extends SceneTree
## Saca y vuelve a mirar cada pieza del motor con clic derecho de verdad, como el jugador.
## godot --headless --fixed-fps 60 --path . -s tests/sacar_motor.gd -- motor
## Con PARTIDA=partida.json abre esa partida en vez de armar el motor.
const STOCK := {"main_bearings": "mb_std", "rod_bearings": "rb_std", "rings": "rings_std", "pistons": "pist_std", "oil_filter": "oil_mineral", "head_gasket": "hg_std", "spark_plugs": "sp_std"}
var fails := 0
var main: Node
func _init() -> void: run.call_deferred()
func ok(c: bool, w: String) -> void:
	if not c:
		print("FALLA ", w)
		fails += 1
func frames(n: int) -> void: for i in n: await process_frame
func send(e: InputEventMouse, p: Vector2) -> void:
	e.position = root.get_final_transform() * p
	e.global_position = e.position
	Input.parse_input_event(e)
func move(p: Vector2) -> void:
	send(InputEventMouseMotion.new(), p)
	await frames(1)
func right(p: Vector2) -> void:
	for d in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_RIGHT
		e.pressed = d
		send(e, p)
		await frames(1)

func run() -> void:
	var a := OS.get_cmdline_user_args()
	Career.path = "user://prueba_sacar_%s.json" % a[0]
	root.size = Vector2i(1600, 900)
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames(4)
	for carb in Catalog.parts()["carb"]:
		var c := Career.fresh()
		var model := ""
		for k in Catalog.cars(): if Catalog.car(k)["engine"] == a[0]: model = k
		c.money = 999999
		c.car_id = model
		c.add_car(model, true)
		for i in 2000:
			var s := c.build().next_step()
			if s["kind"] == "done": break
			c.do_step(STOCK.merged({"carb": carb["id"]}))
		ok(c.build().complete(), "motor completo")
		if OS.has_environment("PARTIDA"):
			DirAccess.copy_absolute(OS.get_environment("PARTIDA"), Career.path)
			c = Career.load_saved()
		main.career = c
		main.show_garage()
		await frames(6)
		var g: Garage = main.screen
		g.set_tab("Motor")
		var order := ["turbo", "carb", "intake"]
		if carb["id"] == "carb_1": for s in c.build().slots(): if not s["id"] in order: order.append(s["id"])
		for id in order:
			if not c.build().has_slot(id): continue
			for dep in c.build().dependents(id): if not dep in order: g._take_off(dep)
			if not c.build().dependents(id).is_empty(): continue
			g.select(id)
			for i in 30: g._process(0.1)
			await frames(3)
			var at := Vector2.INF
			for y in range(150, 760, 12):
				for x in range(380, 1180, 12):
					if at == Vector2.INF and g._pick(Vector2(x, y)).get("slot", "") == id: at = Vector2(x, y)
			if at == Vector2.INF:
				print("  no se ve ", id)
				g._take_off(id)
			else:
				await move(at)
				print("  saco ", id, " ", carb["id"])
				await right(at)
			ok(not c.build().has_slot(id), "sale " + id)
			for k in 12: await move((Vector2(700, 400) if at == Vector2.INF else at) + Vector2(k % 4, k / 4) * 15)
			ok(g.view.ghost_slot == id and g.view.ghost.get_child_count() > 0, "queda la silueta de " + id)
			await frames(20)
		print(a[0], " ", carb["id"], " ok")
	# Cada lugar tiene que poder dibujarse sin la pieza, como al abrir un motor desarmado.
	var bare := EngineView.new()
	root.add_child(bare)
	bare.setup(EngineBuild.new(a[0]))
	for s in bare.build.slots():
		bare.show_ghost(s["id"])
		ok(bare.ghost.get_child_count() > 0, "silueta sin pieza de " + s["id"])
	bare.queue_free()
	print("%s: %d fallas" % [a[0], fails])
	quit(1 if fails else 0)
