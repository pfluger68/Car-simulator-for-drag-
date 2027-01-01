extends "res://tests/play.gd"
## Una copia del juego en un torneo. tests/tour.sh lanza cuatro.
## -- carpeta rol(host|b|c|d) puerto modo
## corto: 5 lugares con un piloto de la computadora, 3 carreras; Caro se desconecta en la segunda.
## entero: 4 lugares y 8 carreras, sin cortes.
func run() -> void:
	var a := OS.get_cmdline_user_args()
	var role: String = a[1]
	var port := int(a[2])
	var full: bool = a[3] == "entero"
	Career.path = "user://prueba_torneo_%s_%d.json" % [role, port]
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	main.career = Career.fresh()
	var c: Career = main.career
	c.player_name = {"host": "Ana", "b": "Beto", "c": "Caro", "d": "Dani"}[role]
	c.money = 90000
	for m in ["bore", "crank", "head"]: c.machine(m)
	finish_engine(c)
	main.show_garage("En línea")
	await frames(2)
	var net: Net = main.net
	var t: Tour = net.tour
	if role == "host": net.host(c.profile(), port)
	else: net.join("127.0.0.1:%d" % port, c.profile())
	ok(await wait(func(): return net.players.size() == 4, 15), "los cuatro en la sala")
	await create_timer(1.0).timeout
	var seats := 4 if full else 5
	if role == "b":
		# Pedidos malformados: no tienen que hacer nada
		t._ask.rpc_id(1, "nuevo", [99, "x"])
		t._ask.rpc_id(1, 7, {})
		t._ask.rpc_id(1, "largar", [])
		t._sync.rpc_id(1, {"on": true})
	if role == "host":
		await create_timer(0.5).timeout
		ok(t.s.is_empty(), "los pedidos raros no hacen nada")
		t.ask("nuevo", [seats, 8])
		if not full: t.s["total"] = 3
	else:
		ok(await wait(func(): return t.signing(), 8), "aparece la inscripción")
		await create_timer({"b": 0.2, "c": 0.5, "d": 0.8}[role]).timeout
		ok(await press("Anotarme"), "se anota")
	if role == "host" and not full:
		ok(await wait(func(): return t.s["ids"].size() == 4, 8), "se anotaron todos")
		ok(await press("Largar ahora"), "larga con un lugar libre")
	ok(await wait(func(): return t.on(), 8) and t.s["ids"].size() == seats, "empieza el torneo")
	ok(t.humans().size() == 4, "cuatro personas y %d de la computadora" % (seats - 4))
	var total: int = t.s["total"]
	for n in total:
		ok(await wait(func(): return main.screen is RaceScreen and not main.screen.over, 60), "carrera %d" % (n + 1))
		var r: RaceScreen = main.screen
		ok(r.online["tour"]["n"] == n + 1 and r.order.size() == seats and r.foes.size() == seats - 1 and not r.watching, "corren %d a la vez" % r.order.size())
		var px := r.xs.duplicate()
		px.sort()
		ok(range(1, seats).all(func(i): return px[i] - px[i - 1] > 4.0), "cada uno en su carril: %s" % [px])
		if n == 0 and role == "b":
			net.challenge(1, 0)
		await create_timer(0.4).timeout
		await tap(KEY_ENTER)
		ok(await wait(func(): return r.race.phase >= DragRace.TREE, 12), "semáforo")
		r.mode = 1
		var wait_go: float = {"host": 0.15, "b": 0.5, "c": 0.9, "d": 1.3}[role]
		if n == 1 and role == "d": wait_go = -0.7 # larga antes: falta
		if n == 1 and role == "b": # Beto rota los puestos
			wait_go = 0.05
		await wait(func(): return r.race.since_green() > wait_go, 8)
		key(KEY_W, true)
		if n == 1 and role == "c" and not full:
			await create_timer(3.0).timeout
			net.leave()
			print("%d fallas" % fails)
			quit(1 if fails else 0)
			return
		var last := r.foes.map(func(_f): return 0.0)
		var far := last.duplicate()
		var jump := 0.0
		var end := net.local() + 60.0
		while not r.over and net.local() < end:
			await physics_frame
			for i in r.foes.size():
				jump = maxf(jump, last[i] - r.foes[i].x)
				last[i] = r.foes[i].x
				far[i] = maxf(far[i], last[i])
		key(KEY_W, false)
		ok(r.over and jump < 1.0, "terminan. Salto %.2f m, distancias %s" % [jump, far.map(func(q): return int(q))])
		var pts: Dictionary = r.verdict["pts"]
		var ord: Array = r.verdict["order"]
		var me: int = net.me()
		if n == 1 and role == "d": ok(r.race.lanes[0]["foul"] and pts[me] == 0 and ord.find(me) >= seats - (1 if full else 2), "la falta va al fondo y no suma")
		elif n != 1: ok(pts.values().reduce(func(x, y): return x + y) == 9, "se reparten 5, 3 y 1: %s" % [ord.map(func(i): return pts[i])])
		ok(t.s["n"] == n + 1, "cuenta la carrera")
		print("TABLA %d %s" % [n + 1, t.table().map(func(i): return [t.name_of(i), t.s["pts"][i], t.s["wins"][i]])])
		if n == 0 and role == "host":
			await press("Volver al taller")
			ok(main.screen is Garage and find_button("Desafiar") == null, "en el descanso no hay desafíos")
		if n < total - 1:
			await create_timer(0.5).timeout
			if role == "b" and n == 1 and not full: ok(t.humans().size() == 3 and t.s["ids"].size() == 5, "ocupan el lugar de Caro")
			ok(await press("Listo para la próxima"), "listo")
	ok(t.s["done"] and not t.on(), "termina el torneo")
	ok(await wait(func(): return net.players.keys().all(func(i): return not Bots.is_bot(i)), 5), "se van los pilotos prestados")
	ok(c.stats["net_races"] == total and c.money > 0, "cuenta %d carreras" % total)
	await press("Volver al taller")
	ok(main.screen is Garage and (role != "host" or find_button("Armar torneo") != null or t.s["done"]), "vuelven")
	await create_timer(2.0).timeout
	print("%d fallas" % fails)
	quit(1 if fails else 0)

func wait(f: Callable, secs: float) -> bool:
	var end: float = main.net.local() + secs
	while main.net.local() < end:
		if f.call(): return true
		await process_frame
	return f.call()
