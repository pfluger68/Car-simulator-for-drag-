extends "res://tests/play.gd"
## Una foto por escena, adelantando la simulación a mano (sirve sin placa de video).
## godot --path . -s tests/shots.gd -- carpeta taller|banco|auto|quemada|carrera|planilla|mundo_<lugar>
func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	Career.path = "user://prueba_foto_%s.json" % a[1]
	root.size = Vector2i(1280, 720)
	if OS.has_environment("CALIDAD"):
		Gfx._loaded = true
		Gfx.level = int(OS.get_environment("CALIDAD"))
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	main.loading.off = true # la foto es del lugar, no de la carga
	main.screen.queue_free()
	main.screen = null
	var v8: bool = a[1] in ["banco", "auto", "carrera", "quemada"]
	main.career = Career.fresh()
	var c: Career = main.career
	c.money = 90000
	if v8:
		c.add_car("carancho", true)
		c.car_id = "carancho"
		c.inventory = c.inventory.filter(func(i): return not RACE.has(i["type"]) or i["engine"] != "quebracho_v8")
		for q in ["rl", "rr"]: c.state().parts["wheel_" + q]["id"] = "ti_slick"
	c.machine("bore")
	c.machine("crank")
	finish_engine(c, "valvetrain_0" if a[1] == "taller" else "", RACE if v8 else STOCK)
	c.money = 2350
	c.beaten = 3
	match a[1]:
		"taller", "banco", "auto", "picadas", "encargos":
			main.show_garage({"taller": "Motor", "banco": "Banco", "auto": "Autos", "picadas": "Picadas", "encargos": "Encargos"}[a[1]])
			var g: Garage = main.screen
			g.set_process(false)
			if a[1] == "encargos":
				for j in Jobs.offers(c).slice(1, 3): Jobs.take(j, c)
				g.refresh()
			if a[1] == "banco":
				g.last_curve = VehicleSim.synth_curve(230, 4800)
				g.dyno = {"curve": EngineModel.curve(c.build()), "max": 7500.0}
				g.refresh()
			for i in 40: g._process(0.1)
		var id when id.begins_with("mundo_"):
			await _world_shot(c, id.trim_prefix("mundo_"))
		_:
			main.show_race(5 if v8 else 0)
			var r: RaceScreen = main.screen
			r.set_physics_process(false)
			r.set_process(false)
			var goal: float = {"quemada": -1.0, "carrera": 3.2, "planilla": 99.0}[a[1]]
			key(KEY_W, true)
			key(KEY_B, true)
			Input.flush_buffered_events()
			var n := 0
			while not r.over and n < 6000:
				n += 1
				r._physics_process(1.0 / 120)
				if n % 4 == 0: r._process(1.0 / 30)
				if n == 500:
					if goal < 0.0: break
					key(KEY_B, false)
					key(KEY_SPACE, true)
					Input.flush_buffered_events()
					r._start()
				if r.race.since_green() > 0.1 and Input.is_physical_key_pressed(KEY_SPACE):
					key(KEY_SPACE, false)
					Input.flush_buffered_events()
				if r.race.since_green() > 0.4 and r.car.rpm() > r.hud.shift_rpm and r.car.slip < 0.4 and r.car.shift_timer <= 0.0: r.car.shift(1)
				if r.race.since_green() > goal: break
			if goal < 0.0: for p in r.views[0].smoke: p.preprocess = 2.0
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, a[1]])
	quit()

func _world_shot(c: Career, what: String) -> void:
	var night := what.begins_with("noche_")
	what = what.trim_prefix("noche_")
	var walk := what.begins_with("pie_")
	what = what.trim_prefix("pie_")
	var m := WorldMap.get_map()
	var pts: PackedVector2Array = m.roads.filter(func(r): return r["kind"] == "ruta")[1]["pts"]
	var at := pts[90]
	var yaw := atan2(pts[92].x - pts[90].x, pts[92].y - pts[90].y)
	var town: Dictionary = WorldMap.TOWNS[1]
	if what == "pueblo":
		at = town["pos"] + Vector2(0, WorldMap.BLOCK * 0.5)
		yaw = PI / 2
		c.world["day"] = 0.3
	elif what == "vereda":
		at = town["pos"] + Vector2(-WorldMap.BLOCK * 0.5 + 40.0, WorldMap.BLOCK * 0.5 - 8.0)
		yaw = PI * 0.62
		c.world["day"] = 0.2
	elif not m.poi(what).is_empty():
		var q := m.poi(what)
		var spots := m.car_spots(q)
		at = WorldMap.to_world(q, Vector2(4, q["r"] * 0.35))
		yaw = q["rot"] + PI
		if not spots.is_empty(): yaw = atan2(spots[0][0].x - at.x, spots[0][0].y - at.y)
	c.world.merge({"x": at.x, "z": at.y, "yaw": yaw}, true)
	if night: c.world["day"] = 0.86
	c.world["known"] = m.pois.map(func(q): return q["id"])
	main.show_world()
	var w: WorldScreen = main.screen
	w.set_physics_process(false)
	w.set_process(false)
	if what == "mapa": w._toggle_map()
	for i in 200:
		w.world.update(w.car.pos, 1.0)
		OS.delay_msec(5)
	w._scan()
	while not w.to_build.is_empty(): w._mount_find(w.to_build.pop_front())
	if what == "vereda": # parado en la esquina del centro, mirando la calle
		w.cam_mode = 0
	if walk:
		w._toggle_foot()
		w.feet["pos"] += Vector2(sin(yaw), cos(yaw)) * 3.0
		w.feet["v"] = 2.0
		w.feet["step"] = 0.4
	for i in 40:
		w._step_traffic(0.05)
		w._process(0.05)
	if what in ["desarmadero_1", "estancia_0", "clasicos"]: # cámara al ras y ficha del primer auto
		w.target = w.finds[what][0]
		w.car.pos = w.target["f"]["pos"] + Vector2(sin(w.target["f"]["rot"]), cos(w.target["f"]["rot"])) * 5.6
		w.car.yaw = w.target["f"]["rot"] + PI * 0.8
		w.orbit = Vector2(-0.9, -0.1)
		w.orbit_idle = -99.0
		for i in 60: w._process(0.05)
		w._scan()
		w.open_find(w.target)
		w.orbit = Vector2.ZERO
		for i in 60: w._process(0.05)
	if what == "vereda": # acerca la cámara a un vehículo
		var r: CarBake = null
		for i in w.rides: if w.traffic.cars[i]["model"] == "colectivo" or r == null: r = w.rides[i]
		print("vehículos ", w.rides.size(), " personas ", w.crowd.multimesh.visible_instance_count)
		w.beam.visible = false # así se ve sólo la luz del tránsito
		w.cam.position = r.position + r.basis * Vector3(9.0, 5.5, 12.0)
		w.cam.look_at(r.position + r.basis * Vector3(0, 0.8, 5.0))
		w.toast.visible = false
		return
	w.toast_t = 0.0
	w._process(0.01)
