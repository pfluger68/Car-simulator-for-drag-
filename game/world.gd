class_name WorldScreen
extends Node3D
## Mapa abierto: manejar entre pueblos, encontrar autos, regatear y comprarlos.

const DAY_LENGTH := 1500.0 # segundos reales por día de juego
const LOANER := {"gearbox": "gb_4", "diff": "df_373", "tires": "ti_street", "suspension": "su_std"}

var main: Node
var career: Career
var map := WorldMap.get_map()
var world: WorldView
var car: RoadSim
var own := true
var view: CarView
var cam: Camera3D
var cam_mode := 0
var cam_yaw := 0.0
var orbit := Vector2.ZERO
var orbit_idle := 9.0
var sun: DirectionalLight3D
var env: Environment
var ui: Control
var hud: WorldHud
var prompt: Label
var toast: Label
var toast_t := 0.0
var panel: Control        # ficha del auto, menú de pausa
var big_map: MapView
var finds := {}           # lugar -> [{"f", "view", "box"}]
var to_build: Array = []
var target := {}          # hallazgo o lugar al alcance
var others := {}          # jugador -> {"roam", "view", "tag", "ride", "sound"}
var dead := false
var look_t := 0.0
var traffic: Traffic
var rides := {}          # índice de vehículo -> CarBake
var crowd: Crowd
var beam: SpotLight3D
var lights_mode := 0     # 0 automáticas, 1 prendidas, 2 apagadas
var on_foot := false
var feet := {"pos": Vector2.ZERO, "yaw": 0.0, "v": 0.0, "step": 0.0, "shirt": Color("b5432e"), "pants": 0.2, "skin": 0.3, "tall": 1.0, "hair": 0.2}
var dark := 0.0
var _send_t := 0.0
var _scan_t := 0.0
var _build_t := 0.0
var _hull := Vector3.ZERO

func _ready() -> void:
	career = main.career
	own = career.out_block() == "" and career.world.get("ride", "own") == "own"
	if not map.first_yard() in career.world["known"]: career.world["known"].append(map.first_yard())
	_sky()
	cam = Camera3D.new()
	cam.near = 0.15
	cam.far = 3400
	add_child(cam)
	world = WorldView.new()
	add_child(world)
	var home := map.poi("taller")
	var at := WorldMap.to_world(home, Vector2(0, 12))
	var yaw: float = home["rot"]
	if career.world.has("x"):
		at = Vector2(career.world["x"], career.world["z"])
		yaw = career.world["yaw"]
	world.setup(at)
	Loading.step("Sacando los autos a la calle", 0.82)
	traffic = Traffic.new(map)
	CarBake.warm()
	if main.net.bots: main.net.bots.join_traffic(traffic, at)
	crowd = Crowd.new()
	add_child(crowd)
	Loading.step("Preparando tu auto", 0.9)
	_spawn_car(at, yaw)
	_ui()
	main.net.roam_state.connect(_on_roam)
	main.net.changed.connect(_net_changed)
	main.net.notice.connect(say)
	_announce()
	_scan()

func _exit_tree() -> void:
	main.sound.volume = 1.0
	_remember()

## Dónde está el jugador, en auto o a pie.
func here() -> Vector2: return feet["pos"] if on_foot else car.pos

func _remember() -> void:
	career.world["x"] = car.pos.x
	career.world["z"] = car.pos.y
	career.world["yaw"] = car.yaw

func ride_model() -> String: return career.model() if own else "churrinche"

func _announce() -> void:
	var p := career.profile()
	p["ride"] = ride_model()
	if not own:
		p["color"] = "#6f7f8a"
		p["tires"] = "ti_street"
	main.net.set_where("mapa", p)

func _spawn_car(at: Vector2, yaw: float) -> void:
	var spec := career.vehicle_spec() if own else VehicleSim.spec_for("churrinche", LOANER, VehicleSim.synth_curve(115, 4400), 0.24, 1.6, 5000)
	car = RoadSim.new(spec)
	car.map = map
	car.pos = at
	car.yaw = yaw
	car.gear = 1
	cam_yaw = yaw
	if view: view.queue_free()
	view = CarView.new()
	add_child(view)
	if own: view.setup(career.model(), career.car()["parts"], career.color(), career.state())
	else: view.setup("churrinche", LOANER, Color("6f7f8a"), 0.72)
	beam = CarBake.headlight(Vector3(0, view.body["nose"], view.L / 2), true)
	view.add_child(beam)
	main.sound.start_engine(career.build().cylinders() if own else 6)

func _sky() -> void:
	var we := WorldEnvironment.new()
	env = Studio.environment(Color("4f7fb5"), Color("d9d6c4"), Color("77704f"), 0.75)
	env.fog_enabled = true
	env.fog_density = 0.00042
	env.fog_sky_affect = 0.25
	env.adjustment_enabled = true # un poco más de contraste y color que en el taller
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.04
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220
	(env.sky.sky_material as ShaderMaterial).set_shader_parameter("stars", _stars())
	add_child(sun)
	_light()

func _stars() -> ImageTexture:
	var img := Image.create(4096, 2048, false, Image.FORMAT_L8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 3600:
		var lat := asin(rng.randf()) # parejo sobre la media esfera de arriba
		var b := pow(rng.randf(), 3.0) * 0.85 + 0.15
		img.set_pixel(rng.randi() % 4096, int((0.5 - lat / PI) * 2047), Color(b, b, b * rng.randf_range(0.85, 1.0)))
	return ImageTexture.create_from_image(img)

var _lit := -9.0
func hour() -> float: return career.hour()

func _light(now := false) -> void:
	# El cielo cambia lento: no hace falta rehacerlo en cada cuadro
	if not now and absf(float(career.world["day"]) - _lit) < 0.0006: return
	_lit = career.world["day"]
	dark = career.darkness()
	var k := sin(clampf(inverse_lerp(6.2, 20.2, hour()), 0, 1) * PI) # 0 al alba y al ocaso, 1 al mediodía
	var warm := pow(1.0 - k, 1.6)
	sun.rotation_degrees = Vector3(-8.0 - 50.0 * k, 100.0 + clampf(inverse_lerp(6.2, 20.2, hour()), 0, 1) * 160.0, 0)
	sun.light_color = Color("fff3df").lerp(Color("ffb878"), warm)
	sun.light_energy = lerpf(0.9, 1.5, k)
	var sm: ShaderMaterial = env.sky.sky_material
	var put := func(k: String, day: Color, night: Color) -> void: sm.set_shader_parameter(k, day.lerp(night, dark))
	put.call("top", Color("3f74b4").lerp(Color("4a6794"), warm), Color("0a1022"))
	put.call("low", Color("c3d3de").lerp(Color("f0b884"), warm), Color("222d42"))
	put.call("cloud_lit", Color("f6f5f1").lerp(Color("ffcf9e"), warm), Color("2c3548"))
	put.call("cloud_dark", Color("8f9caa").lerp(Color("8a7480"), warm), Color("131a28"))
	put.call("ground_far", Color("98957a"), Color("0b0e14"))
	put.call("ground_near", Color("77704f"), Color("050608"))
	sm.set_shader_parameter("night", smoothstep(0.5, 1.0, dark))
	sm.set_shader_parameter("cover", 0.50 + 0.12 * sin(career.world["day"] * 2.3))
	sm.set_shader_parameter("drift", Vector2(0.9, 0.4) * float(career.world["day"]) * 0.8)
	env.fog_light_color = Color("c3cfd4").lerp(Color("dcab80"), warm)
	# De noche: luna tenue, cielo azul oscuro y estrellas
	if dark > 0.5: sun.rotation_degrees = Vector3(-42, 200, 0)
	sun.light_color = sun.light_color.lerp(Color("9db4e0"), dark)
	sun.light_energy = lerpf(sun.light_energy, 0.0, smoothstep(0.0, 0.5, dark)) if dark <= 0.5 else 0.32 * smoothstep(0.5, 1.0, dark)
	sun.light_specular = 0.5 * (1.0 - dark)
	env.fog_light_color = env.fog_light_color.lerp(Color("0c121d"), dark)
	env.ambient_light_energy = lerpf(0.75, 2.2, dark)

## --- Interfaz ---

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.theme = UI.theme()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	hud = WorldHud.new()
	hud.screen = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	prompt = _banner(Control.PRESET_CENTER_BOTTOM, -120, 24)
	toast = _banner(Control.PRESET_CENTER_TOP, 26, 26)
	say("W acelera, S frena y da marcha atrás, A y D doblan. G bajar del auto, M mapa, C cámara, F1 ayuda.", 9.0)

func _banner(preset: int, y: float, size: int) -> Label:
	var l := UI.label("", size, UI.INK, "SemiBold")
	l.set_anchors_preset(preset)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.offset_top = y
	l.add_theme_stylebox_override("normal", UI.sb(UI.BG, UI.LINE, 10))
	l.visible = false
	ui.add_child(l)
	return l

func say(t: String, secs := 4.5) -> void:
	toast.text = t
	toast.reset_size()
	toast_t = secs

func close_panel() -> void:
	if panel: panel.queue_free()
	panel = null
	if big_map: big_map.queue_free()
	big_map = null

func busy() -> bool: return panel != null or big_map != null or Help.is_open(ui) or Loading.on()

func _card(w: float) -> VBoxContainer:
	close_panel()
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(panel)
	return UI.panel(panel, Control.PRESET_CENTER_LEFT, Rect2(40, -250, w, 10))

func open_find(e: Dictionary) -> void:
	var f: Dictionary = e["f"]
	var c := Catalog.car(f["model"])
	var v := _card(430)
	v.add_child(UI.label(c["name"], 40, UI.INK, "Bold"))
	v.add_child(UI.label("%s, origen %s" % [Finds.CLASS_LABEL[f["class"]], c["origin"]], 22, UI.YELLOW if f["class"] in ["coleccion", "alta"] else UI.DIM, "SemiBold"))
	v.add_child(UI.label(f["story"], 20, UI.INK, "Medium", true))
	UI.row(v, "Motor", Catalog.engine(c["engine"])["name"])
	UI.row(v, "Estado del motor", {"andando": "Arranca" + (", se lo nota cansado" if f["wear"] > 0.4 else ""), "parado": "No arranca", "desarmado": "Desarmado, faltan piezas"}[f["engine"]], UI.GREEN if f["engine"] == "andando" else UI.RED)
	UI.row(v, "Chapa", "%d %%" % int(round(f["body"] * 100)), UI.GREEN if f["body"] > 0.8 else UI.YELLOW if f["body"] > 0.4 else UI.RED)
	if f["tuned"]: UI.row(v, "Se ve", "Tiene piezas de competición", UI.YELLOW)
	UI.row(v, "Piden", UI.money(f["price"]), UI.YELLOW)
	UI.row(v, "Grúa hasta tu taller", UI.money(Finds.freight(f["pos"])))
	UI.row(v, "Tenés", UI.money(career.money))
	var total: int = f["price"] + Finds.freight(f["pos"])
	var buy := UI.button("Comprar y mandarlo al taller  %s" % UI.money(total), func(): _buy(e), true)
	buy.disabled = career.money < total
	v.add_child(buy)
	if not f["id"] in career.world["haggled"]:
		v.add_child(UI.button("Regatear", func():
			career.world["haggled"].append(f["id"])
			var before: int = f["price"]
			f["price"] = int(f["price"] * f["haggle"])
			say("Te lo dejo en %s." % UI.money(f["price"]) if before - f["price"] > before * 0.03 else "Ese es el precio. No bajo más.")
			open_find(e)))
	v.add_child(UI.button("Seguir viaje", close_panel))

func _buy(e: Dictionary) -> void:
	var why := Finds.buy(e["f"], career)
	if why != "":
		say(why)
		return
	main.sound.fx("place")
	e["view"].queue_free()
	for k in finds: finds[k].erase(e)
	target = {}
	close_panel()
	career.save()
	say("La grúa se lo lleva a tu taller.")

func open_menu() -> void:
	var v := _card(360)
	var fee := _tow()
	v.add_child(UI.label("Pausa", 40, UI.INK, "Bold"))
	v.add_child(UI.button("Seguir manejando", close_panel, true))
	if _at("taller") and career.out_block() == "": v.add_child(UI.button("Salir en la camioneta" if own else "Salir en tu " + career.car_name(), func():
		career.world["ride"] = "loaner" if own else "own"
		own = not own
		_spawn_car(car.pos, car.yaw)
		_announce()
		close_panel()))
	if _at("taller"): v.add_child(UI.button("Dormir hasta mañana", func():
		career.sleep()
		Jobs.expire(career)
		say("Empieza otro día.")
		close_panel()))
	v.add_child(UI.button("Volver al camino más cercano", func():
		reset_to_road()
		close_panel()))
	v.add_child(UI.button("Volver al taller en grúa  %s" % UI.money(fee), _go_home))
	v.add_child(UI.button("Ayuda (F1)", func():
		close_panel()
		Help.open(ui, career, 4)))
	v.add_child(UI.button("Opciones", _graphics))
	v.add_child(UI.button("Reportar un error (F8)", func(): Report.open(main)))
	v.add_child(UI.button("Salir al menú" if career.demo else "Guardar y salir al menú", func():
		_remember()
		career.save()
		main.show_menu()))

func _graphics() -> void:
	var v := _card(430)
	v.add_child(UI.label("Opciones", 36, UI.INK, "Bold"))
	Gfx.panel(v, get_viewport(), _graphics)
	v.add_child(UI.button("Volver", open_menu))

func _at(id: String) -> bool:
	var q := map.poi(id)
	return here().distance_to(q["pos"]) < q["r"] + 12.0

func _tow() -> int: return 0 if _at("taller") else mini(Finds.freight(car.pos), career.money)

func _go_home() -> void:
	career.money -= _tow()
	var h := map.poi("taller")
	car.pos = WorldMap.to_world(h, Vector2(0, 12))
	car.yaw = h["rot"]
	_enter("Mecánica")

func _enter(tab: String) -> void:
	_wear()
	if own: career.build().heat_cycle()
	if _at("taller"): # el auto queda estacionado en la puerta
		car.pos = WorldMap.to_world(map.poi("taller"), Vector2(0, 12))
		car.yaw = map.poi("taller")["rot"]
	_remember()
	career.save()
	main.show_garage(tab)

func reset_to_road() -> void:
	on_foot = false
	var best := INF
	var at := car.pos
	var yaw := car.yaw
	for r in map.roads:
		var pts: PackedVector2Array = r["pts"]
		for i in pts.size() - 1:
			var d := car.pos.distance_squared_to(pts[i])
			if d < best and not map.push_out(pts[i], 1.3, [])["hit"]:
				best = d
				at = pts[i]
				var dir := pts[i + 1] - pts[i]
				yaw = atan2(dir.x, dir.y)
	car.pos = at
	car.yaw = yaw
	for k in ["v", "vy", "yaw_rate", "wheel_w", "accel"]: car.set(k, 0.0)
	car.gear = 1

## --- Entrada ---

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		orbit += Vector2(-e.relative.x * 0.005, e.relative.y * 0.003)
		orbit.y = clampf(orbit.y, -0.25, 0.9)
		orbit_idle = 0.0
	if e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A: _use()
			JOY_BUTTON_Y: _toggle_foot()
			JOY_BUTTON_START: _toggle_menu()
			JOY_BUTTON_BACK: _toggle_map()
	if not (e is InputEventKey and e.pressed and not e.echo): return
	match e.physical_keycode:
		KEY_F, KEY_ENTER: _use()
		KEY_G: _toggle_foot()
		KEY_L: if not on_foot:
			lights_mode = (lights_mode + 1) % 3
			say(["Luces automáticas.", "Luces prendidas.", "Luces apagadas."][lights_mode], 2.0)
		KEY_M, KEY_TAB: _toggle_map()
		KEY_ESCAPE: _toggle_menu()
		KEY_C: cam_mode = (cam_mode + 1) % 3
		KEY_E: if not busy() and not on_foot: _manual(1)
		KEY_Q: if not busy() and not on_foot: _manual(-1)
		KEY_T:
			car.auto_box = not car.auto_box
			say("Caja automática." if car.auto_box else "Caja manual: E sube, Q baja.")

func _manual(d: int) -> void:
	car.auto_box = false
	car.shift(d)

func _toggle_menu() -> void:
	if busy(): close_panel()
	else: open_menu()

func _toggle_map() -> void:
	var was := big_map != null
	close_panel()
	if was: return
	big_map = MapView.new()
	big_map.screen = self
	big_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(big_map)

func _use() -> void:
	if busy() or target.is_empty(): return
	if target.has("f"): open_find(target)
	elif target.has("rival"): _dare(target["rival"])
	elif target.has("search"): _rummage(target)
	elif target.has("ride"): _toggle_foot()
	elif target["kind"] == "taller": _enter("Motor")
	else: _enter("Picadas")

func _dare(id: int) -> void:
	if not main.net.players.has(id): return
	if not own:
		say("Para correr necesitás tu auto en condiciones, no la camioneta prestada.")
		return
	var v := _card(400)
	v.add_child(UI.label("Desafiar a %s" % main.net.name_of(id), 34, UI.INK, "Bold", true))
	for stake in [0, 200, 1000]:
		var b := UI.button("Sin apuesta" if stake == 0 else "Por " + UI.money(stake), func():
			close_panel()
			main.net.challenge(id, stake)
			say("Desafío enviado a %s." % main.net.name_of(id)), stake == 0)
		b.disabled = stake > 0 and (career.demo or career.money < stake)
		v.add_child(b)
	v.add_child(UI.button("Seguir viaje", close_panel))

## Avisa y paga un primer paso.
func _step_done(what: String) -> void:
	var n := career.done_step(what)
	if n > 0: say("Primer paso hecho. Ganaste %s." % UI.money(n), 5.0)

func _controls(dt: float) -> void:
	var k := func(a: int, b: int) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0
	var axis := func(a: int) -> float:
		var q := Input.get_joy_axis(0, a)
		return q if absf(q) > 0.12 else 0.0
	var go: float = maxf(k.call(KEY_W, KEY_UP), axis.call(JOY_AXIS_TRIGGER_RIGHT))
	var stop: float = maxf(k.call(KEY_S, KEY_DOWN), axis.call(JOY_AXIS_TRIGGER_LEFT))
	var steer := clampf(k.call(KEY_A, KEY_LEFT) - k.call(KEY_D, KEY_RIGHT) - axis.call(JOY_AXIS_LEFT_X), -1, 1)
	car.handbrake = 1.0 if Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_B) else 0.0
	if busy() or dead or on_foot:
		go = 0.0
		stop = 1.0 if car.gear >= 0 else 0.0
		steer = 0.0
		car.handbrake = 1.0
	elif car.auto_box:
		# Parado, S pone marcha atrás y W vuelve a primera
		if stop > 0.1 and go < 0.1 and car.v < 0.5 and car.gear >= 0:
			car.v = minf(car.v, 0.0)
			car.gear = -1
		elif go > 0.1 and car.gear <= 0 and car.v > -0.5: car.gear = 1
	if car.gear == -1 and car.auto_box and not busy():
		var t := go
		go = stop
		stop = t
	if career.assist and car.slip > 0.2: go = minf(go, clampf(1.0 - (car.slip - 0.2) * 2.0, 0.25, 1.0))
	car.throttle = move_toward(car.throttle, go, dt * 5.0)
	car.brake = move_toward(car.brake, stop, dt * 6.0)
	# Con las ayudas, el volante también contravolantea si se cruza la cola
	if career.assist and car.v > 6.0: steer = clampf(steer + clampf(atan2(car.vy, car.v), -0.5, 0.5) * 1.6, -1, 1)
	car.steer = move_toward(car.steer, steer, dt * (3.2 if steer != 0.0 else 5.0))
	if car.stalled and not car.broken and not on_foot and go > 0.3 and car.engine_w < 34.0:
		car.stalled = false
		car.engine_w = 105.0

## --- Simulación ---

func _physics_process(dt: float) -> void:
	_controls(dt)
	_step_traffic(dt)
	car.advance(dt)
	if on_foot: _walk(dt)
	if car.bump > 2.5:
		main.sound.fx("place")
		if own:
			var cb := career.state()
			cb.hit(car.bump, car.bump_dir)
			for p in view.panels: view.refresh_panel(p)
			career.sync()
			car.spec["pull"] = cb.effects()["pull"]
	if own and not dead:
		var b := career.build()
		# En la ruta se cuida más que en la picada: el desgaste es una fracción
		EngineModel.apply_damage(b, EngineModel.damage_rates(b, car.rpm(), car.throttle if not car.cut else 0.2, car.accel / 9.81), dt * 0.12)
		if b.health.values().any(func(q): return q <= 0.0):
			dead = true
			car.broken = true
			main.sound.fx("break")
			say("Se rompió el motor. Con Esc podés llamar a la grúa.", 12.0)
		_km += absf(car.v) * dt / 1000.0
		_brk += absf(car.v) * dt / 1000.0 * car.brake
		_slid += absf(car.v) * dt / 1000.0 * clampf(absf(car.slip) + absf(car.vy) * 0.1, 0.0, 1.0)
		if _km > 0.5: _wear()
	career.stats["km"] += absf(car.v) * dt / 1000.0
	_trip += absf(car.v) * dt / 1000.0
	if _trip > 1.0: _step_done("ruta")
	_send_t += dt
	if _send_t > 0.05 and main.net.active():
		_send_t = 0.0
		main.net.send_roam(Roam.pack_walk(feet["pos"], feet["yaw"], feet["v"], main.net.now()) if on_foot else Roam.pack(car, main.net.now()))

var _trip := 0.0
var _km := 0.0
var _brk := 0.0
var _slid := 0.0
func _wear() -> void:
	if not own or _km <= 0.0: return
	career.state().drive(_km, _brk / _km, _slid / _km)
	career.sync()
	_km = 0.0
	_brk = 0.0
	_slid = 0.0

func _process(dt: float) -> void:
	var before := int(career.world["day"])
	career.world["day"] = float(career.world["day"]) + dt / DAY_LENGTH
	if int(career.world["day"]) != before:
		say("Empieza otro día." if Jobs.expire(career) == 0 else "Empieza otro día. Un cliente pasó a buscar su auto.")
	_light()
	world.update(here(), dt)
	_night_lights()
	_draw_traffic(dt)
	_draw_people()
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 0.3
		_scan()
	_build_t -= dt
	if _build_t <= 0.0 and not to_build.is_empty():
		_build_t = 0.12
		_mount_find(to_build.pop_front())
	_pose(view, car.pos, car.yaw, car.delta, dt)
	view.wheels[0].rotation.x += car.v / view.Rf * dt
	view.wheels[1].rotation.x = view.wheels[0].rotation.x
	for i in [2, 3]: view.wheels[i].rotation.x += car.wheel_w * dt
	var lat := car.yaw_rate * car.v / 9.81
	_hull = _hull.lerp(Vector3(-clampf(car.accel / 9.81, -1.1, 1.1) * 0.035, absf(car.accel) * 0.001, clampf(lat, -1, 1) * 0.045), 1.0 - exp(-dt * 7.0))
	view.hull.rotation = Vector3(_hull.x, 0, _hull.z)
	var slide := clampf(absf(car.slip) * 1.2 - 0.2, 0, 1) if car.wheel_w > 5.0 else 0.0
	slide = maxf(slide, clampf(absf(car.vy) * 0.22 - 0.25, 0, 1) if absf(car.v) > 4.0 else 0.0)
	var hard := car.surface in ["ruta", "calle"]
	for p in view.smoke: p.emitting = slide > 0.25 or (not hard and absf(car.v) > 7.0)
	view.brake_mat.emission_energy_multiplier = 3.0 if car.brake > 0.1 and not on_foot else 0.25 + 1.0 * _lamp_on()
	main.sound.volume = 1.0 if not on_foot else clampf(5.0 / (5.0 + here().distance_to(car.pos)), 0.0, 0.5)
	main.sound.update(0.0 if on_foot or (car.stalled and car.engine_w <= 5) else car.rpm(), car.throttle, dt, slide if hard else 0.0)
	_others(dt)
	_camera(dt)
	toast_t -= dt
	toast.visible = toast_t > 0.0
	prompt.visible = prompt.text != "" and not busy()

## Apoya un auto en el terreno, con su inclinación.
func _pose(n: CarView, p: Vector2, yaw: float, delta: float, dt: float) -> void:
	var f := Vector2(sin(yaw), cos(yaw))
	var l := Vector2(cos(yaw), -sin(yaw))
	var hf := map.height(p + f * 1.35)
	var hr := map.height(p - f * 1.35)
	var hl := map.height(p + l * 0.75)
	var hr2 := map.height(p - l * 0.75)
	var lift := 0.06 if map.road_distance(p, 7.0) < 5.0 else 0.0
	var fwd := Vector3(f.x * 2.7, hf - hr, f.y * 2.7).normalized()
	var side := Vector3(l.x * 1.5, hl - hr2, l.y * 1.5).normalized()
	var up := fwd.cross(side).normalized()
	n.transform = Transform3D(Basis(up.cross(fwd).normalized(), up, fwd), Vector3(p.x, lerpf(n.position.y, (hf + hr) / 2 + lift, 1.0 - exp(-dt * 25.0)) if n.has_meta("posed") else (hf + hr) / 2 + lift, p.y))
	n.set_meta("posed", true)
	for i in 2: n.wheels[i].get_parent().rotation.y = delta

func _camera(dt: float) -> void:
	orbit_idle += dt
	if orbit_idle > 2.0 and absf(car.v) > 2.0 and not on_foot: orbit = orbit.lerp(Vector2.ZERO, 1.0 - exp(-dt * 3.0))
	var want := car.yaw + (PI if car.gear == -1 and car.v < -1.0 else 0.0)
	if not on_foot: cam_yaw = lerp_angle(cam_yaw, want, 1.0 - exp(-dt * 4.5))
	var p := view.position
	if panel and target.has("f"): # mirando un auto en venta: cámara de tres cuartos que gira despacio
		look_t += dt
		var n: CarView = target["view"]
		var side := 1.0 if (car.pos - target["f"]["pos"]).dot(Vector2(n.basis.x.x, n.basis.x.z)) < 0.0 else -1.0
		var ang := side * (0.75 + sin(look_t * 0.35) * 0.35) + orbit.x
		var eye := n.position + n.basis * Vector3(sin(ang) * 5.4, 1.35 + orbit.y * 3.0, cos(ang) * 5.4)
		eye.y = maxf(eye.y, map.height(Vector2(eye.x, eye.z)) + 0.4)
		cam.position = cam.position.lerp(eye, 1.0 - exp(-dt * 5.0))
		cam.look_at(n.position + Vector3(0, 0.65, 0) - cam.basis.x * 1.2)
		cam.fov = 50.0
		return
	look_t = 0.0
	if on_foot:
		var w := cam_yaw + orbit.x
		var q := Vector3(feet["pos"].x, map.height(feet["pos"]), feet["pos"].y)
		if cam_mode == 1:
			cam.position = q + Vector3(sin(w) * 0.1, 1.66, cos(w) * 0.1)
			cam.look_at(cam.position + Vector3(sin(w), -sin(orbit.y), cos(w)))
		else:
			var g := q + Vector3(-sin(w) * 3.1 * cos(orbit.y), 1.85 + sin(orbit.y) * 3.0, -cos(w) * 3.1 * cos(orbit.y))
			var free: Dictionary = map.push_out(Vector2(g.x, g.z), 0.25, [], car.extra)
			cam.position = Vector3(free["pos"].x, maxf(g.y, map.height(free["pos"]) + 0.3), free["pos"].y)
			cam.look_at(q + Vector3(0, 1.4, 0) + Vector3(cos(w), 0, -sin(w)) * -0.35)
		cam.fov = 62.0
		return
	if cam_mode == 1:
		cam.position = view.transform * Vector3(0, view.eye_y(), 0.5)
		cam.look_at(cam.position + view.basis * Vector3(sin(orbit.x), -0.04 + orbit.y * 0.5, cos(orbit.x)))
	else:
		var far := 6.3 if cam_mode == 0 else 9.0
		var a := cam_yaw + orbit.x
		var goal := p + Vector3(-sin(a) * far * cos(orbit.y), 1.75 + (0.9 if cam_mode == 2 else 0.0) + sin(orbit.y) * far, -cos(a) * far * cos(orbit.y))
		# No se mete adentro de paredes ni del suelo
		var out: Dictionary = map.push_out(Vector2(goal.x, goal.z), 0.5, [])
		goal = Vector3(out["pos"].x, maxf(goal.y, map.height(out["pos"]) + 0.6), out["pos"].y)
		cam.position = goal
		cam.look_at(p + Vector3(0, 1.05, 0) + Vector3(sin(a), 0, cos(a)) * 1.5)
	cam.fov = lerpf(cam.fov, 58.0 + clampf(absf(car.v) / 50.0, 0, 1) * 16.0, 1.0 - exp(-dt * 3.0))

## --- A pie ---

var parked: Array = []

func _toggle_foot() -> void:
	if busy(): return
	if on_foot:
		if feet["pos"].distance_to(car.pos) > 4.5:
			say("Tu auto está a %d m." % int(feet["pos"].distance_to(car.pos)))
			return
		on_foot = false
		cam_yaw = car.yaw
	else:
		if absf(car.v) > 1.5:
			say("Frená para bajar.")
			return
		# Baja del lado que tenga lugar
		var at := car.pos
		for s in [1.0, -1.0]:
			at = car.pos + car.left() * 1.6 * s
			if not map.push_out(at, 0.35, car.trees, parked)["hit"]: break
		feet["pos"] = at
		feet["yaw"] = car.yaw
		on_foot = true
		say("W camina, Mayúsculas corre, A y D giran. G para volver a subir.", 5.0)
	orbit = Vector2.ZERO
	main.sound.fx("click")
	_scan()

func _walk(dt: float) -> void:
	var k := func(a: int, b: int) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0
	var go: float = k.call(KEY_W, KEY_UP) - k.call(KEY_S, KEY_DOWN) * 0.6
	var turn: float = k.call(KEY_A, KEY_LEFT) - k.call(KEY_D, KEY_RIGHT)
	var jy := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if absf(jy) > 0.15: go = -jy
	if absf(jx) > 0.15: turn = -jx
	if busy():
		go = 0.0
		turn = 0.0
	var run := Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_B)
	if go > 0.0: # camina hacia donde mira la cámara
		cam_yaw += orbit.x
		orbit.x = 0.0
	cam_yaw += turn * dt * 2.4
	feet["v"] = move_toward(feet["v"], go * (5.2 if run else 2.1), dt * 14.0)
	if feet["v"] != 0.0: feet["yaw"] = lerp_angle(feet["yaw"], cam_yaw, 1.0 - exp(-dt * 12.0))
	var p: Vector2 = feet["pos"] + Vector2(sin(cam_yaw), cos(cam_yaw)) * feet["v"] * dt
	var mine := {"c": car.pos, "h": Vector2(0.86, view.L / 2), "rot": car.yaw}
	feet["pos"] = map.push_out(p, 0.32, car.trees, car.extra + [mine])["pos"].clamp(Vector2(-WorldMap.HALF, -WorldMap.HALF), Vector2(WorldMap.HALF, WorldMap.HALF))
	feet["step"] += feet["v"] * dt * (0.75 if run else 1.0)

func _rummage(t: Dictionary) -> void:
	var id := Finds.search_id(t["search"], career)
	Finds.mark_searched(id, career)
	main.sound.fx("ratchet")
	var r := Finds.rummage(id, map.solids[t["search"]]["kind"])
	target = {}
	if r.is_empty():
		say("Revolviste todo y no hay nada que sirva.")
		_scan()
		return
	var it: Dictionary = r["item"]
	var part := Catalog.part(it["id"])
	var v := _card(430)
	v.add_child(UI.label("Encontraste algo", 22, UI.DIM))
	v.add_child(UI.label(part["name"], 36, UI.INK, "Bold", true))
	if it["engine"] != "": UI.row(v, "Para motor", Catalog.engine(it["engine"])["name"])
	var fits: bool = it["engine"] == "" or career.cars.values().any(func(c): return c["engine"].engine_id == it["engine"])
	if not fits: v.add_child(UI.label("No es para ninguno de tus autos.", 19, UI.DIM))
	if it["type"] == "head" and it["warp"] > EngineBuild.MAX_WARP: UI.row(v, "Estado", "Torcida, hay que cepillarla", UI.YELLOW)
	else: UI.row(v, "Desgaste", "%d %%" % int(it["wear"] * 100), UI.GREEN if it["wear"] < 0.25 else UI.YELLOW)
	UI.row(v, "Nueva cuesta", UI.money(r["new"]))
	UI.row(v, "Te la dejan en", UI.money(r["price"]), UI.YELLOW)
	for k in career.cars: if career.is_client(k) and career.cars[k]["engine"].engine_id == it["engine"] and it["engine"] != "": v.add_child(UI.label("Es para el motor de un cliente que tenés en el taller.", 20, UI.GREEN, "Medium", true))
	var buy := UI.button("Comprar  %s" % UI.money(r["price"]), func():
		career.money -= int(r["price"])
		career.inventory.append(it)
		main.sound.fx("place")
		career.save()
		close_panel()
		say("Lo guardaste con tus repuestos.")
		_scan(), true)
	buy.disabled = career.money < r["price"]
	v.add_child(buy)
	v.add_child(UI.button("Dejarlo", close_panel))

## --- Tránsito, gente y luces ---

func density() -> float: return lerpf(1.0, 0.28, dark)

func _step_traffic(dt: float) -> void:
	var f := car.forward()
	var obs := [[car.pos + f * 1.3, 1.0], [car.pos, 1.0], [car.pos - f * 1.3, 1.0]]
	if on_foot: obs.append([feet["pos"], 0.5])
	for id in others: if others[id].has("pos") and not Bots.is_bot(id): obs.append([others[id]["pos"], 1.9])
	traffic.update(main.net.now(), dt, here(), obs, density())
	car.extra = parked + traffic.boxes(here(), 25.0)

func _draw_traffic(dt: float) -> void:
	var made := 0
	for i in traffic.cars.size():
		var c: Dictionary = traffic.cars[i]
		if c.has("bot"): continue # se ve como un jugador más
		if not c["near"]:
			if rides.has(i):
				rides[i].queue_free()
				rides.erase(i)
			continue
		if not rides.has(i):
			if made > 0: continue
			made += 1
			var n := CarBake.new()
			add_child(n)
			n.setup(c["model"], Color(c["color"]))
			rides[i] = n
		var r: CarBake = rides[i]
		r.transform = _ground_pose(c["pos"], c["yaw"], c["half"].y * 0.6)
		for w in r.wheels: w.rotation.x = fmod(w.rotation.x + c["v"] / r.radius * dt, TAU)
		r.lights(dark, c.get("brake", false))

func _ground_pose(p: Vector2, yaw: float, reach: float) -> Transform3D:
	var f := Vector2(sin(yaw), cos(yaw))
	var a := map.height(p + f * reach)
	var b := map.height(p - f * reach)
	var fwd := Vector3(f.x * reach * 2, a - b, f.y * reach * 2).normalized()
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var up := fwd.cross(side).normalized()
	return Transform3D(Basis(up.cross(fwd).normalized(), up, fwd), Vector3(p.x, (a + b) / 2 + 0.06, p.y))

func _draw_people() -> void:
	var list := People.near(map, here(), main.net.now(), 150.0, density())
	for p in list: # se corren si les pasa un auto cerca
		var d: Vector2 = p["pos"] - car.pos
		if d.length() < 2.6 and not on_foot: p["pos"] = car.pos + (d.normalized() if d.length() > 0.1 else car.left()) * 2.6
	if on_foot and cam_mode != 1: list.push_front(feet)
	for id in others: if others[id].has("walk"): list.push_front(others[id]["walk"])
	crowd.show_people(list, map)

func _lamp_on() -> float:
	return 0.0 if lights_mode == 2 or on_foot else 1.0 if lights_mode == 1 else smoothstep(0.15, 0.5, dark)

func _night_lights() -> void:
	var on := _lamp_on()
	beam.visible = on > 0.02
	beam.light_energy = on * 14.0
	view.head_mat.emission_energy_multiplier = 0.25 + on * 5.0
	world.night(smoothstep(0.35, 0.8, dark), cam.position)

## --- Lugares y autos ---

func _scan() -> void:
	var me := here()
	car.trees = world.trees_near(me)
	_explore(me)
	for q in map.pois:
		var d: float = me.distance_to(q["pos"])
		if d < q["r"] + 45.0 and not q["id"] in career.world["known"]:
			career.world["known"].append(q["id"])
			hud.stale()
			var won := career.done_step("lugar")
			say("Lugar nuevo: %s, %s.%s" % [WorldMap.KINDS[q["kind"]]["label"].to_lower(), q["name"], " Primer paso hecho: ganaste %s." % UI.money(won) if won > 0 else ""], 4.5 if won == 0 else 6.0)
		if d < 480.0 and not finds.has(q["id"]):
			finds[q["id"]] = []
			for f in Finds.at(q, career): to_build.append([q["id"], f])
		elif d > 640.0 and finds.has(q["id"]):
			for e in finds[q["id"]]: e["view"].queue_free()
			finds.erase(q["id"])
			to_build = to_build.filter(func(t): return t[0] != q["id"])
	parked = []
	var held := panel != null and not target.is_empty()
	if not held: target = {}
	var best := 6.5 if not on_foot else 4.2
	for k in finds:
		for e in finds[k]:
			var d: float = me.distance_to(e["f"]["pos"])
			if d < 30.0: parked.append(e["box"])
			if d < best and not held:
				best = d
				target = e
	if held: return
	if target.is_empty() and on_foot:
		var s := map.searchable(me)
		if s >= 0 and not Finds.search_id(s, career) in career.world["searched"]: target = {"search": s}
		elif me.distance_to(car.pos) < 3.6: target = {"ride": true}
	if target.is_empty() and main.net.race.is_empty():
		var close := 13.0
		for id in others:
			if others[id].has("pos") and others[id]["pos"].distance_to(me) < close:
				close = others[id]["pos"].distance_to(me)
				target = {"rival": id}
	if target.is_empty(): for id in ["taller", "pista"]: if _at(id): target = map.poi(id)
	prompt.text = ""
	if target.has("rival"): prompt.text = "F  Desafiar a %s" % main.net.name_of(target["rival"])
	elif target.has("search"): prompt.text = "F  Revolver " + ("la pila" if map.solids[target["search"]]["kind"] == "pila" else "el galpón")
	elif target.has("ride"): prompt.text = "G  Subir al auto"
	elif absf(car.v) < 4.0 and not target.is_empty():
		prompt.text = "F  Ver el %s" % Catalog.car(target["f"]["model"])["name"] if target.has("f") else "F  Entrar al taller" if target["kind"] == "taller" else "F  Ir a las picadas"
	elif not target.is_empty(): target = {}
	prompt.reset_size()

## Anota en el mapa los pueblos y las huellas por donde se pasa.
func _explore(me: Vector2) -> void:
	var t := map.in_town(me, 40.0)
	if t >= 0 and not map.town_known(t, career.world):
		career.world["towns"].append(WorldMap.TOWNS[t]["id"])
		say("Pueblo nuevo: %s." % WorldMap.TOWNS[t]["name"])
		hud.stale()
	var n: int = map.nearest_road(me, 10.0)["road"]
	if n < 0 or not map.roads[n].has("id") or map.roads[n]["id"] in career.world["trails"]: return
	career.world["trails"].append(map.roads[n]["id"])
	hud.stale()

func _mount_find(t: Array) -> void:
	if not finds.has(t[0]): return
	var f: Dictionary = t[1]
	var v := CarView.new()
	add_child(v)
	v.setup(f["model"], {}, Color(f["color"]), Career.state_of_found(f))
	_pose(v, f["pos"], f["rot"], 0.0, 1.0)
	if f["engine"] == "desarmado": v.open_hood(true, false)
	if f["body"] < 0.45: # abandonado: hundido y con una goma en el piso
		v.hull.position.y = -0.05
		v.rotate_object_local(Vector3.BACK, 0.018 if f["seed"] % 2 == 0 else -0.018)
	finds[t[0]].append({"f": f, "view": v, "box": {"c": f["pos"], "h": Vector2(0.9, v.L / 2), "rot": f["rot"]}})

## --- Otros jugadores ---

func _on_roam(id: int, p: PackedFloat32Array) -> void:
	if not main.net.players.has(id): return
	if not others.has(id): others[id] = {"roam": Roam.new(), "view": null, "ride": ""}
	others[id]["roam"].push(p)

func _drop_other(id: int) -> void:
	if others[id]["view"]: others[id]["view"].queue_free()
	others.erase(id)

func _net_changed() -> void:
	for id in others.keys():
		if not main.net.players.has(id) or main.net.players[id]["where"] != "mapa": _drop_other(id)

func _others(dt: float) -> void:
	for id in others.keys():
		var o: Dictionary = others[id]
		var s: Dictionary = o["roam"].at(main.net.now())
		if s.is_empty() or not main.net.players.has(id): continue
		if s["age"] > 6.0:
			_drop_other(id)
			continue
		var p: Dictionary = main.net.players[id]
		var look: String = str([p["ride"], p["color"], p["tires"], p["rims"], p["design"], snappedf(p["body"], 0.1)])
		if o["view"] == null or o["ride"] != look:
			if o["view"]: o["view"].queue_free()
			o["ride"] = look
			var v := CarView.new()
			add_child(v)
			v.setup(p["ride"] if p["ride"] != "" else p["model"], {"tires": p["tires"], "rims": p["rims"], "design": p["design"] if p["ride"] in ["", p["model"]] else {}}, Color(p["color"]), p["body"])
			var tag := Label3D.new()
			tag.text = p["name"]
			tag.font = UI.font("Bold")
			tag.font_size = 48
			tag.pixel_size = 0.006
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.position.y = 2.1
			v.add_child(tag)
			var snd := Sound.new()
			v.add_child(snd)
			snd.start_engine(EngineBuild.new(Catalog.car(v.car_id)["engine"]).cylinders())
			o["view"] = v
			o["sound"] = snd
		if s["throttle"] < -0.5: # va caminando: el auto queda donde lo dejó
			if not o.has("walk"): o["walk"] = {"shirt": Color(p["color"]), "pants": 0.3, "skin": 0.5, "tall": 1.0, "hair": 0.1, "step": 0.0}
			o["walk"].merge({"pos": s["pos"], "yaw": s["yaw"], "v": s["v"], "step": o["walk"]["step"] + s["v"] * dt}, true)
			o["pos"] = s["pos"]
			o["sound"].update(0.0, 0.0, dt)
			continue
		o.erase("walk")
		o["view"].head_mat.emission_energy_multiplier = 0.25 + dark * 5.0
		_pose(o["view"], s["pos"], s["yaw"], s["delta"], dt)
		for w in o["view"].wheels: w.rotation.x += s["v"] / o["view"].R * dt
		var d: float = cam.position.distance_to(o["view"].position)
		o["sound"].volume = clampf(6.0 / (6.0 + d), 0.0, 0.6) if d < 250.0 else 0.0
		o["sound"].update(s["rpm"], s["throttle"], dt)
		o["pos"] = s["pos"]
