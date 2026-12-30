extends SceneTree
## Fotos de las publicaciones que trae el Muro: assets/muro/compu-N.webp, sacadas en el taller.
## godot --path . -s tools/muro.gd -- parte de_cuántas
func _init() -> void: _run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	Career.path = "user://prueba_fotos_muro_%s.json" % a[0]
	root.size = Vector2i(Wall.W, Wall.H)
	Gfx._loaded = true
	Gfx.level = 1
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	main.career = Career.fresh_running()
	main.show_garage("Autos")
	var g: Garage = main.screen
	g.set_process(false)
	g.ui.visible = false
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/muro_fotos.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/muro"))
	for k in 30: await process_frame # reflejos del taller listos
	for i in list.size():
		if i % int(a[1]) != int(a[0]): continue
		var q: Dictionary = list[i]
		g.car_view.free()
		g.car_view = CarView.new()
		g.lift.deck.add_child(g.car_view)
		g.lift.go(0.0, true)
		g.lift.show_frame(false)
		g.car_view.setup(q["model"], {"rims": ["ri_estrella", "ri_doble", "ri_rayos", "ri_plato"][i % 4], "tires": "ti_semi", "design": q["design"]}, Color(q["color"]), 1.0)
		g.orbit = Vector2(q["orbit"], 0.13)
		g.dist_goal = 5.9
		for k in 60: g._process(0.1)
		for k in 6: await process_frame
		root.get_texture().get_image().save_webp("res://assets/muro/compu-%d.webp" % (i + 1), true, 0.85)
	print("listo")
	quit()
