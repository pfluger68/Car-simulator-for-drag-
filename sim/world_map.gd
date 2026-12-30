class_name WorldMap
extends RefCounted
## El mapa: tres pueblos, rutas, caminos de tierra y lugares para revisar.
## Sale todo de una semilla fija, así es igual en todas las PC de una sala.
## Coordenadas en metros: Vector2(x, z).

const SEED := 47
const HALF := 4600.0
const CELL := 64.0
const TOWNS := [
	{"id": "quebracho", "name": "Villa Quebracho", "pos": Vector2(-2700, 2100), "nx": 5, "nz": 4, "tall": 0.15},
	{"id": "pampero", "name": "Puerto Pampero", "pos": Vector2(2800, 1500), "nx": 8, "nz": 7, "tall": 0.5},
	{"id": "colonia", "name": "Colonia El Hornero", "pos": Vector2(300, -2900), "nx": 4, "nz": 3, "tall": 0.05}]
const BLOCK := 92.0
const STREET := 11.0
const KINDS := {
	"granja": {"label": "Granja", "r": 62.0, "cars": 2}, "casa": {"label": "Casa abandonada", "r": 34.0, "cars": 1},
	"desarmadero": {"label": "Desarmadero", "r": 58.0, "cars": 6}, "corralon": {"label": "Corralón de grúas", "r": 50.0, "cars": 5},
	"estancia": {"label": "Estancia", "r": 75.0, "cars": 2}, "clasicos": {"label": "Concesionaria de clásicos", "r": 34.0, "cars": 4},
	"taller": {"label": "Tu taller", "r": 30.0, "cars": 0}, "pista": {"label": "Pista de picadas", "r": 45.0, "cars": 0}}

static var _one: WorldMap
static func get_map() -> WorldMap:
	if _one == null: _one = WorldMap.new()
	return _one

var roads: Array = []    # {"kind": "ruta"|"tierra"|"calle", "pts": PackedVector2Array, "w": ancho}
var pois: Array = []     # {"id", "kind", "name", "pos", "rot", "r"}
var solids: Array = []   # {"c", "h" (medias), "rot", "tall", "kind", "tint"}
var _low := FastNoiseLite.new()
var _hill := FastNoiseLite.new()
var _tint := FastNoiseLite.new()
var _road_grid := {}
var _solid_grid := {}
var _town_h := []

func _init() -> void:
	_low.seed = SEED
	_low.frequency = 0.00032
	_low.fractal_octaves = 2
	_hill.seed = SEED + 1
	_hill.frequency = 0.0022
	_hill.fractal_octaves = 3
	_tint.seed = SEED + 2
	_tint.frequency = 0.006
	for t in TOWNS: _town_h.append(_low.get_noise_2dv(t["pos"]) * 34.0)
	_make_roads()
	_make_pois()
	_make_buildings()
	_make_streets()

## --- Terreno ---

func _base(p: Vector2) -> float:
	var h := _low.get_noise_2dv(p) * 34.0
	for i in TOWNS.size():
		var d: float = p.distance_to(TOWNS[i]["pos"])
		var r := town_radius(i)
		if d < r + 420.0: h = lerpf(_town_h[i], h, smoothstep(r, r + 420.0, d))
	return h

static func town_radius(i: int) -> float:
	return Vector2(TOWNS[i]["nx"], TOWNS[i]["nz"]).length() * BLOCK / 2.0 + 30.0

func height(p: Vector2) -> float:
	var base := _base(p)
	var d := road_distance(p, 160.0)
	var pd := 999.0
	for q in pois: pd = minf(pd, p.distance_to(q["pos"]) - q["r"])
	var m := smoothstep(28.0, 160.0, d) * smoothstep(0.0, 110.0, pd)
	for i in TOWNS.size(): m *= smoothstep(town_radius(i), town_radius(i) + 200.0, p.distance_to(TOWNS[i]["pos"]))
	if m <= 0.0: return base
	return base + m * (_hill.get_noise_2dv(p) * 0.5 + 0.35) * 26.0

func road_distance(p: Vector2, reach := 60.0) -> float: return nearest_road(p, reach)["d"]

## {"d": distancia al eje, "w": ancho, "kind", "on": bool}
func nearest_road(p: Vector2, reach := 60.0) -> Dictionary:
	var best := {"d": reach, "w": 0.0, "kind": "", "on": false}
	var n := int(ceil(reach / CELL))
	var c := Vector2i((p / CELL).floor())
	for gx in range(c.x - n, c.x + n + 1):
		for gz in range(c.y - n, c.y + n + 1):
			for s in _road_grid.get(Vector2i(gx, gz), []):
				var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
				var d := p.distance_to(q)
				if d < best["d"]:
					best["d"] = d
					best["w"] = s[2]
					best["kind"] = s[3]
	best["on"] = best["d"] <= best["w"] / 2.0
	return best

func in_town(p: Vector2, margin := 0.0) -> int:
	for i in TOWNS.size():
		var t: Dictionary = TOWNS[i]
		var q: Vector2 = (p - t["pos"]).abs()
		if q.x < t["nx"] * BLOCK / 2.0 + margin and q.y < t["nz"] * BLOCK / 2.0 + margin: return i
	return -1

## Color del suelo: mosaico de lotes sembrados, pastura y tierra.
func ground_color(p: Vector2) -> Color:
	var cell := (p / 340.0 + Vector2(0.3, 0.1)).floor()
	var k := absi(hash(Vector3i(int(cell.x), int(cell.y), SEED))) % 7
	var col: Color = [Color("7f8a45"), Color("b39a55"), Color("6d7f3d"), Color("7a6246"), Color("99934f"), Color("5f7638"), Color("a88f58")][k]
	return col.lerp(Color("6b7040"), 0.5 + 0.5 * _tint.get_noise_2dv(p))

## --- Rutas ---

func _spline(ctrl: Array, step := 12.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in ctrl.size() - 1:
		var p0: Vector2 = ctrl[maxi(i - 1, 0)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p3: Vector2 = ctrl[mini(i + 2, ctrl.size() - 1)]
		var n := maxi(1, int(p1.distance_to(p2) / step))
		for k in n: out.append(p1.cubic_interpolate(p2, p0, p3, float(k) / n))
	out.append(ctrl[-1])
	return out

func _add_road(kind: String, pts: PackedVector2Array, w: float) -> void:
	roads.append({"kind": kind, "pts": pts, "w": w})
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var lo := Vector2i((a.min(b) / CELL).floor())
		var hi := Vector2i((a.max(b) / CELL).floor())
		for gx in range(lo.x, hi.x + 1):
			for gz in range(lo.y, hi.y + 1):
				var key := Vector2i(gx, gz)
				if not _road_grid.has(key): _road_grid[key] = []
				_road_grid[key].append([a, b, w, kind])

func _edge(i: int, side: Vector2) -> Vector2: ## salida del pueblo, alineada con una calle
	var t: Dictionary = TOWNS[i]
	return t["pos"] + Vector2(side.x * t["nx"] / 2.0, side.y * t["nz"] / 2.0) * BLOCK + Vector2(0.0 if side.x != 0.0 else (BLOCK / 2.0 if int(t["nx"]) % 2 == 1 else 0.0), 0.0 if side.y != 0.0 else (BLOCK / 2.0 if int(t["nz"]) % 2 == 1 else 0.0))

func _make_roads() -> void:
	for t in TOWNS:
		var hx: float = t["nx"] * BLOCK / 2.0
		var hz: float = t["nz"] * BLOCK / 2.0
		for i in int(t["nx"]) + 1:
			var x: float = t["pos"].x - hx + i * BLOCK
			_add_road("calle", _spline([Vector2(x, t["pos"].y - hz), Vector2(x, t["pos"].y + hz)], 46.0), STREET)
		for i in int(t["nz"]) + 1:
			var z: float = t["pos"].y - hz + i * BLOCK
			_add_road("calle", _spline([Vector2(t["pos"].x - hx, z), Vector2(t["pos"].x + hx, z)], 46.0), STREET)
	var q := _edge(0, Vector2(1, 0))
	var p := _edge(1, Vector2(-1, 0))
	_add_road("ruta", _spline([q, q + Vector2(260, 0), Vector2(-1500, 2500), Vector2(-500, 2050), Vector2(500, 1250), Vector2(1500, 1150), p - Vector2(320, 0), p]), 9.0)
	var q2 := _edge(0, Vector2(0, -1))
	var c := _edge(2, Vector2(-1, 0))
	_add_road("ruta", _spline([q2, q2 - Vector2(0, 260), Vector2(-3100, 900), Vector2(-2700, -300), Vector2(-2000, -1400), Vector2(-1100, -2500), c - Vector2(280, 0), c]), 9.0)
	var p2 := _edge(1, Vector2(0, -1))
	var c2 := _edge(2, Vector2(1, 0))
	_add_road("ruta", _spline([p2, p2 - Vector2(0, 280), Vector2(3300, 300), Vector2(3000, -900), Vector2(2100, -1700), Vector2(1300, -2700), c2 + Vector2(280, 0), c2]), 9.0)

## --- Lugares ---

const NAMES := {
	"granja": ["La Esperanza", "Don Hilario", "Los Teros", "El Ombú", "Santa Elvira", "La Calandria", "El Molino", "San Isidro Labrador", "El Trébol", "La Porfiada", "Los Nogales", "Doña Rosa", "La Lechuza", "El Recuerdo", "Tres Hermanos", "La Invernada", "El Chajá"],
	"casa": ["lo de Aguirre", "la casa del ferroviario", "lo de los Benítez", "la tapera del arroyo", "lo de doña Coca", "el rancho quemado", "lo del maestro", "la casa de los postigos verdes", "lo de Sosa", "la casilla del guardavía", "lo de los mellizos", "el almacén viejo", "lo de Farías", "la casa del médico"],
	"desarmadero": ["Fierros Nelson", "Desarme El Paisano", "Chatarra Dos Hermanos", "Repuestos La Curva", "Desarme Cacho", "Fierros del Sur", "El Cementerio de Autos", "Chatarrería Luna"],
	"corralon": ["Grúas Mansilla", "Auxilio El Gaucho", "Depósito municipal", "Remolques Ibáñez", "Auxilio Ruta Vieja", "Grúas El Tano", "Playa judicial"],
	"estancia": ["Los Aromos", "La Colorada", "Monte Alto", "Santa Úrsula", "Los Cipreses", "El Retiro", "La Magdalena", "Aguas Claras"]}

func _make_pois() -> void:
	var home: Dictionary = TOWNS[0]
	pois.append({"id": "taller", "kind": "taller", "name": "Tu taller", "pos": home["pos"] + Vector2(-home["nx"] * BLOCK / 2.0 - 42, 0), "rot": PI / 2, "r": 30.0})
	pois.append({"id": "pista", "kind": "pista", "name": "Aeródromo Villa Quebracho", "pos": home["pos"] + Vector2(BLOCK / 2.0 , home["nz"] * BLOCK / 2.0 + 70), "rot": PI, "r": 45.0})
	var city: Dictionary = TOWNS[1]
	pois.append({"id": "clasicos", "kind": "clasicos", "name": "Clásicos del Puerto", "pos": city["pos"] + Vector2(city["nx"] * BLOCK / 2.0 + 46, BLOCK / 2.0), "rot": -PI / 2, "r": 34.0})
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var order := ["granja", "desarmadero", "casa", "granja", "corralon", "casa", "granja", "estancia"]
	var used := {}
	var k := 0
	_cross_roads()
	for road in roads.filter(func(r): return r["kind"] == "ruta" or r["w"] == 6.5):
		var pts: PackedVector2Array = road["pts"]
		var i := 38
		while i < pts.size() - 38:
			var kind: String = order[k % order.size()]
			var dir := (pts[i + 1] - pts[i - 1]).normalized()
			var ok := false
			for attempt in 6:
				var side := 1.0 if (k + attempt) % 2 == 0 else -1.0
				var normal := Vector2(-dir.y, dir.x) * side
				# Lo más valioso queda más lejos del asfalto
				var far := rng.randf_range(110, 210) if kind in ["desarmadero", "corralon"] else rng.randf_range(520, 820) if kind == "estancia" else rng.randf_range(170, 460)
				var pos: Vector2 = pts[i] + normal * far + dir * rng.randf_range(-60, 60)
				var r: float = KINDS[kind]["r"]
				if absf(pos.x) > HALF - 200 or absf(pos.y) > HALF - 200 or road_distance(pos, 260.0) < r + 25.0: continue
				if in_town(pos, 260.0) >= 0 or pois.any(func(q): return pos.distance_to(q["pos"]) < r + q["r"] + 120.0): continue
				var n: int = used.get(kind, 0)
				used[kind] = n + 1
				var nm: String = NAMES[kind][n % NAMES[kind].size()]
				var gate := pos - normal * r * 0.9
				var turn: Vector2 = normal.rotated(rng.randf_range(-0.3, 0.3))
				_add_road("tierra", _spline([pts[i], pts[i] + normal * 26.0, pts[i].lerp(gate, 0.55) + turn.orthogonal() * far * 0.08, gate - normal * 14.0, pos - normal * r * 0.25], 9.0), 5.0)
				pois.append({"id": "%s_%d" % [kind, n], "kind": kind, "name": nm, "pos": pos, "rot": atan2(-normal.x, -normal.y), "r": r})
				ok = true
				break
			k += 1
			i += rng.randi_range(26, 36) if ok else 8
	for q in pois: # accesos de los lugares fijos
		if q["id"] == "taller": _add_road("calle", PackedVector2Array([q["pos"], q["pos"] + Vector2(42, 0)]), 8.0)
		elif q["id"] == "pista": _add_road("calle", PackedVector2Array([q["pos"], q["pos"] + Vector2(0, -70)]), 9.0)
		elif q["id"] == "clasicos": _add_road("calle", PackedVector2Array([q["pos"], q["pos"] + Vector2(-46, 0)]), 9.0)

func _cross_roads() -> void: ## caminos de ripio que cruzan el campo por el medio
	var c := _edge(2, Vector2(0, 1))
	_add_road("tierra", _spline([c, c + Vector2(0, 220), Vector2(-200, -1100), Vector2(400, 0), Vector2(500, 1250)]), 6.5)
	_add_road("tierra", _spline([Vector2(-2700, -300), Vector2(-1600, -350), Vector2(-600, 250), Vector2(400, 0), Vector2(1700, -250), Vector2(3300, 300)]), 6.5)

func poi(id: String) -> Dictionary:
	for q in pois: if q["id"] == id: return q
	return {}

## Punto local del lugar (x a la derecha de la entrada, z hacia la entrada) al mapa.
static func to_world(q: Dictionary, local: Vector2) -> Vector2:
	var s := sin(q["rot"])
	var c := cos(q["rot"])
	return q["pos"] + Vector2(local.x * c + local.y * s, -local.x * s + local.y * c)

## --- Edificios y cosas que frenan ---

func _solid(c: Vector2, half: Vector2, rot: float, tall: float, kind: String, tint := 0.0) -> void:
	var s := {"c": c, "h": half, "rot": rot, "tall": tall, "kind": kind, "tint": tint, "i": solids.size()}
	solids.append(s)
	var r := half.length()
	var lo := Vector2i(((c - Vector2(r, r)) / CELL).floor())
	var hi := Vector2i(((c + Vector2(r, r)) / CELL).floor())
	for gx in range(lo.x, hi.x + 1):
		for gz in range(lo.y, hi.y + 1):
			var key := Vector2i(gx, gz)
			if not _solid_grid.has(key): _solid_grid[key] = []
			_solid_grid[key].append(s)

func _put(q: Dictionary, x: float, z: float, w: float, d: float, tall: float, kind: String, rot := 0.0, tint := 0.0) -> void:
	_solid(to_world(q, Vector2(x, z)), Vector2(w, d) / 2.0, q["rot"] + rot, tall, kind, tint)

func _make_buildings() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 5
	for t in TOWNS:
		var origin: Vector2 = t["pos"] - Vector2(t["nx"], t["nz"]) * BLOCK / 2.0
		for bx in int(t["nx"]):
			for bz in int(t["nz"]):
				var c := origin + Vector2(bx + 0.5, bz + 0.5) * BLOCK
				if bx == int(t["nx"]) / 2 and bz == int(t["nz"]) / 2: # plaza
					for i in 16: _solid(c + Vector2.from_angle(TAU * (i + 0.5) / 16.0) * (30.0 if i % 2 else 21.0), Vector2(0.2, 0.2), 0.0, rng.randf_range(6, 9), "arbol", rng.randf())
					continue
				for side in 4: # faroles y árboles de vereda
					for u in [17.0, -32.0]: _solid(c + Vector2(u, (BLOCK - STREET) / 2.0 - 0.5).rotated(-side * PI / 2), Vector2(0.1, 0.1), side * PI / 2, 6.0, "farol")
					for i in 3: if rng.randf() < 0.7: _solid(c + Vector2((i - 1) * 24.0 + 5.0, (BLOCK - STREET) / 2.0 - 1.1).rotated(-side * PI / 2), Vector2(0.18, 0.18), 0.0, rng.randf_range(4.5, 6.5), "arbol", rng.randf())
				var central: float = 1.0 - (c - t["pos"]).length() / (Vector2(t["nx"], t["nz"]).length() * BLOCK / 2.0)
				var inner := (BLOCK - STREET) / 2.0 - 3.0
				for side in 4:
					var ang := side * PI / 2
					var u := -inner
					while u < inner - 9.0:
						var w := rng.randf_range(9, 17)
						if u + w > inner - (12.0 if side % 2 == 1 else 0.0): break
						var start := u + (12.0 if side % 2 == 1 and u == -inner else 0.0)
						var dp := rng.randf_range(10, 14)
						var floors := 1 + int(rng.randf() < 0.3) + (int(rng.randf_range(1, 7)) if rng.randf() < t["tall"] * central * 1.6 else 0)
						if rng.randf() < 0.9:
							var local := Vector2(start + w / 2.0, inner - dp / 2.0).rotated(-ang)
							_solid(c + local, Vector2(w - 0.4, dp) / 2.0, ang, floors * 3.2 + 0.7, "casa" if floors == 1 and rng.randf() < 0.6 else "edificio", rng.randf())
						u = start + w
	for r in roads: # postes de luz al costado de la ruta
		if r["kind"] != "ruta": continue
		var pts: PackedVector2Array = r["pts"]
		for i in range(4, pts.size() - 4, 4):
			var d := (pts[i + 1] - pts[i - 1]).normalized()
			var p := pts[i] + Vector2(-d.y, d.x) * 10.5
			if nearest_road(p, 20.0)["d"] > 8.0: _solid(p, Vector2(0.12, 0.12), atan2(d.x, d.y), 8.0, "poste")
	for q in pois:
		rng.seed = hash(q["id"]) + SEED
		match q["kind"]:
			"taller": _put(q, 0, -12, 18, 14, 5.0, "galpon", 0.0, 0.2)
			"pista":
				_put(q, -22, -20, 12, 8, 3.6, "edificio", 0.0, 0.8)
				_put(q, 22, -22, 16, 10, 6.0, "galpon", 0.0, 0.6)
			"clasicos": _put(q, 0, -20, 40, 14, 5.0, "salon", 0.0, 0.5)
			"granja":
				_put(q, -26, -22, 13, 10, 3.6, "casa", 0.0, rng.randf())
				_put(q, 18, -26, 20, 13, 7.0, "granero", 0.0, rng.randf())
				_put(q, 40, -10, 6, 6, 11.0, "silo")
				_put(q, 40, 0, 6, 6, 11.0, "silo")
				_put(q, -42, 6, 2.4, 2.4, 10.0, "molino")
			"casa":
				_put(q, 0, -12, 11, 9, 3.4, "tapera", 0.0, rng.randf())
				_put(q, 15, -10, 7, 8, 3.2, "granero", 0.0, rng.randf())
			"desarmadero":
				_put(q, -36, 22, 9, 7, 3.2, "casilla", 0.0, 0.4)
				for i in 10: _put(q, -40 + i * 8.8, -44, 4.6, 2.0, [1.3, 2.6, 3.9][rng.randi() % 3], "pila", PI / 2 + rng.randf_range(-0.1, 0.1), rng.randf())
				for i in 7: _put(q, 48, -32 + i * 8.6, 4.6, 2.0, [1.3, 2.6, 3.9][rng.randi() % 3], "pila", rng.randf_range(-0.1, 0.1), rng.randf())
				for i in 5: _put(q, -45, -30 + i * 9.0, 4.6, 2.0, [1.3, 2.6, 3.9][rng.randi() % 3], "pila", rng.randf_range(-0.15, 0.15), rng.randf())
				for side in [-1.0, 1.0]:
					for i in 4: _put(q, side * (15.0 + i * 7.2), 6.0 + rng.randf_range(-1, 1), 4.6, 2.0, [1.3, 1.3, 2.6][rng.randi() % 3], "pila", PI / 2 + rng.randf_range(-0.3, 0.3), rng.randf())
				for i in 9: _put(q, rng.randf_range(12, 44) * (1 if i % 2 else -1), rng.randf_range(12, 18), 0.8, 0.8, rng.randf_range(0.5, 1.6), "gomas")
				for i in 6: _put(q, rng.randf_range(16, 40), rng.randf_range(28, 44), 0.6, 0.6, 0.9, "tambor", 0.0, rng.randf())
				_fence(q, 53)
			"corralon":
				_put(q, -30, 20, 10, 8, 3.4, "casilla", 0.0, 0.7)
				_put(q, 26, 18, 7.5, 2.4, 2.6, "grua", 0.35)
				_put(q, 26, 9, 7.5, 2.4, 2.6, "grua", 0.35)
				_fence(q, 45)
			"estancia":
				_put(q, 0, -34, 30, 14, 5.0, "casco", 0.0, 0.5)
				_put(q, 42, -14, 18, 12, 6.0, "granero", 0.0, 0.3)
				_put(q, -44, -12, 12, 9, 4.2, "galpon", 0.0, 0.7)

const PARKED := ["tero", "nandu", "benteveo", "churrinche", "picaflor", "hornero", "calandria", "aguilucho", "chimango", "cardenal", "martineta", "cascarudo", "huron", "coipo"]

## Lo que llena las calles: autos estacionados, cestos, carteles de esquina y fuentes.
func _make_streets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 21
	for t in TOWNS:
		var o: Vector2 = t["pos"] - Vector2(t["nx"], t["nz"]) * BLOCK / 2.0
		_solid(o + (Vector2(int(t["nx"]) / 2, int(t["nz"]) / 2) + Vector2(0.5, 0.5)) * BLOCK, Vector2(2.6, 2.6), 0.0, 0.7, "fuente")
		var rim := STREET / 2.0 + 0.7
		for x in int(t["nx"]) + 1:
			for z in int(t["nz"]) + 1:
				var p := o + Vector2(x, z) * BLOCK
				var at := Vector2(-1.0 if x > 0 else 1.0, -1.0 if z > 0 else 1.0)
				_solid(p + at * rim, Vector2(0.05, 0.05), 0.0, 2.9, "esquina", float((x * 31 + z) % 1000))
				if rng.randf() < 0.5: _solid(p + at * rim + Vector2(at.x * 3.4, 0.0), Vector2(0.22, 0.22), 0.0, 0.95, "cesto", rng.randf())
		for axis in 2:
			var along := Vector2(1, 0) if axis == 0 else Vector2(0, 1)
			var lines := int(t["nz"] if axis == 0 else t["nx"]) + 1
			var blocks := int(t["nx"] if axis == 0 else t["nz"])
			for l in lines:
				for b in blocks:
					for way in [-1.0, 1.0]:
						var d: Vector2 = along * way
						var right := Vector2(-d.y, d.x)
						var mid := o + Vector2(l * BLOCK, l * BLOCK) * (Vector2.ONE - along) + along * (b + 0.5) * BLOCK
						for k in range(-5, 6):
							if rng.randf() > (0.17 if t["id"] == "pampero" else 0.09): continue
							var c := mid + along * (k * 5.9 + rng.randf_range(-0.4, 0.4)) + right * (STREET / 2.0 - 0.95)
							_solid(c, Vector2(0.86, 2.1), atan2(d.x, d.y) + rng.randf_range(-0.025, 0.025), 1.4, "auto", rng.randf())
							solids[-1]["model"] = PARKED[rng.randi() % PARKED.size()]

func _fence(q: Dictionary, r: float) -> void: ## alambrado con portón al frente
	_put(q, 0, -r, r * 2, 0.3, 2.2, "chapa")
	_put(q, -r, 0, 0.3, r * 2, 2.2, "chapa")
	_put(q, r, 0, 0.3, r * 2, 2.2, "chapa")
	for s in [-1.0, 1.0]: _put(q, s * (r / 2 + 4), r, r - 8, 0.3, 2.2, "chapa")

## Dónde se estacionan los autos en venta de un lugar: [posición, rumbo, a cubierto]
func car_spots(q: Dictionary) -> Array:
	var local: Array = {
		"granja": [[Vector2(18, -13), 0.2], [Vector2(-12, -24), 2.2]], "casa": [[Vector2(15, -1), 0.1]],
		"desarmadero": [[Vector2(-30, -28), 0.3], [Vector2(-18, -28), 0.2], [Vector2(-6, -28), 0.35], [Vector2(6, -28), 0.1], [Vector2(18, -28), 0.3], [Vector2(30, -26), 0.6]],
		"corralon": [[Vector2(-28, -28), 0.0], [Vector2(-15, -28), 0.0], [Vector2(-2, -28), 0.0], [Vector2(11, -28), 0.0], [Vector2(24, -28), 0.0]],
		"estancia": [[Vector2(42, -2), 0.0], [Vector2(-44, -2), 0.0]],
		"clasicos": [[Vector2(-15, -5), 0.45], [Vector2(-5, -5), 0.45], [Vector2(5, -5), 0.45], [Vector2(15, -5), 0.45]]}.get(q["kind"], [])
	return local.map(func(s): return [to_world(q, s[0]), q["rot"] + s[1]])

## Árboles de una manzana de terreno: [Vector3(x, radio, z), alto, tipo]
func trees_in(cell: Vector2i, size: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cell.x, cell.y, SEED))
	var out := []
	var o := Vector2(cell) * size
	if rng.randf() < 0.42: # cortina de árboles en el borde del lote
		var along := rng.randf() < 0.5
		var kind := rng.randi() % 2
		var u := 0.0
		while u < size:
			var p := o + (Vector2(u, 6) if along else Vector2(6, u)) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			_try_tree(out, p, rng, kind)
			u += rng.randf_range(7, 10)
	for i in rng.randi_range(1, 6): _try_tree(out, o + Vector2(rng.randf(), rng.randf()) * size, rng, 2)
	if rng.randf() < 0.12:
		var c := o + Vector2(rng.randf(), rng.randf()) * size
		for i in 22: _try_tree(out, c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3, 38), rng, 2)
	return out

func _try_tree(out: Array, p: Vector2, rng: RandomNumberGenerator, kind: int) -> void:
	var tall := rng.randf_range(9, 15) if kind < 2 else rng.randf_range(4.5, 8)
	if road_distance(p, 30.0) < 13.0 or in_town(p, 14.0) >= 0: return
	for q in pois: if p.distance_to(q["pos"]) < q["r"] + 4.0: return
	out.append([p, tall, kind])

## Lo más cercano que se puede revolver a pie: índice del sólido o -1.
func searchable(p: Vector2, reach := 1.5) -> int:
	var c := Vector2i((p / CELL).floor())
	for gx in range(c.x - 1, c.x + 2):
		for gz in range(c.y - 1, c.y + 2):
			for s in _solid_grid.get(Vector2i(gx, gz), []):
				if Finds.WHERE.has(s["kind"]) and _push_box(p, reach, s["c"], s["h"], s["rot"])[1] != Vector2.ZERO: return s["i"]
	return -1

## Empuja un círculo fuera de lo sólido. Devuelve {"pos", "normal", "hit"}.
func push_out(p: Vector2, r: float, trees: Array, extra: Array = []) -> Dictionary:
	var hit := false
	var normal := Vector2.ZERO
	var c := Vector2i((p / CELL).floor())
	for gx in range(c.x - 1, c.x + 2):
		for gz in range(c.y - 1, c.y + 2):
			for s in _solid_grid.get(Vector2i(gx, gz), []):
				var res := _push_box(p, r, s["c"], s["h"], s["rot"])
				if res[1] != Vector2.ZERO:
					p = res[0]
					normal = res[1]
					hit = true
	for s in extra:
		var res := _push_box(p, r, s["c"], s["h"], s["rot"])
		if res[1] != Vector2.ZERO:
			p = res[0]
			normal = res[1]
			hit = true
	for t in trees:
		var d: Vector2 = p - t[0]
		var rr := r + 0.35
		if d.length_squared() < rr * rr:
			normal = d.normalized() if d.length() > 0.01 else Vector2.RIGHT
			p = t[0] + normal * rr
			hit = true
	return {"pos": p, "normal": normal, "hit": hit}

static func _push_box(p: Vector2, r: float, c: Vector2, h: Vector2, rot: float) -> Array:
	var q := (p - c).rotated(rot) # el giro 3D en Y va al revés que el 2D
	var n := q.clamp(-h, h)
	var d := q - n
	if d == Vector2.ZERO: # adentro: sale por la cara más cercana
		var gap := h - q.abs()
		var nn := Vector2(signf(q.x) if q.x != 0.0 else 1.0, 0) if gap.x < gap.y else Vector2(0, signf(q.y) if q.y != 0.0 else 1.0)
		return [c + (q + nn * (minf(gap.x, gap.y) + r)).rotated(-rot), nn.rotated(-rot)]
	if d.length_squared() >= r * r: return [p, Vector2.ZERO]
	var nn := d.normalized()
	return [c + (n + nn * r).rotated(-rot), nn.rotated(-rot)]
