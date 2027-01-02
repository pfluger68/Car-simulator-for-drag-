extends SceneTree
## Fotos de la ciudad y de los autos con la calidad real, y cuánto tarda cada cuadro.
## Hace falta placa de video: godot --path . -s tests/vistas.gd -- <carpeta> [nivel 0-3] [vista,vista]
var out := ""
func _init() -> void: run.call_deferred()
func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	Career.path = "user://prueba_vistas.json"
	root.size = Vector2i(1600, 900)
	Gfx._loaded = true
	Gfx.level = int(a[1]) if a.size() > 1 else 3
	Gfx.vsync = false
	var only: PackedStringArray = a[2].split(",") if a.size() > 2 else PackedStringArray()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	main.screen.queue_free()
	main.screen = null
	main.career = Career.fresh()
	var c: Career = main.career
	c.world["day"] = 0.3
	var city: Vector2 = WorldMap.TOWNS[1]["pos"]
	c.world.merge({"x": city.x, "z": city.y + 46.0, "yaw": PI / 2}, true)
	c.world["known"] = []
	main.show_world()
	var w: WorldScreen = main.screen
	w.set_physics_process(false)
	w.set_process(false)
	w.ui.visible = false
	Gfx.apply(root)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var b := WorldMap.BLOCK
	var road: PackedVector2Array = w.map.roads.filter(func(r): return r["kind"] == "ruta")[1]["pts"]
	# nombre: [posición, mira hacia, altura del ojo, altura a la que mira, hora]
	var views := {
		"calle": [city + Vector2(-38, 46), city + Vector2(30, 47.5), 1.9, 2.6, 0.3],
		"locales": [city + Vector2(-26, 46), city + Vector2(-16, 56), 1.7, 2.3, 0.3],
		"esquina": [city + Vector2(-56, 40), city + Vector2(-30, 54), 2.6, 1.6, 0.3],
		"altura": [city + Vector2(-150, 46), city + Vector2(60, 46), 24.0, 4.0, 0.4],
		"noche": [city + Vector2(-38, 46), city + Vector2(30, 47.5), 1.9, 2.6, 0.9],
		"ruta": [road[90], road[96], 1.9, 1.2, 0.35],
		"auto": [city + Vector2(4.0, 41.5), city + Vector2(0, 46), 1.5, 0.6, 0.3]}
	for n in views:
		if not only.is_empty() and not n in only: continue
		var v: Array = views[n]
		c.world["day"] = v[4]
		w._light(true)
		w.world.night(w.dark, Vector3(v[0].x, w.map.height(v[0]) + v[2], v[0].y))
		for i in 120:
			w.world.update(v[0], 1.0)
			OS.delay_msec(2)
		w.cam.position = Vector3(v[0].x, w.map.height(v[0]) + v[2], v[0].y)
		w.cam.look_at(Vector3(v[1].x, w.map.height(v[1]) + v[3], v[1].y))
		for i in 12: await process_frame
		var gpu := 0.0
		for i in 40:
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		print("%s nivel %d: placa %.1f ms, dibujos %d, triángulos %d" % [n, Gfx.level, gpu / 40.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	quit()
