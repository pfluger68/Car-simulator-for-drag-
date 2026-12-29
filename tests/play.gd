extends SceneTree
## Juega de punta a punta con clics y teclas reales, y saca imágenes.
## godot --path . -s tests/play.gd -- carpeta taller|pista|varios
var main: Node
var out: String
var fails := 0

func _init() -> void: run.call_deferred()
func ok(c: bool, w: String) -> void:
	print("[%.0f s] " % (Time.get_ticks_msec() / 1000.0), ("bien  " if c else "FALLA ") + w)
	if not c: fails += 1
func frames(n: int) -> void: for i in n: await process_frame
func shot(n: String) -> void:
	if DisplayServer.get_name() == "headless": return
	RenderingServer.render_loop_enabled = true # sólo se dibuja para la foto
	await frames(3)
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	RenderingServer.render_loop_enabled = false
func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
func click(p: Vector2) -> void:
	p = root.get_final_transform() * p
	for d in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		e.global_position = p
		e.pressed = d
		Input.parse_input_event(e)
		await frames(2)
func find_button(txt: String, from: Node = root) -> Button:
	for b: Button in from.find_children("*", "Button", true, false):
		if b.text.begins_with(txt) and b.is_visible_in_tree() and not b.disabled: return b
	return null
func press(txt: String) -> bool:
	var b := find_button(txt)
	if b == null: return false
	b.pressed.emit()
	await frames(3)
	return true

const STOCK := {"main_bearings": "mb_std", "rod_bearings": "rb_std", "rings": "rings_std", "pistons": "pist_std", "oil_filter": "oil_mineral", "head_gasket": "hg_std", "spark_plugs": "sp_std"}
const RACE := {"cam": "cam_238", "pistons": "pist_forged", "rings": "rings_moly", "head": "head_ported", "valvetrain": "vt_race", "carb": "carb_4", "intake": "in_single", "header": "ex_tubular", "valve_cover": "vc_chrome", "head_gasket": "hg_mls", "distributor": "di_elec", "clutch": "cl_race"}

func finish_engine(c: Career, stop := "", parts := STOCK) -> void:
	for i in 900:
		var s := c.build().next_step()
		if s["kind"] == "done" or s.get("slot", "") == stop: return
		var e := c.do_step(parts.merged(STOCK))
		if e != "" and s["kind"] == "place": ok(false, e); return

func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	Career.path = "user://prueba_%s.json" % a[1]
	root.size = Vector2i(1600, 900) if a.size() < 3 else Vector2i(1280, 720)
	main = load("res://game/main.tscn").instantiate()
	RenderingServer.render_loop_enabled = false
	root.add_child(main)
	await frames(4)
	await call(a[1])
	print("%d fallas" % fails)
	quit(1 if fails else 0)

func taller() -> void:
	await shot("menu")
	main.career = Career.fresh()
	main.show_garage()
	await frames(4)
	var g: Garage = main.screen
	var c: Career = main.career
	await shot("taller_inicio")
	g.set_tab("Rectificadora")
	ok(await press("Hacer el trabajo por"), "botón de rectificar")
	ok(c.build().items["block"]["size"] == 0.5, "cilindros a +0,50")
	c.machine("crank")
	g.set_tab("Motor")
	var cost := c.money
	ok(await press("−0,25"), "compra cojinetes de la submedida")
	ok(c.money < cost, "se descontó la plata")
	await create_timer(1.0).timeout
	for i in 25: g._process(0.1)
	await frames(4)
	var sp := g.cam.unproject_position(g.view.ghost.get_child(2).global_transform * g.view.ghost.get_child(2).mesh.get_aabb().get_center())
	await click(sp)
	ok(c.build().has_slot("main_bearings"), "clic en la pieza fantasma la coloca")
	finish_engine(c, "main_cap_2")
	g.view.rebuild()
	g.refresh()
	c.place("main_cap_2", {})
	g.view.add_slot("main_cap_2", false)
	g.refresh()
	await create_timer(1.0).timeout
	for i in 25: g._process(0.1)
	await frames(3)
	var bolt: Node3D = g.view.bolts["main_cap_2"][0]
	await click(g.cam.unproject_position(bolt.global_position))
	ok(c.build().installed["main_cap_2"]["bolts"][0] > 80.0, "clic en el tornillo lo aprieta: %.0f Nm" % c.build().installed["main_cap_2"]["bolts"][0])
	await shot("taller_bancada")
	var before := c.build().installed.size()
	ok(await press("Que lo haga el ayudante"), "ayudante")
	ok(c.build().installed.size() > before, "el ayudante avanzó")
	finish_engine(c, "piston_2")
	g.view.rebuild()
	g.refresh()
	await create_timer(1.0).timeout
	for i in 25: g._process(0.1)
	await shot("taller_pistones")

func varios() -> void:
	main.career = Career.fresh()
	var c: Career = main.career
	c.money = 90000
	c.add_car("carancho", true)
	c.car_id = "carancho"
	c.inventory = c.inventory.filter(func(i): return not RACE.has(i["type"]) or i["engine"] != "quebracho_v8")
	c.machine("bore")
	c.machine("crank")
	finish_engine(c, "", RACE)
	c.car()["parts"]["tires"] = "ti_slick"
	main.show_garage("Banco")
	await frames(3)
	var g: Garage = main.screen
	ok(await press("Medir"), "arranca el banco")
	var n := 0
	while g.busy and n < 4000:
		await process_frame
		n += 1
	ok(not g.busy and g.dyno.has("curve"), "terminó la medición")
	for i in 25: g._process(0.1)
	await shot("banco_v8")
	g.set_tab("Puesta a punto")
	await shot("puesta")
	g.set_tab("Auto")
	for i in 25: g._process(0.1)
	await shot("auto")
	g.set_tab("Picadas")
	await shot("picadas")

func pista() -> void:
	main.career = Career.fresh()
	var c: Career = main.career
	c.money = 90000
	c.machine("bore")
	c.machine("crank")
	finish_engine(c)
	var m0 := c.money
	main.show_race(0)
	await frames(3)
	var r: RaceScreen = main.screen
	key(KEY_B, true)
	key(KEY_W, true)
	for i in 700: if r.car.tire_temp < 0.62: await physics_frame
	ok(r.car.tire_temp > 0.3, "quemar cubiertas las calienta: %.2f" % r.car.tire_temp)
	await shot("pista_quemada")
	key(KEY_B, false)
	key(KEY_W, false)
	for i in 60: await physics_frame
	key(KEY_SPACE, true)
	key(KEY_ENTER, true)
	key(KEY_ENTER, false)
	key(KEY_W, true)
	var shots := {0.0: "pista_verde", 2.5: "pista_carrera"}
	var n := 0
	while not r.over and n < 6000:
		n += 1
		await physics_frame
		if r.race.since_green() > 0.1: key(KEY_SPACE, false)
		if r.race.since_green() > 0.5 and r.car.rpm() > r.hud.shift_rpm and r.car.gear < 4 and r.car.shift_timer <= 0.0 and r.car.slip < 0.4:
			key(KEY_E, true)
			key(KEY_E, false)
		for t in shots.keys():
			if r.race.since_green() > t:
				await shot(shots[t])
				shots.erase(t)
	var l: Dictionary = r.race.lanes[0]
	print("tiempos ", l["times"], " reacción ", l["reaction"])
	ok(r.over and l["done"] and not l["foul"], "la pasada terminó")
	ok(r.race.winner() == 0, "le gana al primer rival")
	ok(c.money == m0 + 250 and c.beaten == 1, "cobra el premio y desbloquea al siguiente")
	await create_timer(0.5).timeout
	await shot("pista_planilla")
	ok(await press("Volver al taller"), "vuelve al taller")
	ok(main.screen is Garage, "está en el taller")
	var again := Career.load_saved()
	ok(again != null and again.beaten == 1 and again.build().can_start(), "la partida se guardó")
