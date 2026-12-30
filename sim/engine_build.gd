class_name EngineBuild
extends RefCounted
## Estado de armado de un motor: qué está puesto, con qué torque y con qué luces.
## No depende de la escena: se puede probar sin gráficos y mandar por red.

const ADJUST_DEFAULTS := {"ring_gap": 0.20, "cam_phase": 0.0, "lash": 0.0, "advance": 22.0, "jet": 100.0, "plug_gap": 0.6}
const ADJUSTS := {
	"ring_gap": {"label": "Luz entre puntas de aros", "unit": "mm", "min": 0.10, "max": 0.90, "step": 0.01, "slot": "rings"},
	"cam_phase": {"label": "Calado del árbol de levas", "unit": "°", "min": -8.0, "max": 8.0, "step": 1.0, "slot": "timing_set"},
	"lash": {"label": "Luz de válvulas", "unit": "mm", "min": 0.0, "max": 0.8, "step": 0.01, "slot": "valvetrain_0"},
	"advance": {"label": "Avance total de encendido", "unit": "°", "min": 10.0, "max": 50.0, "step": 1.0, "slot": "distributor"},
	"jet": {"label": "Pasaje de los chicleres", "unit": "%", "min": 70.0, "max": 140.0, "step": 1.0, "slot": "carb"},
	"plug_gap": {"label": "Luz de bujías", "unit": "mm", "min": 0.4, "max": 1.4, "step": 0.05, "slot": "spark_plugs_0"},
}

const TORQUE_TOL := 0.10     # tolerancia de apriete: ±10 %
const RELAXATION := 0.86     # torque que queda cuando la junta se asienta

var engine_id := ""
var items := {}      # tipo -> pieza (Dictionary) usada por ese juego
var installed := {}  # id de lugar -> {"bolts": [Nm], "faults": int, "stretched": int}
var adjust := ADJUST_DEFAULTS.duplicate()
var health := {"rings": 1.0, "bearings": 1.0, "valves": 1.0, "gasket": 1.0, "rods": 1.0}
var _slots: Array = []
var _by_id := {}

func _init(p_engine_id := "chingolo_l4", block := {}) -> void:
	engine_id = p_engine_id
	items["block"] = block if not block.is_empty() else new_item("block_std", engine_id)
	_make_slots()

var oil_film := 1.0 # estado del aceite; lo pone el auto
static var _uid := 0
static func new_item(part_id: String, p_engine := "", size := 0.0, wear := 0.0) -> Dictionary:
	_uid += 1
	var type: String = Catalog.part(part_id)["type"]
	return {"uid": "%d-%d" % [Time.get_ticks_usec(), _uid], "id": part_id, "type": type,
		"engine": "" if type in Catalog.CAR_TYPES else p_engine, "size": size, "wear": wear, "skim": 0.0, "used": false, "age": 0.0}

func def() -> Dictionary: return Catalog.engine(engine_id)
func dohc() -> bool: return def().get("dohc", false) # doble árbol de levas a la cabeza
func cylinders() -> int: return def()["banks"].size() * int(def()["per_bank"])
func mains() -> int: return int(def()["per_bank"]) + 1
func slots() -> Array: return _slots
func slot(id: String) -> Dictionary: return _by_id[id]
func has_slot(id: String) -> bool: return installed.has(id)
func item_part(type: String) -> Dictionary:
	return Catalog.part(items[type]["id"]) if items.has(type) else {}

func _add(id: String, type: String, needs: Array, flip := false, bolts := 0, spec := 0.0, opts := {}) -> void:
	var s := {"id": id, "type": type, "needs": needs, "flip": flip, "bolts": bolts, "spec": spec, "index": 0, "bank": 0, "label": Catalog.type_label(type)}
	s.merge(opts, true)
	_slots.append(s)
	_by_id[id] = s

func _make_slots() -> void:
	_slots.clear()
	_by_id.clear()
	var d := def()
	var nb: int = d["banks"].size()
	var per := int(d["per_bank"])
	var n := cylinders()
	_add("main_bearings", "main_bearings", [], true)
	_add("crank", "crank", ["main_bearings"], true)
	var mains_ids := []
	for i in mains():
		_add("main_cap_%d" % i, "main_caps", ["crank"], true, 2, d["torque"]["main"], {"index": i, "label": "Tapa de bancada %d" % (i + 1)})
		mains_ids.append("main_cap_%d" % i)
	var ohc := dohc()
	if not ohc: _add("cam", "cam", mains_ids)
	_add("rod_bearings", "rod_bearings", mains_ids)
	_add("rings", "rings", ["rod_bearings"])
	var rods := []
	for i in n:
		_add("piston_%d" % i, "pistons", ["rings"], false, 0, 0.0, {"index": i, "bank": i / per if nb > 1 else 0, "label": "Pistón y biela %d" % (i + 1)})
	for i in n:
		_add("rod_cap_%d" % i, "rod_caps", ["piston_%d" % i], true, 2, d["torque"]["rod"], {"index": i, "label": "Tapa de biela %d" % (i + 1)})
		rods.append("rod_cap_%d" % i)
	var add_front := func(cams: Array) -> void:
		_add("timing_set", "timing_set", cams + ["crank"])
		_add("timing_cover", "timing_cover", ["timing_set"])
	if not ohc: add_front.call(["cam"])
	_add("oil_pump", "oil_pump", mains_ids, true)
	if not ohc: _add("oil_pan", "oil_pan", rods + ["oil_pump", "timing_cover"], true)
	var heads := []
	var bridges := []
	for b in nb:
		var suffix := "" if nb == 1 else (" izquierda" if b == 0 else " derecha")
		var ps := []
		for i in per:
			ps.append("piston_%d" % (b * per + i))
		var o := {"bank": b}
		_add("head_gasket_%d" % b, "head_gasket", ps, false, 0, 0.0, o.merged({"label": "Junta de tapa" + suffix}))
		_add("head_%d" % b, "head", ["head_gasket_%d" % b], false, per * 2 + 2, d["torque"]["head"], o.merged({"label": "Tapa de cilindros" + suffix}))
		_add("valvetrain_%d" % b, "valvetrain", ["head_%d" % b] + ([] if ohc else ["cam"]), false, 0, 0.0, o.merged({"label": ("Válvulas y botadores" if ohc else "Tren de válvulas") + suffix}))
		if ohc:
			_add("cam_%d" % b, "cam", ["valvetrain_%d" % b], false, 0, 0.0, o.merged({"label": "Árboles de levas" + suffix}))
			for i in per:
				_add("cam_cap_%d_%d" % [b, i], "cam_caps", ["cam_%d" % b], false, 4, d["torque"]["cam"], {"bank": b, "index": i, "label": "Puente de levas %d" % (b * per + i + 1)})
				bridges.append("cam_cap_%d_%d" % [b, i])
		else: _add("valve_cover_%d" % b, "valve_cover", ["valvetrain_%d" % b], false, 0, 0.0, o.merged({"label": "Tapa de válvulas" + suffix}))
		heads.append("head_%d" % b)
	if ohc:
		add_front.call(bridges)
		for b in nb: _add("valve_cover_%d" % b, "valve_cover", ["timing_cover"], false, 0, 0.0, {"bank": b, "label": "Tapa de válvulas" + ("" if nb == 1 else (" izquierda" if b == 0 else " derecha"))})
		_add("oil_pan", "oil_pan", rods + ["oil_pump", "timing_cover"], true)
	_add("intake", "intake", heads.duplicate())
	_add("carb", "carb", ["intake"])
	for b in nb:
		_add("header_%d" % b, "header", ["head_%d" % b], false, 0, 0.0, {"bank": b, "label": "Escape" + ("" if nb == 1 else (" izquierdo" if b == 0 else " derecho"))})
		if b == nb - 1 and d.get("turbo", false): _add("turbo", "turbo", ["header_0", "carb"])
		_add("spark_plugs_%d" % b, "spark_plugs", ["head_%d" % b], false, 0, 0.0, {"bank": b, "label": "Bujías" + ("" if nb == 1 else (" lado izquierdo" if b == 0 else " lado derecho"))})
	_add("distributor", "distributor", bridges if ohc else ["cam"])
	_add("water_pump", "water_pump", ["timing_cover"])
	_add("alternator", "alternator", ["timing_cover"])
	_add("damper", "damper", ["water_pump", "alternator"])
	_add("flywheel", "flywheel", ["crank"] + mains_ids)
	_add("clutch", "clutch", ["flywheel"])
	_add("starter", "starter", ["flywheel"])
	_add("oil_filter", "oil_filter", ["oil_pan"])

## --- Montaje ---

## Tipo de pieza que ocupa un lugar ("rod_caps" viene con las bielas).
func set_type(slot_id: String) -> String:
	var t: String = _by_id[slot_id]["type"]
	return "pistons" if t == "rod_caps" else "head" if t == "cam_caps" else t

func missing_needs(slot_id: String) -> Array:
	return _by_id[slot_id]["needs"].filter(func(n): return not installed.has(n))

func dependents(slot_id: String) -> Array:
	return installed.keys().filter(func(o): return slot_id in _by_id[o]["needs"])

func can_place(slot_id: String) -> bool:
	return not installed.has(slot_id) and missing_needs(slot_id).is_empty()

## Devuelve "" si se pudo, o el motivo por el que la pieza no entra.
func install(slot_id: String, item := {}) -> String:
	if installed.has(slot_id):
		return "Eso ya está puesto."
	var miss := missing_needs(slot_id)
	if not miss.is_empty():
		return "Primero va: %s." % _by_id[miss[0]]["label"].to_lower()
	var type := set_type(slot_id)
	if not items.has(type):
		if item.is_empty():
			return "No tenés %s para este motor." % Catalog.type_label(type).to_lower()
		if item["type"] != type or item["engine"] != engine_id:
			return "Esa pieza no corresponde a este motor."
		if item["used"] and Catalog.part(item["id"]).get("single_use", false):
			return "La junta ya fue apretada una vez: hay que poner una nueva."
		if type == "pistons" and item["size"] > items["block"]["size"] + 0.01:
			return "El pistón +%.2f no entra: hay que rectificar los cilindros a esa medida." % item["size"]
		if type == "valvetrain" and items.has("cam") and Catalog.part(items["cam"]["id"])["lift"] > Catalog.part(item["id"])["max_lift"]:
			return "Los resortes hacen tope con %.1f mm de alzada. Necesitás un tren de válvulas mejor o una leva más mansa." % Catalog.part(items["cam"]["id"])["lift"]
		if type == "cam" and items.has("valvetrain") and Catalog.part(item["id"])["lift"] > Catalog.part(items["valvetrain"]["id"])["max_lift"]:
			return "Con esta leva los resortes hacen tope. Necesitás un tren de válvulas mejor o una leva más mansa."
		items[type] = item
		if type == "rings":
			adjust["ring_gap"] = 0.20
	var bolts := []
	bolts.resize(_by_id[slot_id]["bolts"])
	bolts.fill(0.0)
	installed[slot_id] = {"bolts": bolts, "faults": 0, "stretched": 0}
	return ""

## Devuelve {"error": String, "item": Dictionary}. "item" trae la pieza cuando
## se sacó el último componente de ese juego.
func remove(slot_id: String) -> Dictionary:
	if not installed.has(slot_id):
		return {"error": "Ahí no hay nada puesto.", "item": {}}
	var deps := dependents(slot_id)
	if not deps.is_empty():
		return {"error": "Primero sacá: %s." % _by_id[deps[0]]["label"].to_lower(), "item": {}}
	if _by_id[slot_id]["type"] == "head":
		items["head_gasket"]["used"] = items["head_gasket"]["used"] or installed[slot_id]["bolts"].any(func(t): return t > 0.0)
	installed.erase(slot_id)
	var type := set_type(slot_id)
	for o in installed:
		if set_type(o) == type:
			return {"error": "", "item": {}}
	var it: Dictionary = items[type]
	items.erase(type)
	return {"error": "", "item": it}

func bolt_rank(slot_id: String, bolt: int) -> int:
	## 0 = centro. En la tapa se aprieta del centro hacia afuera.
	var s: Dictionary = _by_id[slot_id]
	if s["type"] != "head":
		return 0
	var cols: int = s["bolts"] / 2
	return int(floor(absf((bolt / 2) - (cols - 1) / 2.0)))

## Aprieta un tornillo a "nm". Devuelve un aviso o "".
func tighten(slot_id: String, bolt: int, nm: float) -> String:
	var s: Dictionary = _by_id[slot_id]
	var st: Dictionary = installed[slot_id]
	var prev: float = st["bolts"][bolt]
	if nm <= prev:
		return "El tornillo ya tiene %d Nm." % int(prev)
	var msg := ""
	if s["type"] == "head":
		var rank := bolt_rank(slot_id, bolt)
		for i in s["bolts"]:
			if bolt_rank(slot_id, i) < rank and st["bolts"][i] < nm * 0.6:
				msg = "Fuera de orden: se aprieta del centro hacia afuera."
		if nm - prev > s["spec"] * 0.75:
			msg = "Demasiado de una sola vez: la tapa se aprieta en etapas."
		if msg != "":
			st["faults"] += 1
	if nm > s["spec"] * 1.3 and prev <= s["spec"] * 1.3:
		st["stretched"] += 1
		msg = "Te pasaste de torque: el tornillo se estiró."
	st["bolts"][bolt] = nm
	return msg

func next_bolt(slot_id: String) -> Dictionary:
	## Próximo tornillo y torque según el procedimiento, o {} si está terminado.
	var s: Dictionary = _by_id[slot_id]
	if s["bolts"] == 0 or not installed.has(slot_id):
		return {}
	var stages := [0.5, 1.0] if s["type"] == "head" else [1.0]
	var order := range(s["bolts"])
	order.sort_custom(func(a, b): return [bolt_rank(slot_id, a), a] < [bolt_rank(slot_id, b), b])
	for f in stages:
		for i in order:
			if installed[slot_id]["bolts"][i] < s["spec"] * f * (1.0 - TORQUE_TOL):
				return {"bolt": i, "nm": round(s["spec"] * f)}
	return {}

func clamp_quality(slot_id: String) -> float:
	## 1 = apriete perfecto. Baja por falta de torque, mal orden y estiramiento.
	var s: Dictionary = _by_id[slot_id]
	if s["bolts"] == 0:
		return 1.0
	if not installed.has(slot_id):
		return 0.0
	var st: Dictionary = installed[slot_id]
	var low := 1.0
	var sum := 0.0
	var over := 0
	for t in st["bolts"]:
		var r := clampf(t / (s["spec"] * (1.0 - TORQUE_TOL)), 0.0, 1.0)
		if t > s["spec"] * (1.0 + TORQUE_TOL): over += 1
		sum += r
		low = minf(low, r)
	var q: float = 0.5 * low + 0.5 * sum / s["bolts"]
	return clampf(q - 0.025 * st["faults"] - 0.12 * st["stretched"] - 0.015 * over, 0.0, 1.0)

func type_quality(type: String) -> float:
	var q := 1.0
	for s in _slots:
		if s["type"] == type:
			q = minf(q, clamp_quality(s["id"]))
	return q

## Las juntas comunes se asientan la primera vez que el motor trabaja y los
## tornillos de la tapa pierden tensión. Las multilámina no lo necesitan.
func heat_cycle() -> void:
	if not item_part("head_gasket").get("retorque", false): return
	for s in _slots:
		if s["type"] != "head" or not installed.has(s["id"]): continue
		var st: Dictionary = installed[s["id"]]
		if st.get("settled", false): continue
		st["settled"] = true
		st["bolts"] = st["bolts"].map(func(t): return t * RELAXATION)

func needs_retorque(slot_id: String) -> bool:
	return installed.has(slot_id) and installed[slot_id].get("settled", false) and not next_bolt(slot_id).is_empty()

## --- Mediciones (mm) ---

func bore() -> float: return def()["bore"] + items["block"]["size"]

func piston_clearance() -> float:
	if not items.has("pistons"): return -1.0
	return 0.045 + items["block"]["wear"] + items["block"]["size"] - items["pistons"]["size"] + items["pistons"]["wear"] * 0.08

func ring_gap() -> float:
	if not items.has("rings"): return -1.0
	return adjust["ring_gap"] + PI * (items["block"]["wear"] + items["block"]["size"] - items["rings"]["size"]) + items["rings"]["wear"] * 0.6

func ring_gap_spec() -> Array: return [snappedf(def()["bore"] * 0.0036, 0.01), snappedf(def()["bore"] * 0.0052, 0.01)]

func main_clearance() -> float: return _journal("main_bearings", 0.042)
func rod_clearance() -> float: return _journal("rod_bearings", 0.038)
func _journal(type: String, base: float) -> float:
	if not items.has(type) or not items.has("crank"): return -1.0
	return base + items["crank"]["wear"] + items["crank"]["size"] - items[type]["size"] + items[type]["wear"] * 0.08

const MAX_WARP := 0.05 # alabeo máximo del plano de la tapa

func head_warp() -> float:
	return float(items["head"].get("warp", 0.0)) if items.has("head") else 0.0

func displacement() -> float: ## litros
	var b := bore() / 1000.0
	return PI / 4.0 * b * b * def()["stroke"] / 1000.0 * cylinders() * 1000.0

func compression() -> float:
	if not (items.has("pistons") and items.has("head") and items.has("head_gasket")): return 0.0
	var area := PI / 4.0 * pow(bore() / 10.0, 2)
	var swept: float = area * def()["stroke"] / 10.0
	var scale: float = swept / 500.0
	var vc: float = def()["chamber_cc"] + def()["deck_cc"] - items["head"]["skim"] * area * 0.08
	vc += item_part("head_gasket")["thickness"] / 10.0 * area - item_part("pistons")["dome"] * scale
	return swept / maxf(vc, 5.0) + 1.0

## --- Guía y diagnóstico ---

func next_step() -> Dictionary:
	## {"kind": "bolt"|"place"|"adjust"|"done", ...}
	for s in _slots:
		var id: String = s["id"]
		if installed.has(id):
			var nb := next_bolt(id)
			if not nb.is_empty():
				return {"kind": "bolt", "slot": id, "bolt": nb["bolt"], "nm": nb["nm"], "text": ("Reapretá %s a %d Nm, la junta ya se asentó" if needs_retorque(id) else "Apretá %s a %d Nm") % [s["label"].to_lower(), int(nb["nm"])]}
			if id == "rings" and not installed.has("piston_0") and ring_gap() < ring_gap_spec()[0]:
				return {"kind": "adjust", "slot": id, "adjust": "ring_gap", "text": "Abrí la luz de los aros a %.2f mm antes de poner los pistones" % suggested("ring_gap")}
		elif missing_needs(id).is_empty():
			return {"kind": "place", "slot": id, "text": "Colocá %s" % s["label"].to_lower()}
	for a in ["lash", "advance", "jet", "plug_gap"]:
		if not adjust_ok(a):
			return {"kind": "adjust", "slot": ADJUSTS[a]["slot"], "adjust": a, "text": "Regulá: %s" % ADJUSTS[a]["label"].to_lower()}
	return {"kind": "done", "text": "Motor terminado. Probalo en el banco."}

func suggested(a: String) -> float:
	match a:
		"ring_gap": return snappedf((ring_gap_spec()[0] + ring_gap_spec()[1]) / 2.0 - (ring_gap() - adjust["ring_gap"]), 0.01)
		"lash": return 0.30
		"advance": return floorf(EngineModel.safe_advance(self))
		"jet": return round(EngineModel.ideal_jet(self))
		"plug_gap": return 0.8
	return 0.0

func adjust_ok(a: String) -> bool:
	var tol: float = {"ring_gap": 0.08, "cam_phase": 3.0, "lash": 0.06, "advance": 5.0, "jet": 5.0, "plug_gap": 0.16}[a]
	return absf(adjust[a] - suggested(a)) <= tol

func complete() -> bool: return installed.size() == _slots.size()

func diagnose() -> Array:
	## Lista de {"sev": 0 dato | 1 atención | 2 no arranca, "text": String}
	var out := []
	var missing := _slots.filter(func(s): return not installed.has(s["id"]))
	if not missing.is_empty():
		out.append({"sev": 2, "text": "Faltan %d componentes. El próximo: %s." % [missing.size(), next_missing_label().to_lower()]})
		return out
	if main_clearance() < 0.01 or rod_clearance() < 0.01:
		out.append({"sev": 2, "text": "El cigüeñal no gira: los cojinetes son de una submedida que no corresponde al rectificado."})
	if adjust["lash"] < 0.04:
		out.append({"sev": 2, "text": "Las válvulas no cierran: falta dar luz a los balancines."})
	if piston_clearance() > 0.13:
		out.append({"sev": 1, "text": "Pistones flojos (%.2f mm). Pierde compresión y golpea." % piston_clearance()})
	if ring_gap() < ring_gap_spec()[0] - 0.02:
		out.append({"sev": 1, "text": "Aros con poca luz (%.2f mm): al calentarse se tocan y rayan el cilindro." % ring_gap()})
	elif ring_gap() > ring_gap_spec()[1] + 0.12:
		out.append({"sev": 1, "text": "Aros muy abiertos (%.2f mm): pasa compresión al cárter." % ring_gap()})
	if main_clearance() > 0.085 or rod_clearance() > 0.085:
		out.append({"sev": 1, "text": "Presión de aceite baja: hay demasiada luz en los cojinetes."})
	for t in [["cam_caps", "puentes de levas"], ["main_caps", "bancada"], ["rod_caps", "biela"], ["head", "tapa de cilindros"]]:
		var q := type_quality(t[0])
		if q < 0.9:
			out.append({"sev": 1, "text": "Apriete deficiente en %s (%d %%)." % [t[1], int(q * 100)]})
	if head_warp() > MAX_WARP:
		out.append({"sev": 1, "text": "Tapa de cilindros alabeada (%.2f mm, máximo 0,05): la junta va a terminar soplando." % head_warp()})
	if _slots.any(func(s): return needs_retorque(s["id"])):
		out.append({"sev": 1, "text": "La junta se asentó con el calor: hay que reapretar la tapa de cilindros."})
	var k := EngineModel.knock(self)
	if k > 0.0:
		out.append({"sev": 1, "text": "Pistonea: bajá el avance, o bajá la compresión con una junta más gruesa."})
	var jr: float = adjust["jet"] / EngineModel.ideal_jet(self)
	if jr < 0.94: out.append({"sev": 1, "text": "Bujías blancas: mezcla pobre, subí los chicleres."})
	elif jr > 1.07: out.append({"sev": 1, "text": "Bujías negras: mezcla rica, bajá los chicleres."})
	if not adjust_ok("lash") and adjust["lash"] >= 0.04:
		out.append({"sev": 1, "text": "Luz de válvulas fuera de medida (va 0,30 mm)."})
	if absf(adjust["cam_phase"]) > 5.0:
		out.append({"sev": 1, "text": "El árbol de levas está muy corrido de su marca."})
	var names := {"rings": "aros", "bearings": "cojinetes", "valves": "válvulas", "gasket": "junta de tapa", "rods": "bielas"}
	for h in health:
		if health[h] <= 0.0: out.append({"sev": 2, "text": "Motor roto: %s. Hay que desarmar y cambiar." % names[h]})
		elif health[h] < 0.6: out.append({"sev": 1, "text": "Desgaste avanzado en %s." % names[h]})
	return out

func next_missing_label() -> String:
	for s in _slots:
		if can_place(s["id"]): return s["label"]
	return ""

func can_start() -> bool:
	return not diagnose().any(func(d): return d["sev"] == 2)

## Pasa el daño acumulado a las piezas cuando se desarma.
func apply_health_to(type: String, item: Dictionary) -> void:
	var h: String = {"rings": "rings", "main_bearings": "bearings", "rod_bearings": "bearings", "valvetrain": "valves", "head_gasket": "gasket", "pistons": "rods"}.get(type, "")
	if h != "":
		item["wear"] = maxf(item["wear"], 1.0 - health[h])

## La salud vuelve al colocar piezas nuevas de ese grupo.
func refresh_health() -> void:
	var m := {"rings": ["rings"], "bearings": ["main_bearings", "rod_bearings"], "valves": ["valvetrain"], "gasket": ["head_gasket"], "rods": ["pistons"]}
	for h in m:
		var w := 0.0
		for t in m[h]:
			if items.has(t): w = maxf(w, items[t]["wear"])
		health[h] = 1.0 - w

func to_dict() -> Dictionary:
	return {"engine_id": engine_id, "items": items, "installed": installed, "adjust": adjust, "health": health}

static func from_dict(d: Dictionary) -> EngineBuild:
	var b := EngineBuild.new(d["engine_id"], d["items"]["block"])
	b.items = d["items"]
	b.installed = d["installed"]
	b._update()
	b.adjust = ADJUST_DEFAULTS.merged(d["adjust"], true)
	b.health = d["health"]
	return b

var orphans := [] # piezas de partidas viejas que quedaron sin lugar

## Pone al día un armado guardado antes de que existieran el alternador, el
## arranque y los árboles de levas a la cabeza.
func _update() -> void:
	var fill := func(id: String) -> void:
		var bolts := []
		bolts.resize(_by_id[id]["bolts"])
		bolts.fill(_by_id[id]["spec"])
		installed[id] = {"bolts": bolts, "faults": 0, "stretched": 0}
	for q in [["damper", "alternator", "al_std"], ["flywheel", "starter", "st_std"]]:
		if installed.has(q[0]) and not items.has(q[1]):
			items[q[1]] = new_item(q[2], engine_id)
			fill.call(q[1])
	if dohc() and installed.has("cam"):
		for b in def()["banks"].size():
			if not installed.has("valvetrain_%d" % b): continue
			fill.call("cam_%d" % b)
			for i in int(def()["per_bank"]): fill.call("cam_cap_%d_%d" % [b, i])
	for id in installed.keys(): if not _by_id.has(id): installed.erase(id)
	var again := true
	while again: # nada puede quedar apoyado en el aire
		again = false
		for id in installed.keys():
			if not missing_needs(id).is_empty():
				installed.erase(id)
				again = true
	var used := {"block": true}
	for id in installed: used[set_type(id)] = true
	for t in items.keys():
		if not used.has(t):
			orphans.append(items[t])
			items.erase(t)

## Cuánta mugre muestra una pieza, de 0 a 1.
func age(type: String) -> float:
	if not items.has(type): return 0.0
	return float(items[type].get("age", 1.0 - float(health.values().min())))
