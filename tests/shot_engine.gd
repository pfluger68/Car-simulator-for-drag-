extends SceneTree
## Imágenes de control del motor: xvfb-run godot --path . -s tests/shot_engine.gd -- carpeta
func _init() -> void: run.call_deferred()
func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1200, 800)
	var world := Node3D.new()
	root.add_child(world)
	Studio.light(world)
	var cam := Camera3D.new()
	cam.fov = 30
	world.add_child(cam)
	for car in [OS.get_cmdline_user_args()[1]]:
		var c := Career.new()
		c.money = 999999
		c.car_id = car
		c.add_car(car, true)
		c.machine("bore")
		c.machine("crank")
		var stock := {"main_bearings": "mb_std", "rod_bearings": "rb_std", "rings": "rings_std", "pistons": "pist_std", "oil_filter": "oil_mineral", "head_gasket": "hg_std", "spark_plugs": "sp_std"}
		c.build().items["block"]["age"] = float(OS.get_cmdline_user_args()[2])
		for it in c.inventory: it["age"] = float(OS.get_cmdline_user_args()[2])
		var v := EngineView.new()
		world.add_child(v)
		var stops := {"rod_cap_1": 1, "valvetrain_0": 1, "cam_cap_0_1": 1}
		var k := 0
		while c.build().next_step()["kind"] != "done":
			var s := c.build().next_step()
			c.do_step(stock)
			if not v.is_inside_tree(): world.add_child(v)
			if (s["kind"] == "place" and stops.has(s["slot"])) or c.build().next_step()["kind"] == "done":
				v.setup(c.build())
				var under: bool = s["slot"] == "rod_cap_1"
				v.rotation.z = PI if under else 0.0
				for ang in ([0.7] if c.build().next_step()["kind"] != "done" else [0.7, 3.9]):
					cam.position = Vector3(sin(ang), 0.62, cos(ang)) * 1.30 + Vector3(0, 0.12 if not under else -0.05, 0)
					cam.look_at(Vector3(0, 0.12 if not under else -0.05, 0))
					for f in 3: await process_frame
					root.get_texture().get_image().save_png("%s/%s_%d_%d.png" % [out, car, k, int(ang * 10)])
				k += 1
		v.queue_free()
	quit()
