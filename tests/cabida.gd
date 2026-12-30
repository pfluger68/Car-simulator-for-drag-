extends SceneTree
## Cada auto con su motor de serie: entra bajo el capot y no asoma por la trompa.
## godot --headless --path . -s tests/cabida.gd
func _init() -> void: _run.call_deferred()
func _run() -> void:
	Career.path = "user://prueba_cabida.json"
	var bad := 0
	var T := load("res://tests/run_tests.gd")
	var done := {}
	for id in Catalog.cars():
		var e: String = Catalog.car(id)["engine"]
		if not done.has(e):
			var c := Career.new(); c.money = 9999999; c.car_id = id; c.add_car(id, true)
			for j in ["bore","crank","head"]: c.machine(j)
			while c.build().next_step()["kind"] != "done": c.do_step(T.STOCK)
			done[e] = c.build()
		var v := CarView.new(); root.add_child(v)
		v.setup(id, {}, Color.WHITE, 1.0); v.mount_engine(done[e])
		var z0: float = v.engine_view.position.z + v._eng.position.z; var z1: float = v.engine_view.position.z + v._eng.end.z
		var nose: float = v.L / 2 - 0.23 if not v.mid() else INF
		var tail: float = v.L / 2 - 0.1
		var top: float = v.ey() + v._eng.end.y - minf(v.hood_y(z0), v.hood_y(z1))
		if z1 > nose + 0.005 or (v.mid() and z0 < -tail):
			bad += 1
			print("FALLA %s %s hood %.3f L %.2f pasa %.2f necesita %.3f" % [id, e, v.body["hood"], v.L, z1 - nose if not v.mid() else -tail - z0, v.body["hood"] + (z1 - nose) / v.L])
		if top > 0.002:
			bad += 1
			print("FALLA alto %s %s %.3f" % [id, e, top])
		v.free()
	print("%d autos, %d fallas" % [Catalog.cars().size(), bad])
	quit(1 if bad else 0)
