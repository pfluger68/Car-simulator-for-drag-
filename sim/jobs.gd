class_name Jobs
## Encargos: la gente trae su auto al taller para arreglarlo o mejorarlo.
## El auto entra a la lista de autos con "owner" y vuelve a su dueño al entregarlo.

const PER_DAY := 5
const LIMIT := 3
const CLIENTS := ["Mirta", "el Chueco", "don Anselmo", "Graciela", "el Turco Amado", "Rosana", "los Pereyra", "Nito", "la Negra Sosa", "el profesor Vidal", "Celeste", "el Colorado", "la doctora Ruiz", "Tito", "Marisa", "el Flaco Medina"]
const COLOR_NAME := {"#8c2f25": "rojo teja", "#3f5f7a": "azul", "#d8d2c0": "crema", "#4d6a4b": "verde", "#c29a3d": "ocre", "#2b2f36": "negro", "#8a8f93": "gris", "#b5622d": "naranja", "#6f4a5e": "borravino", "#e6e3da": "blanco"}
const LABOR := {"slot": 32, "fit": 28, "oil": 45, "fluid": 30, "align": 45, "panel": 70, "color": 480, "engine": 130}
## Lo que cuenta el cliente cuando no sabe qué tiene el auto.
const SYMPTOM := {"pads": "Cuando freno se escucha un chillido de fierro contra fierro.", "disc": "Al frenar me vibra todo el volante.", "caliper": "Una rueda queda frenada y larga olor a quemado.", "shock": "En los pozos rebota como una lancha.", "spring": "Está caído de una punta.",
	"arm": "Golpea abajo cada vez que agarro un lomo de burro.", "wheel": "En la lluvia patina y las gomas ya no tienen dibujo.", "muffler": "Hace un ruido bárbaro y entra olor a escape.", "air_filter": "Quedó flojo y gasta mucha nafta.", "fuel_filter": "A fondo se ahoga, como si le faltara nafta.",
	"battery": "A la mañana no tiene fuerza para arrancar.", "belt": "Chilla en frío y se prende la luz de carga."}
const ENGINE_SYMPTOM := {"head_gasket": "Echa humo blanco y se come el agua.", "spark_plugs": "Falla en un cilindro y tironea.", "water_pump": "Pierde agua por adelante y recalienta.", "clutch": "Acelero y el motor sube, pero el auto no camina."}

static func offers(career: Career) -> Array:
	var day := int(career.world["day"])
	var out := []
	for i in PER_DAY:
		var j := make(day, i, int(career.world.get("rep", 0)))
		if not j["id"] in career.world["jobs_seen"]: out.append(j)
	return out

static func _pick(rng: RandomNumberGenerator, a: Array) -> Variant: return a[rng.randi() % a.size()]

static func make(day: int, i: int, rep := 0) -> Dictionary:
	var id := "e:%d:%d" % [day, i]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for k in 3: rng.randf()
	var classes := ["comun", "clasico"] if rep < 6 else ["comun", "clasico", "coleccion"] if rep < 15 else ["comun", "clasico", "coleccion", "alta"]
	var model: String = _pick(rng, Catalog.cars().keys().filter(func(m): return Catalog.car(m)["class"] in classes))
	var j := {"id": id, "client": _pick(rng, CLIENTS), "model": model, "color": _pick(rng, Finds.COLORS), "seed": hash(id), "body": rng.randf_range(0.72, 0.97), "mech": rng.randf_range(0.12, 0.3), "rims": _pick(rng, ["ri_chapa", "ri_chapa", "ri_plato", "ri_estrella"]), "until": day + 3, "tasks": []}
	var t: Array = j["tasks"]
	var axle: String = _pick(rng, ["f", "r"])
	var both := func(type: String, a: String) -> Dictionary: return {"k": "slot", "slots": ["%s_%sl" % [type, a], "%s_%sr" % [type, a]], "hint": rng.randf() < 0.6}
	match i:
		0: # service
			t.append({"k": "oil", "id": "oil_mineral" if rng.randf() < 0.7 else "oil_synth"})
			for f in ["air_filter", "fuel_filter"]: if rng.randf() < 0.65: t.append({"k": "slot", "slots": [f], "hint": false})
			if rng.randf() < 0.4: t.append({"k": "fluid", "f": _pick(rng, ["brake", "coolant"])})
		1: # frenos o tren delantero
			if rng.randf() < 0.55:
				t.append(both.call("pads", axle))
				if rng.randf() < 0.5: t.append(both.call("disc", axle))
				if rng.randf() < 0.35: t.append({"k": "slot", "slots": ["caliper_" + axle + _pick(rng, ["l", "r"])], "hint": true})
			else:
				t.append(both.call("shock", axle))
				if rng.randf() < 0.4: t.append(both.call("arm", axle))
				t.append({"k": "align"})
		2: # chapa y pintura
			var ps := CarBuild.panel_names(model).filter(func(p): return p not in CarBuild.ITEMS and p != "roof")
			var side: String = _pick(rng, ["_l", "_r"])
			var hit: Array = _pick(rng, [["bumper_f", "hood", "head" + side], ["fender" + side, "door" + side], ["bumper_r", "trunk", "tail" + side], ["quarter" + side, "door" + side]])
			t.append({"k": "panel", "panels": hit})
			if rng.randf() < 0.25 and ps.size() > 0: t.append({"k": "align"})
			j["until"] = day + 4
		3: # mejora
			match rng.randi() % 5:
				0: t.append({"k": "fit", "type": "tires", "id": "ti_semi"})
				1:
					t.append({"k": "fit", "type": "rims", "id": _pick(rng, ["ri_estrella", "ri_doble", "ri_multi", "ri_rayos"])})
					j["rims"] = "ri_chapa"
				2:
					t.append({"k": "fit", "type": "pads", "id": "bp_sport"})
					t.append({"k": "fit", "type": "disc", "id": "bd_sport"})
				3:
					t.append({"k": "fit", "type": "shock", "id": "sh_sport"})
					t.append({"k": "fit", "type": "spring", "id": "es_low"})
					t.append({"k": "align"})
				4:
					t.append({"k": "fit", "type": "muffler", "id": "mf_sport"})
					t.append({"k": "fit", "type": "air_filter", "id": "af_sport"})
			j["until"] = day + 5
		_: # lo que no anda, motor o pintura completa
			var r := rng.randf()
			if r < 0.35: t.append({"k": "slot", "slots": [_pick(rng, CarBuild.LOOSE)], "hint": true})
			elif r < 0.75: t.append({"k": "engine", "type": _pick(rng, ENGINE_SYMPTOM.keys()), "hint": true})
			else:
				t.append({"k": "color", "color": _pick(rng, Finds.COLORS.filter(func(c): return c != j["color"]))})
				j["body"] = rng.randf_range(0.55, 0.8)
				j["until"] = day + 6
			if r < 0.75 and rng.randf() < 0.5: t.append(both.call("wheel", axle))
	var cost := 0.0
	for q in t: cost += _cost(q, j) * 1.15 + _labor(q)
	j["pay"] = int(cost * rng.randf_range(0.95, 1.2) * (1.0 + minf(rep, 25) * 0.012) / 5.0) * 5
	return j

static func _labor(t: Dictionary) -> float:
	var n: int = LABOR[t["k"]]
	match t["k"]:
		"slot": return n * t["slots"].size()
		"fit": return n * (4 if t["type"] in CarBuild.BY_CORNER or t["type"] in ["tires", "rims"] else 1)
		"panel": return n * t["panels"].size()
	return n

static func _cost(t: Dictionary, j: Dictionary) -> float:
	var eng: String = Catalog.car(j["model"])["engine"]
	match t["k"]:
		"slot":
			var c := 0.0
			for s in t["slots"]: c += Catalog.price(CarBuild.DEFAULTS[CarBuild.type_of(s)], "")
			return c
		"fit": return Catalog.price(t["id"], "") * (4.0 if t["type"] in CarBuild.BY_CORNER or t["type"] in ["tires", "rims"] else 1.0)
		"oil": return Catalog.price(t["id"], eng)
		"fluid": return 18.0
		"align": return 0.0
		"panel":
			var c := 0.0
			for p in t["panels"]: c += Catalog.car(j["model"])["price"] * CarBuild.PANEL_COST[p][0] if p in CarBuild.ITEMS else 40.0
			return c
		"color": return 320.0
		"engine": return Catalog.price(Catalog.parts()[t["type"]][0]["id"], eng) + (70.0 if t["type"] == "head_gasket" else 0.0)
	return 0.0

## Texto de una tarea. Con cb se sabe si la pieza ya fue revisada.
static func task_text(t: Dictionary, cb: CarBuild = null) -> String:
	match t["k"]:
		"slot":
			var known: bool = not t["hint"] or (cb != null and t["slots"].all(func(s): return cb.seen.has(s)))
			var type := CarBuild.type_of(t["slots"][0])
			if not known: return "«%s»" % SYMPTOM[type]
			var ref := cb if cb != null else CarBuild.new("tero")
			return "Cambiar %s." % ", ".join(t["slots"].map(func(s): return ref.label(s).to_lower()))
		"fit":
			var four: bool = t["type"] in CarBuild.BY_CORNER or t["type"] in ["tires", "rims"]
			return "Poner %s%s." % ["en las cuatro ruedas: " if four else "", Catalog.part(t["id"])["name"].to_lower()]
		"oil": return "Cambio de aceite y filtro: %s." % Catalog.part(t["id"])["name"].to_lower()
		"fluid": return "Cambiar el líquido de frenos y purgar." if t["f"] == "brake" else "Cambiar el refrigerante."
		"align": return "Dejarlo alineado."
		"panel": return "Chapa y pintura: %s." % ", ".join(t["panels"].map(func(p): return CarBuild.PANEL_LABEL[p].to_lower()))
		"color": return "Pintarlo entero de %s, sin óxido ni bollos." % COLOR_NAME[t["color"]]
		"engine": return ("«%s»" % ENGINE_SYMPTOM[t["type"]]) if t["hint"] and (cb == null or not cb.seen.has("motor")) else "Cambiar: %s." % Catalog.type_label(t["type"]).to_lower()
	return ""

static func text(j: Dictionary, cb: CarBuild = null) -> String: return "\n".join(j["tasks"].map(func(t): return "·  " + task_text(t, cb)))

static func done(t: Dictionary, car: Dictionary) -> bool:
	var cb: CarBuild = car["state"]
	var e: EngineBuild = car["engine"]
	var ok := func(s: String) -> bool: return cb.parts.has(s) and cb.is_tight(s)
	match t["k"]:
		"slot": return t["slots"].all(func(s): return ok.call(s) and cb.wear(s) < 0.2)
		"fit":
			if t["type"] == "rims": return CarBuild.CORNERS.all(func(c): return ok.call("wheel_" + c) and cb.rim(c) == t["id"])
			var type: String = "wheel" if t["type"] == "tires" else t["type"]
			return CarBuild.slot_names().filter(func(s): return CarBuild.type_of(s) == type).all(func(s): return ok.call(s) and cb.parts[s]["id"] == t["id"] and cb.wear(s) < 0.2)
		"oil": return cb.oil["life"] > 0.9 and cb.oil["level"] > 0.85 and cb.oil["level"] < 1.12 and absf(cb.oil["plug"] - CarBuild.DRAIN_NM) < 5.0 and e.has_slot("oil_filter") and e.items["oil_filter"]["id"] == t["id"] and e.items["oil_filter"]["wear"] < 0.1
		"fluid": return cb.fluids[t["f"]] > 0.9
		"align": return absf(cb.align) < 0.15
		"panel": return t["panels"].all(func(p): return cb.quality(p) > 0.94)
		"color": return cb.color == t["color"] and cb.panels.keys().all(func(p): return p in CarBuild.ITEMS or cb.quality(p) > 0.94)
		"engine": return e.items.has(t["type"]) and e.items[t["type"]]["wear"] < 0.1 and e.complete()
	return false

## El pedido renglón por renglón, para tildar: [texto, hecho]. Las tareas de varias piezas
## van separadas, salvo que el cliente sólo haya contado el síntoma y falte revisar.
static func steps(j: Dictionary, car: Dictionary) -> Array:
	var cb: CarBuild = car["state"]
	var e: EngineBuild = car["engine"]
	var out := []
	for t in j["tasks"]:
		var all := done(t, car)
		var text := task_text(t, cb)
		match t["k"]:
			"slot":
				if t["hint"] and not t["slots"].all(func(s): return cb.seen.has(s)):
					out.append([text, all])
					continue
				for s in t["slots"]:
					var loose: bool = cb.parts.has(s) and cb.wear(s) < 0.2 and not cb.is_tight(s)
					out.append(["Cambiar %s%s." % [cb.label(s).to_lower(), " (falta apretar)" if loose else ""], done({"k": "slot", "slots": [s]}, car)])
			"panel":
				for p in t["panels"]: out.append(["Chapa y pintura: %s." % CarBuild.PANEL_LABEL[p].to_lower(), done({"k": "panel", "panels": [p]}, car)])
			"fit":
				var n := 0
				if t["type"] in CarBuild.BY_CORNER or t["type"] in ["tires", "rims"]:
					for c in CarBuild.CORNERS: if _fitted(t, cb, c): n += 1
				out.append([text + (" Van %d de 4." % n if n > 0 and not all else ""), all])
			"engine":
				var fresh: bool = e.items.has(t["type"]) and e.items[t["type"]]["wear"] < 0.1
				out.append([text + (" Falta terminar de armar el motor." if fresh and not all else ""), all])
			_: out.append([text, all])
	return out

static func _fitted(t: Dictionary, cb: CarBuild, corner: String) -> bool:
	var s: String = ("wheel_" if t["type"] in ["tires", "rims"] else t["type"] + "_") + corner
	if not cb.parts.has(s) or not cb.is_tight(s): return false
	return cb.rim(corner) == t["id"] if t["type"] == "rims" else cb.parts[s]["id"] == t["id"] and cb.wear(s) < 0.2

## Lo que hay que gastar, más o menos, para hacerlo a mano.
static func need(j: Dictionary) -> int:
	var n := 0.0
	for t in j["tasks"]: n += _cost(t, j) + {"oil": 36.0, "align": 40.0}.get(t["k"], 0.0)
	return int(ceilf(n / 5.0)) * 5

## Adelanto para quien no llega a comprar los repuestos: sólo en trabajos chicos y uno por
## día. Se descuenta al cobrar y se devuelve si el auto se va sin terminar.
const ADVANCE_MAX := 150
static func advance(j: Dictionary, career: Career) -> int:
	var n := need(j)
	if n > ADVANCE_MAX or int(career.world.get("advance_day", -1)) == int(career.world["day"]): return 0
	return maxi(0, n - career.money)

static func take(j: Dictionary, career: Career) -> bool:
	if career.world["jobs"].size() >= LIMIT or j["id"] in career.world["jobs_seen"]: return false
	j["advance"] = advance(j, career)
	if j["advance"] > 0:
		career.money += j["advance"]
		career.world["advance_day"] = int(career.world["day"])
	career.world["jobs_seen"].append(j["id"])
	career.world["jobs"].append(j)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(j["seed"])
	var e := Career.used_engine(Catalog.car(j["model"])["engine"], j["mech"], false, rng)
	e.items["oil_filter"]["wear"] = 0.4
	var cb := CarBuild.generate(j["model"], int(j["seed"]), j["body"], j["mech"], j["color"], j["rims"])
	var spare := []
	for t in j["tasks"]:
		match t["k"]:
			"slot": for s in t["slots"]:
				cb.parts[s]["wear"] = rng.randf_range(0.78, 0.96)
				spare.append(s)
			"oil":
				cb.oil["life"] = rng.randf_range(0.0, 0.15)
				cb.oil["level"] = rng.randf_range(0.55, 0.75)
			"fluid": cb.fluids[t["f"]] = rng.randf_range(0.15, 0.3)
			"align": cb.align = _pick(rng, [-1.0, 1.0]) * rng.randf_range(1.0, 2.2)
			"panel": for p in t["panels"]:
				if p in CarBuild.ITEMS: cb.panels[p]["wear"] = 0.9
				else: cb.panels[p].merge({"dent": rng.randf_range(0.45, 0.85), "rust": rng.randf_range(0.1, 0.5), "fade": 0.5}, true)
			"engine": e.items[t["type"]]["wear"] = 0.8
	e.refresh_health()
	var start := {}
	for s in cb.parts: if not s in spare: start[s] = [cb.parts[s]["id"], cb.parts[s]["wear"], cb.parts[s].get("rim", "")]
	for ty in e.items: start["m:" + ty] = [e.items[ty]["id"], e.items[ty]["wear"], ""]
	j["start"] = start
	var key := career.new_key(j["model"])
	j["car"] = key
	career.cars[key] = {"model": j["model"], "color": j["color"], "body": 1.0, "parts": {"gearbox": "gb_4", "diff": "df_373", "tires": "ti_street", "suspension": "su_std"}, "engine": e, "state": cb, "owner": j["id"]}
	career.sync(key)
	return true

static func of_car(key: String, career: Career) -> Dictionary:
	for j in career.world["jobs"]: if j.get("car", "") == key: return j
	return {}

## Lo que descuenta el cliente si el auto vuelve con piezas peores que las que traía.
static func penalty(j: Dictionary, career: Career) -> int:
	var c: Dictionary = career.cars[j["car"]]
	var eng: String = c["engine"].engine_id
	var out := 0.0
	for s in j["start"]:
		var was: Array = j["start"][s]
		var now: Dictionary = c["engine"].items.get(s.substr(2), {}) if s.begins_with("m:") else c["state"].parts.get(s, {})
		var a: float = Catalog.price(was[0], eng) * (1.0 - was[1]) + (Catalog.price(was[2], "") if was[2] != "" else 0)
		var b: float = 0.0 if now.is_empty() else Catalog.price(now["id"], eng) * (1.0 - now["wear"]) + (Catalog.price(now["rim"], "") if now.get("rim", "") != "" else 0)
		if a - b > a * 0.12 + 3.0: out += (a - b) * 1.5
	return int(out)

## Lo que falta para poder entregarlo.
static func pending(j: Dictionary, career: Career) -> Array:
	var c: Dictionary = career.cars[j["car"]]
	var out: Array = j["tasks"].filter(func(t): return not done(t, c)).map(func(t): return task_text(t, c["state"]))
	out.append_array(extras(j, career))
	return out

## Lo que no pidió el cliente pero impide entregarlo: piezas afuera, sin aceite, motor roto.
static func extras(j: Dictionary, career: Career) -> Array:
	var c: Dictionary = career.cars[j["car"]]
	var out: Array = c["state"].problems()
	for d in c["engine"].diagnose(): if d["sev"] == 2: out.append(d["text"])
	return out

static func deliver(j: Dictionary, career: Career) -> int: ## lo cobrado, o -1
	if not pending(j, career).is_empty(): return -1
	var pay := maxi(0, int(j["pay"]) - penalty(j, career)) - int(j.get("advance", 0))
	career.money += pay
	career.world["rep"] = int(career.world.get("rep", 0)) + 1
	career.stats["jobs"] += 1
	Season.add(career, 12)
	_close(j, career)
	return pay

static func drop(j: Dictionary, career: Career) -> void:
	career.world["rep"] = maxi(0, int(career.world.get("rep", 0)) - 1)
	career.money -= int(j.get("advance", 0))
	_close(j, career)

static func _close(j: Dictionary, career: Career) -> void:
	career.world["jobs"].erase(j)
	career.cars.erase(j["car"])
	if career.car_id == j["car"]: career.car_id = career.own_cars()[0]

## Los clientes se llevan el auto si se vence el plazo. Devuelve cuántos.
static func expire(career: Career) -> int:
	var day := int(career.world["day"])
	var late: Array = career.world["jobs"].filter(func(j): return j["until"] < day)
	for j in late: drop(j, career)
	career.world["jobs_seen"] = career.world["jobs_seen"].filter(func(id): return int(id.split(":")[1]) >= day - 1)
	return late.size()
