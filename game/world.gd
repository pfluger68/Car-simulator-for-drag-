class_name WorldScreen
extends Node3D
## Mapa abierto: manejar entre pueblos, encontrar autos, regatear y comprarlos.

const DAY_LENGTH := 1200.0 # segundos reales por día de juego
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
var _send_t := 0.0
var _scan_t := 0.0
var _build_t := 0.0
var _hull := Vector3.ZERO

func _ready() -> void:
	career = main.career
	own = career.build().can_start() and career.world.get("ride", "own") == "own"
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
	_spawn_car(at, yaw)
	_ui()
	main.net.roam_state.connect(_on_roam)
	main.net.changed.connect(_net_changed)
	main.net.notice.connect(say)
	_announce()
	_scan()

func _exit_tree() -> void: _remember()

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
	if own: view.setup(career.model(), career.car()["parts"], career.color(), career.car()["body"])
	else: view.setup("churrinche", LOANER, Color("6f7f8a"), 0.72)
	main.sound.start_engine(career.build().cylinders() if own else 6)

func _sky() -> void:
	var we := WorldEnvironment.new()
	env = Studio.environment(Color("4f7fb5"), Color("d9d6c4"), Color("77704f"), 0.75)
	env.fog_enabled = true
	env.fog_density = 0.00042
	env.fog_sky_affect = 0.25
	env.ssao_enabled = false
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220
	add_child(sun)
	_light()

func hour() -> float: return 7.0 + fmod(float(career.world["day"]), 1.0) * 12.5

func _light() -> void:
	var k := sin(clampf(inverse_lerp(6.2, 20.2, hour()), 0, 1) * PI) # 0 al alba y al ocaso, 1 al mediodía
	var warm := pow(1.0 - k, 1.6)
	sun.rotation_degrees = Vector3(-8.0 - 50.0 * k, 100.0 + inverse_lerp(6.2, 20.2, hour()) * 160.0, 0)
	sun.light_color = Color("fff3df").lerp(Color("ffb878"), warm)
	sun.light_energy = lerpf(0.9, 1.5, k)
	var sm: ProceduralSkyMaterial = env.sky.sky_material
	sm.sky_top_color = Color("4a7db8").lerp(Color("46608a"), warm)
	sm.sky_horizon_color = Color("cfd8dc").lerp(Color("f0b884"), warm)
	env.fog_light_color = Color("c3cfd4").lerp(Color("dcab80"), warm)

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
	say("W acelera, S frena y da marcha atrás, A y D doblan, Espacio freno de mano. M abre el mapa.", 9.0)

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

func busy() -> bool: return panel != null or big_map != null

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
	v.add_child(UI.label(Finds.CLASS_LABEL[f["class"]], 22, UI.YELLOW if f["class"] in ["coleccion", "alta"] else UI.DIM, "SemiBold"))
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
	if _at("taller") and career.build().can_start(): v.add_child(UI.button("Salir en la camioneta" if own else "Salir en tu " + career.car_name(), func():
		career.world["ride"] = "loaner" if own else "own"
		own = not own
		_spawn_car(car.pos, car.yaw)
		_announce()
		close_panel()))
	v.add_child(UI.button("Volver al camino más cercano", func():
		reset_to_road()
		close_panel()))
	v.add_child(UI.button("Volver al taller en grúa  %s" % UI.money(fee), _go_home))
	v.add_child(UI.button("Guardar y salir al menú", func():
		_remember()
		career.save()
		main.show_menu()))

func _at(id: String) -> bool:
	var q := map.poi(id)
	return car.pos.distance_to(q["pos"]) < q["r"] + 12.0

func _tow() -> int: return 0 if _at("taller") else mini(Finds.freight(car.pos), career.money)

func _go_home() -> void:
	career.money -= _tow()
	var h := map.poi("taller")
	car.pos = WorldMap.to_world(h, Vector2(0, 12))
	car.yaw = h["rot"]
	_enter("Auto")

func _enter(tab: String) -> void:
	if own: career.build().heat_cycle()
	_remember()
	career.save()
	main.show_garage(tab)

func reset_to_road() -> void:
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
			JOY_BUTTON_START: _toggle_menu()
			JOY_BUTTON_BACK: _toggle_map()
	if not (e is InputEventKey and e.pressed and not e.echo): return
	match e.physical_keycode:
		KEY_F, KEY_ENTER: _use()
		KEY_M, KEY_TAB: _toggle_map()
		KEY_ESCAPE: _toggle_menu()
		KEY_C: cam_mode = (cam_mode + 1) % 3
		KEY_E: if not busy(): _manual(1)
		KEY_Q: if not busy(): _manual(-1)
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
	elif target["kind"] == "taller": _enter("Motor")
	else: _enter("Picadas")

func _controls(dt: float) -> void:
	var k := func(a: int, b: int) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0
	var axis := func(a: int) -> float:
		var q := Input.get_joy_axis(0, a)
		return q if absf(q) > 0.12 else 0.0
	var go: float = maxf(k.call(KEY_W, KEY_UP), axis.call(JOY_AXIS_TRIGGER_RIGHT))
	var stop: float = maxf(k.call(KEY_S, KEY_DOWN), axis.call(JOY_AXIS_TRIGGER_LEFT))
	var steer := clampf(k.call(KEY_A, KEY_LEFT) - k.call(KEY_D, KEY_RIGHT) - axis.call(JOY_AXIS_LEFT_X), -1, 1)
	car.handbrake = 1.0 if Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_B) else 0.0
	if busy() or dead:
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
	if car.stalled and not car.broken and go > 0.3 and car.engine_w < 34.0:
		car.stalled = false
		car.engine_w = 105.0

## --- Simulación ---

func _physics_process(dt: float) -> void:
	_controls(dt)
	car.advance(dt)
	if car.bump > 2.5:
		main.sound.fx("place")
		if own: career.car()["body"] = maxf(0.05, career.car()["body"] - car.bump * 0.0022)
	if own and not dead:
		var b := career.build()
		# En la ruta se cuida más que en la picada: el desgaste es una fracción
		EngineModel.apply_damage(b, EngineModel.damage_rates(b, car.rpm(), car.throttle if not car.cut else 0.2, car.accel / 9.81), dt * 0.12)
		if b.health.values().any(func(q): return q <= 0.0):
			dead = true
			car.broken = true
			main.sound.fx("break")
			say("Se rompió el motor. Con Esc podés llamar a la grúa.", 12.0)
	_send_t += dt
	if _send_t > 0.05 and main.net.active():
		_send_t = 0.0
		main.net.send_roam(Roam.pack(car, main.net.now()))

func _process(dt: float) -> void:
	var before := int(career.world["day"])
	career.world["day"] = float(career.world["day"]) + dt / DAY_LENGTH
	if int(career.world["day"]) != before: say("Empieza otro día.")
	_light()
	world.update(car.pos, dt)
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 0.3
		_scan()
	_build_t -= dt
	if _build_t <= 0.0 and not to_build.is_empty():
		_build_t = 0.12
		_mount_find(to_build.pop_front())
	_pose(view, car.pos, car.yaw, car.delta, dt)
	view.wheels[0].rotation.x += car.v / view.R * dt
	view.wheels[1].rotation.x = view.wheels[0].rotation.x
	for i in [2, 3]: view.wheels[i].rotation.x += car.wheel_w * dt
	var lat := car.yaw_rate * car.v / 9.81
	_hull = _hull.lerp(Vector3(-clampf(car.accel / 9.81, -1.1, 1.1) * 0.035, absf(car.accel) * 0.001, clampf(lat, -1, 1) * 0.045), 1.0 - exp(-dt * 7.0))
	view.hull.rotation = Vector3(_hull.x, 0, _hull.z)
	var slide := clampf(absf(car.slip) * 1.2 - 0.2, 0, 1) if car.wheel_w > 5.0 else 0.0
	slide = maxf(slide, clampf(absf(car.vy) * 0.22 - 0.25, 0, 1) if absf(car.v) > 4.0 else 0.0)
	var hard := car.surface in ["ruta", "calle"]
	for p in view.smoke: p.emitting = slide > 0.25 or (not hard and absf(car.v) > 7.0)
	view.brake_mat.emission_energy_multiplier = 3.0 if car.brake > 0.1 else 0.25
	main.sound.update(car.rpm() if not car.stalled or car.engine_w > 5 else 0.0, car.throttle, dt, slide if hard else 0.0)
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
	if orbit_idle > 2.0 and absf(car.v) > 2.0: orbit = orbit.lerp(Vector2.ZERO, 1.0 - exp(-dt * 3.0))
	var want := car.yaw + (PI if car.gear == -1 and car.v < -1.0 else 0.0)
	cam_yaw = lerp_angle(cam_yaw, want, 1.0 - exp(-dt * 4.5))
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
	if cam_mode == 1:
		cam.position = view.transform * Vector3(0, 1.12, 0.5)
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

## --- Lugares y autos ---

func _scan() -> void:
	car.trees = world.trees_near(car.pos)
	for q in map.pois:
		var d: float = car.pos.distance_to(q["pos"])
		if d < q["r"] + 45.0 and not q["id"] in career.world["known"]:
			career.world["known"].append(q["id"])
			say("Lugar nuevo: %s, %s." % [WorldMap.KINDS[q["kind"]]["label"].to_lower(), q["name"]])
		if d < 480.0 and not finds.has(q["id"]):
			finds[q["id"]] = []
			for f in Finds.at(q, career): to_build.append([q["id"], f])
		elif d > 640.0 and finds.has(q["id"]):
			for e in finds[q["id"]]: e["view"].queue_free()
			finds.erase(q["id"])
			to_build = to_build.filter(func(t): return t[0] != q["id"])
	car.extra = []
	if panel and target.has("f"): return
	target = {}
	var best := 6.5
	for k in finds:
		for e in finds[k]:
			var d: float = car.pos.distance_to(e["f"]["pos"])
			if d < 30.0: car.extra.append(e["box"])
			if d < best:
				best = d
				target = e
	if target.is_empty(): for id in ["taller", "pista"]: if _at(id): target = map.poi(id)
	prompt.text = ""
	if absf(car.v) < 4.0 and not target.is_empty():
		prompt.text = "F  Ver el %s" % Catalog.car(target["f"]["model"])["name"] if target.has("f") else "F  Entrar al taller" if target["kind"] == "taller" else "F  Ir a las picadas"
	elif not target.is_empty(): target = {}
	prompt.reset_size()

func _mount_find(t: Array) -> void:
	if not finds.has(t[0]): return
	var f: Dictionary = t[1]
	var v := CarView.new()
	add_child(v)
	v.setup(f["model"], {"tires": "ti_street"}, Color(f["color"]), f["body"])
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
		var look: String = str([p["ride"], p["color"], p["tires"]])
		if o["view"] == null or o["ride"] != look:
			if o["view"]: o["view"].queue_free()
			o["ride"] = look
			var v := CarView.new()
			add_child(v)
			v.setup(p["ride"] if p["ride"] != "" else p["model"], {"tires": p["tires"]}, Color(p["color"]))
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
		_pose(o["view"], s["pos"], s["yaw"], s["delta"], dt)
		for w in o["view"].wheels: w.rotation.x += s["v"] / o["view"].R * dt
		var d: float = cam.position.distance_to(o["view"].position)
		o["sound"].volume = clampf(6.0 / (6.0 + d), 0.0, 0.6) if d < 250.0 else 0.0
		o["sound"].update(s["rpm"], s["throttle"], dt)
		o["pos"] = s["pos"]
