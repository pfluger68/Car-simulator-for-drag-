class_name Jobs
## Encargos: fletes entre lugares, repuestos pedidos y autos a medida.

const HP := {"chingolo_l4": 105, "picaflor_l4": 78, "pampero_l6": 175, "yacare_v6": 150, "quebracho_v8": 255, "toro_v8": 310}
const PER_DAY := 5
const LIMIT := 3
const CLIENTS := ["Mirta", "el Chueco", "don Anselmo", "Graciela", "el Turco Amado", "Rosana", "los Pereyra", "Nito", "la Negra Sosa", "el profesor Vidal", "Celeste", "el Colorado"]
const CARGO := ["un tanque de agua", "cajones de fruta", "bolsas de alimento", "una heladera", "chapas para un techo", "un motor de lancha", "rollos de alambre", "una cocina a leña"]

static func offers(career: Career) -> Array:
	var day := int(career.world["day"])
	var out := []
	for i in PER_DAY:
		var j := make(day, i)
		if not j["id"] in career.world["jobs_seen"]: out.append(j)
	return out

static func make(day: int, i: int) -> Dictionary:
	var id := "j:%d:%d" % [day, i]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for k in 3: rng.randf()
	var j := {"id": id, "client": CLIENTS[rng.randi() % CLIENTS.size()], "loaded": false}
	match i:
		0, 1:
			var pois := WorldMap.get_map().pois.filter(func(q): return Finds.ODDS.has(q["kind"]))
			var a: Dictionary = pois[rng.randi() % pois.size()]
			var b: Dictionary = a
			while a["pos"].distance_to(b["pos"]) < 1200.0: b = pois[rng.randi() % pois.size()]
			var km: float = a["pos"].distance_to(b["pos"]) / 1000.0
			j.merge({"kind": "flete", "from": a["id"], "to": b["id"], "cargo": CARGO[rng.randi() % CARGO.size()], "pay": int((70 + km * 48.0) / 10.0) * 10, "until": day + 2})
		2, 3:
			var it := Finds.random_part(rng)
			var price := Catalog.price(it["id"], it["engine"])
			j.merge({"kind": "repuesto", "part": it["id"], "type": it["type"], "engine": it["engine"], "pay": int((price * 1.12 + 35) / 5.0) * 5, "until": day + 4})
		_:
			var models := Catalog.cars().keys().filter(func(m): return Catalog.car(m)["class"] != "alta")
			var model: String = models[rng.randi() % models.size()]
			var hp := 0
			var value := Career.value_of(model, 0.95, 0.1, true) * 1.18
			if rng.randf() < 0.5:
				hp = int(round(HP[Catalog.car(model)["engine"]] * rng.randf_range(1.0, 1.15) / 5.0)) * 5
				value += 900.0
			j.merge({"kind": "auto", "model": model, "hp": hp, "body": 0.9, "pay": int(value / 10.0) * 10, "until": day + 8})
	return j

static func text(j: Dictionary) -> String:
	var m := WorldMap.get_map()
	match j["kind"]:
		"flete": return "Llevar %s de %s a %s." % [j["cargo"], m.poi(j["from"])["name"], m.poi(j["to"])["name"]]
		"repuesto": return "Conseguir: %s%s. Puede ser usado, con menos de 40 %% de desgaste." % [Catalog.part(j["part"])["name"], "" if j["engine"] == "" else " para %s" % Catalog.engine(j["engine"])["name"]]
	return "Quiere un %s que arranque, con la chapa al 90 %% o más%s." % [Catalog.car(j["model"])["name"], " y al menos %d cv" % int(j["hp"]) if j["hp"] > 0 else ""]

static func take(j: Dictionary, career: Career) -> bool:
	if career.world["jobs"].size() >= LIMIT or j["id"] in career.world["jobs_seen"]: return false
	career.world["jobs"].append(j)
	career.world["jobs_seen"].append(j["id"])
	return true

## Saca los vencidos y devuelve cuántos eran.
static func expire(career: Career) -> int:
	var day := int(career.world["day"])
	var n: int = career.world["jobs"].size()
	career.world["jobs"] = career.world["jobs"].filter(func(j): return j["until"] >= day)
	career.world["jobs_seen"] = career.world["jobs_seen"].filter(func(id): return int(id.split(":")[1]) >= day - 1)
	return n - career.world["jobs"].size()

## Repuesto del inventario o clave del auto que cumple el pedido.
static func match_part(j: Dictionary, career: Career) -> Dictionary:
	for it in career.inventory:
		if it["id"] == j["part"] and it["engine"] == j["engine"] and not it["used"] and it["wear"] < 0.4: return it
	return {}

static func match_car(j: Dictionary, career: Career) -> String:
	if career.cars.size() < 2: return ""
	for key in career.cars:
		var c: Dictionary = career.cars[key]
		if c["model"] != j["model"] or c["body"] < j["body"] or not c["engine"].can_start(): continue
		if j["hp"] > 0 and EngineModel.summary(c["engine"])["hp"] < j["hp"]: continue
		return key
	return ""

static func deliver(j: Dictionary, career: Career) -> bool:
	match j["kind"]:
		"repuesto":
			var it := match_part(j, career)
			if it.is_empty(): return false
			career.inventory.erase(it)
		"auto":
			var key := match_car(j, career)
			if key == "": return false
			career.cars.erase(key)
			if career.car_id == key: career.car_id = career.cars.keys()[0]
		"flete": if not j["loaded"]: return false
	career.money += int(j["pay"])
	career.world["jobs"].erase(j)
	return true

## Flete que se puede cargar o entregar en este lugar.
static func at_place(place: String, career: Career) -> Dictionary:
	for j in career.world["jobs"]:
		if j["kind"] == "flete" and place == (j["to"] if j["loaded"] else j["from"]): return j
	return {}
