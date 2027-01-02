class_name Traffic
extends RefCounted
## Tránsito. Cada vehículo sigue un horario fijo sobre un circuito cerrado, así
## todas las PC de una sala ven los mismos autos en el mismo lugar. Si algo lo
## frena, se atrasa por su cuenta ("lag") y después recupera el tiempo.

class Loop:
	var pts := PackedVector2Array()
	var s := PackedFloat32Array()   # distancia acumulada
	var t := PackedFloat32Array()   # tiempo acumulado
	var length := 0.0
	var period := 0.0

	func _init(center: PackedVector2Array, offset: float, limit: Callable) -> void:
		var c := _round(center)
		var n := c.size()
		for i in n:
			var a := (c[i] - c[posmod(i - 1, n)]).normalized()
			var b := (c[(i + 1) % n] - c[i]).normalized()
			var d := (a + b).normalized()
			# Se maneja por la derecha
			pts.append(c[i] + Vector2(-d.y, d.x) * offset / maxf(d.dot(a), 0.5))
		var v := PackedFloat32Array()
		v.resize(n)
		for i in n:
			var p := pts[posmod(i - 1, n)]
			var q := pts[(i + 1) % n]
			var turn := absf((pts[i] - p).angle_to(q - pts[i]))
			var r: float = maxf((p.distance_to(pts[i]) + pts[i].distance_to(q)) / 2.0 / maxf(turn, 0.0001), 4.0)
			v[i] = minf(limit.call(pts[i]), sqrt(2.6 * r))
		for k in 2 * n: # aceleración posible
			var i := k % n
			var j := (i + 1) % n
			v[j] = minf(v[j], sqrt(v[i] * v[i] + 2.0 * 1.6 * pts[i].distance_to(pts[j])))
		for k in range(2 * n - 1, -1, -1): # frenado previo
			var i := k % n
			var j := (i + 1) % n
			v[i] = minf(v[i], sqrt(v[j] * v[j] + 2.0 * 2.2 * pts[i].distance_to(pts[j])))
		for i in n + 1:
			s.append(length)
			t.append(period)
			if i == n: break
			var d := pts[i].distance_to(pts[(i + 1) % n])
			length += d
			period += d / ((v[i] + v[(i + 1) % n]) / 2.0)

	static func _round(c: PackedVector2Array) -> PackedVector2Array:
		var clean := PackedVector2Array()
		for p in c: if clean.is_empty() or clean[-1].distance_to(p) > 1.0: clean.append(p)
		if clean[0].distance_to(clean[-1]) < 1.0: clean.remove_at(clean.size() - 1)
		var out := PackedVector2Array()
		var n := clean.size()
		for i in n:
			var p := clean[i]
			var a := clean[posmod(i - 1, n)] - p
			var b := clean[(i + 1) % n] - p
			if absf(a.angle_to(-b)) < 0.35:
				out.append(p)
				continue
			var cut := minf(8.0, minf(a.length(), b.length()) * 0.45)
			for k in 7:
				var u := k / 6.0
				out.append((p + a.normalized() * cut).lerp(p, u).lerp(p.lerp(p + b.normalized() * cut, u), u))
		return out

	func dist_at(time: float) -> float:
		var q := fposmod(time, period)
		var i := clampi(t.bsearch(q, false) - 1, 0, pts.size() - 1)
		return lerpf(s[i], s[i + 1], (q - t[i]) / maxf(t[i + 1] - t[i], 0.0001))

	func speed_at(time: float) -> float:
		var i := clampi(t.bsearch(fposmod(time, period), false) - 1, 0, pts.size() - 1)
		return (s[i + 1] - s[i]) / maxf(t[i + 1] - t[i], 0.0001)

	func point(d: float) -> Vector2:
		d = fposmod(d, length)
		var i := clampi(s.bsearch(d, false) - 1, 0, pts.size() - 1)
		return pts[i].lerp(pts[(i + 1) % pts.size()], (d - s[i]) / maxf(s[i + 1] - s[i], 0.0001))

const NEAR := 320.0
const COLORS := ["#d9d6cc", "#8f959a", "#2e3338", "#7c2f28", "#2f4d6b", "#b9a679", "#4f6350", "#c7ccd0", "#6b5138", "#a9542e"]

var map: WorldMap
var loops: Array = []
var cars: Array = []   # {"loop", "phase", "lag", "k", "pos", "yaw", "v", "model", "color", "half", "near", "stuck"}
var _tick := 0

func _init(m: WorldMap) -> void:
	map = m
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldMap.SEED + 9
	var limit := func(p: Vector2) -> float: return 10.0 if map.in_town(p, 60.0) >= 0 else 23.0
	var r := map.roads.filter(func(q): return q["kind"] == "ruta")
	var ring := PackedVector2Array(r[0]["pts"])
	ring.append(Vector2(r[2]["pts"][0].x, r[0]["pts"][-1].y))
	ring.append_array(r[2]["pts"])
	var back := PackedVector2Array(r[1]["pts"])
	back.reverse()
	ring.append_array(back)
	ring.append(Vector2(r[1]["pts"][0].x, r[0]["pts"][0].y))
	_add(ring, 2.15, limit, 26, rng, false)
	for i in WorldMap.TOWNS.size():
		var t: Dictionary = WorldMap.TOWNS[i]
		var nx: int = t["nx"]
		var nz: int = t["nz"]
		var o: Vector2 = t["pos"] - Vector2(nx, nz) * WorldMap.BLOCK / 2.0
		var rects := [[0, 0, nx, nz], [1, 1, nx - 1, nz - 1], [0, 1, nx / 2 + 1, nz], [nx / 2, 0, nx, nz - 1]]
		if i >= WorldMap.OLD_TOWNS: rects = rects.slice(0, 1) # en los pueblos chicos circula poca gente
		for q in rects:
			if q[2] - q[0] < 1 or q[3] - q[1] < 1: continue
			var c := PackedVector2Array()
			for e in [[q[0], q[1]], [q[2], q[1]], [q[2], q[3]], [q[0], q[3]]]: c.append(o + Vector2(e[0], e[1]) * WorldMap.BLOCK)
			var n := maxi(1, int((q[2] - q[0] + q[3] - q[1]) / 5.0))
			_add(c, 2.5, limit, n, rng, true)

	for q in r.slice(3): # ida y vuelta entre pueblos, dando la vuelta a una manzana en cada punta
		var go: PackedVector2Array = q["pts"]
		if map.in_town(go[0], 2.0) < 0 or map.in_town(go[-1], 2.0) < 0: continue
		var c := go.duplicate()
		c.append_array(_turn(go[-1], go[-1] - go[-2]))
		var home := go.duplicate()
		home.reverse()
		c.append_array(home)
		c.append_array(_turn(go[0], go[0] - go[1]))
		_add(c, 2.15, limit, 3, rng, false)

func _turn(p: Vector2, dir: Vector2) -> PackedVector2Array: ## la manzana de la entrada, llegando con rumbo dir
	var n := Vector2(signf(dir.x), 0) if absf(dir.x) > absf(dir.y) else Vector2(0, signf(dir.y))
	var side := n.orthogonal().abs() * WorldMap.BLOCK
	n *= WorldMap.BLOCK
	return PackedVector2Array([p + n, p + n + side, p + side])

func _add(center: PackedVector2Array, offset: float, limit: Callable, count: int, rng: RandomNumberGenerator, town: bool) -> void:
	var models := ["tero", "nandu", "benteveo", "churrinche", "tero", "picaflor", "hornero", "calandria", "aguilucho", "chimango", "cardenal", "martineta", "cascarudo", "huron", "coipo"]
	for dir in 2:
		var c := center.duplicate()
		if dir == 1: c.reverse()
		var l := Loop.new(c, offset, limit)
		loops.append(l)
		for i in count:
			var model: String = models[rng.randi() % models.size()]
			if rng.randf() < 0.16: model = "colectivo" if town else "camion"
			cars.append({"loop": l, "phase": (i + rng.randf_range(-0.28, 0.28)) / count * l.period, "lag": 0.0, "k": 1.0, "pos": Vector2.INF, "yaw": 0.0, "v": 0.0, "near": false, "stuck": 0.0, "gap": 99.0,
				"model": model, "color": COLORS[rng.randi() % COLORS.size()], "half": Vector2(1.2, 4.3) if model in ["colectivo", "camion"] else Vector2(0.88, 2.2), "rank": rng.randf()})

## density: de noche circulan menos. people: puntos que hay que respetar, además de los autos.
func update(t: float, dt: float, focus: Vector2, people: Array, density := 1.0) -> void:
	_tick += 1
	var close := []
	for i in cars.size():
		var c: Dictionary = cars[i]
		if not c["near"] and c["pos"] != Vector2.INF and (i + _tick) % 20 != 0: continue
		var l: Loop = c["loop"]
		var time: float = t + c["phase"] - c["lag"]
		var d := l.dist_at(time)
		c["pos"] = l.point(d)
		var near: bool = c["pos"].distance_squared_to(focus) < NEAR * NEAR
		# Uno que no circula a esta hora sólo aparece o desaparece lejos de la vista
		if near and not c["near"] and c["rank"] > density: near = false
		c["near"] = near
		if not near:
			c["lag"] = 0.0
			c["k"] = 1.0
			continue
		c["d"] = d
		c["time"] = time
		var dir := l.point(d + 1.6) - l.point(d - 1.6)
		c["yaw"] = atan2(dir.x, dir.y)
		close.append(i)
	for n in close.size():
		var i: int = close[n]
		var c: Dictionary = cars[i]
		var l: Loop = c["loop"]
		var plan := l.speed_at(c["time"])
		if (i + _tick) % 6 == 0:
			var clear := _ahead(c, i, close, people, plan)
			c["gap"] = clear
		var want := clampf((c["gap"] - 3.0) / (plan * 1.1 + 1.0), 0.0, 1.0)
		if want >= 1.0 and c["lag"] > 0.0: want = 1.12
		c["k"] = move_toward(c["k"], want, dt * (1.6 if want < c["k"] else 0.5) * clampf(8.0 / plan, 0.4, 1.0))
		if want == 0.0 and c["gap"] < 1.0: c["k"] = move_toward(c["k"], 0.0, dt * 4.0)
		c["lag"] = maxf(0.0, c["lag"] + dt * (1.0 - c["k"]))
		c["brake"] = want < c["k"] - 0.05 or c["k"] < 0.05
		c["v"] = plan * c["k"]
		c["stuck"] = c["stuck"] + dt if c["k"] < 0.05 else 0.0

## Metros libres por delante del paragolpes.
func _ahead(c: Dictionary, me: int, close: Array, people: Array, plan: float) -> float:
	var l: Loop = c["loop"]
	var nose: float = c["half"].y
	var reach := plan * 1.4 + 9.0
	var list := []
	for p in people: if c["pos"].distance_to(p[0]) < reach + 8.0: list.append(p)
	for j in close:
		if j == me: continue
		var o: Dictionary = cars[j]
		if c["pos"].distance_to(o["pos"]) > reach + 8.0: continue
		# Dos que se esperan mutuamente: pasa primero el de número menor
		if c["stuck"] > 3.0 and o["stuck"] > 0.0 and me < j: continue
		var f := Vector2(sin(o["yaw"]), cos(o["yaw"]))
		for q in ([-0.7, 0.0, 0.7]): list.append([o["pos"] + f * o["half"].y * q, 1.0])
	if list.is_empty(): return 99.0
	var d := nose + 0.5
	while d < reach + nose:
		var p := l.point(c["d"] + d)
		for o in list: if p.distance_to(o[0]) < o[1] + c["half"].x - 0.1: return d - nose
		d += 1.5
	return 99.0

func boxes(p: Vector2, r: float) -> Array:
	var out := []
	for c in cars: if c["near"] and c["pos"].distance_to(p) < r: out.append({"c": c["pos"], "h": c["half"], "rot": c["yaw"]})
	return out
