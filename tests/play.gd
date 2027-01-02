extends SceneTree
## Juega de punta a punta con clics y teclas reales, y saca imágenes.
## godot --path . -s tests/play.gd -- carpeta taller|pista|varios
var main: Node
var out: String
var fails := 0
var only := OS.get_environment("FOTOS").split(",", false) # sacar sólo estas

func _init() -> void: run.call_deferred()
func ok(c: bool, w: String) -> void:
	print("[%.0f s] " % (Time.get_ticks_msec() / 1000.0), ("bien  " if c else "FALLA ") + w)
	if not c: fails += 1
func frames(n: int) -> void: for i in n: await process_frame
func shot(n: String) -> void:
	if DisplayServer.get_name() == "headless" or not (only.is_empty() or n in only): return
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
	if FileAccess.file_exists(Profile.file()): DirAccess.remove_absolute(Profile.file()) # perfil de una corrida anterior
	root.size = Vector2i(1600, 900) if a.size() < 3 else Vector2i(1280, 720)
	if OS.has_environment("CALIDAD"):
		Gfx._loaded = true
		Gfx.level = int(OS.get_environment("CALIDAD"))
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
	ok(c.build().has_slot("main_bearings"), "y quedan puestos en un solo toque")
	g._take_off("main_bearings")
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

## Frenos de un cliente con clics.
func mecanica() -> void:
	main.career = Career.fresh()
	var c: Career = main.career
	c.money = 3000
	c.world["day"] = 3.3
	var j := {}
	for d in range(3, 40):
		j = Jobs.make(d, 1)
		if j["tasks"].size() == 1 and j["tasks"][0]["k"] == "slot" and j["tasks"][0]["slots"][0] == "pads_fl": break
	j["until"] = 9
	Jobs.take(j, c)
	c.car_id = j["car"]
	main.show_garage("Mecánica")
	await frames(4)
	var g: Garage = main.screen
	var sh := g.shop
	var st := func() -> void:
		await create_timer(1.6).timeout
		for i in 25: g._process(0.1)
		await frames(3)
	await st.call()
	await shot("mec_inicio")
	await walk_keys(g, st)
	ok(await press("Revisión completa") and c.state().seen.has("pads_fl"), "revisa el auto")
	await shot("mec_revisado")
	sh.select("wheel_fl")
	await st.call()
	ok(sh.up() == 1, "el elevador sube a media altura")
	await shot("mec_rueda")
	ok(await press("Sacar") and not c.state().parts.has("wheel_fl"), "saca la rueda")
	sh.select("pads_fl")
	await st.call()
	await shot("mec_frenos")
	sh.take("pads_fl")
	ok(c.state().parts.has("pads_fl"), "el cáliper la tapa")
	sh.take("caliper_fl")
	sh.take("pads_fl")
	ok(not c.state().parts.has("pads_fl"), "saca las pastillas")
	ok(await press(Catalog.part("bp_std")["name"]) and c.state().wear("pads_fl") == 0.0, "pone nuevas")
	sh.select("caliper_fl")
	await frames(2)
	ok(await press("Colocar:"), "vuelve el cáliper")
	for i in 2: ok(await press("Apretar el que sigue"), "aprieta")
	sh.select("wheel_fl")
	await frames(2)
	ok(await press("Colocar:"), "vuelve la rueda")
	await st.call()
	var i0 := c.state().next_bolt("wheel_fl")
	var bolt: Node3D = g.car_view.bolts["wheel_fl"][i0]
	await click(g.cam.unproject_position(bolt.global_position))
	ok(c.state().parts["wheel_fl"]["bolts"][i0] > 90.0, "clic en la tuerca la aprieta: %d Nm" % int(c.state().parts["wheel_fl"]["bolts"][i0]))
	await shot("mec_tuercas")
	for i in 4: await press("Apretar el que sigue")
	ok(c.state().is_tight("wheel_fl"), "rueda apretada")
	sh.select("pads_fr")
	await frames(2)
	ok(await press(Catalog.part("bp_std")["name"]) and c.state().wear("pads_fr") == 0.0 and c.state().is_tight("wheel_fr"), "el ayudante hace el otro lado")
	ok(Jobs.done(j["tasks"][0], c.car()), "las pastillas quedan como pidió")

## Los nombres de las piezas al pasar el mouse por el motor puesto en el auto.
func nombres() -> void:
	main.career = Career.fresh()
	var c: Career = main.career
	c.money = 90000
	var who := OS.get_environment("AUTO") if OS.has_environment("AUTO") else "vizcacha"
	c.add_car(who, true)
	c.car_id = who
	c.machine("bore")
	c.machine("crank")
	finish_engine(c)
	c.state().parts.erase("air_filter")
	main.show_garage("Mecánica")
	await frames(4)
	var g: Garage = main.screen
	var move := func(p: Vector2) -> String:
		var e := InputEventMouseMotion.new()
		e.position = root.get_final_transform() * p
		e.global_position = e.position
		Input.parse_input_event(e)
		await frames(2)
		return g.hover.text if g.hover.visible else ""
	var look := func(yaw: float, pitch: float, d: float) -> void:
		g.orbit = Vector2(yaw, pitch)
		g.focus_goal = g.car_view.global_transform * (g.car_view.engine_view.position + g.car_view.hull.position + Vector3(0, 0.25, 0))
		g.dist_goal = d
		g.focus_goal -= g._near_side()
		for i in 40: g._process(0.1)
		await frames(3)
	await create_timer(1.0).timeout
	await look.call(-0.5 + (PI if g.car_view.mid() else 0.0), 0.8, 1.9)
	await shot("nombres_vista_%s" % who)
	var seen := {}
	for y in range(200, 700, 14): for x in range(400, 1180, 14):
		var h := g._pick(Vector2(x, y))
		var t: String = g.shop.hover(h)
		if t != "": seen[t] = seen.get(t, []) + [Vector2(x, y)]
	print(seen.keys().map(func(k): return "%s %d" % [k, seen[k].size()]))
	if who == "vizcacha":
		for n in ["Tapa de válvulas izquierda", "Múltiple de admisión", "Distribuidor", "Cables de bujías", "Alternador", "Tapa para cargar el aceite", "Batería", "Radiador", "Depósito de refrigerante"]: ok(seen.has(n), "se ve el nombre: " + n)
	var inj: String = "Carburador" if seen.has("Carburador") else "Múltiple de admisión"
	for n in [inj, "Batería"]:
		var l: Array = seen.get(n, [])
		if l.is_empty(): continue
		var p: Vector2 = l[l.size() / 2]
		ok(await move.call(p) == n, "el cartel dice %s" % n)
		await shot("nombres_%s_%s" % [who, n.to_lower().replace(" ", "_").replace("á", "a").replace("í", "i")])
	var q: Vector2 = seen[inj][seen[inj].size() / 2]
	await click(q)
	ok(g.shop.sel == "" and g.toast.visible and g.toast.text.contains("Motor"), "el clic avisa dónde se saca: " + g.toast.text)
	g.shop.select("battery")
	if OS.has_environment("AUTO"):
		await create_timer(1.0).timeout
		for i in 40: g._process(0.1)
		await shot("elegir_%s" % who)
	await create_timer(1.0).timeout
	g.orbit = Vector2(-0.3 + (PI if g.car_view.mid() else 0.0), 0.75)
	g.dist_goal = 0.8
	for i in 40: g._process(0.1)
	await shot("bateria_%s" % who)
	var nut: Node3D = g.car_view.bolts["battery"][1]
	ok(g._pick(g.cam.unproject_position(nut.global_position)).get("bolt", -1) == 1, "se puede tocar el borne")
	g.shop.take("battery")
	g.shop.select("")
	g.focus_goal = g.car_view.global_transform * g.car_view.battery_at()
	g.dist_goal = 1.0
	g.focus_goal -= g._near_side()
	for i in 40: g._process(0.1)
	await shot("sin_bateria_%s" % who)
	ok(not seen.has("") and not c.state().parts.has("battery"), "la batería se saca")
	if who == "vizcacha": # de un costado no se ven piezas a través de la chapa
		await look.call(-1.5, 0.1, 3.0)
		var side := {}
		for y in range(200, 700, 20): for x in range(300, 1180, 20):
			var h := g._pick(Vector2(x, y))
			if h.has("name"): side[h["name"]] = 1
		print(side.keys())
		ok(not side.has("Carburador") and not side.has("Múltiple de admisión"), "la chapa tapa el motor")
	g.set_tab("Motor")
	await create_timer(1.0).timeout
	for i in 40: g._process(0.1)
	await frames(3)
	var block := false
	for y in range(200, 700, 20): for x in range(400, 1100, 20):
		if not block and g._pick(Vector2(x, y)).get("name", "") == "Block": block = await move.call(Vector2(x, y)) == "Block"
	ok(block, "en la pestaña Motor el block también tiene nombre")

## La cámara del taller con W, A, S, D.
func walk_keys(g: Garage, st: Callable) -> void:
	var hold := func(k: Key) -> void:
		key(k, true)
		await frames(2)
		for i in 20: g._process(0.05)
		key(k, false)
		await frames(2)
		for i in 20: g._process(0.05)
	var o := g.orbit
	var d := g.dist_goal
	g.orbit = Vector2(0.0, 0.45)
	await hold.call(KEY_W)
	ok(g.dist_goal < d * 0.5, "W acerca: de %.1f a %.1f m" % [d, g.dist_goal])
	ok(g.focus.z > g.focus_goal.z + 1.0, "de frente se llega al motor")
	await shot("wasd_motor")
	await hold.call(KEY_S)
	ok(g.dist_goal > d * 0.8, "S aleja")
	await hold.call(KEY_D)
	ok(g.orbit.x > 0.8, "D da la vuelta por la derecha")
	await shot("wasd_costado")
	await hold.call(KEY_A)
	ok(absf(g.orbit.x) < 0.2, "A vuelve por la izquierda")
	var h := Help.open(g.ui)
	await shot("wasd_ayuda")
	await hold.call(KEY_D)
	ok(absf(g.orbit.x) < 0.2, "con la ayuda abierta no se mueve")
	h.close()
	await frames(2)
	g.orbit = o
	g.dist_goal = d
	await st.call()

## Cambio de aceite y filtro, líquido de frenos.
func service() -> void:
	main.career = Career.fresh()
	var c: Career = main.career
	c.world["day"] = 3.3
	var j := Jobs.make(3, 0)
	j["tasks"] = [{"k": "oil", "id": "oil_mineral"}, {"k": "fluid", "f": "brake"}]
	Jobs.take(j, c)
	c.car_id = j["car"]
	main.show_garage("Mecánica")
	await frames(4)
	var g: Garage = main.screen
	var sh := g.shop
	var st := func() -> void:
		await create_timer(1.6).timeout
		for i in 25: g._process(0.1)
		await frames(3)
	sh.select("oil")
	await st.call()
	ok(sh.up() == 2 and sh._level_for("brake") == 0, "arriba de todo para el aceite, abajo para los líquidos")
	await shot("mec_aceite")
	ok(await press("Sacar el tapón") and c.state().oil["level"] == 0.0, "vacía el aceite")
	ok(await press(Catalog.part("oil_mineral")["name"]), "filtro nuevo")
	sh.select("") # soltar la pieza con el auto arriba: la cámara no puede quedar debajo del piso
	await st.call()
	ok(g.cam.get_camera_transform().origin.y > 0.05, "la cámara queda sobre el piso")
	ok(await press("Tapón del cárter") and sh.sel == "oil", "el aviso lleva al tapón")
	await st.call()
	await shot("mec_sin_tapon")
	g._set_nm(110)
	var hole := func() -> Vector2: return g.cam.unproject_position(g.car_view.slots["drain"].global_position)
	await click(hole.call())
	ok(c.state().oil["plug"] == 0.0, "clic en la marca pone el tapón")
	await frames(3)
	await click(hole.call())
	ok(absf(c.state().oil["plug"] - 30.0) < 1.0, "otro clic lo aprieta a 30")
	await shot("mec_con_tapon")
	ok(await press("Agregar medio") and c.state().oil["level"] == 0.0, "arriba no se puede cargar")
	sh.click({}, false)
	ok(sh.sel == "oil", "un clic en el aire no suelta el cambio a medio hacer")
	await shot("mec_cargar")
	ok(await press("Al piso"), "baja el auto")
	await press("Agregar medio")
	sh.select("oil")
	ok(sh.up() == 0, "con aceite por cargar no vuelve a subir")
	ok(await press("Cargar aceite"), "completa de una vez")
	ok(absf(c.state().oil["level"] - 1.0) < 0.05, "carga 4,5 litros")
	sh.select("brake")
	await frames(2)
	await press("Cambiar el líquido")
	# filtro de aire: sacarlo y volver a poner uno con un clic en la silueta
	sh.select("air_filter")
	await st.call()
	sh.take("air_filter")
	sh._item(g.checklist, "air_filter", "x", UI.INK)
	(g.checklist.get_child(-1) as Button).pressed.emit()
	ok(sh.sel == "air_filter", "repetir el clic en la lista no lo suelta")
	await st.call()
	await shot("mec_sin_filtro")
	c.inventory = c.inventory.filter(func(i): return i["type"] != "air_filter")
	var gp := func() -> Vector2: return g.cam.unproject_position(g.car_view.to_global(g.car_view.center_of("air_filter")))
	await click(gp.call())
	ok(not c.state().parts.has("air_filter") and sh.sel == "air_filter", "sin repuesto, muestra cuáles comprar")
	c.inventory.append(CarBuild.item("af_std"))
	await click(gp.call())
	ok(c.state().parts.has("air_filter") and c.state().wear("air_filter") == 0.0, "clic en la silueta lo coloca")
	sh.take("air_filter")
	await frames(2)
	ok(await press(Catalog.part("af_std")["name"]) and c.state().parts.has("air_filter"), "comprar lo deja puesto")
	ok(Jobs.pending(j, c).is_empty(), "todo listo: %s" % [Jobs.pending(j, c)])

## Chapa de una puerta, etapa por etapa, entregar el auto y ver los propios.
func chapa() -> void:
	main.career = Career.fresh()
	var c: Career = main.career
	c.world["day"] = 3.3
	var j := Jobs.make(3, 2)
	j["tasks"] = [{"k": "panel", "panels": ["door_l"]}]
	Jobs.take(j, c)
	c.car_id = j["car"]
	main.show_garage("Chapa")
	await frames(4)
	var g: Garage = main.screen
	var sh := g.shop
	var st := func() -> void:
		await create_timer(1.6).timeout
		for i in 25: g._process(0.1)
		await frames(3)
	await st.call()
	await shot("chapa_inicio")
	sh.select("door_l")
	await st.call()
	await shot("chapa_puerta")
	ok(sh.up() == 0, "para chapa va al piso")
	var n := 0
	while c.state().next_work("door_l") != "" and n < 10:
		ok(await press(CarBuild.WORK_LABEL[c.state().next_work("door_l")]), "trabajo de chapa")
		n += 1
		if c.state().panels["door_l"]["stage"] == 2: await shot("chapa_masilla")
	ok(c.state().quality("door_l") > 0.94, "la puerta queda nueva")
	await shot("chapa_lista")
	g.set_tab("Encargos")
	await st.call()
	await shot("encargos")
	var m0 := c.money
	ok(Jobs.pending(j, c).is_empty(), "todo listo: %s" % [Jobs.pending(j, c)])
	ok(await press("Entregar el auto") and c.money > m0 and not c.is_client(), "entrega y cobra %d de %d" % [c.money - m0, j["pay"]])
	g.set_tab("Autos")
	await st.call()
	await shot("autos")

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
	for q in ["rl", "rr"]: c.state().parts["wheel_" + q]["id"] = "ti_slick"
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
	g.set_tab("Autos")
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
	ok(c.money == m0 + 250 + Help.REWARD and c.beaten == 1, "cobra el premio (y el primer paso) y desbloquea al siguiente")
	await create_timer(0.5).timeout
	await shot("pista_planilla")
	ok(await press("Volver al taller"), "vuelve al taller")
	ok(main.screen is Garage, "está en el taller")
	var again := Career.load_saved()
	ok(again != null and again.beaten == 1 and again.build().can_start(), "la partida se guardó")

func tap(k: Key) -> void:
	key(k, true)
	key(k, false)
	await frames(3)

## Tránsito, caminar, revolver, encargos y noche.
func paseo() -> void:
	main.career = Career.fresh()
	var c: Career = main.career
	c.money = 5000
	var town: Vector2 = WorldMap.TOWNS[1]["pos"]
	c.world.merge({"x": town.x, "z": town.y + 46.0, "yaw": PI / 2}, true)
	main.show_world()
	await frames(5)
	var w: WorldScreen = main.screen
	for i in 60: await physics_frame
	ok(w.rides.size() > 3, "hay tránsito dibujado: %d" % w.rides.size())
	ok(w.crowd.multimesh.visible_instance_count > 10, "hay gente: %d" % w.crowd.multimesh.visible_instance_count)
	await tap(KEY_G)
	ok(w.on_foot, "baja del auto")
	var p0: Vector2 = w.feet["pos"]
	key(KEY_W, true)
	for i in 240: await physics_frame
	key(KEY_W, false)
	var walked := p0.distance_to(w.feet["pos"])
	ok(walked > 2.0 and walked < 5.0, "camina: %.1f m" % walked)
	ok(absf(w.car.v) < 0.3, "el auto queda frenado")
	w.feet["pos"] = w.car.pos + Vector2(9, 0)
	await tap(KEY_G)
	ok(w.on_foot, "de lejos no se puede subir")
	# Desarmadero: revolver pilas hasta encontrar algo y comprarlo
	var yard: Dictionary = w.map.pois.filter(func(q): return q["kind"] == "desarmadero")[0]
	var found := false
	var tries := 0
	var inv := c.inventory.size()
	for s in w.map.solids:
		if s["kind"] != "pila" or s["c"].distance_to(yard["pos"]) > 60.0: continue
		w.feet["pos"] = w.map.push_out(s["c"], 1.0, [])["pos"]
		w._scan()
		if not w.target.has("search"): continue
		tries += 1
		await tap(KEY_F)
		w._scan()
		ok(not w.target.has("search") or w.target["search"] != s["i"], "no se revuelve dos veces")
		if w.panel:
			ok(await press("Comprar"), "compra el repuesto")
			ok(c.inventory.size() == inv + 1, "queda en el inventario")
			found = true
			break
	ok(found, "encuentra un repuesto en %d pilas" % tries)
	# Noche
	c.world["day"] = 0.9
	w.car.pos = Vector2(town.x, town.y + 46.0)
	w.feet["pos"] = w.car.pos + Vector2(0, 1.8)
	await frames(4)
	await tap(KEY_G)
	ok(not w.on_foot, "vuelve a subir")
	await frames(4)
	ok(w.dark == 1.0 and w.beam.visible, "de noche se prenden las luces")
	ok(w.world._pool.any(func(o): return o.visible), "se prenden los faroles")
	await tap(KEY_L)
	await tap(KEY_L)
	ok(not w.beam.visible, "L las apaga")
	main.show_garage("Encargos")
	await frames(3)
	ok(await press("Aceptar el encargo") and c.world["jobs"].size() == 1 and c.is_client(), "acepta desde el taller y queda el auto en el elevador")
	var d := int(c.world["day"])
	ok(await press("Dormir hasta") and int(c.world["day"]) == d + 1, "duerme hasta mañana")
	ok(await press("Devolverlo") and await press("¿Seguro?") and c.world["jobs"].is_empty(), "abandona el encargo")

func mundo() -> void:
	main.career = Career.fresh()
	var c: Career = main.career
	c.money = 60000
	main.show_garage()
	await frames(3)
	ok(await press("Salir a la ruta"), "sale a la ruta")
	var w: WorldScreen = main.screen
	ok(not w.own, "sin motor armado sale en la camioneta")
	for i in 30: await physics_frame
	var from := w.car.pos
	key(KEY_W, true)
	for i in 420: await physics_frame
	key(KEY_W, false)
	ok(w.car.pos.distance_to(from) > 12.0, "avanza con W: %.0f m" % w.car.pos.distance_to(from))
	key(KEY_S, true)
	for i in 600:
		await physics_frame
		if w.car.v < -1.0: break
	ok(w.car.v < -1.0, "S frena y después da marcha atrás")
	key(KEY_S, false)
	key(KEY_M, true)
	key(KEY_M, false)
	await frames(3)
	ok(w.big_map != null, "abre el mapa")
	await click(w.big_map.to_px(Vector2(0, 0)))
	ok(w.hud.goal.length() < 40.0, "marca un destino")
	key(KEY_M, true)
	key(KEY_M, false)
	await frames(3)
	ok(w.big_map == null, "cierra el mapa")
	var yard := w.map.first_yard()
	ok(yard in c.world["known"], "el desarmadero está marcado desde el principio")
	ok(c.world["known"].size() < 6, "los demás lugares no: %d" % c.world["known"].size())
	var track: Dictionary = w.map.roads.filter(func(r): return r.has("id") and not r.has("poi"))[0]
	w.car.pos = track["pts"][track["pts"].size() / 2]
	w._scan()
	ok(track["id"] in c.world["trails"] and w.map.on_map(track, c.world), "pasar por una huella la anota en el mapa")
	w.car.pos = WorldMap.TOWNS[4]["pos"] + Vector2(0, 0)
	w._scan()
	ok(w.map.town_known(4, c.world) and not w.map.town_known(5, c.world), "un pueblo nuevo se descubre al llegar")
	# Recorre todos los lugares y mira cada auto
	var seen := 0
	var bought := 0
	for q in w.map.pois:
		if not Finds.ODDS.has(q["kind"]): continue
		w.car.pos = q["pos"] + Vector2(0, 0)
		w.car.v = 0.0
		w._scan()
		if not q["id"] in c.world["known"]: ok(false, "no descubre " + q["name"])
		if q["kind"] in ["granja", "casa"] and seen > 14: continue
		var n := Finds.at(q, c).size()
		while not w.to_build.is_empty(): w._mount_find(w.to_build.pop_front())
		if w.finds[q["id"]].size() != n: ok(false, "faltan autos en " + q["name"])
		seen += n
		if bought < 2 and n > 0:
			var e: Dictionary = w.finds[q["id"]][0]
			w.car.pos = e["f"]["pos"] + Vector2(sin(e["f"]["rot"]), cos(e["f"]["rot"])) * 4.6
			for i in 40: await physics_frame
			w._scan()
			ok(w.target.has("f"), "se puede ver el auto: " + w.prompt.text)
			key(KEY_F, true)
			key(KEY_F, false)
			await frames(3)
			ok(w.panel != null, "abre la ficha")
			var p0: int = w.target["f"]["price"]
			ok(await press("Regatear"), "regatea")
			ok(w.target["f"]["price"] <= p0 and find_button("Regatear") == null, "una sola vez, de %d a %d" % [p0, w.target["f"]["price"]])
			var cars := c.cars.size()
			ok(await press("Comprar y mandarlo"), "compra")
			ok(c.cars.size() == cars + 1 and w.panel == null, "lo lleva la grúa")
			bought += 1
	print("%d autos vistos" % seen)
	ok(bought == 2 and seen > 25, "hay autos en el mapa")
	w.car.pos = Vector2(3900, -3900)
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	await frames(3)
	ok(await press("Volver al camino"), "vuelve al camino")
	ok(w.map.nearest_road(w.car.pos)["on"], "queda sobre un camino")
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	await frames(3)
	ok(await press("Volver al taller"), "vuelve en grúa")
	ok(main.screen is Garage, "está en el taller")
	var g: Garage = main.screen
	g._use_car(c.cars.keys()[-1])
	g.set_tab("Chapa")
	await frames(3)
	ok(await press("Que el ayudante la deje"), "restaura la chapa")
	ok(c.car()["body"] > 0.995, "queda como nueva")
	g.set_tab("Autos")
	await frames(3)
	var m := c.money
	ok(await press("Vender este auto") and c.money == m, "pide confirmación")
	ok(await press("¿Seguro?") and c.money > m, "vende")
	ok(c.cars.size() == 2, "sale del taller")
	c.save()
	var again := Career.load_saved()
	ok(again.world["known"].size() > 10 and again.cars.size() == 2, "se guarda lo descubierto")
	main.show_menu()
	await frames(3)
	ok(await press("Partida nueva") and main.screen is MainMenu, "partida nueva avisa antes de borrar")
	ok(await press("Se borra la partida") and main.screen is MainMenu, "pide nombre y país")
	(main.screen.find_children("Apodo", "LineEdit", true, false)[0] as LineEdit).text = "Tito  "
	ok(await press("Empezar") and main.screen is Garage and Profile.player == "Tito", "y empieza de cero")
	ok(main.career.cars.size() == 1 and main.career.out_block() != "" and main.career.money == Career.START_MONEY, "con poca plata y un auto para armar")
	ok(Help.is_open(main.screen.ui), "la primera vez se abre la ayuda")

## Lo que pidió el jugador: filtro que falta, ayuda, perfil y prueba libre.
func novedades() -> void:
	Profile.player = "Ana"
	Profile.country = "uy"
	Profile._from = Profile.file()
	main.career = Career.fresh_running()
	var c: Career = main.career
	ok(c.out_block() == "", "el auto inicial sale a la calle")
	c.car_id = c.cars.keys()[1]
	c.car_id = "tero"
	main.show_garage("Motor")
	await frames(4)
	var g: Garage = main.screen
	ok(find_button("Filtro y aceite,") == null, "motor completo: nada que falte")
	g.select("oil_filter")
	ok(await press("Sacar la pieza") and not c.build().has_slot("oil_filter"), "saca el filtro")
	ok(find_button("Filtro y aceite,") != null, "avisa que falta el filtro")
	g.select("oil_pan") # toca otra pieza, como hizo el jugador
	await frames(2)
	ok(find_button("Filtro y aceite,") != null, "el aviso sigue mirando otra pieza")
	await shot("falta_filtro")
	ok(await press("Filtro y aceite,") and g.selected == "oil_filter", "el aviso lleva a la pieza")
	await shot("falta_filtro_2")
	var m0 := c.money
	ok(await press("$ ") and c.build().has_slot("oil_filter") and c.money < m0, "comprar lo deja puesto")
	ok(c.build().items["oil_filter"]["wear"] < 0.05, "es el nuevo")
	g._take_off("oil_filter")
	g.set_tab("Mecánica")
	await frames(3)
	ok(await press("Filtro de aceite del motor") and g.shop.sel == "oil", "Mecánica también avisa")
	await create_timer(1.6).timeout
	for i in 25: g._process(0.1)
	await shot("falta_filtro_mec")
	ok(await press(Catalog.part("oil_mineral")["name"]) and c.build().has_slot("oil_filter"), "y lo resuelve ahí mismo")
	ok(c.did("pieza"), "primer paso: cambiar una pieza")
	g.shop.select("")
	await frames(2)
	ok(await press("Revisión completa") and c.did("revision"), "primer paso: revisión")
	await tap(KEY_F1)
	ok(Help.is_open(g.ui), "F1 abre la ayuda")
	await shot("ayuda")
	var h: Help = g.ui.get_children().filter(func(n): return n is Help)[0]
	for i in Help.PAGES.size():
		h.show_page(i)
		await frames(2)
		await shot("ayuda_%d" % i)
	await tap(KEY_ESCAPE)
	ok(not Help.is_open(g.ui), "Esc la cierra")
	# Motor vacío: comprar todo junto
	g._use_car(c.cars.keys()[1])
	g.set_tab("Motor")
	await frames(3)
	ok(find_button("Ir a la Rectificadora") != null, "avisa que antes va la rectificadora")
	await shot("motor_vacio")
	c.money = 5000
	c.machine("bore")
	c.machine("crank")
	g.refresh()
	await frames(2)
	ok(await press("Comprar todo lo que falta"), "compra todo junto")
	ok(c.missing_parts().all(func(m): return not m["have"].is_empty()), "no queda nada por comprar")
	finish_engine(c, "", {})
	ok(c.build().can_start(), "con eso el motor arranca")
	c.stats["wins"] = 3
	g.set_tab("En línea")
	await frames(2)
	ok(await press("Mi perfil"), "abre el perfil")
	await shot("perfil")
	ok(find_button("Cambiar nombre") == null and await press("Cambiar país"), "sólo deja cambiar el país")
	await shot("perfil_editar")
	ok(g.find_children("Apodo", "LineEdit", true, false).is_empty(), "el nombre ya elegido no se edita")
	for b in g.find_children("*", "Button", true, false): if b.tooltip_text == Flag.NAMES["cl"] and b.is_visible_in_tree(): b.pressed.emit()
	ok(await press("Guardar perfil") and c.profile()["name"] == "Ana" and c.profile()["country"] == "cl", "cambia el país y queda el nombre")
	# Quien quedó como "Piloto" nunca eligió: puede hacerlo una vez, y no vacío
	Profile.player = "Piloto"
	await press("Mi perfil")
	await shot("perfil_elegir")
	var box: LineEdit = g.find_children("Apodo", "LineEdit", true, false)[0]
	for bad in ["", "  ", "piloto"]:
		box.text = bad
		await press("Guardar perfil")
		ok(Profile.player == "Piloto" and is_instance_valid(box) and box.is_visible_in_tree(), "no acepta \"%s\"" % bad)
	box.text = "Rayo"
	ok(await press("Guardar perfil") and c.profile()["name"] == "Rayo" and Profile.exists(), "elige el nombre una vez")
	c.save()
	Profile._from = ""
	ok(Career.load_saved().stats["wins"] == 3 and Career.load_saved().profile()["name"] == "Rayo", "queda guardado")
	# Prueba libre
	var saved := FileAccess.get_file_as_string(Career.path)
	main.show_menu()
	await frames(3)
	await shot("menu")
	ok(await press("Prueba libre"), "prueba libre")
	var find: LineEdit = root.find_children("*", "LineEdit", true, false).filter(func(q): return q.is_visible_in_tree())[0]
	find.text = "aguara"
	find.text_changed.emit(find.text)
	await process_frame
	ok(root.find_children("*", "Button", true, false).filter(func(q): return q.is_visible_in_tree() and q.text.begins_with("Aguará")).size() == 2, "la búsqueda no pide acentos")
	find.text = ""
	find.text_changed.emit("")
	await process_frame
	await shot("prueba")
	ok(await press("Recorrer la ciudad") and main.screen is WorldScreen, "sale a la ciudad")
	var w: WorldScreen = main.screen
	ok(w.own and w.map.in_town(w.car.pos) == 1, "en auto propio y en el centro")
	for i in 40: await physics_frame
	ok(w.rides.size() > 2, "con tránsito")
	key(KEY_W, true)
	var top := 0.0 # la más alta: el tránsito va con el reloj real y a veces se cruza justo adelante
	for i in 500:
		await physics_frame
		top = maxf(top, w.car.v)
	key(KEY_W, false)
	ok(top > 5.0, "anda: %d km/h" % int(top * 3.6))
	await tap(KEY_ESCAPE)
	ok(await press("Salir al menú"), "vuelve al menú")
	ok(FileAccess.get_file_as_string(Career.path) == saved, "la partida no se tocó")
	await press("Prueba libre")
	ok(await press("Probar una picada") and main.screen is RaceScreen, "picada de prueba")
	var r: RaceScreen = main.screen
	ok(r.auto and r.mode == 0 and r.foe != null, "con embrague solo, cambios a mano y rival")
	await _auto_pass(r, 0.25)
	var l: Dictionary = r.race.lanes[0]
	ok(r.over and l["done"] and not l["foul"], "corre con W y E: %s" % [l["times"]])
	ok(r.shifts.size() >= 2 and r.shifts.all(func(q): return q == "Perfecto"), "cambios en el momento justo: %s" % [r.shifts])
	var et_hand: float = l["times"][-1]
	ok(l["reaction"] > 0.2 and l["reaction"] < 0.9, "la reacción es la del jugador: %.2f" % l["reaction"])
	await shot("prueba_planilla")
	ok(await press("Correr de nuevo"), "otra")
	r = main.screen
	await tap(KEY_T)
	ok(r.mode == 1, "con T pasa a la automática")
	await _auto_pass(r, 0.25)
	ok(r.race.lanes[0]["done"] and r.race.lanes[0]["times"][-1] > et_hand, "la automática llega sola, pero es más lenta: %.2f contra %.2f" % [r.race.lanes[0]["times"][-1], et_hand])
	await press("Correr de nuevo")
	r = main.screen
	await _auto_pass(r, -0.8)
	ok(r.race.lanes[0]["foul"], "si sale antes, pierde")

## Reporte de errores desde el menú.
func reporte() -> void:
	ok(await press("Reportar un error"), "botón en el menú")
	var r: Report = main.get_node("Reporte").get_child(0)
	await press("Preparar el reporte")
	ok(find_button("Publicarlo", main) == null, "pide una explicación")
	r._text.text = "No pude poner la rueda & se trabó"
	ok(await press("Preparar el reporte") and find_button("Publicarlo", main) != null, "queda listo")
	var dirs := DirAccess.get_directories_at("user://reportes")
	var t := FileAccess.get_file_as_string("user://reportes/%s/reporte.txt" % dirs[-1])
	ok("rueda" in t and "Versión" in t and "Placa de video" in t and not OS.get_user_data_dir() in t, "archivo completo y sin carpetas del usuario")
	var u := Report.link("Hola & chau\nmás", "Versión: 1", "x".repeat(20000))
	ok(u.length() < 8000 and u.begins_with(Report.URL + "?title=Hola%20%26%20chau&body="), "dirección de largo razonable: %d" % u.length())
	await tap(KEY_ESCAPE)
	ok(not main.has_node("Reporte") or main.get_node("Reporte").is_queued_for_deletion(), "se cierra")
	await frames(2)
	main.career = Career.fresh_running()
	main.show_garage("Mecánica")
	await frames(2)
	await tap(KEY_F8)
	ok(main.has_node("Reporte") and "Mecánica" in main.get_node("Reporte").get_child(0).where, "F8 desde el taller")

## Partida nueva desde el menú: poca plata, encargos primero y autos en venta aparte de los propios.
func arranque() -> void:
	for m: Vector2i in [Vector2i(1366, 768), Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(3440, 1440)]:
		var free := Rect2i(0, 0, m.x, m.y - 48) # sin la barra de tareas
		ok(free.grow_individual(0, -30, 0, 0).encloses(Gfx.window_rect(free)), "la ventana entra con su título en %d x %d" % [m.x, m.y])
	Profile.player = "Ana"
	Profile.country = "uy"
	Profile.save_file()
	DirAccess.remove_absolute(Career.path)
	main.show_menu()
	await frames(3)
	ok(await press("Partida nueva") and main.screen is Garage, "empieza la partida")
	var g: Garage = main.screen
	var c: Career = main.career
	ok(c.money == Career.START_MONEY and g.tab == "Encargos", "con poca plata y en Encargos")
	ok(Help.is_open(g.ui), "y se abre la ayuda")
	await tap(KEY_ESCAPE)
	await frames(3)
	await shot("arranque_encargos")
	g.set_tab("Autos")
	await frames(3)
	g.side_scroll.scroll_vertical = 330
	await shot("arranque_autos")
	ok(find_button("Trabajar en") == null and find_button("Comprar ") == null, "ningún auto más, ni plata para comprarlo")
	g.set_tab("Encargos")
	c.money = 0
	g.refresh()
	await frames(2)
	await shot("arranque_adelanto")
	ok(await press("Aceptar el encargo") and c.is_client() and c.money > 0, "sin plata, el cliente adelanta: %d" % c.money)
	ok(await press("Devolverlo") and await press("¿Seguro?") and c.money == 0 and not c.is_client(), "devolverlo devuelve el adelanto")
	ok(await press("Salir a la ruta") and main.screen is WorldScreen, "sale en la camioneta prestada")
	main.career = Career.trial("carancho")
	main.show_garage("Autos")
	await frames(3)
	await shot("arranque_libre")

## Copa, foto y Muro.
func club() -> void:
	main.career = Career.fresh_running()
	var c: Career = main.career
	main.show_garage("Picadas")
	await frames(3)
	var g: Garage = main.screen
	ok(await press("Copas: 12 torneos") and g.club() != null, "abre el Club")
	for p in Club.PAGES:
		g.club().show_page(p)
		await frames(2)
	g.club().show_page("Copas")
	ok(await press("Correr por") and main.screen is RaceScreen, "larga la fecha")
	var r: RaceScreen = main.screen
	await _auto_pass(r, 0.12)
	var l: Dictionary = r.race.lanes[0]
	ok(r.over and l["done"], "termina: %s contra %s" % [l["times"], r.race.lanes[1]["times"]])
	ok(Cups.won(c, r.cup["cup"]) == (1 if r.race.winner() == 0 else 0), "la fecha queda anotada")
	ok(await press("Volver al taller"), "vuelve")
	await frames(3)
	g = main.screen
	ok(g.club() != null and g.club().page == "Copas", "y cae en las copas")
	await tap(KEY_ESCAPE)
	await frames(2)
	ok(g.club() == null and main.screen == g, "Escape cierra sólo el Club")
	g.set_tab("Chapa")
	await press("Damero")
	ok(c.state().design["kind"] == CarBuild.DESIGNS.find("Damero"), "pone un vinilo")
	await press("+10")
	ok(c.state().design["num"] == 9, "y un número: %d" % c.state().design["num"])
	await press("Sacarle una foto")
	var ph: Photo = g.find_children("*", "Photo", true, false)[0]
	ok(not g.ui.visible, "modo foto sin interfaz")
	var im := Image.create(1280, 720, false, Image.FORMAT_RGB8)
	im.fill(Color("355c7d"))
	ph.set_shot(im)
	await frames(2)
	ok(await press("Publicar"), "publica")
	ok(g.ui.visible and g.club().page == "Muro" and g.club().post != "" and c.stats["posts"] == 1, "y abre la publicación")
	var line: LineEdit = g.club().find_children("Comentario", "LineEdit", true, false)[0]
	line.text = "Gracias a todos"
	await press("Comentar")
	ok(Wall.find(g.club().post)["comments"][-1]["text"] == "Gracias a todos", "comenta")
	await tap(KEY_ESCAPE)
	ok(g.club() != null and g.club().post == "", "Escape vuelve a la lista")

## Una pasada con W; si los cambios son a mano, los pasa en el momento justo. wait: segundos desde la verde.
func _auto_pass(r: RaceScreen, wait: float) -> void:
	await frames(2)
	await tap(KEY_ENTER)
	for i in 6000:
		await physics_frame
		if r.race.since_green() > wait:
			break
	key(KEY_W, true)
	for i in 6000:
		await physics_frame
		if r.over: break
		if r.mode == 0 and r.car.gear < 4 and r.car.rpm() > r.hud.shift_rpm * 0.98 and r.car.shift_timer <= 0.0 and r.car.slip < 0.4:
			key(KEY_E, true)
			key(KEY_E, false)
	key(KEY_W, false)
	await frames(3)
