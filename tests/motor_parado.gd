extends "res://tests/practice.gd"
## El motor que se para vuelve con un toque de W, y el que se rompe lo dice y no traba la carrera.
## godot --headless --path . -s tests/motor_parado.gd -- sola|linea|torneo
func run() -> void:
	var part: String = OS.get_cmdline_user_args()[0]
	Career.path = "user://prueba_motor_%s.json" % part
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	main.show_menu()
	await frames(2)
	await press("Prueba libre")
	if part == "sola": ok(await press("Probar una picada"), "picada sola")
	else: await press("Practicar en línea")
	await open(part)
	var r: RaceScreen = main.screen
	ok(r.online.is_empty() == (part == "sola") and r.online.has("tour") == (part == "torneo"), "es la carrera que corresponde")
	# Acelerar mientras se espera no rompe nada
	key(KEY_W, true)
	await create_timer(14.0).timeout
	key(KEY_W, false)
	ok(not r.car.broken and not r.over, "14 s de W antes del semáforo no rompen el motor: salud %.2f" % main.career.build().health.values().min())
	if r.car.broken: print("CARTEL ", r.help.text)
	await create_timer(0.3).timeout
	await stall(r, "antes del semáforo")
	await tap(KEY_ENTER)
	ok(await wait(func(): return r.race.since_green() > 0.3, 15), "larga")
	r.mode = 1
	key(KEY_W, true)
	await create_timer(1.0).timeout
	key(KEY_W, false)
	await create_timer(0.2).timeout
	await stall(r, "en plena carrera")
	key(KEY_W, true)
	ok(await wait(func(): return r.over, 45), "termina")
	key(KEY_W, false)
	ok(r.race.lanes[0]["done"], "y llega a la meta después de pararse: %s" % [r.race.lanes[0]["times"]])
	if part == "sola": return end()
	var old := r.get_instance_id()
	# Si igual se rompe antes de largar, lo dice y la carrera sigue sin él
	if part == "torneo": await press("Listo para la próxima")
	else:
		await press("Volver al taller")
		await open(part)
	ok(await wait(func(): return main.screen is RaceScreen and main.screen.get_instance_id() != old, 8), "otra carrera")
	r = main.screen
	await create_timer(0.5).timeout
	main.career.build().health["rods"] = 0.0
	ok(await wait(func(): return r.car.broken, 2), "se rompe en la largada")
	var said := [""]
	ok(await wait(func():
		if r.help.visible: said[0] = r.help.text
		return r.over, 60), "no queda trabada")
	if part == "torneo": ok("Se rompió el motor" in said[0] and not "Tocá W" in said[0], "el cartel lo dice: " + said[0])
	end()

func end() -> void:
	print("%d fallas" % fails)
	quit(1 if fails else 0)

func open(part: String) -> void:
	if part == "linea": main.net.challenge(102, 0)
	if part == "torneo": await press("Armar torneo")
	ok(await wait(func(): return main.screen is RaceScreen, 8), "se abre la pista")
	await create_timer(0.5).timeout

## Para el motor y lo vuelve a arrancar con un toque corto de W.
func stall(r: RaceScreen, when: String) -> void:
	r.car.stalled = true
	r.car.engine_w = 0.0
	r.car.throttle = 0.0
	await frames(2)
	ok(when != "antes del semáforo" or "Tocá W" in r.help.text, "avisa que se paró " + when)
	key(KEY_W, true)
	await physics_frame
	key(KEY_W, false)
	await create_timer(0.5).timeout
	ok(not r.car.stalled and r.car.rpm() > 600.0, "con un toque de W arranca %s: %d rpm" % [when, r.car.rpm()])
