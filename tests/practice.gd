extends "res://tests/play.gd"
## Sala de práctica en tiempo real, con los pilotos de la computadora.
## godot --headless --path . -s tests/practice.gd
func run() -> void:
	Career.path = "user://prueba_practica.json"
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	main.show_menu()
	await frames(2)
	await press("Prueba libre")
	ok(await press("Practicar en línea") and main.screen is Garage, "entra a la sala")
	var net: Net = main.net
	ok(net.active() and net.players.size() == 4 and net.port_status == "", "tres pilotos, sin abrir puertos")
	net.say("hola")
	net.challenge(102, 1000)
	ok(net.race.is_empty(), "con el auto prestado no se apuesta")
	net.challenge(102, 0)
	ok(await wait(func(): return main.screen is RaceScreen, 6), "Vale acepta y se abre la pista")
	var r: RaceScreen = main.screen
	await create_timer(0.5).timeout
	await tap(KEY_ENTER)
	ok(await wait(func(): return r.race.phase >= DragRace.TREE, 8), "arranca el semáforo")
	await wait(func(): return r.race.since_green() > 0.2, 8)
	r.mode = 1 # la automática, que no necesita E
	key(KEY_W, true)
	var far := 0.0
	var back := 0.0
	var last := 0.0
	var t1 := net.local() + 40.0
	while not r.over and net.local() < t1:
		await physics_frame
		back = maxf(back, last - r.foe.x)
		last = r.foe.x
		far = maxf(far, last)
	key(KEY_W, false)
	ok(r.over and far > 330.0 and back < 1.0, "corre de verdad: %.0f m, salto %.2f" % [far, back])
	ok(r.race.lanes[1]["times"].size() == 5 or r.race.lanes[1]["foul"], "llega la planilla del rival: %s" % [r.race.lanes[1]])
	ok(main.career.stats["net_races"] == 1, "cuenta la carrera")
	print("GANA ", net.name_of(r.verdict["winner"]), "  ", r.race.lanes[0]["times"], r.race.lanes[1]["times"])
	ok(await press("Volver al taller"), "vuelve")
	ok(await wait(func(): return net.chat_log.size() >= 4, 5), "charlan: %s" % [net.chat_log])
	# Desafío de ellos
	net.bots._next = 0.1
	ok(await wait(func(): return net._prompt != null, 4), "también desafían")
	net.answer(net.bots._waiting, false)
	ok(net._prompt == null and net.race.is_empty(), "se puede rechazar")
	# En el mapa
	await press("Salir a la ruta")
	var w: WorldScreen = main.screen
	ok(await wait(func(): return w.others.size() == 3 and w.others.values().all(func(o): return o["view"] != null), 8), "andan por el mapa")
	var id: int = w.others.keys()[0]
	var p0: Vector2 = w.others[id]["pos"]
	await create_timer(5.0).timeout
	ok(w.others[id]["pos"].distance_to(p0) > 12.0, "se mueven: %.0f m" % w.others[id]["pos"].distance_to(p0))
	w.car.pos = w.others[id]["pos"] + Vector2(4, 4)
	w.car.v = 0.0
	await create_timer(0.3).timeout
	w._scan()
	ok(w.target.has("rival"), "al acercarse se puede desafiar: " + w.prompt.text)
	await tap(KEY_F)
	ok(await press("Sin apuesta"), "lo desafía desde la calle")
	ok(await wait(func(): return main.screen is RaceScreen, 6), "y van a la pista")
	await tap(KEY_ESCAPE)
	await frames(3)
	ok(main.screen is Garage and net.race.is_empty(), "salir antes de largar suspende la picada")
	# Torneo contra la computadora
	ok(await press("6") and await press("10") and await press("Armar torneo"), "arma un torneo de 6")
	ok(net.tour.on() and net.tour.s["ids"].size() == 6 and net.tour.s["total"] == 10 and net.players.size() == 6, "se suman pilotos hasta completar")
	ok(await wait(func(): return main.screen is RaceScreen, 6), "larga solo")
	r = main.screen
	await create_timer(0.4).timeout
	await tap(KEY_ENTER)
	ok(await wait(func(): return r.race.since_green() > 0.2, 12), "semáforo para seis")
	r.mode = 1
	key(KEY_W, true)
	ok(await wait(func(): return r.over, 45), "termina la carrera")
	key(KEY_W, false)
	ok(net.tour.s["n"] == 1 and net.tour.s["pts"].values().reduce(func(x, y): return x + y) == 9, "reparte puntos: %s" % [net.tour.s["pts"]])
	var bt: EngineBuild = main.career.build()
	var had := bt.installed.duplicate()
	var top: String = had.keys().filter(func(q): return bt.dependents(q).is_empty())[0]
	bt.installed.erase(top) # desarma el motor en el descanso
	await press("Listo para la próxima")
	ok(await wait(func(): return main.screen is RaceScreen and main.screen != r, 6), "con uno solo larga enseguida")
	await frames(10)
	ok(main.screen.watching and net._reports.has(1), "con el motor desarmado mira la carrera")
	bt.installed = had
	await tap(KEY_ESCAPE)
	await frames(3)
	ok(main.screen is Garage and await press("Dejar el torneo") and await press("Tocá otra vez"), "se puede dejar")
	ok(net.tour.s.is_empty() and net.race.is_empty(), "y se suspende")
	await frames(3)
	ok(net.players.size() == 4, "quedan los tres de siempre")
	main.show_menu()
	await frames(2)
	ok(not net.active() and net.bots == null, "al salir se cierra la sala")
	print("%d fallas" % fails)
	quit(1 if fails else 0)

func wait(f: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while Time.get_ticks_msec() < end:
		if f.call(): return true
		await process_frame
	return false
