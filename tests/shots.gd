extends "res://tests/play.gd"
## Una foto por escena, adelantando la simulación a mano (sirve sin placa de video).
## godot --path . -s tests/shots.gd -- carpeta taller|banco|auto|quemada|carrera|planilla
func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	Career.path = "user://prueba_foto_%s.json" % a[1]
	root.size = Vector2i(1280, 720)
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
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
		c.car()["parts"]["tires"] = "ti_slick"
	c.machine("bore")
	c.machine("crank")
	finish_engine(c, "valvetrain_0" if a[1] == "taller" else "", RACE if v8 else STOCK)
	c.money = 2350
	c.beaten = 3
	match a[1]:
		"taller", "banco", "auto", "picadas":
			main.show_garage({"taller": "Motor", "banco": "Banco", "auto": "Auto", "picadas": "Picadas"}[a[1]])
			var g: Garage = main.screen
			g.set_process(false)
			if a[1] == "banco":
				g.last_curve = VehicleSim.synth_curve(230, 4800)
				g.dyno = {"curve": EngineModel.curve(c.build()), "max": 7500.0}
				g.refresh()
			for i in 40: g._process(0.1)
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
