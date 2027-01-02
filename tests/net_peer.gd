extends "res://tests/play.gd"
## Una copia del juego dentro de una sala. tests/net.sh lanza varias.
## -- carpeta rol(host|b|c) puerto [atraso]
func run() -> void:
	var a := OS.get_cmdline_user_args()
	var role: String = a[1]
	var port := int(a[2])
	Career.path = "user://prueba_red_%s_%d.json" % [role, port]
	for f in DirAccess.get_files_at(Wall.dir()): DirAccess.remove_absolute(Wall.dir() + f) # muro de la corrida anterior
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	main.career = Career.fresh()
	var c: Career = main.career
	c.player_name = {"host": "Ana", "b": "Beto\n<b>", "c": "beto<b>"}[role]
	c.money = 90000
	c.machine("bore")
	c.machine("crank")
	c.machine("head")
	finish_engine(c)
	c.money = 5000
	c.stats["goals"] = Goals.LIST.map(func(q): return q[0]) # ni los logros
	c.stats["did"].append("picada") # el premio del primer paso no entra en estas cuentas
	main.show_garage("En línea")
	await frames(2)
	var net: Net = main.net
	var mark := a[0] + "/b_adentro"
	if role == "c": ok(await wait(func(): return FileAccess.file_exists(mark), 30), "espera a que entre el segundo") # si no, el orden depende de la carga de la PC
	if role == "host": ok(net.host(c.profile(), port) == "", "crea la sala")
	else: ok(net.join("127.0.0.1:%d" % port, c.profile()) == "", "se conecta")
	if role == "b":
		ok(await wait(func(): return net.players.size() >= 2, 15), "entra segundo")
		FileAccess.open(mark, FileAccess.WRITE).close()
	ok(await wait(func(): return net.players.size() == 3, 30), "ven a los tres jugadores")
	var ids := {}
	for id in net.players: ids[net.players[id]["name"]] = id
	ok(ids.has("Beto<b>"), "el nombre llega limpio")
	ok(ids.has("beto<b> 2"), "al segundo con el mismo nombre se le agrega un número")
	if role == "c":
		var other := c.profile()
		other["name"] = "Ana"
		net._where.rpc_id(1, other)
	await create_timer(1.2).timeout
	ok(net.players.has(ids["beto<b> 2"]) and net.name_of(ids["beto<b> 2"]) == "beto<b> 2", "adentro de la sala no se cambia de nombre")
	# Muro: cada uno publica y los otros lo ven
	var im := Image.create(1280, 720, false, Image.FORMAT_RGB8)
	im.fill(Color("355c7d"))
	var mine := Wall.publish(c, "Auto de " + role, "", Wall.pack_photo(im))
	net.share_post(mine)
	ok(await wait(func(): return Wall.posts.filter(func(p): return not p.has("compu")).size() == 3, 8), "llegan las tres publicaciones")
	for p in Wall.posts: if not p.get("mine", false) and not p.has("compu"):
		Wall.like(p["id"], c.profile_name())
		net.react(p["id"], "like")
	ok(await wait(func(): return Wall.find(mine["id"])["likes"].size() == 2, 8), "y los me gusta: %s" % [Wall.find(mine["id"])["likes"]])
	ok(Wall.photo(Wall.posts[0]["id"]) != null and Season.friends(c).size() == 3, "con foto, y los amigos en la tabla")
	if role == "c":
		net._wall_up.rpc_id(1, {"id": 4}, "basura")
		net._wall_up.rpc_id(1, "x", PackedByteArray([1, 2]))
		net._react_up.rpc_id(1, "../x", 5, [], "z")
		net.say("hola a todos")
		# Mensajes malformados: no tienen que romper nada
		net._report.rpc_id(1, {"times": ["x", INF], "done": true})
		net._challenge.rpc_id(1, "nadie", 9999999)
		net._challenge.rpc_id(1, ids["Ana"], 777)
		net._where.rpc_id(1, 42)
		net._where.rpc_id(1, c.profile())
		net._state.rpc(PackedFloat32Array([NAN, 1]))
		net._roam.rpc(PackedFloat32Array([0, 1, INF, 0, 0, 0, 0, 0, 0, 0]))
		net._roam.rpc("basura")
		net._verdict.rpc({"winner": net.me()})
	if role == "host": net.challenge(ids["Beto<b>"], 200)
	if role == "b":
		ok(await wait(func(): return net._prompt != null, 8), "llega el desafío")
		ok(await press_in("Aceptar", net), "acepta")
	ok(await wait(func(): return main.screen is RaceScreen, 10), "se abre la pista")
	var r: RaceScreen = main.screen
	ok(r.watching == (role == "c"), "rol correcto en la pista")
	if role != "c":
		await create_timer(0.6 if role == "host" else 1.4).timeout
		key(KEY_ENTER, true)
		key(KEY_ENTER, false)
	ok(await wait(func(): return r.race.phase >= DragRace.TREE, 12), "se enciende el semáforo")
	print("HORA %s %.3f" % [role, r.race.tree_t - net.now()])
	if role != "c":
		key(KEY_SPACE, true)
		key(KEY_W, true)
	var foe_max := 0.0
	var jump := 0.0
	var last := 0.0
	var t_end := net.local() + 45.0
	while not r.over and net.local() < t_end:
		await physics_frame
		if role != "c":
			if r.race.since_green() > (0.15 if role == "host" else 0.9): key(KEY_SPACE, false)
			if r.race.since_green() > 1.4 and r.car.rpm() > r.hud.shift_rpm and r.car.gear < 4 and r.car.slip < 0.4 and r.car.shift_timer <= 0.0:
				key(KEY_E, true)
				key(KEY_E, false)
		jump = maxf(jump, last - r.foe.x)
		last = r.foe.x
		foe_max = maxf(foe_max, r.foe.x)
	ok(r.over, "terminó la picada")
	ok(foe_max > 380.0, "se vio correr al otro auto: %.0f m" % foe_max)
	ok(jump < 1.0, "sin saltos hacia atrás: %.2f m" % jump)
	print("GANADOR %s %s" % [role, net.name_of(r.verdict.get("winner", 0))])
	print("PLATA %s %d" % [role, c.money])
	ok(c.money == {"host": 5200, "b": 4800, "c": 5000}[role], "la apuesta se liquida")
	ok(net.chat_log.any(func(m): return m == "beto<b> 2: hola a todos"), "llega la charla")
	await create_timer(0.5).timeout
	main.show_garage("En línea")
	await create_timer(1.0).timeout
	# Los tres salen al mapa y se ven
	main.show_world()
	var w: WorldScreen = main.screen
	key(KEY_W, true)
	ok(await wait(func(): return w.others.size() == 2 and w.others.values().all(func(o): return o["view"] != null and o["view"].position.length() > 100.0), 12), "se ven los tres en el mapa")
	await create_timer(3.0).timeout
	key(KEY_W, false)
	ok(w.others.values().all(func(o): return absf(o["view"].position.y - w.map.height(o["pos"])) < 1.0), "apoyados en el suelo")
	if role == "b":
		w.car.v = 0.0 # sólo deja bajar con el auto parado
		w.car.wheel_w = 0.0
		key(KEY_G, true)
		await frames(3)
	if role != "b": ok(await wait(func(): return w.others.get(ids["Beto<b>"], {}).has("walk"), 8), "se ve a Beto a pie")
	else:
		ok(w.on_foot, "Beto se baja")
		await create_timer(4.0).timeout
	await create_timer(1.5).timeout
	main.show_garage("En línea")
	await create_timer(1.5).timeout
	# Segunda vuelta: Beto se desconecta en plena carrera
	if role == "host": net.challenge(ids["Beto<b>"], 1000)
	if role == "b":
		await wait(func(): return net._prompt != null, 8)
		await press_in("Aceptar", net)
	ok(await wait(func(): return main.screen is RaceScreen, 10), "segunda picada")
	r = main.screen
	if role != "c":
		await create_timer(0.3).timeout
		key(KEY_ENTER, true)
		key(KEY_ENTER, false)
	await wait(func(): return r.race.phase >= DragRace.TREE, 12)
	if role == "b":
		await create_timer(2.0).timeout
		net.leave()
	else:
		ok(await wait(func(): return r.over, 20), "la desconexión cierra la picada")
		ok(c.money == (6200 if role == "host" else 5000), "gana el que se quedó: %d" % c.money)
		ok(net.players.size() == 2, "sale de la lista")
		if role == "host":
			await create_timer(1.0).timeout
			main.show_menu()
		else: ok(await wait(func(): return not net.active(), 10), "avisa que se cerró la sala")
	print("%d fallas" % fails)
	quit(1 if fails else 0)

func wait(f: Callable, secs: float) -> bool:
	var t: float = main.net.local() + secs
	while main.net.local() < t:
		if f.call(): return true
		await process_frame
	return f.call()

func press_in(txt: String, from: Node) -> bool:
	var b := find_button(txt, from)
	if b == null: return false
	b.pressed.emit()
	await frames(2)
	return true
