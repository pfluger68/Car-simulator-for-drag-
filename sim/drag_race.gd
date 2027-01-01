class_name DragRace
extends RefCounted
## Largada con semáforo y planilla de tiempos. Los autos parten en x = 0 y el
## reloj de cada uno arranca cuando deja el haz, como en una pista real.

enum { STAGING, TREE, RUN, FINISHED }
const ROLLOUT := 0.30
const FINISH := 402.336
const MARKS := [18.288, 100.584, 201.168, 304.8, 402.336]
const MARK_NAMES := ["18 m", "100 m", "201 m", "305 m", "402 m"]
const AMBER := 0.5

var phase := STAGING
var tree_t := 0.0
var lanes := [] # {car, left, times, speed, foul, reaction, out, done}
var countdown := 0.0

func _init(cars: Array) -> void:
	for c in cars:
		lanes.append({"car": c, "started": false, "left": 0.0, "times": [], "speed": 0.0, "foul": false, "reaction": 0.0, "out": false, "done": false})

func start_tree(rng: RandomNumberGenerator) -> void:
	phase = TREE
	countdown = rng.randf_range(0.8, 1.8)
	tree_t = -countdown

func green_time() -> float: return AMBER * 3.0
func since_green() -> float: return tree_t - green_time() if phase >= TREE else -99.0
func ambers() -> int: ## 0..3 luces amarillas encendidas
	return clampi(int(floor(tree_t / AMBER)) + 1, 0, 3) if tree_t >= 0.0 and since_green() < 0.0 else 0

func update(dt: float) -> void:
	if phase < TREE: return
	tree_t += dt
	for l in lanes:
		var c: VehicleSim = l["car"]
		if l.get("remote", false): continue # esos tiempos los manda el otro jugador
		if not l["started"]:
			if c.x >= ROLLOUT:
				l["started"] = true
				l["left"] = tree_t
				l["reaction"] = since_green()
				l["foul"] = since_green() < 0.0
			continue
		if l["done"]: continue
		if absf(c.y) > 2.6: l["out"] = true
		while l["times"].size() < MARKS.size() and c.x - ROLLOUT >= MARKS[l["times"].size()]:
			var over: float = (c.x - ROLLOUT - MARKS[l["times"].size()]) / maxf(c.v, 1.0)
			l["times"].append(tree_t - l["left"] - over)
			if l["times"].size() == MARKS.size():
				l["speed"] = c.kmh()
				l["done"] = true
	if since_green() > 0.0: phase = maxi(phase, RUN)
	if lanes.all(func(l): return l["done"]) or since_green() > 45.0: phase = FINISHED

func total(i: int) -> float: ## tiempo desde la luz verde hasta la meta
	var l: Dictionary = lanes[i]
	return l["reaction"] + l["times"][-1] if l["done"] else INF

## Resultado de un carril para mandar por red.
func report(i: int) -> Dictionary:
	var l: Dictionary = lanes[i]
	return {"reaction": l["reaction"], "times": l["times"].duplicate(), "speed": l["speed"], "foul": l["foul"], "out": l["out"], "started": l["started"], "done": l["done"]}

func set_report(i: int, r: Dictionary) -> void:
	lanes[i].merge(r, true)

func winner() -> int:
	## -1 = todavía no hay ganador
	if lanes.size() < 2: return 0 if lanes[0]["done"] else -1
	return decide(lanes[0], lanes[1])

## Llegó a la meta sin falta y por su carril.
static func clean(r: Dictionary) -> bool: return r["done"] and not r["foul"] and not r["out"]

## Orden de llegada con varios autos: los limpios por tiempo desde la luz verde,
## después los que no llegaron y al final los que hicieron falta.
static func rank(reports: Array) -> Array:
	var key := func(i: int) -> Array:
		var r: Dictionary = reports[i]
		return [1 if r["foul"] or r["out"] else 0, r["reaction"] + r["times"][-1] if r["done"] and not r["times"].is_empty() else INF, i]
	var out := range(reports.size())
	out.sort_custom(func(a, b): return key.call(a) < key.call(b))
	return out

## Regla de la picada: la falta pierde; si no, gana quien cruza primero
## contando reacción más tiempo. 0, 1, o -1 si nadie llegó.
static func decide(a: Dictionary, b: Dictionary) -> int:
	var bad := [a["foul"] or a["out"], b["foul"] or b["out"]]
	if bad[0] != bad[1]: return 1 if bad[0] else 0
	var tot := [a, b].map(func(l): return l["reaction"] + l["times"][-1] if l["done"] and not l["times"].is_empty() else INF)
	if tot[0] == INF and tot[1] == INF: return -1
	return 0 if tot[0] <= tot[1] else 1
