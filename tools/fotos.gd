extends SceneTree
## Fotos chicas de cada auto para el álbum: assets/album/<id>.webp
## godot --path . -s tools/fotos.gd -- parte de_cuántas [ancho carpeta]
func _init() -> void: _run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var w := int(a[2]) if a.size() > 2 else 400
	var dir := a[3] if a.size() > 3 and a[3] != "" else ProjectSettings.globalize_path("res://assets/album")
	DirAccess.make_dir_recursive_absolute(dir)
	root.size = Vector2i(w * 3 / 2, w * 3 / 2 * 9 / 16)
	Career.path = "user://prueba_fotos.json"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("4a5560")
	sm.sky_horizon_color = Color("a9a69e")
	sm.ground_bottom_color = Color("3a3b3c")
	sm.ground_horizon_color = Color("77736a")
	env.sky.sky_material = sm
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 40, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.75
	root.add_child(sun)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("4a4946")
	floor_mat.roughness = 0.75
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	fl.mesh.size = Vector2(80, 80)
	fl.material_override = floor_mat
	root.add_child(fl)
	var cam := Camera3D.new()
	cam.fov = 24
	root.add_child(cam)
	var ids := Catalog.cars().keys()
	for i in ids.size():
		if i % int(a[1]) != int(a[0]): continue
		if a.size() > 4 and not ids[i] in a[4].split(","): continue
		var v := CarView.new()
		root.add_child(v)
		var d := Catalog.car(ids[i])
		v.setup(ids[i], {"rims": "ri_plato" if d["class"] == "clasico" and hash(ids[i]) % 2 == 0 else ["ri_rayos", "ri_estrella", "ri_doble", "ri_multi"][hash(ids[i]) % 4] if d["class"] != "comun" else "ri_chapa"}, Color(d["color"]), 1.0)
		var l: float = d["body"]["length"]
		cam.position = Vector3(1.05, 0.42, 1.25).normalized() * (l * 1.75 + 1.0)
		cam.look_at(Vector3(0, d["body"]["height"] * 0.42, 0))
		for k in 3: await process_frame
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(w, w * 9 / 16, Image.INTERPOLATE_LANCZOS)
		im.save_webp("%s/%s.webp" % [dir, ids[i]], true, 0.82)
		v.queue_free()
		await process_frame
	print("listo")
	quit()
