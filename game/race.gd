class_name RaceScreen
extends Node3D
## Una pasada de 400 m, sola, contra un rival o de a varios en un torneo.

var main: Node
var rival := -1
var cup := {}          # fecha de copa: el rival que devuelve Cups.foe
var online := {}       # {id, ids, stake, tour} cuando es contra otros jugadores
var watching := false  # espectador
var ghosts := []       # [carril, Ghost] de los autos que llegan por red
var order := []        # en línea: qué piloto va en cada carril de "race", el propio primero
var foes: Array[VehicleSim] = [] # los demás autos; "foe" es el primero
var sounds: Array[Sound] = []    # sus motores
var xs := [Track.LANE, -Track.LANE] # dónde está cada carril
var wait_note: Label   # cuánto falta para la próxima del torneo
var sent := false
var verdict := {}
var _send_t := 0.0
var career: Career
var car: VehicleSim
var foe: VehicleSim
var ai: DriverAI
var race: DragRace
var views: Array[CarView] = []
var hud: RaceHud
var ui: Control
var help: Label
var cam: Camera3D
var cam_mode := 0
var bulbs: Array
var over := false
var end_t := 0.0
var _lit := -1
var _rng := RandomNumberGenerator.new()
var _shake := 0.0
var _over_dt := 0.0
var armed := false
var mode := 0          # 0 cambios con E y embrague solo, 1 automática, 2 manual completa
var auto := true       # el juego maneja el embrague
var shifts := []       # calificación de cada cambio del jugador
var _go := false       # con automática: ya soltó el embrague
var _fresh := false    # soltó el acelerador después de que arrancó el semáforo

func _ready() -> void:
	career = main.career
	_set_mode(clampi(int(career.stats.get("caja", 2 if career.stats.get("manual", false) else 0)), 0, 2))
	_rng.randomize()
	Loading.step("Preparando la pista", 0.1)
	bulbs = Track.build(self, online["tour"]["seats"].size() if online.has("tour") else 2)["bulbs"]
	Loading.step("Acomodando los autos", 0.4)
	if not online.is_empty(): _setup_online()
	if not watching: car = VehicleSim.new(career.vehicle_spec())
	if not watching:
		_add_view(career.model(), career.car()["parts"], career.color(), career.state())
		views.push_front(views.pop_back()) # el propio siempre primero
	if rival >= 0:
		var r := _foe()
		foe = VehicleSim.new(Career.rival_spec(r))
		foe.tire_temp = 0.55
		ai = DriverAI.new(foe, r["skill"], r["rpm"] * 1.04, _rng)
		foes = [foe]
		_add_view(r["car"], {"tires": "ti_slick" if r["tire"] > 1.4 else "ti_semi" if r["tire"] > 1.1 else "ti_street", "rims": ["ri_plato", "ri_rayos", "ri_estrella", "ri_doble", "ri_multi"][rival % 5], "design": _foe_design()}, Color.from_hsv(fmod(rival * 0.37 + 0.08 + hash(cup.get("cup", "")) % 10 * 0.1, 1.0), 0.55, 0.5))
		sounds = [_engine_sound(r["car"])]
	race = DragRace.new([car] + foes)
	for g in ghosts: race.lanes[g[0]]["remote"] = true
	if not watching: main.sound.start_engine(career.build().cylinders())
	main.net.set_where("carrera", career.profile())
	cam = Camera3D.new()
	cam.far = 1600
	add_child(cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.theme = UI.theme()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	hud = RaceHud.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.car = car
	hud.race = race
	hud.mode = mode
	if watching: hud.shift_rpm = car.spec["limiter"] / 1.12
	else: hud.shift_rpm = career.shift_rpm()
	ui.add_child(hud)
	help = UI.label("", 22, UI.INK, "Medium")
	help.position = Vector2(24, 20)
	help.add_theme_stylebox_override("normal", UI.sb(UI.BG, UI.LINE, 10))
	ui.add_child(help)
	car.shift(1)
	_update_cam(1.0)

func _setup_online() -> void:
	var net: Net = main.net
	watching = not net.me() in online["ids"]
	if not watching and not career.build().can_start(): # lo desarmó en el taller justo antes
		watching = true
		net.forfeit.call_deferred()
	var ids: Array = online["ids"].filter(func(i): return watching or i != net.me())
	order = ids if watching else [net.me()] + ids
	if online.has("tour"):
		var seats: Array = online["tour"]["seats"]
		xs = order.map(func(i): return Track.lane_x(seats.find(i), seats.size()))
	for i in ids.size():
		var p: Dictionary = net.players.get(ids[i], {"model": "tero", "tires": "ti_street", "rims": "ri_chapa", "body": 1.0, "color": "#888888"})
		var sim := VehicleSim.new(VehicleSim.spec_for(p["model"], {"gearbox": "gb_5", "diff": "df_373", "tires": p["tires"], "suspension": "su_std"}, VehicleSim.synth_curve(150, 5500), 0.2, 2.0, 7500))
		var g := Ghost.new()
		net.ghosts[ids[i]] = g
		if watching and i == 0:
			car = sim
			ghosts.append([0, g])
		else:
			foes.append(sim)
			ghosts.append([foes.size(), g])
		_add_view(p["model"], {"tires": p["tires"], "rims": p["rims"], "design": p["design"]}, Color(p["color"]), p["body"])
		if online.has("tour"): _name_tag(views[-1], net.name_of(ids[i]))
		var s := _engine_sound(p["model"])
		if watching and i == 0: car_sound = s
		else: sounds.append(s)
	if not foes.is_empty(): foe = foes[0]
	net.tree_go.connect(func(t0: float):
		if race.phase != DragRace.STAGING: return
		race.phase = DragRace.TREE
		race.tree_t = net.now() - t0
		if not watching: _settle())
	net.race_over.connect(_on_verdict)

func _on_verdict(v: Dictionary) -> void:
	verdict = v
	for i in order.size():
		var r: Dictionary = v["reports"].get(order[i], {})
		if not r.is_empty() and (watching or i == 1): race.set_report(i, r)
	if not over: _finish()

var car_sound: Sound

func _engine_sound(model: String) -> Sound:
	var s := Sound.new()
	add_child(s)
	s.volume = 0.35
	s.start_engine(EngineBuild.new(Catalog.car(model)["engine"]).cylinders())
	return s

func _name_tag(v: CarView, text: String) -> void:
	var tag := Label3D.new()
	tag.text = text
	tag.font = UI.font("Bold")
	tag.font_size = 48
	tag.pixel_size = 0.005
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 1.9
	v.add_child(tag)

func _add_view(id: String, parts: Dictionary, col: Color, cond: Variant = 1.0) -> void:
	var v := CarView.new()
	add_child(v)
	v.setup(id, parts, col, cond)
	views.append(v)

func _start() -> void:
	if watching: return
	if not online.is_empty():
		if race.phase == DragRace.STAGING and not armed:
			armed = true
			main.net.arm()
		return
	if race.phase == DragRace.STAGING:
		race.start_tree(_rng)
		_settle()

func _set_mode(m: int, keep := false) -> void:
	mode = m
	auto = m < 2
	if hud: hud.mode = m
	if keep: career.stats["caja"] = m

func _next_mode() -> void:
	if race.phase == DragRace.STAGING or over: _set_mode((mode + 1) % 3, true)

## El jugador sube un cambio.
func _up() -> void:
	if over or mode == 1: return
	if auto and not _go: return
	if car.shift_timer > 0.0: return
	var q := car.shift_up(hud.shift_rpm)
	if q == "": return
	main.sound.fx("place")
	shifts.append(q)
	hud.praise(q)

func _unhandled_input(e: InputEvent) -> void:
	if Help.is_open(ui): return
	if watching:
		if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE: _leave()
		return
	if e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_LEFT_SHOULDER: if race.phase < DragRace.RUN: _set_mode(2)
			JOY_BUTTON_Y: _next_mode()
			JOY_BUTTON_A: _up()
			JOY_BUTTON_X: if mode != 1 and (not auto or _go): if car.gear > 1 or car.v < 1.0: car.shift(-1)
			JOY_BUTTON_START: _start()
	if not (e is InputEventKey and e.pressed and not e.echo): return
	# El que pisa el embrague antes de largar quiere la manual completa
	if auto and not _go and race.phase < DragRace.RUN and e.physical_keycode == KEY_SPACE: _set_mode(2)
	match e.physical_keycode:
		KEY_W, KEY_UP: _restart() # alcanza con un toque
		KEY_T: _next_mode()
		KEY_E, KEY_SHIFT: _up()
		KEY_Q, KEY_CTRL: if mode != 1 and (not auto or _go): if car.gear > 1 or car.v < 1.0: car.shift(-1)
		KEY_C: cam_mode = (cam_mode + 1) % 3
		KEY_ENTER, KEY_KP_ENTER: _start()
		KEY_ESCAPE: _leave()

func _leave() -> void:
	if not online.is_empty():
		if not over and not watching: main.net.forfeit()
		if not watching and race.phase != DragRace.STAGING and not over: _store()
		main.show_garage("En línea")
		return
	if not over and race.phase != DragRace.STAGING: _store()
	main.show_garage("Picadas")

## Le da arranque al motor que se paró. Si está roto, no hay caso.
func _restart() -> void:
	if not car.stalled or car.broken or car.engine_w >= 34.0: return
	car.stalled = false
	car.engine_w = 105.0

func _hold() -> void:
	car.x = 0.0
	car.v = 0.0
	car.y = 0.0
	car.yaw = 0.0

func _settle() -> void:
	_hold()
	car.wheel_w = 0.0
	car.accel = 0.0
	car.transfer = 0.0

func _axis(a: JoyAxis) -> float:
	var v := Input.get_joy_axis(0, a)
	return v if v > 0.05 else 0.0

func _controls() -> void:
	var k := func(a: int, c: int) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(c) else 0.0
	var gas := maxf(k.call(KEY_W, KEY_UP), _axis(JOY_AXIS_TRIGGER_RIGHT))
	# Con la guía encendida, el teclado dosifica el acelerador cuando patina
	if career.assist and race.phase == DragRace.RUN and car.slip > 0.22: gas = minf(gas, clampf(1.0 - (car.slip - 0.22) * 2.0, 0.3, 1.0))
	car.throttle = move_toward(car.throttle, gas, 0.09)
	# Antes del semáforo el motor no pasa de las vueltas que aguanta, así no se
	# rompe calentando cubiertas o esperando a los demás
	if race.phase == DragRace.STAGING: car.throttle = minf(car.throttle, clampf((hud.shift_rpm * 0.95 - car.rpm()) / 300.0, 0.0, 1.0))
	car.brake = maxf(k.call(KEY_S, KEY_DOWN), _axis(JOY_AXIS_TRIGGER_LEFT))
	var stick := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	car.steer = move_toward(car.steer, clampf(k.call(KEY_A, KEY_LEFT) - k.call(KEY_D, KEY_RIGHT) - (stick if absf(stick) > 0.12 else 0.0), -1, 1), 0.06)
	car.clutch = 1.0 if Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER) else move_toward(car.clutch, 0.0, 0.03)
	if auto:
		_automatic(gas)
		return
	# Con el embrague pisado, el freno de largada sostiene el auto en la línea
	if race.phase == DragRace.TREE and car.clutch > 0.9: car.brake = 1.0
	car.line_lock = (Input.is_physical_key_pressed(KEY_B) or Input.is_joy_button_pressed(0, JOY_BUTTON_B)) and race.phase == DragRace.STAGING

## Caja automática: tiene el motor en vueltas de largada y, al apretar W, suelta
## el embrague y pasa los cambios. La reacción sigue siendo la del jugador.
func _automatic(gas: float) -> void:
	car.line_lock = (Input.is_physical_key_pressed(KEY_B) or Input.is_joy_button_pressed(0, JOY_BUTTON_B)) and race.phase == DragRace.STAGING
	if race.phase == DragRace.STAGING:
		car.clutch = 0.0 if car.line_lock else 1.0
		return
	if not _go:
		if car.gear != 1: car.gear = 1
		if gas < 0.1: _fresh = true
		_go = _fresh and gas > 0.4
		car.clutch = 1.0
		car.brake = 1.0
		car.throttle = clampf((clampf(hud.shift_rpm * 0.52, 1800.0, 6000.0) - car.rpm()) / 500.0, 0.0, 1.0)
		return
	car.clutch = move_toward(car.clutch, 0.0, 0.03)
	if car.rpm() > hud.shift_rpm and car.gear < car.spec["ratios"].size() and car.shift_timer <= 0.0 and car.slip < 0.5 and mode == 1:
		car.shift_up(hud.shift_rpm)
		car.shift_timer *= 1.5 # cómoda, pero más lenta que un buen cambio a mano

func _physics_process(dt: float) -> void:
	if not online.is_empty():
		_physics_online(dt)
		return
	if not over: _controls()
	else:
		car.throttle = 0.0
		car.brake = 0.55
		car.steer = clampf(-car.yaw * 5.0 - car.y * 0.4, -1, 1)
		if foe:
			foe.throttle = 0.0
			foe.brake = 0.55
	car.advance(dt)
	if race.phase == DragRace.STAGING: _hold()
	if foe:
		if not over and not race.lanes[1]["done"]: ai.update(dt, race.since_green())
		elif not over:
			foe.throttle = 0.0
			foe.brake = 0.4
		foe.advance(dt)
		if race.phase < DragRace.TREE: foe.x = 0.0
	race.update(dt)
	_wear(dt)
	# Si el rival ya llegó, se espera un poco al jugador
	if foe and race.lanes[1]["done"] and not race.lanes[0]["done"]: _over_dt += dt
	if not over and (race.phase == DragRace.FINISHED or race.lanes[0]["done"] and (foe == null or race.lanes[1]["done"]) or _over_dt > 12.0 or (car.broken and car.v < 0.5) or (race.lanes[0]["out"])):
		_finish()

func _physics_online(dt: float) -> void:
	var net: Net = main.net
	for g in ghosts: g[1].apply(car if g[0] == 0 else foes[g[0] - 1], net.now())
	if race.phase >= DragRace.TREE: race.update(dt)
	if online.has("tour") and race.phase >= DragRace.RUN and not over and not race.lanes[0]["done"]:
		hud.place = "%d.º de %d" % [1 + foes.filter(func(f): return f.x > car.x).size(), order.size()]
	if watching: return
	# El que ya llegó frena solo mientras espera a los demás
	if not over and not race.lanes[0]["done"]: _controls()
	else:
		car.throttle = 0.0
		car.brake = 0.55
		car.steer = clampf(-car.yaw * 5.0 - car.y * 0.4, -1, 1)
	car.advance(dt)
	if race.phase == DragRace.STAGING: _hold()
	_wear(dt)
	_send_t += dt
	if _send_t >= 0.04:
		_send_t = 0.0
		net.send_state(Ghost.pack(car, net.now()))
	if car.broken and not sent and race.phase == DragRace.STAGING: # no va a poder largar: que nadie lo espere
		sent = true
		net.forfeit()
	var l: Dictionary = race.lanes[0]
	if not sent and race.phase >= DragRace.TREE and (l["done"] or l["out"] or (car.broken and car.v < 0.5) or race.since_green() > 45.0):
		sent = true
		net.send_report(race.report(0))

func _wear(dt: float) -> void:
	if car.broken or over: return
	var b := career.build()
	EngineModel.apply_damage(b, EngineModel.damage_rates(b, car.rpm(), car.throttle if not car.cut else 0.2, car.accel / 9.81), dt)
	if b.health.values().any(func(v): return v <= 0.0):
		car.broken = true
		main.sound.fx("break")

func _process(dt: float) -> void:
	views[0].apply(car, xs[0], dt)
	for i in foes.size(): views[i + 1].apply(foes[i], xs[i + 1], dt)
	(car_sound if watching else main.sound).update(car.rpm() if not car.stalled or car.engine_w > 5 else 0.0, car.throttle * (0.25 if car.cut else 1.0), dt, clampf(car.slip * 1.4, 0, 1) if car.wheel_w > 6.0 else 0.0)
	for i in foes.size():
		var f := foes[i]
		var d := cam.position.distance_to(views[i + 1].position)
		sounds[i].volume = clampf(6.0 / (6.0 + d), 0.05, 0.6) / sqrt(foes.size())
		sounds[i].update(f.rpm(), f.throttle, dt, clampf(f.slip, 0, 0.6))
	if wait_note and is_instance_valid(wait_note): _tick_wait()
	_lights()
	_update_cam(dt)
	match race.phase:
		DragRace.STAGING:
			var warm := car.tire_temp >= 0.5
			help.text = ("1. Calentá las cubiertas: mantené B y W\n2. Después, Enter para el semáforo" if not warm else "Cubiertas a punto. Enter para el semáforo") + "\n\nW acelera     S frena     A y D volante\n" + ["E sube el cambio, Q lo baja. El embrague va solo.\nCambiá cuando la aguja entra en la zona verde.\nT: caja automática", "Caja automática: no hay que tocar nada más, pero es más lenta.\nT: manual con embrague", "Manual completa. Espacio embrague     E sube     Q baja\nT: embrague solo"][mode] + "\nC cámara     F1 ayuda     Esc volver"
			if not online.is_empty():
				if watching: help.text = "Mirando la picada. Esc para salir"
				elif armed: help.text = "Listo. Esperando a los demás..." if online.has("tour") else "Listo. Esperando al otro piloto..."
				else: help.text += "\n\nContra " + ", ".join(order.slice(1).map(func(i): return main.net.name_of(i)))
				if online.has("tour"): help.text = "Torneo, carrera %d de %d\n\n" % [online["tour"]["n"], online["tour"]["total"]] + help.text
			if car.stalled: help.text = "Se paró el motor. Tocá W para arrancar."
		DragRace.TREE: help.text = "" if watching else ("Con la luz verde, apretá W" if _fresh else "Soltá W y volvé a apretarla con la luz verde") if auto else "Mantené Espacio, subí las vueltas con W\ny soltá Espacio con la luz verde"
		_ when auto and not _go and not watching: help.text = "¡Verde! Apretá W" if _fresh else "¡Verde! Soltá W y apretala de nuevo"
		_: help.text = "Se paró el motor. Tocá W para arrancar." if car.stalled and not race.lanes[0]["done"] else "Llegaste. Esperando a los demás..." if race.lanes[0]["done"] and online.has("tour") else ""
	if car.broken and not watching: help.text = "Se rompió el motor: con W no arranca.\nDespués de la carrera se arregla en el taller." + ("\nEsperando a los demás..." if not online.is_empty() else "")
	elif not watching and car.throttle > 0.3: _restart()
	help.visible = help.text != "" and not over

func _lights() -> void:
	var g := race.since_green() >= 0.0 and race.phase >= DragRace.TREE
	var st := race.ambers() + (10 if g else 0) + (100 if race.lanes[0]["foul"] else 0)
	if st == _lit: return
	if race.ambers() > 0: main.sound.fx("beep")
	elif g and _lit < 10: main.sound.fx("go")
	_lit = st
	for i in 3: bulbs[i].emission_energy_multiplier = 5.0 if race.ambers() > i else 0.0
	bulbs[3].emission_energy_multiplier = 5.0 if g and not race.lanes[0]["foul"] else 0.0
	bulbs[4].emission_energy_multiplier = 5.0 if race.lanes[0]["foul"] else 0.0

func _update_cam(dt: float) -> void:
	var p := views[0].position
	var g := clampf(car.accel / 9.81, -1, 1.5)
	_shake = lerpf(_shake, clampf(car.v / 60.0, 0, 1) * 0.012 + (0.01 if car.slip > 0.4 else 0.0), 0.1)
	var j := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0) * _shake
	var goal: Vector3
	var look: Vector3
	match cam_mode:
		0:
			goal = p + Vector3(-0.9, 1.75, -5.6 - g * 0.7)
			look = p + Vector3(-0.35, 0.95, 6)
			if online.has("tour"): # más atrás y mirando hacia el medio, para ver a los demás
				var side: float = -xs[0] / maxf(1.0, absf(xs[0]))
				goal = p + Vector3(-side * 0.6, 2.7, -8.8 - g * 0.7)
				look = p + Vector3(side * 2.4, 0.6, 6)
		1:
			goal = p + Basis(Vector3.UP, car.yaw) * Vector3(0, views[0].eye_y(), 0.55)
			look = goal + Basis(Vector3.UP, car.yaw) * Vector3(0, -0.03 + g * 0.02, 10)
		2:
			goal = p + Vector3(5.2, 0.8, 4.2)
			look = p + Vector3(-1.2, 0.6, 0)
			if online.has("tour"): # de costado taparía el auto de al lado
				goal = p + Vector3(-signf(p.x) * 2.0, 2.4, 8.5)
				look = p + Vector3(-signf(p.x) * 1.5, 0.5, 0)
	cam.position = goal if cam_mode == 1 else Vector3(lerpf(cam.position.x, goal.x, 1.0 - exp(-dt * 8.0)), lerpf(cam.position.y, goal.y, 1.0 - exp(-dt * 8.0)), goal.z)
	cam.look_at(look)
	cam.position += j
	cam.fov = lerpf(cam.fov, 52.0 + clampf(car.v / 60.0, 0, 1) * 20.0, 1.0 - exp(-dt * 4.0))

func _store() -> void:
	career.build().heat_cycle()
	career.save()

func _finish() -> void:
	over = true
	var me: Dictionary = race.lanes[0]
	if not online.is_empty():
		_finish_online(me)
		return
	var win: bool = race.winner() == 0 and me["done"] and not me["foul"] and not me["out"]
	var gain := 0
	if not cup.is_empty():
		if win:
			var w := Cups.win(career, cup["cup"], cup["n"])
			career.money -= w["gain"] # se suma abajo con el resto
			gain = w["gain"]
			trophy = w["trophy"]
		else: Season.add(career, 2)
	elif rival < 0: gain = 60 if me["done"] else 0
	elif win:
		var pr: int = Catalog.rivals()[rival]["prize"]
		gain = pr if rival >= career.beaten else int(pr * 0.35)
		Season.add(career, 25 if rival >= career.beaten else 5)
		career.beaten = maxi(career.beaten, rival + 1)
	career.money += gain
	_count(me, win and rival >= 0, "")
	if me["done"] and not me["foul"] and (career.best_et == 0.0 or me["times"][-1] < career.best_et): career.best_et = me["times"][-1]
	if not watching: _store()
	_slip(me, win, gain)

func _count(me: Dictionary, win: bool, pre: String) -> void:
	career.stats[pre + "races"] += 1
	if win: career.stats[pre + "wins"] += 1
	career.stats["km"] += car.x / 1000.0
	if me["done"]:
		career.stats["top"] = maxf(career.stats["top"], me["speed"])
		first = career.done_step("picada")

var first := 0
var trophy := ""  # categoría de copa recién ganada

func _foe_design() -> Dictionary:
	if cup.is_empty(): return {}
	return {"kind": hash([cup["cup"], cup["n"]]) % CarBuild.DESIGNS.size(), "col": ["#e9e4d6", "#101113", "#e0a81a", "#b3201a"][(rival + rival / 4) % 4], "num": hash(cup["name"]) % 98 + 1}

func _foe() -> Dictionary: return cup if not cup.is_empty() else Catalog.rivals()[rival]

func _finish_online(me: Dictionary) -> void:
	var win: bool = verdict["winner"] == main.net.me()
	var gain := 0
	if not watching:
		if verdict["winner"] != 0: gain = int(online["stake"]) * (1 if win else -1)
		career.money = maxi(0, career.money + gain)
		_count(me, win, "net_")
		if main.net.bots == null and order.filter(func(i): return not Bots.is_bot(i)).size() > 1: Season.add(career, 15 if win else 5)
		if me["done"] and not me["foul"] and (career.best_et == 0.0 or me["times"][-1] < career.best_et): career.best_et = me["times"][-1]
		_store()
	if online.has("tour"):
		main.net.set_where("carrera", career.profile()) # si se rompió el motor, la sala se entera
		_tour_slip(me)
	else: _slip(me, win, gain)

const PLACES := ["primero", "segundo", "tercero", "cuarto", "quinto", "sexto"]

## Planilla de una carrera de torneo, con la tabla de posiciones al lado.
func _tour_slip(me: Dictionary) -> void:
	var t: Tour = main.net.tour
	var id: int = main.net.me()
	var place: Array = verdict.get("order", [])
	hud.place = ""
	var v := UI.panel(ui, Control.PRESET_CENTER_LEFT, Rect2(40, -300, 640, 10))
	var title := "Carrera terminada"
	if verdict["why"] != "": title = verdict["why"]
	elif watching: title = "Ganó " + t.name_of(verdict["winner"]) if verdict["winner"] != 0 else "Nadie llegó a la meta"
	elif me["foul"]: title = "Largaste antes de tiempo"
	elif me["out"]: title = "Te fuiste de tu carril"
	elif car.broken: title = "Rompiste el motor"
	elif not me["done"]: title = "No llegaste a la meta"
	elif id in place: title = "Ganaste" if verdict["winner"] == id else "Saliste " + PLACES[place.find(id)]
	v.add_child(UI.label(title, 44, UI.GREEN if verdict["winner"] == id and not watching else UI.INK, "Bold"))
	if not place.is_empty():
		var rows := []
		for k in place.size():
			var r: Dictionary = verdict["reports"][place[k]]
			var et: String = UI.num(r["times"][-1], 2) + " s" if r["done"] else "no llegó"
			rows.append([place[k], [UI.num(r["reaction"], 3) if r["started"] else "", "falta" if r["foul"] or r["out"] else et, "%d km/h" % int(r["speed"]) if r["done"] else "", str(verdict["pts"][place[k]])]])
		v.add_child(UI.label("Carrera %d de %d" % [online["tour"]["n"], online["tour"]["total"]], 22, UI.DIM))
		v.add_child(tour_grid(t, id, rows, ["Reacción", "402 m", "Velocidad", "Puntos"]))
	if not watching:
		if not shifts.is_empty(): v.add_child(UI.label("Cambios perfectos: %d de %d" % [shifts.count("Perfecto"), shifts.size()], 20, UI.DIM, "SemiBold"))
		for q in Goals.check(career): v.add_child(UI.label(q, 22, UI.GREEN, "SemiBold", true))
		career.save()
		if first > 0: v.add_child(UI.label("Primer paso hecho: %s más" % UI.money(first), 22, UI.GREEN, "SemiBold"))
		for d in career.build().diagnose().slice(0, 2): v.add_child(UI.label("!  " + d["text"], 20, UI.RED if d["sev"] == 2 else UI.YELLOW, "Medium", true))
	if not t.s.is_empty():
		var w := UI.panel(ui, Control.PRESET_CENTER_LEFT, Rect2(720, -300, 470, 10))
		var done: bool = t.s["done"]
		w.add_child(UI.label("%s ganó el torneo" % t.name_of(t.table()[0]) if done else "Posiciones", 34, UI.YELLOW if done else UI.INK, "Bold", true))
		w.add_child(tour_table(t, id))
	var h := HBoxContainer.new()
	v.add_child(h)
	if t.on():
		wait_note = UI.label("", 22, UI.YELLOW, "SemiBold", true)
		v.add_child(wait_note)
		v.move_child(h, -1)
		if t.has(id):
			var b := UI.button("Listo para la próxima", func(): pass, true)
			b.pressed.connect(func():
				b.disabled = true
				t.ask("listo"))
			h.add_child(b)
	h.add_child(UI.button("Volver al taller", func(): main.show_garage("En línea"), not t.on()))

func _tick_wait() -> void:
	var t: Tour = main.net.tour
	if not t.on():
		wait_note.text = "El torneo se suspendió."
		return
	var hum := t.humans()
	wait_note.text = "La próxima larga en %d s" % ceili(t.left())
	if hum.size() > 1: wait_note.text += ", o cuando estén todos listos (%d de %d)" % [t.s["ready"].size(), hum.size()]

## Posiciones del torneo. También la usa la pestaña En línea.
static func tour_table(t: Tour, me: int) -> GridContainer:
	return tour_grid(t, me, t.table().map(func(i): return [i, [str(t.s["wins"][i]), UI.num(t.s["best"][i], 2) + " s" if t.s["best"][i] < 99.0 else "", str(t.s["pts"][i])]]), ["Ganadas", "Mejor", "Puntos"])

## rows: [piloto, [textos]] en orden de puesto.
static func tour_grid(t: Tour, me: int, rows: Array, heads: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = heads.size() + 2
	g.add_theme_constant_override("h_separation", 14)
	for q in ["", "Piloto"] + heads: g.add_child(UI.label(q, 18, UI.DIM))
	for k in rows.size():
		var col := UI.YELLOW if rows[k][0] == me else UI.INK
		g.add_child(UI.label("%d.º" % (k + 1), 22, col, "Bold"))
		var nm := UI.label(t.name_of(rows[k][0]), 22, col, "SemiBold")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		nm.custom_minimum_size.x = 120
		g.add_child(nm)
		for q in rows[k][1]: g.add_child(UI.label(q, 22, col))
	return g

func _slip(me: Dictionary, win: bool, gain: int) -> void:
	var v := UI.panel(ui, Control.PRESET_CENTER_LEFT, Rect2(60, -260, 520, 10))
	var title := "Pasada terminada"
	if watching: title = "Ganó " + main.net.name_of(verdict["winner"]) if verdict["winner"] != 0 else "Nadie llegó a la meta"
	elif verdict.get("why", "") != "": title = verdict["why"]
	elif not online.is_empty() and not me["foul"] and not me["out"] and not car.broken: title = "Ganaste" if win else "Perdiste" if verdict["winner"] != 0 else "Nadie llegó a la meta"
	elif me["foul"]: title = "Largaste antes de tiempo"
	elif me["out"]: title = "Te fuiste de tu carril"
	elif car.broken: title = "Rompiste el motor"
	elif rival >= 0: title = "Ganaste" if win else "Perdiste"
	elif not me["done"]: title = "No llegaste a la meta"
	v.add_child(UI.label(title, 44, UI.GREEN if win else UI.INK, "Bold"))
	var g := GridContainer.new()
	g.columns = 3 if foe else 2
	g.add_theme_constant_override("h_separation", 34)
	v.add_child(g)
	var cols := [me] + ([race.lanes[1]] if foe else [])
	g.add_child(UI.label("", 20))
	g.add_child(UI.label("Vos" if not watching else main.net.name_of(order[0]), 22, UI.YELLOW, "SemiBold"))
	if foe: g.add_child(UI.label(_foe()["name"] if online.is_empty() else main.net.name_of(order[1]), 22, UI.DIM, "SemiBold"))
	g.add_child(UI.label("Reacción", 22, UI.DIM))
	for l in cols: g.add_child(UI.label(UI.num(l["reaction"], 3) + " s" if l["started"] else "sin salir", 24))
	for i in DragRace.MARKS.size():
		g.add_child(UI.label(DragRace.MARK_NAMES[i], 22, UI.DIM))
		for l in cols: g.add_child(UI.label(UI.num(l["times"][i], 3 if i < 4 else 2) + " s" if l["times"].size() > i else "sin tiempo", 24 if i < 4 else 30, UI.INK, "Medium" if i < 4 else "Bold"))
	g.add_child(UI.label("Velocidad", 22, UI.DIM))
	for l in cols: g.add_child(UI.label("%d km/h" % int(l["speed"]) if l["done"] else "sin dato", 24))
	if not shifts.is_empty() and not watching:
		var good := shifts.count("Perfecto")
		v.add_child(UI.label("Cambios perfectos: %d de %d" % [good, shifts.size()], 22, UI.GREEN if good == shifts.size() else UI.INK, "SemiBold"))
	if gain > 0: v.add_child(UI.label("Cobraste %s" % UI.money(gain), 26, UI.YELLOW, "SemiBold"))
	if gain < 0: v.add_child(UI.label("Pagaste %s" % UI.money(-gain), 26, UI.RED, "SemiBold"))
	if trophy != "": v.add_child(UI.label("Ganaste la %s de %s" % [Cups.cup(cup["cup"])["name"], trophy], 28, UI.GREEN, "Bold", true))
	if not cup.is_empty(): v.add_child(UI.label("%s, %s. Fecha %d de %d." % [Cups.cup(cup["cup"])["name"], Cups.TIERS[cup["n"] / Cups.DATES], cup["n"] % Cups.DATES + 1, Cups.DATES], 20, UI.DIM, "Medium", true))
	for t in [] if watching else Goals.check(career): v.add_child(UI.label(t, 22, UI.GREEN, "SemiBold", true))
	if not watching: career.save()
	if first > 0: v.add_child(UI.label("Primer paso hecho: %s más" % UI.money(first), 22, UI.GREEN, "SemiBold"))
	for d in [] if watching else career.build().diagnose().slice(0, 3): v.add_child(UI.label("!  " + d["text"], 20, UI.RED if d["sev"] == 2 else UI.YELLOW, "Medium", true))
	var h := HBoxContainer.new()
	v.add_child(h)
	if online.is_empty() and career.out_block() == "":
		h.add_child(UI.button("Correr de nuevo", func(): main.show_race(rival) if cup.is_empty() else main.show_cup(cup["cup"], cup["n"])))
		if win and not cup.is_empty() and cup["n"] + 1 < Cups.RACES: h.add_child(UI.button("Fecha siguiente", func(): main.show_cup(cup["cup"], cup["n"] + 1), true))
	h.add_child(UI.button("Volver al taller", func(): main.show_garage("Picadas" if online.is_empty() else "En línea", "" if cup.is_empty() else "Copas"), cup.is_empty() or not win))
