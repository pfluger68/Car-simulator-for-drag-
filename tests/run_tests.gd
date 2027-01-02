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
	Career.path = "user://prueba_logica.json"
	var args := OS.get_cmdline_user_args()
	for part in (args if args.size() else PackedStringArray(["armado", "tero", "nandu", "carancho", "rivales", "roturas", "motores", "mapa", "manejo", "transito", "encargos", "chapista", "inicio", "metas", "muro", "torneo"])):
		match part:
			"armado": test_assembly()
			"motores": test_engines()
			"rivales": test_rivals()
			"roturas": test_bad_build()
			"mapa": test_world()
			"manejo": test_driving()
			"transito": test_traffic()
			"encargos": test_jobs()
			"chapista": test_shop()
			"inicio": test_start()
			"metas": test_goals()
			"muro": test_wall()
			"torneo": test_tour()
			_: test_power(part)
	print("%d comprobaciones, %d fallas" % [checks, fails])
	quit(1 if fails or checks == 0 else 0)

func test_tour() -> void:
	var rep := func(reaction: float, et: float, foul := false, done := true) -> Dictionary:
		return {"reaction": reaction, "times": [2.0, 6.0, 9.0, 12.0, et] if done else [2.0], "speed": 150.0, "foul": foul, "out": false, "started": true, "done": done}
	var all := [rep.call(0.9, 14.0), rep.call(0.2, 14.5), rep.call(-0.1, 12.0, true), rep.call(0.1, 0.0, false, false), rep.call(0.3, 15.0), rep.call(0.3, 16.0)]
	var order := DragRace.rank(all)
	ok(order == [1, 0, 4, 5, 3, 2], "orden: cuenta reacción más tiempo, falta al final: %s" % [order])
	ok(range(6).map(func(k): return Tour.points(k, all[order[k]])) == [5, 3, 1, 0, 0, 0], "puntos 5, 3 y 1")
	ok(Tour.points(0, all[2]) == 0 and Tour.points(1, all[3]) == 0, "con falta o sin llegar no se suma")
	for a in all: for b in all:
		if a == b or not a["done"] and not b["done"]: continue
		ok(DragRace.rank([a, b])[0] == DragRace.decide(a, b), "de a dos vale la misma regla")
	var t := {"ids": [1, 2, 3, 4], "pts": {1: 8, 2: 9, 3: 8, 4: 8}, "wins": {1: 0, 2: 1, 3: 1, 4: 1}, "best": {1: 12.0, 2: 15.0, 3: 14.0, 4: 13.0}}
	ok(Tour.sorted(t) == [2, 4, 3, 1], "desempate por ganadas y después mejor tiempo")
	for n in [2, 4, 5, 6]:
		var xs := range(n).map(func(i): return Track.lane_x(i, n))
		ok(is_zero_approx(xs[0] + xs[-1]) and is_equal_approx(xs[0] - xs[1], Track.LANE * 2.0), "%d carriles: %s" % [n, xs])

func test_goals() -> void:
	print("== metas ==")
	Career.path = "user://prueba_metas.json"
	Season.clock = {"year": 2027, "month": 3, "day": 10, "hour": 12}
	var c := Career.fresh_running()
	var m0 := c.money
	Goals.check(c)
	# Copas: entran autos en todas, los premios suben y cada fecha es más rápida
	for q in Cups.LIST:
		ok(Goals.models().filter(func(m): return Cups.fits(q, m)).size() >= 6, q["name"] + ": hay autos para elegir")
		var et := 99.0
		var pay := 0
		for n in Cups.RACES:
			var f := Cups.foe(q["id"], n)
			ok(Cups.fits(q, f["car"]) and f["et"] < et and f["hp"] < 1100, "%s %d: rival válido y más rápido" % [q["id"], n])
			ok(n % Cups.DATES != 0 or Cups.prize(q["id"], n) > pay, "la categoría siguiente paga más")
			et = f["et"]
			if n % Cups.DATES == 0: pay = Cups.prize(q["id"], n)
	ok(Cups.block(c, Cups.cup("barrial")) == "", "el auto inicial corre la primera copa: " + Cups.block(c, Cups.cup("barrial")))
	ok(Cups.block(c, Cups.cup("coleccion")) != "", "la de colección pide avanzar")
	c.money = 0
	var gain := 0
	for n in 4: gain += Cups.win(c, "barrial", n)["gain"]
	ok(c.money == gain and Cups.trophies(c) == 1 and Cups.won(c, "barrial") == 4, "cuatro fechas son una copa")
	ok(Cups.win(c, "barrial", 0)["gain"] < Cups.prize("barrial", 0) and Cups.won(c, "barrial") == 4, "repetir paga menos y no suma fechas")
	ok(Season.state(c)["pts"] >= 125, "suma puntos: %d" % Season.state(c)["pts"])
	ok(Goals.check(c).any(func(t): return "Primera copa" in t) and Goals.check(c).is_empty(), "el logro se cobra una sola vez")
	# Álbum
	ok(Goals.lacks(c, c.car_id) != "" and not Goals.has(c, c.model()), "el auto gastado no entra al álbum")
	for p in c.state().panels: c.state().finish(p) if not p in CarBuild.ITEMS else c.state().renew(p)
	c.state().polish()
	Goals.check(c)
	ok(Goals.has(c, c.model()) and Goals.done(c, "primero"), "restaurado, entra: " + Goals.lacks(c, c.car_id))
	for m in Goals.models("coleccion"): c.stats["album"][m] = 1
	ok(Goals.check(c).any(func(t): return "Coleccionista" in t), "logro de los autos de colección")
	# Temporada
	c.stats["season"]["pts"] = 230
	var t := Season.table(c)
	ok(t.size() == 20 and Season.place(t) == 1, "arriba de todos a mitad de mes")
	for i in range(1, t.size()): ok(t[i - 1]["pts"] >= t[i]["pts"], "tabla ordenada")
	ok(Season.close(c).is_empty(), "dentro del mes no cierra")
	Season.clock = {"year": 2027, "month": 4, "day": 1, "hour": 0}
	m0 = c.money
	var end := Season.close(c)
	ok(end["pos"] == 1 and end["up"] and c.money == m0 + 3000 and Season.state(c)["div"] == 1 and Season.state(c)["pts"] == 0, "cierra, paga, sube y vuelve a cero: %s" % end)
	ok(Season.close(c).is_empty(), "no se cobra dos veces")
	Season.clock["month"] = 9
	Season.add(c, 3)
	end = Season.close(c)
	ok(not end["up"] and Season.state(c)["div"] == 1, "con pocos puntos se queda: nadie baja")
	Season.clock = {}
	# Guardar, cargar y partidas de la 0.7
	c.save()
	var d := Career.load_saved()
	ok(d.stats["album"].size() == c.stats["album"].size() and Cups.won(d, "barrial") == 4 and d.stats["goals"] == c.stats["goals"], "se guarda todo")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Career.path))
	for k in ["album", "goals", "cups", "season", "season_log", "friends", "jobs", "posts"]: raw["stats"].erase(k)
	raw["world"]["rep"] = 7
	for q in raw["cars"].values(): if q.has("state"): q["state"].erase("design")
	var f := FileAccess.open(Career.path, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	d = Career.load_saved()
	ok(d != null and d.stats["jobs"] == 7 and d.stats["album"].is_empty() and d.state().design.is_empty(), "abre una partida anterior y cuenta los clientes")
	Goals.check(d)
	ok(Goals.done(d, "cliente1"), "y paga lo que ya estaba hecho")
	# Vinilo y cambio de marchas
	ok(CarBuild.clean_design({"kind": 99, "col": "x", "num": 500}) == {"kind": CarBuild.DESIGNS.size() - 1, "col": "#e9e4d6", "num": 99} and CarBuild.clean_design("x").is_empty(), "diseño ajeno revisado")
	ok(VehicleSim.shift_quality(5000, 5000)[1] < VehicleSim.shift_quality(4600, 5000)[1] and VehicleSim.shift_quality(3900, 5000)[0] == "Temprano" and VehicleSim.shift_quality(5600, 5000)[0] == "Tarde", "el cambio justo entra más rápido")

func test_wall() -> void:
	print("== muro ==")
	Career.path = "user://prueba_muro_%d.json" % Time.get_ticks_usec()
	var c := Career.fresh_running()
	Profile.load_file()
	Profile.player = "Ana"
	var im := Image.create(1600, 900, false, Image.FORMAT_RGBA8)
	for y in 90: for x in 160: im.fill_rect(Rect2i(x * 10, y * 10, 10, 10), Color.from_hsv(randf(), randf(), randf()))
	var jpg := Wall.pack_photo(im)
	ok(Wall.photo_ok(jpg), "la foto entra en el tamaño permitido: %d bytes" % jpg.size())
	ok(not Wall.photo_ok(im.save_jpg_to_buffer()) and not Wall.photo_ok(PackedByteArray([0xFF, 0xD8])) and not Wall.photo_ok(im.save_png_to_buffer()), "otras medidas y formatos se rechazan")
	var p := Wall.publish(c, "  ", "Un texto", jpg)
	ok(p["title"] == c.car_name() and p["comments"].size() >= 2 and p["comments"].all(func(q): return q["compu"]), "publica y comentan los de la computadora")
	ok(Wall.photo(p["id"]) != null and Wall.mine().size() == 1, "queda guardada con su foto")
	ok(Wall.like(p["id"], "Beto") and not Wall.like(p["id"], "Beto") and p["likes"] == ["Beto"], "un me gusta por persona")
	ok(not Wall.comment(p["id"], "Beto", "Qué lindo\n").is_empty() and Wall.comment(p["id"], "Beto", "  ").is_empty(), "comentario limpio")
	# Lo que llega de afuera
	var from := {"name": "Beto", "country": "ar"}
	var o := {"id": "0123456789ab-1700000000", "author": "Falso", "title": "Hola\u0007", "text": "x".repeat(999), "model": "condor", "hp": INF, "et": -4, "date": 4e9, "likes": ["Caro", "Caro", 5], "comments": [{"who": "Caro", "text": "bien", "date": 5, "compu": true}, "x"], "mine": true}
	ok(Wall.receive(o, jpg, from), "llega una publicación")
	var r := Wall.find(o["id"])
	ok(r["author"] == "Beto" and r["title"] == "Hola" and r["text"].length() == Wall.TEXT and r["likes"] == ["Caro"] and r["comments"].size() == 1 and not r.has("mine") and r["date"] <= Wall.now(), "revisada de punta a punta")
	ok(not r["comments"][0].has("compu"), "nadie se hace pasar por la computadora")
	ok(not Wall.receive(o, jpg, {"name": "Otro", "country": ""}), "otro no la cambia")
	for bad in ["../../x-1700000000", "0123456789ab-17/0000000", "compu-1", "", 5]:
		var q := o.duplicate()
		q["id"] = bad
		ok(not Wall.receive(q, jpg, from), "código inválido rechazado: %s" % str(bad))
	var q := o.duplicate()
	q["id"] = Profile.uid() + "-1700000000"
	ok(not Wall.receive(q, jpg, from), "no se puede publicar en nombre propio desde afuera")
	q["id"] = "0123456789ab-1700000001"
	q["model"] = "../x"
	ok(not Wall.receive(q, jpg, from), "auto que no existe")
	Wall.remove(o["id"])
	ok(Wall.find(o["id"]).is_empty() and not Wall.receive(o, jpg, from), "lo quitado no vuelve")
	Wall._from = ""
	ok(Wall.find(p["id"])["comments"].size() == p["comments"].size() and Wall.find(p["id"])["mine"], "se vuelve a leer del disco")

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

## Todos los motores se arman de punta a punta, y las partidas viejas siguen andando.
func test_engines() -> void:
	print("== motores ==")
	var done := {}
	for id in Catalog.cars():
		var eng: String = Catalog.car(id)["engine"]
		if done.has(eng): continue
		done[eng] = true
		var c := assembled(id, false)
		var b := c.build()
		var s := EngineModel.summary(b)
		print("%s: %d cv a %d, %d Nm a %d, %d piezas" % [Catalog.engine(eng)["name"], s["hp"], s["hp_rpm"], s["tq"], s["tq_rpm"], b.slots().size()])
		near(s["hp"] / s["liters"], 32, 110, eng + " potencia por litro")
		near(s["hp_rpm"], 4000, s["safe_rpm"] + 300, eng + " régimen de potencia")
		if b.dohc():
			ok(b.remove("cam_0")["error"] != "", eng + ": la leva no sale con los puentes puestos")
			b.installed["cam_cap_0_0"]["bolts"].fill(4.0)
			ok(b.diagnose().any(func(d): return "puentes de levas" in d["text"]), eng + ": avisa de los puentes flojos")
			b.installed["cam_cap_0_0"]["bolts"].fill(b.slot("cam_cap_0_0")["spec"])
		if Catalog.engine(eng).get("turbo", false):
			ok(EngineModel.boost(b, 1200) < 0.05 and EngineModel.boost(b, 5000) > 0.5, eng + ": el turbo sopla recién arriba")
			b.installed.erase("turbo")
			ok(EngineModel.summary(b)["hp"] < s["hp"] * 0.8, eng + ": sin turbo pierde potencia")
			b.installed["turbo"] = {"bolts": [], "faults": 0, "stretched": 0}
		# Como se guardaba antes de la versión 0.6
		var d: Dictionary = JSON.parse_string(JSON.stringify(b.to_dict()))
		for k in ["alternator", "starter"]:
			d["installed"].erase(k)
			d["items"].erase(k)
		if b.dohc():
			for k in d["installed"].keys(): if k.begins_with("cam_"): d["installed"].erase(k)
			d["installed"]["cam"] = {"bolts": [], "faults": 0, "stretched": 0}
		var old := EngineBuild.from_dict(d)
		if not Catalog.engine(eng).get("turbo", false): ok(old.complete() and old.can_start(), eng + ": la partida vieja abre armada: " + str(old.diagnose()))
		ok(old.orphans.is_empty(), eng + ": no sobran piezas")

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
			c.car()["parts"].merge({"gearbox": "gb_4c", "diff": "df_411"}, true)
			for q in ["rl", "rr"]:
				c.state().parts["wheel_" + q].merge({"id": "ti_slick", "wear": 0.0}, true)
				c.state().parts["shock_" + q].merge({"id": "sh_drag", "wear": 0.0}, true)
			c.sync()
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
	near(km, 50, 90, "kilómetros de ruta")
	# Partidas de la 0.10: los lugares que ya estaban siguen en el mismo sitio
	var old := []
	for q in m.pois.slice(0, 67): old.append("%s %d %d" % [q["id"], roundi(q["pos"].x), roundi(q["pos"].y)])
	ok("|".join(old).md5_text() == "140554824205158f89ff08c710e1f97e", "los lugares viejos no se movieron: " + "|".join(old).md5_text())
	# Qué se ve en el mapa al empezar
	var start: Dictionary = Career.fresh().world
	var yard := m.first_yard()
	ok(m.poi(yard)["pos"].distance_to(m.poi("taller")["pos"]) < 2500.0, "el desarmadero marcado queda cerca")
	var shown := m.roads.filter(func(r): return m.on_map(r, start)).size()
	ok(m.roads.all(func(r): return m.on_map(r, start) or r.has("id") or r.has("town")) and shown < m.roads.size() / 2, "los caminos a los lugares no se ven: %d de %d" % [shown, m.roads.size()])
	var spur: Dictionary = m.roads.filter(func(r): return r.get("poi", "") == yard)[0]
	start["known"].append(yard)
	ok(m.on_map(spur, start), "al conocer un lugar se ve su camino")
	var ids_seen := {}
	for r in m.roads: if r.has("id"): ids_seen[r["id"]] = true
	ok(ids_seen.size() == m.roads.filter(func(r): return r.has("id")).size(), "cada huella tiene su identificador")
	for i in WorldMap.TOWNS.size(): ok(m.pois.any(func(q): return q["kind"] == "cochera" and m.in_town(q["pos"], 60.0) == i), "hay autos para buscar en " + WorldMap.TOWNS[i]["name"])
	for q in m.pois:
		var flat := absf(m.height(q["pos"]) - m.height(q["pos"] + Vector2(q["r"] * 0.7, 0)))
		ok(flat < 2.5, q["name"] + " está en terreno parejo: %.2f" % flat)
		for s in m.car_spots(q): ok(not m.push_out(s[0], 1.2, [])["hit"], "%s: auto a la vista en %s" % [q["name"], s[0]])
	for id in Catalog.cars():
		var cv := CarView.new()
		root.add_child(cv)
		cv.setup(id, {})
		for p in CarBuild.panel_names(id): ok(cv.panels.has(p), "%s tiene %s" % [id, p])
		ok(cv.wheels.size() == 4, id + " tiene cuatro ruedas")
		for w in cv.wheels:
			ok(absf(w.get_parent().position.y - cv.R) < 0.06, "%s: la rueda apoya en el piso" % id)
			var q: AABB = cv.panels["fender_l"].get_aabb().merge(cv.panels["quarter_l"].get_aabb())
			ok(absf(w.get_parent().position.x) < q.end.x + 0.02, "%s: la rueda no sobresale" % id)
		cv.free()
	var ids := {}
	for ty in Catalog.parts():
		for q in Catalog.parts()[ty]:
			ok(not ids.has(q["id"]), "código repetido: " + q["id"])
			ids[q["id"]] = ty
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
	var per := 0.0
	for k in count: per += count[k] / 30.0
	near(per, 80, 150, "autos en venta por tanda")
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
			var j := Jobs.make(day, i, day)
			for t in j["tasks"]: kinds[t["k"]] = kinds.get(t["k"], 0) + 1
			ok(j["pay"] > 20 and not j["tasks"].is_empty() and Jobs.text(j).length() > 10, "encargo válido")
	print(kinds)
	ok(kinds.size() == Jobs.LABOR.size(), "aparecen todos los tipos de trabajo")
	c.world["day"] = 5.1
	for j in Jobs.offers(c).slice(0, 4): Jobs.take(j, c)
	ok(c.world["jobs"].size() == Jobs.LIMIT and Jobs.offers(c).size() == 2 and c.cars.size() == 4, "hasta tres autos a la vez")
	ok(c.own_cars().size() == 1 and not c.sell_car(c.world["jobs"][0]["car"]), "no se vende el auto de un cliente")
	c.car_id = c.world["jobs"][0]["car"]
	ok(c.out_block() != "", "ni se sale a pasear con él")
	c.world["day"] = 20.0
	ok(Jobs.expire(c) == 3 and c.world["jobs"].is_empty() and c.cars.size() == 1 and not c.is_client(), "si se vence, el dueño se lo lleva")
	# Resolver de verdad encargos de muchos días
	var gain_all := 0
	var worst := 1e9
	for day in range(30, 50):
		c.world["day"] = float(day)
		for i in Jobs.PER_DAY:
			var j := Jobs.make(day, i, 20)
			c.money = 20000
			ok(Jobs.take(j, c), "toma")
			ok(not Jobs.pending(j, c).is_empty() and Jobs.deliver(j, c) == -1, "sin arreglar no se entrega: " + Jobs.text(j))
			ok(Jobs.penalty(j, c) == 0, "recién llegado no hay descuento")
			var st := Jobs.steps(j, c.cars[j["car"]])
			ok(st.size() >= j["tasks"].size() and st.any(func(s): return not s[1]), "recién llegado quedan casillas vacías: %s" % [st])
			var m0 := c.money
			solve(j, c)
			ok(Jobs.steps(j, c.cars[j["car"]]).all(func(s): return s[1]), "arreglado queda todo tildado")
			var left := Jobs.pending(j, c)
			ok(left.is_empty(), "queda listo: %s" % [left])
			ok(Jobs.penalty(j, c) == 0, "sin descuento por arreglarlo bien")
			ok(Jobs.deliver(j, c) == j["pay"], "cobra lo pactado")
			gain_all += c.money - m0
			worst = minf(worst, c.money - m0)
	print("100 encargos: ganancia media %d, la peor %d" % [gain_all / 100, int(worst)])
	near(gain_all / 100.0, 40, 700, "ganancia media por encargo")
	ok(worst > -30.0, "ningún encargo da pérdida haciéndolo a mano: %d" % int(worst))
	# Se tilda pieza por pieza, y se destilda si se afloja
	var p := Jobs.make(55, 0)
	c.world["day"] = 55.0
	p["tasks"] = [{"k": "slot", "slots": ["pads_fl", "pads_fr"], "hint": false}, {"k": "panel", "panels": ["hood", "door_l"]}, {"k": "fit", "type": "shock", "id": "sh_sport"}]
	Jobs.take(p, c)
	var ticks := func() -> Array: return Jobs.steps(p, c.cars[p["car"]]).map(func(s): return s[1])
	ok(ticks.call() == [false, false, false, false, false], "cinco casillas vacías")
	var pb := c.state(p["car"])
	CarShop.swap(pb, "pads_fl", CarBuild.item(CarBuild.DEFAULTS["pads"]))
	pb.finish("door_l")
	CarShop.swap(pb, "shock_fl", CarBuild.item("sh_sport"))
	ok(ticks.call() == [true, false, false, true, false], "sólo lo hecho queda tildado: %s" % [ticks.call()])
	ok(Jobs.steps(p, c.cars[p["car"]])[4][0].ends_with("Van 1 de 4."), "cuenta las ruedas hechas")
	pb.parts.erase("pads_fl")
	ok(not ticks.call()[0], "si se saca la pieza se destilda")
	Jobs.drop(p, c)
	# Robarle piezas al cliente se paga
	var k := Jobs.make(60, 0)
	c.world["day"] = 60.0
	Jobs.take(k, c)
	solve(k, c)
	c.state(k["car"]).parts["shock_fl"]["wear"] = 1.0
	c.state(k["car"]).parts["wheel_fl"]["wear"] = 1.0
	ok(Jobs.penalty(k, c) > 0, "piezas peores se descuentan: %d" % Jobs.penalty(k, c))
	c.save()
	var re := Career.load_saved()
	var kj: Dictionary = re.world["jobs"][0]
	ok(Jobs.pending(kj, re).is_empty() and Jobs.deliver(kj, re) >= 0, "un encargo guardado se puede entregar después")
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

## Hace todo lo que pide un encargo, comprando lo que falta.
func solve(j: Dictionary, c: Career) -> void:
	var cb := c.state(j["car"])
	var e: EngineBuild = c.cars[j["car"]]["engine"]
	var buy := func(id: String) -> void: c.money -= Catalog.price(id, e.engine_id)
	var fit := func(s: String, id: String, rim := "") -> void:
		var it := CarBuild.item(id)
		if CarBuild.type_of(s) == "wheel": it["rim"] = rim if rim != "" else cb.rim(CarBuild.corner_of(s))
		var old := CarShop.swap(cb, s, it)
		if not old.is_empty() and rim == "": c.money += c.resale(old)
	for t in j["tasks"]:
		match t["k"]:
			"slot": for s in t["slots"]:
				buy.call(CarBuild.DEFAULTS[CarBuild.type_of(s)])
				fit.call(s, CarBuild.DEFAULTS[CarBuild.type_of(s)])
			"fit":
				var type: String = {"tires": "wheel", "rims": "wheel"}.get(t["type"], t["type"])
				for s in CarBuild.slot_names().filter(func(q): return CarBuild.type_of(q) == type):
					buy.call(t["id"])
					if t["type"] == "rims": cb.parts[s]["rim"] = t["id"]
					else: fit.call(s, t["id"])
			"oil":
				buy.call(t["id"])
				c.money -= 36
				e.items["oil_filter"] = EngineBuild.new_item(t["id"], e.engine_id)
				cb.oil = {"level": 1.0, "life": 1.0, "plug": 30.0}
			"fluid":
				c.money -= 18
				cb.fluids[t["f"]] = 1.0
			"panel": for p in t["panels"]:
				c.money -= cb.work_cost(p)
				cb.finish(p)
			"color":
				cb.color = t["color"]
				for p in cb.panels: if p not in CarBuild.ITEMS:
					c.money -= cb.work_cost(p)
					cb.finish(p)
			"engine":
				var id: String = Catalog.parts()[t["type"]][0]["id"]
				buy.call(id)
				e.items[t["type"]] = EngineBuild.new_item(id, e.engine_id, e.items[t["type"]]["size"])
				if t["type"] == "head_gasket": c.money -= 40
	for t in j["tasks"]: if t["k"] == "align":
		c.money -= CarShop.ALIGN
		cb.align = 0.0
	c.sync(j["car"])

func test_shop() -> void:
	print("== mecánica y chapa ==")
	for car in ["tero", "carancho"]:
		var cb := CarBuild.generate(car, 3, 1.0, 0.0)
		ok(cb.problems().is_empty() and cb.body() > 0.99, car + " nuevo sale andando")
		var e0 := cb.effects()
		near(e0["brake_f"], 0.95, 1.05, "freno de serie")
		near(e0["grip"], 0.97, 1.03, "agarre de serie")
		near(e0["power"], 0.97, 1.03, "potencia de serie")
		ok(cb.remove("disc_fl")["error"] != "", "el disco no sale con la rueda puesta")
		# Desarma y arma una esquina entera, delantera y trasera
		for q in ["fl", "rr"]:
			var out := {}
			for n in 20:
				for s in CarBuild.BY_CORNER.map(func(t): return "%s_%s" % [t, q]):
					if cb.parts.has(s) and cb.holding(s).is_empty(): out[s] = cb.remove(s)["item"]
			ok(out.size() == CarBuild.BY_CORNER.size(), "se desarma la esquina %s: %d" % [q, out.size()])
			ok(not cb.problems().is_empty(), "así no puede salir")
			for n in 20:
				for s in out: if not cb.parts.has(s) and cb.missing(s).is_empty(): ok(cb.install(s, out[s]) == "", "pone " + s)
			ok(cb.problems().any(func(t): return t.begins_with("Sin apretar")), "avisa lo flojo")
			for s in out:
				var n := 0
				while cb.next_bolt(s) >= 0 and n < 9:
					cb.tighten(s, cb.next_bolt(s), CarBuild.spec(s)[1])
					n += 1
				ok(cb.is_tight(s), "aprieta " + s)
		ok(cb.problems().is_empty(), "queda para salir")
		ok(cb.fluids["brake"] < 0.5 and cb.effects()["brake_f"] < e0["brake_f"], "hay que purgar los frenos")
		ok(cb.align > 0.5, "y alinear")
		ok(cb.tighten("wheel_fl", 0, 200.0) != "" and not cb.is_tight("wheel_fl"), "pasarse de torque barre la rosca")
	# Mejores piezas, mejor auto. Gastadas, peor.
	var a := CarBuild.generate("carancho", 3, 1.0, 0.0)
	var b0 := a.effects()
	for q in CarBuild.CORNERS:
		CarShop.swap(a, "pads_" + q, CarBuild.item("bp_sport"))
		CarShop.swap(a, "disc_" + q, CarBuild.item("bd_sport"))
	ok(a.problems().is_empty() and a.effects()["brake_f"] > b0["brake_f"] * 1.1, "frenos deportivos frenan más")
	for q in CarBuild.CORNERS: a.parts["pads_" + q]["wear"] = 1.0
	ok(a.effects()["brake_f"] < b0["brake_f"] * 0.6, "sin pastillas casi no frena")
	a.parts["wheel_fl"]["wear"] = 1.0
	ok(a.effects()["grip"] < b0["grip"], "la goma lisa agarra menos")
	a.drive(100.0, 0.2, 0.1)
	ok(a.oil["life"] < 0.6 and a.dirt == 1.0 and a.wear("air_filter") > 0.3, "andar gasta el aceite, el filtro y ensucia")
	# Chapa: cada etapa en orden hasta terminar
	for sd in 30:
		var d := CarBuild.generate("carancho", sd, 0.3, 0.6)
		near(d.body(), 0.24, 0.36, "chapa pedida")
		for p in d.panels:
			var cost := d.work_cost(p)
			var paid := 0
			var n := 0
			while d.next_work(p) != "" and n < 12:
				ok(d.next_work(p) == "paint" or d.work(p, "paint") != "", "no deja pintar sobre óxido o masilla")
				paid += CarBuild.WORK[d.next_work(p)]
				d.work(p)
				n += 1
			if p in CarBuild.ITEMS: d.renew(p)
			else: ok(paid == cost, "el presupuesto coincide: %d y %d" % [paid, cost])
		d.polish()
		ok(d.body() > 0.99, "queda como nuevo: %.2f" % d.body())
	var h := CarBuild.generate("tero", 1, 1.0, 0.0)
	h.hit(14.0, Vector2(0.1, 1.0))
	ok(h.panels["bumper_f"]["dent"] > 0.3 and h.panels["bumper_r"]["dent"] == 0.0 and h.align > 0.3, "un golpe de frente abolla la trompa")
	h.hit(1.5, Vector2(0, -1))
	ok(h.panels["bumper_r"]["dent"] == 0.0, "un toque suave no")
	var back := CarBuild.from_dict(JSON.parse_string(JSON.stringify(h.to_dict())))
	ok(absf(back.body() - h.body()) < 0.001 and back.problems().is_empty() and back.effects()["grip"] == h.effects()["grip"], "se guarda y vuelve igual")
	# Partida vieja, sin el estado nuevo
	var c := Career.fresh()
	c.save()
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Career.path))
	for id in raw["cars"]: raw["cars"][id].erase("state")
	raw["world"]["jobs"] = [{"id": "j:5:4", "kind": "auto", "model": "tero", "hp": 0, "body": 0.9, "pay": 3000, "until": 9, "client": "x", "loaded": false}]
	var f := FileAccess.open(Career.path, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	var o := Career.load_saved()
	ok(o != null and o.state().parts.size() == CarBuild.slot_names().size() and o.world["jobs"].is_empty(), "abre partidas de la versión anterior")

## La partida nueva: poca plata, un auto que no anda, y se puede salir adelante sólo con encargos.
func _scratch() -> void:
	var c := Career.from_scratch()
	ok(c.money == 150 and c.own_cars().size() == 1 and not c.build().can_start(), "arranca con poco y un auto que no anda")
	var junk := 0
	for it in c.inventory: junk += c.resale(it)
	ok(junk < 80, "los repuestos viejos no son plata fácil: %d" % junk)
	ok(Jobs.offers(c).any(func(j): return Jobs.need(j) <= c.money), "el primer día hay un encargo que se puede pagar")
	# Cuatro días haciendo sólo lo que alcanza
	for day in 4:
		c.world["day"] = day + 0.3
		for j in Jobs.offers(c):
			if Jobs.need(j) + 20 > c.money: continue
			Jobs.take(j, c)
			solve(j, c)
			ok(c.money >= 0, "lo que dice que se gasta alcanza: " + Jobs.text(j))
			Jobs.deliver(j, c)
	print("cuatro días de encargos desde 150: %d" % c.money)
	ok(c.money > 1000, "con encargos se junta para un auto: %d" % c.money)
	# Sin un peso: un adelanto chico por día, que se descuenta o se devuelve
	c = Career.from_scratch()
	c.money = 0
	var small := Jobs.offers(c).filter(func(j): return Jobs.need(j) <= Jobs.ADVANCE_MAX)
	ok(small.size() >= 2 and Jobs.offers(c).all(func(j): return j in small or Jobs.advance(j, c) == 0), "sólo se adelanta en trabajos chicos")
	var j: Dictionary = small[0]
	Jobs.take(j, c)
	var adv := c.money
	ok(adv == Jobs.need(j) and Jobs.advance(small[1], c) == 0, "un adelanto por día")
	c.save()
	c = Career.load_saved()
	j = c.world["jobs"][0]
	ok(c.inventory.all(func(i): return i.get("junk", false)), "los repuestos viejos se guardan como viejos")
	solve(j, c)
	var m0 := c.money
	ok(m0 >= 0 and Jobs.deliver(j, c) == j["pay"] - adv and c.money == m0 + j["pay"] - adv, "el adelanto se descuenta al cobrar")
	c.world["day"] = 1.3
	c.money = 0
	j = Jobs.offers(c).filter(func(q): return Jobs.need(q) <= Jobs.ADVANCE_MAX)[0]
	Jobs.take(j, c)
	ok(c.money > 0, "al otro día adelantan de nuevo")
	Jobs.drop(j, c)
	ok(c.money == 0, "si no lo terminás, lo devolvés")

## Partida nueva, "te falta", prueba libre, perfil y ciudad.
func test_start() -> void:
	print("== inicio ==")
	Career.path = "user://prueba_inicio.json"
	var c := Career.fresh_running()
	ok(c.build().can_start(), "el primer auto anda")
	ok(EngineModel.summary(c.build())["hp"] > 40.0, "y tiene fuerza: %.0f cv" % EngineModel.summary(c.build())["hp"])
	ok(c.missing_parts().is_empty(), "no le falta nada al motor")
	_scratch()
	c = Career.fresh_running()
	c.car_id = "picaflor"
	var list := c.missing_parts()
	ok(list.size() > 10, "el motor vacío avisa %d juegos de piezas" % list.size())
	var seen := {}
	for m in list:
		ok(not seen.has(m["type"]), "un renglón por juego: " + m["type"])
		seen[m["type"]] = true
		ok(m["cost"] > 0 or not m["have"].is_empty(), "tiene precio o repuesto: " + m["type"])
	c.money = 0
	ok(not c.buy_missing() and c.money == 0, "sin plata no compra nada")
	c.money = 50000
	var total := 0
	for m in list: total += m["cost"]
	ok(c.buy_missing() and c.money == 50000 - total, "compra todo y cobra justo")
	ok(c.missing_parts().all(func(m): return not m["have"].is_empty()), "después está todo en el estante")
	ok(c.done_step("ruta") == Help.REWARD and c.done_step("ruta") == 0, "cada paso se paga una vez")
	c.stats["km"] = 12.5
	c.save()
	var d := Career.load_saved()
	ok(d.did("ruta") and is_equal_approx(d.stats["km"], 12.5) and d.stats["races"] is int, "los números del perfil se guardan")
	# Una partida de la versión anterior no trae esos números
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Career.path))
	raw.erase("stats")
	var f := FileAccess.open(Career.path, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	d = Career.load_saved()
	ok(d != null and d.stats["races"] == 0 and d.cars.size() == 2, "una partida vieja carga igual")
	var before := FileAccess.get_file_as_string(Career.path)
	for id in Catalog.cars():
		var t := Career.trial(id)
		ok(t.build().can_start(), "prueba libre: anda " + id)
		t.money = 1
		t.save()
	ok(FileAccess.get_file_as_string(Career.path) == before, "la prueba libre no toca la partida")
	Profile._from = ""
	Profile.load_file()
	Profile.player = Net.clean_text("  Ana\n[b]  ", Net.NAME_LEN)
	Profile.country = "uy"
	Profile.save_file()
	Profile._from = ""
	Profile.load_file()
	ok(Profile.country == "uy" and Profile.player.begins_with("Ana") and not Profile.player.contains("\n"), "el perfil se guarda: " + Profile.player)
	ok(Net.clean_profile({"country": "zz"})["country"] == "" and Net.clean_profile({"country": 7})["country"] == "" and Net.clean_profile({"country": "uy"})["country"] == "uy", "país ajeno se revisa")
	var net := Net.new()
	net.players = {1: {"name": "Ana"}, 2: {"name": "ANA 2"}, 3: {"name": "Un nombre muy largo"}}
	ok(net._free_name(4, "ana") == "ana 3" and net._free_name(1, "Ana") == "Ana" and net._free_name(4, "Beto") == "Beto", "dos con el mismo nombre se distinguen en la sala")
	ok(net._free_name(4, "Un nombre muy largo").length() <= Net.NAME_LEN, "y el nombre no se pasa de largo")
	net.free()
	for x in Flag.NAMES: ok(x == "" or Flag.DRAW.has(x), "bandera de " + Flag.NAMES[x])
	# Ciudad: lo que se agregó en la calle no tapa esquinas ni se encima
	var m := WorldMap.get_map()
	var parked := m.solids.filter(func(s): return s["kind"] == "auto")
	ok(parked.size() > 150, "%d autos estacionados" % parked.size())
	for i in parked.size():
		var s: Dictionary = parked[i]
		ok(m.in_town(s["c"], 8.0) >= 0 and Catalog.cars().has(s["model"]), "estacionado en un pueblo")
		var t: Dictionary = WorldMap.TOWNS[m.in_town(s["c"], 8.0)]
		var q: Vector2 = s["c"] - t["pos"] + Vector2(t["nx"], t["nz"]) * WorldMap.BLOCK / 2.0
		var gap := Vector2(absf(fposmod(q.x + 46.0, 92.0) - 46.0), absf(fposmod(q.y + 46.0, 92.0) - 46.0))
		ok(maxf(gap.x, gap.y) > 12.0, "lejos de la esquina: %s" % gap)
		for j in range(i + 1, parked.size()): if s["c"].distance_to(parked[j]["c"]) < 4.3: ok(false, "dos autos encimados")
