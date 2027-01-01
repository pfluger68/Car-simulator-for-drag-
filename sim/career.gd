class_name Career
extends RefCounted
## Partida del jugador: plata, autos, repuestos y guardado.

static var path := "user://partida.json"  # las pruebas usan otro archivo
const HELPER_COST := 12

var money := 1900
var car_id := "tero" # auto en uso: clave de "cars", no el modelo
var cars := {}        # clave -> {"model", "parts": {tipo: id}, "engine": EngineBuild, "color", "body"}
var player_name := "Piloto"
var demo := false     # prueba libre: no se guarda
var stats := {"races": 0, "wins": 0, "net_races": 0, "net_wins": 0, "km": 0.0, "top": 0.0, "did": [],
	"jobs": 0, "posts": 0, "album": {}, "goals": [], "cups": {}, "season": {}, "season_log": [], "friends": {}}
var world := {"day": 0.3, "known": ["taller", "pista"], "bought": [], "haggled": [], "searched": [], "jobs": [], "jobs_seen": [], "rep": 0}
var inventory: Array = []
var beaten := 0
var best_et := 0.0
var assist := true

## 7 a 20 h ocupa casi tres cuartos del día de juego; la noche pasa rápido.
func hour() -> float:
	var f := fposmod(float(world["day"]), 1.0)
	return 6.5 + f / 0.72 * 13.5 if f < 0.72 else fmod(20.0 + (f - 0.72) / 0.28 * 10.5, 24.0)

## 0 de día, 1 de noche cerrada.
func darkness() -> float:
	var h := hour()
	return maxf(smoothstep(19.0, 20.8, h), 1.0 - smoothstep(5.4, 7.0, h))

func sleep() -> void: world["day"] = floorf(float(world["day"])) + 1.02

func car() -> Dictionary: return cars[car_id]
func build() -> EngineBuild: return cars[car_id]["engine"]
func state(id := car_id) -> CarBuild: return cars[id]["state"]
## Motivo por el que este auto no puede salir del taller, o "".
func out_block(id := car_id) -> String:
	if is_client(id): return "Este auto es de un cliente. Elegí uno tuyo en la pestaña Autos."
	var pr := state(id).problems()
	if not pr.is_empty(): return "Así no puede salir. %s" % pr[0]
	return "" if cars[id]["engine"].can_start() else "El motor no arranca todavía. Mirá el diagnóstico en Banco."

func own_cars() -> Array: return cars.keys().filter(func(k): return not cars[k].has("owner"))
func is_client(id := car_id) -> bool: return cars[id].has("owner")

## Pasa el estado del auto a los datos que usan el manejo, la vista y la red.
func sync(id := car_id) -> void:
	var c: Dictionary = cars[id]
	var s: CarBuild = c["state"]
	c["body"] = s.body()
	c["color"] = s.color
	c["parts"]["tires"] = s.parts["wheel_rl"]["id"] if s.parts.has("wheel_rl") else "ti_street"
	c["parts"]["rims"] = s.rim("rl")
	c["parts"]["suspension"] = "su_drag" if s.parts.get("shock_rl", {}).get("id", "") == "sh_drag" else "su_std"
	c["engine"].oil_film = s.effects()["film"]

func model(id := car_id) -> String: return cars[id]["model"]
func car_name(id := car_id) -> String: return Catalog.car(model(id))["name"]
func color(id := car_id) -> Color: return Color(cars[id]["color"])

static func fresh() -> Career:
	var c := Career.new()
	c.add_car("tero", true)
	return c

## Partida nueva: poca plata y un Picaflor viejo que no anda. Se empieza con encargos;
## los repuestos que vienen con él no valen casi nada, para que no sean plata fácil.
const START_MONEY := 150
static func from_scratch() -> Career:
	var c := Career.new()
	c.money = START_MONEY
	c.car_id = c.add_car("picaflor", true)
	c.car()["state"] = CarBuild.generate("picaflor", 21, 0.6, 0.45)
	c.sync()
	for it in c.inventory: it["junk"] = true
	return c

## Con un Tero que anda y un segundo auto para armarle el motor. La usan las pruebas.
static func fresh_running() -> Career:
	var c := Career.new()
	c.money = 1500
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var eng: String = Catalog.car("tero")["engine"]
	c.cars["tero"] = {"model": "tero", "color": Catalog.car("tero")["color"], "body": 0.8, "parts": {"gearbox": "gb_4", "diff": "df_373", "tires": "ti_street", "suspension": "su_std"}, "engine": used_engine(eng, 0.18, false, rng), "state": CarBuild.generate("tero", 21, 0.82, 0.42)}
	c.sync("tero")
	c.add_car("picaflor", true)
	return c

## Prueba libre: cualquier auto, en buen estado, y plata para jugar con todo.
static func trial(model_id: String) -> Career:
	var c := Career.new()
	c.demo = true
	c.money = 60000
	c.car_id = model_id
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	c.cars[model_id] = {"model": model_id, "color": Catalog.car(model_id)["color"], "body": 1.0, "parts": {"gearbox": "gb_4c", "diff": "df_373", "tires": "ti_street", "suspension": "su_std"}, "engine": used_engine(Catalog.car(model_id)["engine"], 0.03, false, rng), "state": CarBuild.generate(model_id, 7, 1.0, 0.0, "", "ri_estrella")}
	c.beaten = Catalog.rivals().size() - 1
	c.world["known"] = WorldMap.get_map().pois.map(func(q): return q["id"])
	c.sync(model_id)
	return c

func did(what: String) -> bool: return what in stats["did"]

## Marca un primer paso. Devuelve lo que paga, o 0 si ya estaba hecho.
func done_step(what: String) -> int:
	if did(what) or demo: return 0
	stats["did"].append(what)
	money += Help.REWARD
	return Help.REWARD

func new_key(id: String) -> String:
	var key := id
	var n := 2
	while cars.has(key):
		key = "%s_%d" % [id, n]
		n += 1
	return key

func add_car(id: String, disassembled: bool) -> String:
	## Los autos se compran con un motor usado y desarmado.
	var key := new_key(id)
	var eng: String = Catalog.car(id)["engine"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) + (0 if id == "tero" else randi())
	var block := EngineBuild.new_item("block_std", eng, 0.0, rng.randf_range(0.10, 0.14))
	var b := EngineBuild.new(eng, block)
	cars[key] = {"model": id, "color": Catalog.car(id)["color"], "body": 1.0, "parts": {"gearbox": "gb_4", "diff": "df_373" if id != "carancho" else "df_323", "tires": "ti_street", "suspension": "su_std"}, "engine": b, "state": CarBuild.generate(id, hash(key), 0.93, 0.12)}
	sync(key)
	if disassembled:
		block["age"] = 0.6
		for p in ["crank_cast", "caps_std", "cam_208", "ts_std", "tc_std", "op_std", "pan_std", "head_std", "vt_std", "vc_std", "in_std", "carb_1", "ex_std", "di_points", "wp_std", "da_std", "al_std", "st_std", "fw_std", "cl_std"] + (["tb_std"] if Catalog.engine(eng).get("turbo", false) else []):
			var it := EngineBuild.new_item(p, eng)
			it["age"] = rng.randf_range(0.4, 0.75)
			if p == "crank_cast": it["wear"] = 0.06
			if p == "head_std": it["warp"] = rng.randf_range(0.08, 0.14)
			inventory.append(it)
	return key

func available(type: String, engine_id: String) -> Array:
	return inventory.filter(func(i): return i["type"] == type and i["engine"] == engine_id)

func buy(part_id: String, engine_id: String, size := 0.0) -> Dictionary:
	var cost := Catalog.price(part_id, engine_id)
	if money < cost: return {}
	money -= cost
	var it := EngineBuild.new_item(part_id, engine_id, size)
	inventory.append(it)
	return it

func resale(item: Dictionary) -> int:
	if item["used"]: return 0
	return int(Catalog.price(item["id"], item["engine"]) * (0.04 if item.get("junk", false) else 0.45) * (1.0 - clampf(item["wear"], 0.0, 0.8)))

func sell(item: Dictionary) -> void:
	money += resale(item)
	inventory.erase(item)

func place(slot_id: String, item: Dictionary) -> String:
	var b := build()
	var had := b.items.has(b.set_type(slot_id))
	var err := b.install(slot_id, item)
	if err == "" and not had:
		inventory.erase(item)
		b.refresh_health()
	return err

func take_off(slot_id: String) -> String:
	var b := build()
	for t in b.items: b.apply_health_to(t, b.items[t])
	var r := b.remove(slot_id)
	if not r["item"].is_empty():
		inventory.append(r["item"])
		b.refresh_health()
	return r["error"]

## --- Autos encontrados, restauración y venta ---

## Motor ya montado, con un desgaste parejo de 0 (nuevo) a 1 (fundido).
static func used_engine(engine_id: String, wear: float, tuned: bool, rng: RandomNumberGenerator) -> EngineBuild:
	var block := EngineBuild.new_item("block_std", engine_id, 0.0, 0.01 + 0.12 * wear)
	block["age"] = wear * 0.95
	var b := EngineBuild.new(engine_id, block)
	for s in b.slots():
		var type := b.set_type(s["id"])
		if not b.items.has(type):
			var opts: Array = Catalog.parts()[type]
			var p: Dictionary = opts[0]
			if tuned and opts.size() > 1 and rng.randf() < 0.6 and type != "head_gasket": p = opts[1]
			if type == "valvetrain" and p["max_lift"] < b.item_part("cam").get("lift", 0.0): p = opts[1]
			if type == "cam" and p["lift"] > b.item_part("valvetrain").get("max_lift", 99.0): p = opts[0]
			var it := EngineBuild.new_item(p["id"], engine_id)
			it["wear"] = 0.06 * wear if type == "crank" else wear if type in ["rings", "main_bearings", "rod_bearings", "valvetrain", "head_gasket", "pistons"] else 0.0
			if type == "head": it["warp"] = 0.11 * wear
			it["age"] = clampf(wear * 0.95 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)
			b.items[type] = it
		var bolts := []
		bolts.resize(s["bolts"])
		bolts.fill(s["spec"])
		b.installed[s["id"]] = {"bolts": bolts, "faults": 0, "stretched": 0, "settled": true}
	for a in ["ring_gap", "lash", "advance", "jet", "plug_gap"]: b.adjust[a] = b.suggested(a)
	b.refresh_health()
	return b

func add_found(f: Dictionary) -> String:
	var key := new_key(f["model"])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f["seed"])
	var eng: String = Catalog.car(f["model"])["engine"]
	var b := used_engine(eng, f["wear"], f["tuned"], rng)
	if f["engine"] == "desarmado":
		## Las piezas vienen sueltas en cajones y faltan algunas.
		for type in b.items.keys():
			if type == "block": continue
			var p := Catalog.part(b.items[type]["id"])
			if not p.get("single_use", false) and not type in ["rings", "main_bearings", "rod_bearings", "oil_filter", "spark_plugs"] and rng.randf() < 0.85: inventory.append(b.items[type])
		b = EngineBuild.new(eng, b.items["block"])
	cars[key] = {"model": f["model"], "color": f["color"], "body": f["body"], "engine": b,
		"parts": {"gearbox": "gb_4c" if f["tuned"] else "gb_4", "diff": "df_373", "tires": "ti_street", "suspension": "su_std"}, "state": state_of_found(f)}
	sync(key)
	return key

static func state_of_found(f: Dictionary) -> CarBuild:
	return CarBuild.generate(f["model"], int(f["seed"]), f["body"], clampf(1.05 - f["body"], 0.05, 0.9), f["color"])

static func value_of(model_id: String, body: float, wear: float, engine_ok: bool, tuned := false) -> int:
	var c := Catalog.car(model_id)
	var v: float = c["price"] * (0.24 + 0.96 * pow(clampf(body, 0, 1), 1.3))
	var eng: float = 1500.0 * Catalog.engine(c["engine"])["price_mult"]
	v += eng * (0.45 * (1.0 - 0.7 * wear) if engine_ok else 0.1) * (1.5 if tuned else 1.0)
	return int(v)

func car_value(id: String) -> int:
	var c: Dictionary = cars[id]
	var b: EngineBuild = c["engine"]
	var worst := 0.0
	for h in b.health.values(): worst = maxf(worst, 1.0 - h)
	var v := value_of(c["model"], c["body"], worst, b.can_start())
	var s: CarBuild = c["state"] # lo que vale de más o de menos la mecánica
	for q in s.parts:
		v += int((Catalog.price(s.parts[q]["id"], "") * (1.0 - s.wear(q)) - Catalog.price(CarBuild.DEFAULTS[CarBuild.type_of(q)], "") * 0.7) * 0.5)
		if s.parts[q].get("rim", "ri_chapa") != "ri_chapa": v += int(Catalog.price(s.parts[q]["rim"], "") * 0.4)
	for q in CarBuild.slot_names(): if not s.parts.has(q): v -= Catalog.price(CarBuild.DEFAULTS[CarBuild.type_of(q)], "")
	return maxi(50, v)

func sell_price(id: String) -> int: return int(car_value(id) * 0.8)

func sell_car(id: String) -> bool:
	if not cars.has(id) or is_client(id) or own_cars().size() < 2: return false
	money += sell_price(id)
	cars.erase(id)
	if car_id == id: car_id = own_cars()[0]
	return true

func restore_cost(id := car_id) -> int:
	var n := 40.0
	for p in state(id).panels: n += state(id).work_cost(p) * 1.6
	return int(n)

func restore_body() -> bool:
	if car()["body"] >= 0.995 or money < restore_cost(): return false
	money -= restore_cost()
	for p in state().panels: state().finish(p)
	state().polish()
	sync()
	return true

## Rectificadora. Devuelve "" o el motivo del rechazo.
func machine(job: String) -> String:
	var b := build()
	var cost := machine_cost(job)
	if money < cost: return "No te alcanza la plata."
	match job:
		"bore":
			if b.has_slot("main_bearings"): return "Para rectificar los cilindros el block tiene que estar vacío."
			if b.items["block"]["size"] >= 1.0: return "El block ya está en su última sobremedida (+1,00). Hay que cambiarlo."
			b.items["block"]["size"] += 0.5
			b.items["block"]["wear"] = 0.0
			b.items["block"]["age"] = 0.0 # sale lavado de la rectificadora
		"crank":
			var c := find_loose("crank")
			if c.is_empty(): return "El cigüeñal tiene que estar fuera del motor."
			if c["size"] >= 0.5: return "El cigüeñal ya está en su última submedida (0,50)."
			c["size"] += 0.25
			c["wear"] = 0.0
			c["age"] = 0.0
		"head":
			var h := find_loose("head")
			if h.is_empty(): return "La tapa de cilindros tiene que estar fuera del motor."
			if h["skim"] >= 1.5: return "La tapa ya no admite más cepillado."
			h["skim"] += 0.5
			h["warp"] = 0.0
			h["age"] = 0.0
	money -= cost
	return ""

func find_loose(type: String) -> Dictionary:
	var a := available(type, build().engine_id)
	return a[0] if a.size() > 0 else {}

func machine_cost(job: String) -> int:
	return int({"bore": 160, "crank": 110, "head": 70}[job] * build().def()["price_mult"])

func vehicle_spec() -> Dictionary:
	var b := build()
	var safe := EngineModel.safe_rpm(b)
	sync()
	var s := VehicleSim.spec_for(model(), car()["parts"], EngineModel.curve(b), EngineModel.inertia(b), Catalog.part(b.items["clutch"]["id"])["grip"], minf(safe * 1.12, 10300.0))
	return VehicleSim.with_state(s, state().effects())

## Vueltas a las que conviene cambiar, siempre por debajo del corte.
func shift_rpm() -> float:
	var s := EngineModel.summary(build())
	return minf(minf(s["safe_rpm"], s["hp_rpm"] * 1.06), minf(s["safe_rpm"] * 1.12, 10300.0) - 250.0)

func profile_name() -> String:
	Profile.load_file()
	return Profile.player if Profile.player != "" else player_name

## Lo que ven los demás jugadores de la sala.
func profile() -> Dictionary:
	var ok := build().can_start()
	var s := Season.state(self)
	return {"name": profile_name(), "country": Profile.country, "design": state().design, "pts": s["pts"], "div": s["div"], "season": 0 if demo else s["id"], "album": Goals.album_size(self), "model": model(), "color": cars[car_id]["color"], "tires": car()["parts"]["tires"], "rims": car()["parts"].get("rims", "ri_chapa"), "body": car()["body"], "hp": EngineModel.summary(build())["hp"] if ok else 0.0, "ok": ok, "money": 0 if demo else money}

static func rival_spec(r: Dictionary) -> Dictionary:
	var s := VehicleSim.spec_for(r["car"], {"gearbox": "gb_4c" if r["skill"] > 0.7 else "gb_4", "diff": "df_373" if r["hp"] < 400 else "df_411", "tires": "ti_street", "suspension": "su_drag" if r["skill"] > 0.7 else "su_std"},
		VehicleSim.synth_curve(r["hp"], r["rpm"]), Catalog.engine(Catalog.car(r["car"])["engine"])["inertia"], 3.0, r["rpm"] * 1.15)
	s["mu"] = r["tire"]
	return s

func save() -> void:
	if demo: return
	var out := {"version": 1, "money": money, "car_id": car_id, "inventory": inventory, "beaten": beaten, "best_et": best_et, "assist": assist, "player_name": player_name, "stats": stats, "world": world, "cars": {}}
	for id in cars:
		out["cars"][id] = cars[id].duplicate()
		out["cars"][id]["engine"] = cars[id]["engine"].to_dict()
		out["cars"][id]["state"] = cars[id]["state"].to_dict()
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)

static func load_saved() -> Career:
	if not FileAccess.file_exists(path): return null
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or not d.has("cars"): return null
	var c := Career.new()
	c.money = int(d["money"])
	c.car_id = d["car_id"]
	c.inventory = d["inventory"]
	c.beaten = int(d["beaten"])
	c.best_et = d["best_et"]
	c.assist = d["assist"]
	c.world.merge(d.get("world", {}), true)
	c.player_name = d.get("player_name", "Piloto")
	if d.get("stats") is Dictionary: c.stats.merge(d["stats"], true)
	else: c.stats["jobs"] = int(c.world.get("rep", 0))
	if d.get("stats") is Dictionary and not d["stats"].has("jobs"): c.stats["jobs"] = int(c.world.get("rep", 0)) # partidas anteriores
	for k in ["races", "wins", "net_races", "net_wins", "jobs", "posts"]: c.stats[k] = int(c.stats[k])
	for id in d["cars"]:
		var k: Dictionary = d["cars"][id]
		var mod: String = k.get("model", id) # las partidas viejas usaban el modelo como clave
		c.cars[id] = {"model": mod, "color": k.get("color", Catalog.car(mod)["color"]), "body": k.get("body", 1.0), "parts": k["parts"], "engine": EngineBuild.from_dict(k["engine"])}
		c.inventory.append_array(c.cars[id]["engine"].orphans)
		if k.has("owner"): c.cars[id]["owner"] = k["owner"]
		if k.has("state"): c.cars[id]["state"] = CarBuild.from_dict(k["state"])
		else: # partidas de antes del taller completo
			var s := CarBuild.generate(mod, hash(id), k.get("body", 1.0), 0.15, c.cars[id]["color"], "ri_chapa", k["parts"].get("tires", "ti_street"))
			if k["parts"].get("suspension", "") == "su_drag": for w in ["rl", "rr"]: s.parts["shock_" + w]["id"] = "sh_drag"
			c.cars[id]["state"] = s
		c.sync(id)
	c.world["jobs"] = c.world["jobs"].filter(func(j): return j.has("tasks") and c.cars.has(j.get("car", "")))
	for it in c.inventory.duplicate():
		if it["type"] == "suspension": # las viejas venían en juego: quedan los dos traseros
			c.inventory.erase(it)
			for n in 2: c.inventory.append(EngineBuild.new_item("sh_drag" if it["id"] == "su_drag" else "sh_std", "", 0.0, it["wear"]))
	return c

## Arma todo lo que se pueda siguiendo el procedimiento. Lo usan las pruebas y
## el ayudante del taller.
func do_step(prefer := {}) -> String:
	var b := build()
	var s := b.next_step()
	match s["kind"]:
		"bolt": return b.tighten(s["slot"], s["bolt"], s["nm"])
		"adjust":
			b.adjust[s["adjust"]] = b.suggested(s["adjust"])
			return ""
		"place":
			var type := b.set_type(s["slot"])
			var item := {}
			if not b.items.has(type):
				var opts := available(type, b.engine_id).filter(func(i): return fits(i))
				opts.sort_custom(func(i, j): return i["wear"] < j["wear"])
				if prefer.has(type): opts = opts.filter(usable)
				if opts.is_empty() and prefer.has(type):
					opts = [buy(prefer[type], b.engine_id, right_size(type))]
				if opts.is_empty() or opts[0].is_empty():
					return "Falta comprar: %s%s." % [Catalog.type_label(type).to_lower(), size_text(type)]
				item = opts[0]
			return place(s["slot"], item)
	return ""

## Sirve para armar: la medida es la justa y no es un repuesto de desgaste ya gastado.
func usable(item: Dictionary) -> bool:
	return fits(item) and (item["wear"] < 0.3 or not item["type"] in ["oil_filter", "head_gasket", "rings", "main_bearings", "rod_bearings", "spark_plugs"])

## Lo que falta en el motor, un renglón por juego de piezas, en orden de armado:
## {"type", "slot", "have" (repuesto que ya tenés, o {}), "part", "size", "cost"}.
func missing_parts() -> Array:
	var b := build()
	var out := []
	var seen := {}
	for s in b.slots():
		var type := b.set_type(s["id"])
		if b.has_slot(s["id"]) or seen.has(type): continue
		seen[type] = true
		var have: Dictionary = b.items.get(type, {})
		if have.is_empty():
			var stock := available(type, b.engine_id).filter(usable)
			stock.sort_custom(func(i, j): return i["wear"] < j["wear"])
			if not stock.is_empty(): have = stock[0]
		var p: Dictionary = Catalog.parts()[type][0]
		if type == "valvetrain" and p["max_lift"] < b.item_part("cam").get("lift", 0.0): p = Catalog.parts()[type][-1]
		out.append({"type": type, "slot": s["id"], "have": have, "part": p["id"], "size": right_size(type), "cost": 0 if not have.is_empty() else Catalog.price(p["id"], b.engine_id)})
	return out

func buy_missing() -> bool:
	var list := missing_parts().filter(func(m): return m["have"].is_empty())
	var total := 0
	for m in list: total += m["cost"]
	if money < total: return false
	for m in list: buy(m["part"], build().engine_id, m["size"])
	return true

## Todavía conviene rectificar antes de comprar pistones o cojinetes.
func needs_machining() -> bool:
	if build().has_slot("main_bearings"): return false
	return build().items["block"]["wear"] > 0.08 or find_loose("crank").get("wear", 0.0) > 0.04

func right_size(type: String) -> float:
	var b := build()
	match type:
		"pistons", "rings": return b.items["block"]["size"]
		"main_bearings":
			var c: Dictionary = b.items.get("crank", find_loose("crank"))
			return c.get("size", 0.0)
		"rod_bearings": return b.items["crank"]["size"] if b.items.has("crank") else 0.0
	return 0.0

func fits(item: Dictionary) -> bool:
	if item["used"] and Catalog.part(item["id"]).get("single_use", false): return false
	return absf(item["size"] - right_size(item["type"])) < 0.01 if item["type"] in ["pistons", "rings", "main_bearings", "rod_bearings"] else true

func size_text(type: String) -> String:
	var s := right_size(type)
	if s == 0.0 or not type in ["pistons", "rings", "main_bearings", "rod_bearings"]: return ""
	return (" en sobremedida +%.2f" if type in ["pistons", "rings"] else " en submedida %.2f") % s
