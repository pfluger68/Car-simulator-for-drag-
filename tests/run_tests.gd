extends SceneTree
## godot --headless --path . -s tests/run_tests.gd -- [parte]
## Partes independientes: armado, tero, nandu, carancho, rivales, roturas, mapa, manejo, transito, encargos. Sin
## argumento corre todas; tests/run.sh las lanza en paralelo.

var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FALLA: ", what)

func near(v: float, lo: float, hi: float, what: String) -> void:
	ok(v >= lo and v <= hi, "%s = %.3f, esperado %.3f..%.3f" % [what, v, lo, hi])

const STOCK := {"main_bearings": "mb_std", "rod_bearings": "rb_std", "rings": "rings_std", "pistons": "pist_std", "oil_filter": "oil_mineral", "head_gasket": "hg_std", "spark_plugs": "sp_std"}
const RACE := {"main_bearings": "mb_race", "crank": "crank_forged", "main_caps": "caps_steel", "cam": "cam_238", "rod_bearings": "rb_race", "rings": "rings_moly", "pistons": "pist_forged", "timing_set": "ts_double", "oil_pump": "op_high", "oil_pan": "pan_deep", "oil_filter": "oil_synth", "head_gasket": "hg_mls", "head": "head_ported", "valvetrain": "vt_race", "intake": "in_single", "carb": "carb_4", "header": "ex_tubular", "spark_plugs": "sp_cold", "distributor": "di_elec", "clutch": "cl_race"}

func assembled(car: String, race: bool) -> Career:
	var c := Career.new()
	c.money = 999999
	c.car_id = car
	c.add_car(car, true)
	if race:
		c.inventory = c.inventory.filter(func(i): return not RACE.has(i["type"]))
	ok(c.machine("bore") == "", "rectificar cilindros")
	if not race: ok(c.machine("crank") == "", "rectificar cigüeñal")
	if not race: ok(c.machine("head") == "", "cepillar tapa")
	var n := 0
	while c.build().next_step()["kind"] != "done" and n < 900:
		var e := c.do_step(RACE if race else STOCK)
		if e != "":
			ok(false, "%s: %s" % [car, e])
			break
		n += 1
	ok(c.build().complete(), car + " completo")
	ok(c.build().can_start(), car + " arranca: " + str(c.build().diagnose()))
	return c

func run_quarter(spec: Dictionary, shift_rpm: float, skill := 0.95) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var car := VehicleSim.new(spec)
	car.tire_temp = 0.6
	var ai := DriverAI.new(car, skill, shift_rpm, rng)
	var race := DragRace.new([car])
	race.start_tree(rng)
	var peak_g := 0.0
	while race.phase != DragRace.FINISHED:
		ai.update(1.0 / 120, race.since_green())
		car.advance(1.0 / 120)
		race.update(1.0 / 120)
		peak_g = maxf(peak_g, car.accel / 9.81)
		if is_nan(car.v): break
	return {"et": race.lanes[0]["times"][-1] if race.lanes[0]["done"] else 99.0, "kmh": race.lanes[0]["speed"], "t18": race.lanes[0]["times"][0] if race.lanes[0]["times"].size() else 99.0, "g": peak_g, "foul": race.lanes[0]["foul"]}

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for part in (args if args.size() else PackedStringArray(["armado", "tero", "nandu", "carancho", "rivales", "roturas", "mapa", "manejo", "transito", "encargos"])):
		match part:
			"armado": test_assembly()
			"rivales": test_rivals()
			"roturas": test_bad_build()
			"mapa": test_world()
			"manejo": test_driving()
			"transito": test_traffic()
			"encargos": test_jobs()
			_: test_power(part)
	print("%d comprobaciones, %d fallas" % [checks, fails])
	quit(1 if fails or checks == 0 else 0)

func test_assembly() -> void:
	print("== armado ==")
	var b := EngineBuild.new("chingolo_l4")
	ok(b.install("crank", EngineBuild.new_item("crank_cast", "chingolo_l4")) != "", "cigüeñal sin cojinetes se rechaza")
	b.install("main_bearings", EngineBuild.new_item("mb_std", "chingolo_l4", 0.25))
	b.install("crank", EngineBuild.new_item("crank_cast", "chingolo_l4"))
	ok(b.main_clearance() < 0.0, "cojinete de submedida en cigüeñal estándar traba")
	ok(b.remove("main_bearings")["error"] != "", "no se saca lo que está tapado")
	var full := assembled("tero", false)
	var eb := full.build()
	near(eb.compression(), 7.8, 9.6, "compresión de serie")
	near(eb.piston_clearance(), 0.02, 0.09, "luz de pistón tras rectificar")
	near(eb.clamp_quality("head_0"), 0.99, 1.0, "apriete de tapa perfecto")
	var loose := EngineBuild.from_dict(JSON.parse_string(JSON.stringify(eb.to_dict())))
	near(EngineModel.summary(loose)["hp"], EngineModel.summary(eb)["hp"] - 0.01, EngineModel.summary(eb)["hp"] + 0.01, "guardar y cargar")
	ok(loose.next_step()["kind"] == "done", "armado terminado antes de arrancar")
	loose.heat_cycle()
	ok(loose.needs_retorque("head_0") and loose.next_step()["kind"] == "bolt", "la junta común pide reapriete")
	while loose.next_step()["kind"] == "bolt": loose.tighten("head_0", loose.next_step()["bolt"], loose.next_step()["nm"])
	loose.heat_cycle()
	ok(loose.next_step()["kind"] == "done" and loose.clamp_quality("head_0") > 0.99, "el reapriete se hace una sola vez")
	loose.items["head_gasket"]["id"] = "hg_mls"
	loose.installed["head_0"].erase("settled")
	loose.heat_cycle()
	ok(not loose.needs_retorque("head_0"), "la multilámina no se reaprieta")
	var cr := loose.compression()
	loose.items["head_gasket"]["id"] = "hg_over"
	ok(loose.compression() < cr - 0.5, "la junta gruesa baja la compresión")
	loose.items["head_gasket"]["id"] = "hg_std"
	loose.installed["main_cap_0"]["bolts"].fill(95.0 * 0.92)
	ok(loose.clamp_quality("main_cap_0") == 1.0, "8 % menos de torque está en tolerancia")
	loose.installed["main_cap_0"]["bolts"].fill(95.0)
	loose.items["head"]["warp"] = 0.12
	ok(EngineModel.summary(loose)["hp"] < EngineModel.summary(eb)["hp"] - 1.0, "tapa alabeada pierde potencia")
	ok(loose.diagnose().any(func(d): return "alabeada" in d["text"]), "el diagnóstico avisa del alabeo")
	loose.items["head"].erase("warp")
	ok(loose.head_warp() == 0.0, "las partidas viejas siguen abriendo")
	loose.installed["head_0"]["bolts"].fill(20.0)
	ok(EngineModel.summary(loose)["hp"] < EngineModel.summary(eb)["hp"] * 0.85, "tapa floja pierde potencia")
	loose = EngineBuild.from_dict(JSON.parse_string(JSON.stringify(eb.to_dict())))
	loose.installed["head_0"]["bolts"].fill(0.0)
	ok(loose.tighten("head_0", 0, 40.0) != "", "apretar primero una punta avisa")
	loose.adjust["lash"] = 0.0
	ok(not loose.can_start(), "sin luz de válvulas no arranca")
	var take := full.take_off("head_0")
	ok(take != "", "no sale la tapa con el tren de válvulas puesto")
	for t in ["valve_cover_0", "valvetrain_0", "carb", "intake", "header_0", "spark_plugs_0", "head_0", "head_gasket_0"]:
		ok(full.take_off(t) == "", "desarmar " + t)
	var hg: Dictionary = full.inventory.filter(func(i): return i["type"] == "head_gasket")[0]
	ok(full.place("head_gasket_0", hg) != "", "la junta usada no se reutiliza")

func test_power(car: String) -> void:
	print("== potencia %s ==" % car)
	var lim := {"tero": [80, 112, 145, 215], "nandu": [115, 165, 240, 340], "carancho": [180, 255, 390, 540]}
	var ets := {"tero": [16.0, 19.0], "nandu": [15.8, 18.6], "carancho": [14.4, 17.0]}
	var stock_et := 0.0
	for race in [false, true]:
		var c := assembled(car, race)
		var s := EngineModel.summary(c.build())
		print("%s %s: %.0f cv a %d, %.0f Nm a %d, RC %.1f, seguro %d, avance %d chicler %d" % [car, "picada" if race else "serie", s["hp"], s["hp_rpm"], s["tq"], s["tq_rpm"], s["cr"], s["safe_rpm"], c.build().adjust["advance"], c.build().adjust["jet"]])
		near(s["hp"], lim[car][2 if race else 0], lim[car][3 if race else 1], car + " potencia")
		ok(s["safe_rpm"] > s["hp_rpm"], car + " la potencia máxima está en zona segura")
		if race:
			c.car()["parts"] = {"gearbox": "gb_4c", "diff": "df_411", "tires": "ti_slick", "suspension": "su_drag"}
		var r := run_quarter(c.vehicle_spec(), minf(s["safe_rpm"], s["hp_rpm"] * 1.06))
		print("   402 m: %.2f s a %.0f km/h, 18 m %.2f, %.2f g" % [r["et"], r["kmh"], r["t18"], r["g"]])
		ok(not r["foul"], car + " sin falsa largada")
		if not race:
			stock_et = r["et"]
			near(r["et"], ets[car][0], ets[car][1], car + " tiempo de serie")
		else: ok(r["et"] < stock_et - 2.5, car + " preparado baja 2,5 s")
		# 10 pasadas no rompen un motor bien armado
		for k in 1500: EngineModel.apply_damage(c.build(), EngineModel.damage_rates(c.build(), s["hp_rpm"], 1.0, 0.6), 0.1)
		for h in c.build().health: near(c.build().health[h], 0.7, 1.0, "%s salud %s" % [car, h])

func test_early_start() -> void:
	## Salir antes de que se encienda la primera amarilla también es falsa largada.
	var car := VehicleSim.new(Career.rival_spec(Catalog.rivals()[0]))
	var race := DragRace.new([car])
	var rng := RandomNumberGenerator.new()
	race.start_tree(rng)
	car.shift(1)
	car.throttle = 1.0
	while race.tree_t < 0.0 or not race.lanes[0]["started"]:
		car.advance(0.01)
		race.update(0.01)
	ok(race.lanes[0]["foul"], "falsa largada antes del semáforo")
	var left: float = race.lanes[0]["left"]
	for i in 100:
		car.advance(0.01)
		race.update(0.01)
	ok(race.lanes[0]["left"] == left, "el reloj arranca una sola vez")

func test_rivals() -> void:
	test_early_start()
	print("== rivales ==")
	var prev := 99.0
	for r in Catalog.rivals():
		var q := run_quarter(Career.rival_spec(r), r["rpm"] * 1.04, r["skill"])
		print("%-20s %.2f s a %.0f km/h" % [r["name"], q["et"], q["kmh"]])
		ok(q["et"] < prev, r["name"] + " es más rápido que el anterior")
		prev = q["et"]

func test_bad_build() -> void:
	print("== daño por mal armado ==")
	var bad := assembled("tero", false).build()
	for i in 4: bad.installed["rod_cap_%d" % i]["bolts"].fill(10.0)
	for k in 150: EngineModel.apply_damage(bad, EngineModel.damage_rates(bad, 5000, 1.0), 0.1)
	ok(bad.health["rods"] <= 0.0, "bielas flojas rompen el motor en una pasada")

func test_world() -> void:
	print("== mapa ==")
	var t := Time.get_ticks_msec()
	var m := WorldMap.get_map()
	print("generado en %d ms: %d calles y rutas, %d lugares, %d edificios" % [Time.get_ticks_msec() - t, m.roads.size(), m.pois.size(), m.solids.size()])
	var kinds := {}
	for q in m.pois: kinds[q["kind"]] = kinds.get(q["kind"], 0) + 1
	print(kinds)
	for k in WorldMap.KINDS: ok(kinds.get(k, 0) >= 1, "hay al menos un lugar: " + k)
	ok(m.pois.size() >= 18, "hay bastante para explorar")
	# Las rutas unen los pueblos y nada las tapa
	var km := 0.0
	for r in m.roads:
		var pts: PackedVector2Array = r["pts"]
		for i in pts.size() - 1:
			if r["kind"] == "ruta": km += pts[i].distance_to(pts[i + 1]) / 1000.0
			if r["kind"] == "tierra" and i > pts.size() - 4: continue
			var hit: bool = m.push_out(pts[i], 1.0, [])["hit"]
			if hit:
				ok(false, "algo tapa %s en %s" % [r["kind"], pts[i]])
				break
		if r["kind"] == "ruta":
			var worst := 0.0
			for i in pts.size() - 1: worst = maxf(worst, absf(m.height(pts[i + 1]) - m.height(pts[i])) / pts[i].distance_to(pts[i + 1]))
			ok(worst < 0.08, "pendiente de ruta razonable: %.3f" % worst)
	print("%.1f km de ruta" % km)
	near(km, 10, 30, "kilómetros de ruta")
	for q in m.pois:
		var flat := absf(m.height(q["pos"]) - m.height(q["pos"] + Vector2(q["r"] * 0.7, 0)))
		ok(flat < 2.5, q["name"] + " está en terreno parejo: %.2f" % flat)
		for s in m.car_spots(q): ok(not m.push_out(s[0], 1.2, [])["hit"], "%s: auto a la vista en %s" % [q["name"], s[0]])
	for id in Catalog.cars():
		var cv := CarView.new()
		cv.c = Catalog.car(id)
		cv.body = cv.c["body"]
		cv.L = cv.body["length"]
		var fu: float = cv.body["front_axle"] / cv.L
		for u in [fu, fu + cv.c["wheelbase"] / cv.L]:
			var room: float = cv.top_y(u) - (2.0 * cv.c["wheel_r"] + 0.038) - 0.012
			ok(room > 0.0, "%s: la rueda entra bajo la chapa (%.3f)" % [id, room])
		cv.free()
	print("== autos encontrados ==")
	var count := {}
	var c := Career.fresh()
	c.money = 99999999
	var bought := 0
	for turn in 30:
		c.world["day"] = turn * Finds.ROTATION + 0.1
		for q in m.pois:
			var list := Finds.at(q, c)
			for f in list:
				count[f["class"]] = count.get(f["class"], 0) + 1
				ok(f["price"] > 0, "precio positivo")
				if bought < 40 and turn % 3 == 0:
					bought += 1
					var before := c.cars.size()
					ok(Finds.buy(f, c) == "", "se compra")
					ok(c.cars.size() == before + 1, "queda en el taller")
					ok(Finds.buy(f, c) != "", "no se compra dos veces")
					var b: EngineBuild = c.cars[c.cars.keys()[-1]]["engine"]
					ok(b.can_start() == (f["engine"] == "andando"), "%s motor %s: %s" % [f["model"], f["engine"], b.diagnose().map(func(d): return d["text"])])
	print(count)
	ok(count["comun"] > count["clasico"] and count["clasico"] > count["coleccion"] * 0.8 and count["coleccion"] > count["alta"], "los mejores son más raros")
	var saved: Variant = JSON.parse_string(JSON.stringify(c.world))
	ok(saved["bought"].size() == bought, "lo comprado se guarda")
	# Restaurar y vender: da ganancia, pero comprar y vender sin tocar nada no
	var bad := 0
	var good := 0
	for i in 200:
		var f := Finds.make("granja", "x:%d" % i)
		if f.is_empty(): continue
		var k := Career.fresh()
		k.money = 100000
		k.car_id = k.add_found(f)
		var paid: int = f["price"] + 120
		if k.sell_price(k.car_id) > paid: bad += 1
		var rc := k.restore_cost()
		k.restore_body()
		if k.sell_price(k.car_id) > paid + rc: good += 1
	print("reventa directa con ganancia %d, restaurado con ganancia %d de 200" % [bad, good])
	ok(good > bad * 2, "conviene restaurar")
	for car in ["huemul", "picaflor", "calandria", "bagual"]:
		var k := Career.fresh()
		k.money = 999999
		k.car_id = k.add_car(car, true)
		k.machine("bore")
		k.machine("crank")
		k.machine("head")
		var n := 0
		while k.build().next_step()["kind"] != "done" and n < 900:
			var e := k.do_step(STOCK)
			if e != "":
				ok(false, car + ": " + e)
				break
			n += 1
		var s := EngineModel.summary(k.build())
		print("%s: %.0f cv a %d, %.1f L, compresión %.1f" % [car, s["hp"], s["hp_rpm"], s["liters"], s["cr"]])
		var want: Array = {"huemul": [200, 340], "picaflor": [55, 80], "calandria": [105, 150], "bagual": [220, 300]}[car]
		near(s["hp"], want[0], want[1], "potencia de serie de " + car)
		ok(EngineModel.knock(k.build()) < 0.5, "de serie casi no detona")

func drive(sim: RoadSim, secs: float) -> void:
	for i in int(secs * 60): sim.advance(1.0 / 60)

func test_driving() -> void:
	print("== manejo ==")
	var m := WorldMap.get_map()
	var spec := VehicleSim.spec_for("churrinche", {"gearbox": "gb_4", "diff": "df_373", "tires": "ti_street", "suspension": "su_std"}, VehicleSim.synth_curve(140, 4600), 0.24, 1.6, 5200)
	var mk := func(p: Vector2, yaw: float) -> RoadSim:
		var s := RoadSim.new(spec)
		s.map = m
		s.pos = p
		s.yaw = yaw
		s.gear = 1
		return s
	var pts: PackedVector2Array = m.roads.filter(func(r): return r["kind"] == "ruta")[0]["pts"]
	var dir := pts[60] - pts[58]
	var a: RoadSim = mk.call(pts[58], atan2(dir.x, dir.y))
	drive(a, 2.0)
	ok(absf(a.v) < 0.8, "sin acelerar no sale andando: %.2f m/s" % a.v)
	# Sigue la ruta solo durante 60 s
	a.throttle = 0.8
	var idx := 58
	var off := 0.0
	var top := 0.0
	for i in 60 * 60:
		while idx < pts.size() - 3 and a.pos.distance_to(pts[idx]) < 14.0 + a.v * 0.5: idx += 1
		var to := pts[idx] - a.pos
		a.steer = clampf(angle_difference(a.yaw, atan2(to.x, to.y)) * 4.0, -1, 1)
		a.throttle = 0.8 if a.v < 28.0 else 0.0
		a.advance(1.0 / 60)
		off = maxf(off, m.road_distance(a.pos))
		top = maxf(top, a.v)
		if idx >= pts.size() - 12: break
	print("ruta: %.0f m recorridos, máxima %.0f km/h, desvío %.1f m, marcha %d" % [a.x, top * 3.6, off, a.gear])
	ok(a.x > 1100.0 and off < 4.5, "se puede seguir la ruta")
	ok(a.gear >= 3, "la caja automática sube cambios")
	a.brake = 1.0
	a.throttle = 0.0
	var x0 := a.x
	var v0 := a.v
	drive(a, 8.0)
	ok(a.v == 0.0, "frena y queda quieto")
	near((a.x - x0) / (v0 * v0 / (2 * 9.81 * 0.9)), 0.8, 1.8, "distancia de frenado")
	a.brake = 0.0
	a.gear = 0
	a.shift(-1)
	a.throttle = 0.5
	drive(a, 3.0)
	ok(a.v < -1.0, "marcha atrás: %.1f m/s" % a.v)
	# Viraje a fondo a 80 km/h: desliza, pero no se vuelve loco
	var b: RoadSim = mk.call(pts[58], atan2(dir.x, dir.y))
	b.v = 22.0
	b.wheel_w = 22.0 / spec["r"]
	b.gear = 3
	b.engine_w = b.wheel_w * b.ratio()
	b.steer = 1.0
	var lat := 0.0
	for i in 120:
		var v_old := b.forward() * b.v + b.left() * b.vy
		b.advance(1.0 / 60)
		lat = maxf(lat, ((b.forward() * b.v + b.left() * b.vy) - v_old).length() * 60.0)
	ok(is_finite(b.v) and absf(b.yaw_rate) < 3.0, "estable en curva: %.2f rad/s" % b.yaw_rate)
	print("curva a fondo: aceleración máxima %.1f m/s2, agarre %.2f" % [lat, spec["mu"]])
	ok(lat > 5.0 and lat < spec["mu"] * 9.81 * 1.15, "la aceleración no supera el agarre")
	# Contra una pared no la atraviesa
	var w: Dictionary = m.solids.filter(func(s): return s["kind"] == "edificio")[0]
	var c: RoadSim = mk.call(w["c"] + Vector2(0, -60), 0.0)
	c.v = 30.0
	c.throttle = 1.0
	var struck := 0.0
	for i in 360:
		c.advance(1.0 / 60)
		struck = maxf(struck, c.bump)
	ok(struck > 1.0, "choca: %.1f m/s" % struck)
	ok(not m.push_out(c.pos, 0.6, [])["hit"], "no queda adentro del edificio")
	var t := Time.get_ticks_usec()
	drive(a, 5.0)
	print("cuesta %.2f ms por cuadro" % ((Time.get_ticks_usec() - t) / 300.0 / 1000.0))

func test_traffic() -> void:
	print("== tránsito ==")
	var m := WorldMap.get_map()
	var a := Traffic.new(m)
	print("%d vehículos, %d circuitos" % [a.cars.size(), a.loops.size()])
	for l in a.loops:
		var bad := 0
		var d := 0.0
		while d < l.length:
			var p: Vector2 = l.point(d)
			if not m.nearest_road(p, 20.0)["on"] or m.push_out(p, 1.1, [])["hit"]: bad += 1
			d += 5.0
		ok(bad == 0, "el circuito de %.0f m va siempre por la calzada (%d)" % [l.length, bad])
	# Dos PC con la misma hora ven lo mismo
	var b := Traffic.new(m)
	var focus: Vector2 = WorldMap.TOWNS[1]["pos"]
	a.update(5000.0, 0.02, focus, [])
	b.update(5000.0, 0.02, focus, [])
	ok(a.cars[40]["pos"] == b.cars[40]["pos"], "mismo tránsito en todas las PC")
	# Diez minutos de centro: sin choques ni embotellamientos eternos
	var t := 5000.0
	var hits := 0
	var worst := 0.0
	var seen := {}
	var moved := 0.0
	var t0 := Time.get_ticks_usec()
	for i in 60 * 240:
		t += 1.0 / 60
		b.update(t, 1.0 / 60, focus, [])
		if i % 30: continue
		var near := b.cars.filter(func(c): return c["near"])
		for x in near.size():
			worst = maxf(worst, near[x]["stuck"])
			seen[near[x]["phase"]] = true
			for y in range(x + 1, near.size()):
				if near[x]["pos"].distance_to(near[y]["pos"]) < 1.7: hits += 1
	print("%d vehículos distintos, %d encimados, mayor espera %.1f s, %.2f ms por cuadro" % [seen.size(), hits, worst, (Time.get_ticks_usec() - t0) / 1000.0 / (60 * 240)])
	ok(hits <= 4, "casi nunca se enciman")
	ok(worst < 25.0, "nadie queda trabado")
	# Frena ante un auto parado en su carril y después sigue
	var l: Traffic.Loop = b.loops[0]
	var c: Dictionary = b.cars[0]
	t = 10000.0
	var spot := l.point(l.dist_at(t + c["phase"]) + 130.0)
	for i in 60 * 25:
		t += 1.0 / 60
		b.update(t, 1.0 / 60, c["pos"] if c["pos"] != Vector2.INF else spot, [[spot, 1.8]])
	var gap: float = c["pos"].distance_to(spot)
	ok(gap > 3.0 and gap < 14.0 and c["v"] < 0.3, "frena detrás de un auto parado: a %.1f m" % gap)
	for i in 60 * 10:
		t += 1.0 / 60
		b.update(t, 1.0 / 60, c["pos"], [])
	ok(c["pos"].distance_to(spot) > 40.0, "arranca cuando queda libre")
	print("== gente ==")
	var ppl := People.near(m, focus, 777.0, 140.0, 1.0)
	ok(ppl.size() > 25, "hay gente en el centro: %d" % ppl.size())
	var later := People.near(m, focus, 778.0, 140.0, 1.0)
	ok(People.near(m, focus, 777.0, 140.0, 0.1).size() < ppl.size() / 2, "de noche hay menos")
	var stuck := 0
	for k in 40:
		for p in People.near(m, focus, 777.0 + k * 7.3, 200.0, 1.0): if m.push_out(p["pos"], 0.15, [])["hit"]: stuck += 1
	ok(stuck == 0, "nadie camina por dentro de las paredes: %d" % stuck)
	for q in m.pois:
		var k := People.keeper(q)
		if not k.is_empty(): ok(not m.push_out(k["pos"], 0.3, [])["hit"], "encargado libre en " + q["name"])

func test_jobs() -> void:
	print("== encargos y repuestos ==")
	var c := Career.fresh()
	c.world["day"] = 0.0
	ok(is_equal_approx(c.hour(), 6.5) and c.darkness() < 0.35, "el día empieza de mañana")
	c.world["day"] = 0.36
	ok(absf(c.hour() - 13.25) < 0.1 and c.darkness() == 0.0, "mediodía claro")
	c.world["day"] = 3.86
	ok(c.darkness() == 1.0, "noche cerrada")
	c.sleep()
	ok(int(c.world["day"]) == 4 and c.darkness() < 0.3, "dormir pasa a la mañana siguiente")
	var kinds := {}
	for day in 40:
		for i in Jobs.PER_DAY:
			var j := Jobs.make(day, i)
			kinds[j["kind"]] = kinds.get(j["kind"], 0) + 1
			ok(j["pay"] > 0 and Jobs.text(j).length() > 10, "encargo válido")
			if j["kind"] == "flete": ok(j["from"] != j["to"], "va a otro lugar")
	print(kinds)
	c.world["day"] = 5.1
	for j in Jobs.offers(c).slice(0, 4): Jobs.take(j, c)
	ok(c.world["jobs"].size() == Jobs.LIMIT and Jobs.offers(c).size() == 2, "hasta tres a la vez")
	var fl: Dictionary = c.world["jobs"][0]
	ok(Jobs.at_place(fl["from"], c) == fl and not Jobs.deliver(fl, c), "primero hay que cargar")
	fl["loaded"] = true
	var m0 := c.money
	ok(Jobs.at_place(fl["to"], c) == fl and Jobs.deliver(fl, c) and c.money == m0 + fl["pay"], "cobra el flete")
	var rep: Dictionary = c.world["jobs"].filter(func(j): return j["kind"] == "repuesto")[0]
	c.inventory = c.inventory.filter(func(i): return i["id"] != rep["part"])
	ok(not Jobs.deliver(rep, c), "sin el repuesto no cobra")
	c.inventory.append(EngineBuild.new_item(rep["part"], rep["engine"], 0.0, 0.6))
	ok(not Jobs.deliver(rep, c), "muy gastado no lo acepta")
	c.inventory[-1]["wear"] = 0.1
	ok(Jobs.deliver(rep, c), "entrega el repuesto")
	c.world["jobs"] = [{"id": "j:5:4", "kind": "auto", "model": "tero", "hp": 0, "body": 0.9, "pay": 3000, "until": 9, "client": "x", "loaded": false}]
	ok(not Jobs.deliver(c.world["jobs"][0], c), "no vende el único auto ni uno desarmado")
	var f := Finds.make("clasicos", "z:1")
	f.merge({"model": "tero", "engine": "andando", "wear": 0.05, "tuned": false}, true)
	var key := c.add_found(f)
	ok(Jobs.match_car(c.world["jobs"][0], c) == key and Jobs.deliver(c.world["jobs"][0], c) and not c.cars.has(key), "entrega el auto pedido")
	c.world["jobs"] = [fl]
	c.world["day"] = 20.0
	ok(Jobs.expire(c) == 1 and c.world["jobs"].is_empty(), "los vencidos se van")
	var again: Variant = JSON.parse_string(JSON.stringify(Jobs.make(3, 2)))
	c.inventory.append(EngineBuild.new_item(again["part"], again["engine"]))
	ok(not Jobs.match_part(again, c).is_empty(), "un encargo guardado sigue valiendo")
	var found := 0
	var gain := 0
	var perf := 0
	for i in 1000:
		var r := Finds.rummage("r:1:%d" % i, "pila")
		if r.is_empty(): continue
		found += 1
		if c.resale(r["item"]) > r["price"]: gain += 1
		if r["item"]["id"] != Catalog.parts()[r["item"]["type"]][0]["id"]: perf += 1
	print("revolviendo 1000 pilas: %d piezas, %d mejores que las de serie, %d dan ganancia" % [found, perf, gain])
	ok(gain == 0, "revender lo encontrado no es negocio: %d" % gain)
	ok(found > 450 and found < 650, "a veces no hay nada")
	Finds.mark_searched("r:1:5", c)
	Finds.mark_searched("r:2:5", c)
	ok(c.world["searched"] == ["r:2:5"], "las pilas se renuevan")
