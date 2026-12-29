extends SceneTree
## godot --headless --path . -s tests/run_tests.gd -- [parte]
## Partes independientes: armado, tero, nandu, carancho, rivales, roturas. Sin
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
	for part in (args if args.size() else PackedStringArray(["armado", "tero", "nandu", "carancho", "rivales", "roturas"])):
		match part:
			"armado": test_assembly()
			"rivales": test_rivals()
			"roturas": test_bad_build()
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
