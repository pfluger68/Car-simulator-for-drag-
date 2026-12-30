extends SceneTree
## Capturas de autos: godot --path . -s tests/shot_cars.gd -- <carpeta> auto1,auto2,...  [capot]
func _init() -> void: run.call_deferred()
func run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(960, 540)
	Gfx.level = 1
	Gfx.apply(root)
	var w := Node3D.new()
	root.add_child(w)
	Studio.light(w)
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	fl.mesh.size = Vector2(60, 60)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.30, 0.31, 0.32)
	fm.roughness = 0.7
	fl.material_override = fm
	w.add_child(fl)
	var cam := Camera3D.new()
	cam.fov = 19
	w.add_child(cam)
	for id in a[1].split(","):
		var v := CarView.new()
		w.add_child(v)
		v.setup(id, {}, Color(0, 0, 0, 0), 1.0)
		if a.size() > 2:
			var rng := RandomNumberGenerator.new()
			v.mount_engine(Career.used_engine(Catalog.car(id)["engine"], 0.3, false, rng))
			v.open_hood(true, false)
		var s := v.L / 4.3
		for p in ([Vector3(-5.2, 2.2, 7.2), Vector3(-5.6, 1.9, -6.8)] if a.size() < 3 else [Vector3(-2.6, 2.4, 4.4), Vector3(-2.6, 2.4, -4.4)]):
			cam.look_at_from_position(p * s, Vector3(0, v.body["height"] * 0.42, 0.7 * signf(p.z) if a.size() > 2 else 0.0))
			for f in 3: await process_frame
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], id, "f" if p.z > 0 else "r"])
		v.free()
	quit()
