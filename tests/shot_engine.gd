extends SceneTree
## Imágenes de control del motor: xvfb-run godot --path . -s tests/shot_engine.gd -- carpeta
func _init() -> void: run.call_deferred()
func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(900, 600)
	var world := Node3D.new()
	root.add_child(world)
	Studio.light(world)
	var cam := Camera3D.new()
	cam.fov = 35
	world.add_child(cam)
	for car in [OS.get_cmdline_user_args()[1]]:
		var c := Career.new()
		c.money = 999999
		c.car_id = car
		c.add_car(car, true)
		c.machine("bore")
		c.machine("crank")
		var stock := {"main_bearings": "mb_std", "rod_bearings": "rb_std", "rings": "rings_std", "pistons": "pist_std", "oil_filter": "oil_mineral", "head_gasket": "hg_std", "spark_plugs": "sp_std"}
		var v := EngineView.new()
		world.add_child(v)
		var stops := {"rod_cap_1": 1, "oil_pump": 1, "head_gasket_0": 1, "intake": 1, "oil_filter": 1}
		var k := 0
		while c.build().next_step()["kind"] != "done":
			var s := c.build().next_step()
			c.do_step(stock)
			if not v.is_inside_tree(): world.add_child(v)
			if (s["kind"] == "place" and stops.has(s["slot"])) or c.build().next_step()["kind"] == "done":
				v.setup(c.build())
				var under: bool = s["slot"] in ["rod_cap_1", "oil_pump"]
				v.rotation.z = PI if under else 0.0
				for ang in ([0.6] if not k == 4 else [0.6, 3.9]):
					cam.position = Vector3(sin(ang), 0.55, cos(ang)) * 1.35 + Vector3(0, 0.12 if not under else -0.05, 0)
					cam.look_at(Vector3(0, 0.12 if not under else -0.05, 0))
					for f in 3: await process_frame
					root.get_texture().get_image().save_png("%s/%s_%d_%d.png" % [out, car, k, int(ang * 10)])
				k += 1
		v.queue_free()
	quit()
