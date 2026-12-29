class_name Career
extends RefCounted
## Partida del jugador: plata, autos, repuestos y guardado.

static var path := "user://partida.json"  # las pruebas usan otro archivo
const HELPER_COST := 12

var money := 1900
var car_id := "tero" # auto en uso: clave de "cars", no el modelo
var cars := {}        # clave -> {"model", "parts": {tipo: id}, "engine": EngineBuild, "color", "body"}
var player_name := "Piloto"
var inventory: Array = []
var beaten := 0
var best_et := 0.0
var assist := true

func car() -> Dictionary: return cars[car_id]
func build() -> EngineBuild: return cars[car_id]["engine"]
func model(id := car_id) -> String: return cars[id]["model"]
func car_name(id := car_id) -> String: return Catalog.car(model(id))["name"]
func color(id := car_id) -> Color: return Color(cars[id]["color"])

static func fresh() -> Career:
	var c := Career.new()
	c.add_car("tero", true)
	return c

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
	cars[key] = {"model": id, "color": Catalog.car(id)["color"], "body": 1.0, "parts": {"gearbox": "gb_4", "diff": "df_373" if id != "carancho" else "df_323", "tires": "ti_street", "suspension": "su_std"}, "engine": b}
	if disassembled:
		for p in ["crank_cast", "caps_std", "cam_208", "ts_std", "tc_std", "op_std", "pan_std", "head_std", "vt_std", "vc_std", "in_std", "carb_1", "ex_std", "di_points", "wp_std", "da_std", "fw_std", "cl_std"]:
			var it := EngineBuild.new_item(p, eng)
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
	return int(Catalog.price(item["id"], item["engine"]) * 0.45 * (1.0 - clampf(item["wear"], 0.0, 0.8)))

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
		"crank":
			var c := find_loose("crank")
			if c.is_empty(): return "El cigüeñal tiene que estar fuera del motor."
			if c["size"] >= 0.5: return "El cigüeñal ya está en su última submedida (0,50)."
			c["size"] += 0.25
			c["wear"] = 0.0
		"head":
			var h := find_loose("head")
			if h.is_empty(): return "La tapa de cilindros tiene que estar fuera del motor."
			if h["skim"] >= 1.5: return "La tapa ya no admite más cepillado."
			h["skim"] += 0.5
			h["warp"] = 0.0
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
	return VehicleSim.spec_for(model(), car()["parts"], EngineModel.curve(b), EngineModel.inertia(b), Catalog.part(b.items["clutch"]["id"])["grip"], minf(safe * 1.12, 9200.0))

## Lo que ven los demás jugadores de la sala.
func profile() -> Dictionary:
	var ok := build().can_start()
	return {"name": player_name, "model": model(), "color": cars[car_id]["color"], "tires": car()["parts"]["tires"], "hp": EngineModel.summary(build())["hp"] if ok else 0.0, "ok": ok, "money": money}

static func rival_spec(r: Dictionary) -> Dictionary:
	var s := VehicleSim.spec_for(r["car"], {"gearbox": "gb_4c" if r["skill"] > 0.7 else "gb_4", "diff": "df_373" if r["hp"] < 400 else "df_411", "tires": "ti_street", "suspension": "su_drag" if r["skill"] > 0.7 else "su_std"},
		VehicleSim.synth_curve(r["hp"], r["rpm"]), Catalog.engine(Catalog.car(r["car"])["engine"])["inertia"], 3.0, r["rpm"] * 1.15)
	s["mu"] = r["tire"]
	return s

func save() -> void:
	var out := {"version": 1, "money": money, "car_id": car_id, "inventory": inventory, "beaten": beaten, "best_et": best_et, "assist": assist, "player_name": player_name, "cars": {}}
	for id in cars:
		out["cars"][id] = cars[id].duplicate()
		out["cars"][id]["engine"] = cars[id]["engine"].to_dict()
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
	c.player_name = d.get("player_name", "Piloto")
	for id in d["cars"]:
		var k: Dictionary = d["cars"][id]
		var mod: String = k.get("model", id) # las partidas viejas usaban el modelo como clave
		c.cars[id] = {"model": mod, "color": k.get("color", Catalog.car(mod)["color"]), "body": k.get("body", 1.0), "parts": k["parts"], "engine": EngineBuild.from_dict(k["engine"])}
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
				if opts.is_empty() and prefer.has(type):
					opts = [buy(prefer[type], b.engine_id, right_size(type))]
				if opts.is_empty() or opts[0].is_empty():
					return "Falta comprar: %s%s." % [Catalog.type_label(type).to_lower(), size_text(type)]
				item = opts[0]
			return place(s["slot"], item)
	return ""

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
