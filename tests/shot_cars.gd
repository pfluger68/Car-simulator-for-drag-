extends SceneTree
func _init() -> void: run.call_deferred()
func run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(900, 520)
	var world := Node3D.new()
	root.add_child(world)
	Studio.light(world)
	world.add_child(Geo.inst(Geo.bx(30, 0.02, 30), Geo.mat("black", Color("55534f")), Geo.at(0, -0.01, 0)))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 32
	world.add_child(cam)
	var c := Career.new()
	c.car_id = a[1]
	c.add_car(a[1], true)
	var v := CarView.new()
	world.add_child(v)
	v.setup(a[1], c.car()["parts"])
	v.mount_engine(c.build())
	var k := 0
	for p in [Vector3(4.6, 1.7, 6.2), Vector3(7.6, 0.9, 0), Vector3(-4.6, 2.0, -6.2), Vector3(3.0, 3.4, 5.0)]:
		if k == 3: v.open_hood(true, false)
		cam.look_at_from_position(p, Vector3(0, 0.6, 0))
		for f in 3: await process_frame
		root.get_texture().get_image().save_png("%s/auto_%s_%d.png" % [a[0], a[1], k])
		k += 1
	quit()
