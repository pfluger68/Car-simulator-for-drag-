class_name CarBuild
extends RefCounted
## Todo lo que el auto tiene además del motor: ruedas, frenos, suspensión,
## fluidos, filtros y chapa, cada cosa con su desgaste.

const CORNERS := ["fl", "fr", "rl", "rr"]
const CORNER := {"fl": "delantera izquierda", "fr": "delantera derecha", "rl": "trasera izquierda", "rr": "trasera derecha"}
const BY_CORNER := ["arm", "shock", "spring", "disc", "pads", "caliper", "wheel"]
const LOOSE := ["muffler", "air_filter", "fuel_filter", "battery", "belt"]
## [tornillos, Nm]
const BOLTS := {"wheel": [5, 110], "caliper": [2, 95], "shock": [3, 55], "arm": [2, 85], "muffler": [2, 45], "battery": [2, 8]}
const DEFAULTS := {"arm": "ar_std", "shock": "sh_std", "spring": "es_std", "disc": "bd_std", "pads": "bp_std", "caliper": "bc_std", "wheel": "ti_street",
	"muffler": "mf_std", "air_filter": "af_std", "fuel_filter": "ff_std", "battery": "bt_std", "belt": "bl_std"}
const STAR := [0, 2, 4, 1, 3]
const DRAIN_NM := 30.0
const LITERS := 4.5

const PANEL_LABEL := {"hood": "Capot", "trunk": "Tapa trasera", "bumper_f": "Trompa y paragolpes delantero", "bumper_r": "Paragolpes trasero", "fender_l": "Guardabarros izquierdo", "fender_r": "Guardabarros derecho",
	"door_l": "Puerta izquierda", "door_r": "Puerta derecha", "door2_l": "Puerta trasera izquierda", "door2_r": "Puerta trasera derecha", "quarter_l": "Lateral trasero izquierdo", "quarter_r": "Lateral trasero derecho",
	"roof": "Techo y parantes", "sill": "Zócalos", "glass_f": "Parabrisas", "glass_r": "Luneta", "head_l": "Faro izquierdo", "head_r": "Faro derecho", "tail_l": "Luz trasera izquierda", "tail_r": "Luz trasera derecha"}
const ITEMS := ["glass_f", "glass_r", "head_l", "head_r", "tail_l", "tail_r"] # se cambian, no se chapean
## Precio de la pieza nueva como parte del precio del auto, y peso en el estado general.
const PANEL_COST := {"hood": [0.05, 1.4], "trunk": [0.045, 1.0], "bumper_f": [0.05, 1.2], "bumper_r": [0.04, 0.9], "fender_l": [0.035, 1.0], "fender_r": [0.035, 1.0], "door_l": [0.05, 1.2], "door_r": [0.05, 1.2],
	"door2_l": [0.045, 1.0], "door2_r": [0.045, 1.0], "quarter_l": [0.06, 1.1], "quarter_r": [0.06, 1.1], "roof": [0.07, 1.2], "sill": [0.03, 0.6], "glass_f": [0.03, 0.5], "glass_r": [0.025, 0.4], "head_l": [0.02, 0.3], "head_r": [0.02, 0.3], "tail_l": [0.014, 0.2], "tail_r": [0.014, 0.2]}
const STAGES := ["", "Chapa pelada", "Con masilla", "Con fondo"]
const HOLED := 0.7 # óxido a partir del cual la chapa está picada

var model := ""
var color := "#ffffff"
var parts := {}  # slot -> {"id", "wear", "bolts": [Nm], "rim" (sólo ruedas)}
var panels := {} # chapa -> {"dent", "rust", "fade", "stage", "color"}; vidrio o luz -> {"wear"}
var oil := {"level": 1.0, "life": 1.0, "plug": 30.0} # plug: Nm del tapón, -1 = afuera
var fluids := {"brake": 1.0, "coolant": 1.0}
var align := 0.0 # grados fuera de lugar
var dirt := 0.0
var seen := {}   # lo que ya se revisó
var design := {} # vinilo: {"kind", "col", "num"}. Vacío: como salió de fábrica

const DESIGNS := ["Liso", "Dos franjas", "Franja central", "Franja corrida", "Zócalo pintado", "Banda lateral", "Damero", "Flecha", "Bicolor"]

## Diseño que llega de un archivo o de otra PC, revisado.
static func clean_design(d: Variant) -> Dictionary:
	if not d is Dictionary or not (d.get("kind") is int or d.get("kind") is float): return {}
	var n: Variant = d.get("num", -1)
	return {"kind": clampi(int(d["kind"]), 0, DESIGNS.size() - 1), "col": d["col"] if d.get("col") is String and Color.html_is_valid(d["col"]) else "#e9e4d6", "num": clampi(int(n), -1, 99) if n is int or n is float else -1}

## Lo que se ve: el vinilo elegido o las franjas de fábrica.
func look() -> Dictionary:
	if not design.is_empty(): return design
	var c := Catalog.car(model)
	return clean_design(c["look"]) if c.has("look") else {"kind": 1 if c.get("stripes", false) else 0, "col": "#e9e4d6", "num": -1}

func _init(p_model := "") -> void: model = p_model

static func panel_names(id: String) -> Array:
	var out := PANEL_LABEL.keys()
	return out if int(Catalog.car(id).get("doors", 2)) == 4 else out.filter(func(p): return not p.begins_with("door2"))

static func slot_names() -> Array:
	var out := []
	for c in CORNERS: for t in BY_CORNER: out.append("%s_%s" % [t, c])
	return out + LOOSE

static func type_of(slot: String) -> String: return slot if slot in LOOSE else slot.get_slice("_", 0)
static func corner_of(slot: String) -> String: return slot.get_slice("_", 1) if slot.contains("_") and not slot in LOOSE else ""
static func part_type(slot: String) -> String: return "tires" if type_of(slot) == "wheel" else type_of(slot)
func drums() -> bool: return Catalog.car(model)["class"] in ["comun", "clasico"]

func label(slot: String) -> String:
	var t := type_of(slot)
	var c := corner_of(slot)
	if c == "": return Catalog.type_label(t)
	var n: String = {"arm": "Brazo", "shock": "Amortiguador", "spring": "Espiral", "disc": "Disco", "pads": "Pastillas", "caliper": "Cáliper", "wheel": "Rueda"}[t]
	if c[0] == "r" and drums(): n = {"disc": "Campana", "pads": "Cintas de freno", "caliper": "Cilindro de freno"}.get(t, n)
	var male: bool = n in ["Brazo", "Amortiguador", "Espiral", "Disco", "Cáliper", "Cilindro de freno"]
	if n in ["Pastillas", "Cintas de freno"]: return "%s %s" % [n, CORNER[c].replace("era", "eras").replace("quierda", "quierdas").replace("derecha", "derechas")]
	return "%s %s" % [n, CORNER[c] if not male else CORNER[c].replace("delantera", "delantero").replace("trasera", "trasero").replace("izquierda", "izquierdo").replace("derecha", "derecho")]

## Qué tiene que estar puesto antes que esta pieza.
func needs(slot: String) -> Array:
	var c := corner_of(slot)
	if c == "": return []
	var drum := c[0] == "r" and drums()
	var n: Array = {"arm": [], "shock": ["arm"], "spring": ["shock"], "caliper": ["arm"] if drum else ["pads"], "pads": ["caliper"] if drum else ["disc"], "disc": ["pads"] if drum else ["arm"], "wheel": ["arm", "shock", "spring", "disc", "pads", "caliper"]}[type_of(slot)]
	return n.map(func(t): return "%s_%s" % [t, c])

func missing(slot: String) -> Array: return needs(slot).filter(func(s): return not parts.has(s))
func holding(slot: String) -> Array: return parts.keys().filter(func(s): return slot in needs(s))

static func spec(slot: String) -> Array: return BOLTS.get(type_of(slot), [0, 0])

static func item(id: String, wear := 0.0, rim := "") -> Dictionary:
	var it := EngineBuild.new_item(id, "", 0.0, wear)
	if rim != "": it["rim"] = rim
	return it

func _fit(slot: String, it: Dictionary, tight: bool) -> void:
	var s := spec(slot)
	var b := []
	b.resize(s[0])
	b.fill(float(s[1]) if tight else 0.0)
	it["bolts"] = b
	parts[slot] = it

func install(slot: String, it: Dictionary) -> String:
	if parts.has(slot): return "Primero hay que sacar la que está puesta."
	if it["type"] != part_type(slot): return "Esa pieza no va ahí."
	var m := missing(slot)
	if not m.is_empty(): return "Antes hay que poner: %s." % label(m[0]).to_lower()
	_fit(slot, it, false)
	seen[slot] = true
	if type_of(slot) == "arm" or type_of(slot) == "shock": align = maxf(align, 0.9)
	if type_of(slot) == "caliper": fluids["brake"] = minf(fluids["brake"], 0.45) # entró aire: hay que purgar
	return ""

func remove(slot: String) -> Dictionary:
	if not parts.has(slot): return {"error": "Esa pieza no está puesta.", "item": {}}
	var h := holding(slot)
	if not h.is_empty(): return {"error": "Antes hay que sacar: %s." % label(h[0]).to_lower(), "item": {}}
	var it: Dictionary = parts[slot]
	it.erase("bolts")
	parts.erase(slot)
	return {"error": "", "item": it}

func next_bolt(slot: String) -> int:
	if not parts.has(slot): return -1
	var s := spec(slot)
	for k in s[0]:
		var i: int = STAR[k] if s[0] == 5 else k
		if absf(parts[slot]["bolts"][i] - s[1]) > s[1] * 0.15: return i
	return -1

func tighten(slot: String, i: int, nm: float) -> String:
	var s := spec(slot)
	var b: Array = parts[slot]["bolts"]
	if nm > s[1] * 1.5:
		b[i] = 0.0
		return "Te pasaste de torque y se barrió la rosca. Repasala y apretá a %d Nm." % s[1]
	var first := b.all(func(v): return v == 0.0)
	b[i] = nm
	if absf(nm - s[1]) > s[1] * 0.15: return "Quedó en %d Nm y van %d." % [int(nm), s[1]]
	if s[0] == 5 and not first:
		var n := (i + 1) % 5
		var p := (i + 4) % 5
		if (b[n] > 0.0) != (b[p] > 0.0) and b.count(0.0) == 3: return "Conviene en estrella, para que la rueda asiente pareja."
	return ""

func is_tight(slot: String) -> bool: return parts.has(slot) and next_bolt(slot) < 0
func wear(slot: String) -> float: return parts[slot]["wear"] if parts.has(slot) else 1.0
func part(slot: String) -> Dictionary: return Catalog.part(parts[slot]["id"]) if parts.has(slot) else {}
func rim(c: String) -> String: return parts["wheel_" + c].get("rim", "ri_chapa") if parts.has("wheel_" + c) else "ri_chapa"

## --- Chapa ---

func quality(p: String) -> float:
	var d: Dictionary = panels[p]
	if d.has("wear"): return 1.0 - d["wear"]
	var q: float = 1.0 - d["dent"] * 0.6 - d["rust"] * 0.65 - d["fade"] * 0.28 - (0.3 if d["stage"] > 0 else 0.0) - (0.08 if d["color"] != color else 0.0)
	return clampf(q, 0.0, 1.0)

func body() -> float:
	var a := 0.0
	var w := 0.0
	for p in panels:
		a += quality(p) * PANEL_COST[p][1]
		w += PANEL_COST[p][1]
	return a / maxf(w, 0.01)

func panel_price(p: String) -> int: return maxi(12, int(Catalog.car(model)["price"] * PANEL_COST[p][0] / 5.0) * 5)

const WORK := {"beat": 6, "weld": 22, "sand": 4, "putty": 5, "primer": 4, "paint": 11}
const WORK_LABEL := {"beat": "Sacar el bollo con martillo y tas", "weld": "Cortar lo picado y soldar un parche", "sand": "Lijar hasta la chapa sana", "putty": "Enmasillar y emparejar", "primer": "Dar fondo", "paint": "Pintar en cabina"}

## Próximo trabajo de chapa, o "" si está terminada.
func next_work(p: String) -> String:
	var d: Dictionary = panels[p]
	if d.has("wear"): return ""
	if d["dent"] > 0.12: return "beat"
	if d["rust"] > HOLED: return "weld"
	if d["rust"] > 0.02 or (d["stage"] == 0 and (d["dent"] > 0.0 or d["fade"] > 0.35)): return "sand"
	if d["stage"] == 1: return "putty" if d["dent"] > 0.0 else "primer"
	if d["stage"] == 2: return "primer"
	if d["stage"] == 3: return "paint"
	return ""

func work(p: String, what := "", col := "") -> String:
	var d: Dictionary = panels[p]
	if what == "": what = next_work(p)
	if what == "": return "Esa pieza está terminada."
	if what == "paint" and next_work(p) not in ["paint", ""]: return "Antes de pintar hay que terminar la chapa y dar fondo."
	elif what != "paint" and what != next_work(p): return "Primero va otra cosa: %s." % WORK_LABEL.get(next_work(p), "nada").to_lower()
	match what:
		"beat":
			d["dent"] = 0.08
			d["fade"] = maxf(d["fade"], 0.4)
		"weld":
			d["rust"] = 0.4
			d["dent"] = 0.08
		"sand":
			d["rust"] = 0.0
			d["fade"] = 0.0
			d["stage"] = 1
		"putty":
			d["dent"] = 0.0
			d["stage"] = 2
		"primer": d["stage"] = 3
		"paint":
			d["stage"] = 0
			d["fade"] = 0.0
			d["color"] = col if col != "" else color
	return ""

## Lo que falta gastar para dejar la pieza terminada.
func work_cost(p: String) -> int:
	if panels[p].has("wear"): return panel_price(p) if panels[p]["wear"] > 0.15 else 0
	var t := CarBuild.new(model)
	t.color = color
	t.panels = {p: panels[p].duplicate()}
	var n := 0
	while t.next_work(p) != "":
		n += WORK[t.next_work(p)]
		t.work(p)
	return n + (WORK["paint"] if panels[p]["color"] != color and n == 0 else 0)

func finish(p: String) -> void:
	if panels[p].has("wear"): panels[p]["wear"] = 0.0
	else:
		while next_work(p) != "": work(p)
		panels[p]["color"] = color
		panels[p]["fade"] = 0.0

func renew(p: String) -> void: ## la pieza nueva viene con fondo, sin pintar
	panels[p] = {"wear": 0.0} if p in ITEMS else {"dent": 0.0, "rust": 0.0, "fade": 0.0, "stage": 3, "color": color}

func polish() -> void:
	dirt = 0.0
	for p in panels.values(): if p.has("fade") and p["fade"] <= 0.45: p["fade"] = 0.0

## Golpe contra algo: abolla las piezas de ese lado. dir: x + izquierda, y + adelante.
func hit(speed: float, dir: Vector2) -> void:
	var k := clampf((speed - 2.0) * 0.045, 0.0, 0.7)
	if k <= 0.0: return
	var side := "l" if dir.x > 0.0 else "r"
	var list := []
	if absf(dir.y) > absf(dir.x): list = [["bumper_f", 1.0], ["hood", 0.6], ["head_" + side, 0.8], ["fender_" + side, 0.5]] if dir.y > 0.0 else [["bumper_r", 1.0], ["trunk", 0.7], ["tail_" + side, 0.8], ["quarter_" + side, 0.4]]
	else: list = [["door_" + side, 1.0], ["fender_" + side, 0.7], ["quarter_" + side, 0.6], ["door2_" + side, 0.8], ["sill", 0.3]]
	for q in list:
		if not panels.has(q[0]): continue
		var d: Dictionary = panels[q[0]]
		if d.has("wear"): d["wear"] = minf(1.0, d["wear"] + k * q[1])
		else: d["dent"] = minf(1.0, d["dent"] + k * q[1])
	if speed > 8.0: align = minf(3.0, align + (speed - 8.0) * 0.12)

## --- Efectos en el manejo ---

func brake_at(c: String) -> float:
	var k := 1.0
	for t in [["pads", 0.65], ["disc", 0.35], ["caliper", 0.4]]:
		var s: String = "%s_%s" % [t[0], c]
		if not parts.has(s): return 0.0
		k *= float(part(s)["stop"]) * (1.0 - t[1] * wear(s))
	return k * (0.6 + 0.4 * fluids["brake"])

func effects() -> Dictionary:
	var f := (brake_at("fl") + brake_at("fr")) / 2
	var r := (brake_at("rl") + brake_at("rr")) / 2
	var pull := (brake_at("fl") - brake_at("fr")) * 0.5
	var grip := 0.0
	var transfer := 0.0
	for c in CORNERS:
		var g := 1.0
		g *= 1.0 - 0.24 * pow(wear("wheel_" + c), 2)
		g *= float(Catalog.part(rim(c)).get("grip", 1.0))
		for t in ["shock", "spring", "arm"]:
			var s: String = "%s_%s" % [t, c]
			g *= float(part(s).get("grip", 0.9)) * (1.0 - (0.10 if t == "shock" else 0.05) * wear(s))
		grip += g / 4
		if c[0] == "r": transfer += float(part("shock_" + c).get("transfer", 0.8)) * (1.0 - 0.12 * wear("shock_" + c)) / 2
	grip *= 1.0 - 0.03 * minf(absf(align), 3.0)
	var power := 1.0
	for t in [["air_filter", 0.08], ["fuel_filter", 0.05], ["muffler", 0.03]]: power *= float(part(t[0]).get("power", 0.97)) * (1.0 - t[1] * wear(t[0]))
	return {"brake_f": f, "brake_r": r, "pull": pull + align * 0.03, "grip": grip, "transfer": transfer, "power": power, "film": lerpf(0.55, 1.0, oil["life"]) * clampf(oil["level"] / 0.6, 0.05, 1.0)}

## Motivos por los que el auto no puede salir.
func problems() -> Array:
	var out := []
	for s in slot_names():
		if not parts.has(s):
			if type_of(s) not in ["muffler", "air_filter"]: out.append("Falta: %s." % label(s).to_lower())
		elif type_of(s) in ["wheel", "caliper", "arm", "shock"] and not is_tight(s): out.append("Sin apretar: %s." % label(s).to_lower())
	if oil["plug"] < 0.0: out.append("El cárter está sin tapón.")
	elif oil["level"] < 0.5: out.append("No tiene aceite.")
	if fluids["coolant"] < 0.15: out.append("No tiene refrigerante.")
	if parts.has("battery") and wear("battery") > 0.9: out.append("La batería está muerta.")
	return out

## Desgaste por andar. km recorridos, freno 0..1 medio y arrastre de cubiertas.
func drive(km: float, braking: float, slide: float) -> void:
	for c in CORNERS:
		var front: bool = c[0] == "f"
		_use("wheel_" + c, km * (0.004 + slide * (0.02 if front else 0.05) + absf(align) * 0.004))
		_use("pads_" + c, km * braking * (0.10 if front else 0.05))
		_use("disc_" + c, km * braking * 0.02)
		_use("shock_" + c, km * 0.0015)
		_use("arm_" + c, km * 0.0012)
	_use("air_filter", km * 0.005)
	_use("fuel_filter", km * 0.003)
	_use("belt", km * 0.002)
	oil["life"] = maxf(0.0, oil["life"] - km * 0.006)
	fluids["brake"] = maxf(0.0, fluids["brake"] - km * 0.0015)
	dirt = minf(1.0, dirt + km * 0.02)

func _use(s: String, w: float) -> void:
	if parts.has(s): parts[s]["wear"] = minf(1.0, parts[s]["wear"] + w)

## --- Armar uno de la nada ---

## body: estado de la chapa 0..1. mech: desgaste mecánico 0..1.
static func generate(p_model: String, sd: int, p_body: float, mech: float, p_color := "", rims := "ri_chapa", tires := "ti_street") -> CarBuild:
	var b := CarBuild.new(p_model)
	b.color = p_color if p_color != "" else Catalog.car(p_model)["color"]
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for s in slot_names():
		var it := item(DEFAULTS[type_of(s)], clampf(mech * rng.randf_range(0.45, 1.5), 0.0, 1.0))
		if type_of(s) == "wheel":
			it = item(tires, it["wear"], rims)
		b._fit(s, it, true)
	b.oil["life"] = clampf(1.0 - mech * rng.randf_range(0.7, 1.6), 0.0, 1.0)
	b.oil["level"] = clampf(1.0 - mech * rng.randf_range(0.0, 0.45), 0.55, 1.0)
	b.fluids = {"brake": clampf(1.0 - mech * rng.randf_range(0.4, 1.2), 0.0, 1.0), "coolant": clampf(1.0 - mech * rng.randf_range(0.0, 0.8), 0.2, 1.0)}
	b.align = mech * rng.randf_range(-1.8, 1.8)
	b.dirt = clampf(1.0 - p_body, 0.0, 1.0)
	b._age(p_body, rng)
	return b

func _age(target: float, rng: RandomNumberGenerator) -> void:
	var raw := {}
	for p in panel_names(model): raw[p] = [pow(rng.randf(), 2.2) * 1.1, rng.randf_range(0.35, 1.25), rng.randf_range(0.6, 1.3)]
	var lo := 0.0
	var hi := 1.6
	for i in 18:
		var k := (lo + hi) / 2 if target < 0.995 else 0.0
		for p in raw:
			var r: Array = raw[p]
			panels[p] = {"wear": clampf(k * r[0] * 0.9, 0.0, 1.0)} if p in ITEMS else {"dent": clampf(k * r[0], 0.0, 0.9), "rust": clampf(k * r[1] - 0.12, 0.0, 0.95), "fade": clampf(k * r[2] * 1.4, 0.0, 1.0), "stage": 0, "color": color}
		if body() > target: lo = k
		else: hi = k

func to_dict() -> Dictionary:
	return {"model": model, "color": color, "parts": parts, "panels": panels, "oil": oil, "fluids": fluids, "align": align, "dirt": dirt, "seen": seen, "design": design}

static func from_dict(d: Dictionary) -> CarBuild:
	var b := CarBuild.new(d["model"])
	for k in ["color", "parts", "panels", "oil", "fluids", "align", "dirt", "seen"]: b.set(k, d[k])
	b.design = clean_design(d.get("design", {}))
	for p in b.panels.values(): if p.has("stage"): p["stage"] = int(p["stage"])
	return b
