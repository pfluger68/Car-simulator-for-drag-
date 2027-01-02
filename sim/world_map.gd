class_name WorldMap
extends RefCounted
## El mapa: diez pueblos, rutas, caminos de tierra y lugares para revisar.
## Sale todo de una semilla fija, así es igual en todas las PC de una sala.
## Coordenadas en metros: Vector2(x, z).

const SEED := 47
const HALF := 6200.0
const OLD_HALF := 4600.0 # hasta acá llegaba el mapa de la 0.10: lo de adentro no cambia de lugar
const CELL := 64.0
const TOWNS := [
	{"id": "quebracho", "name": "Villa Quebracho", "pos": Vector2(-2700, 2100), "nx": 5, "nz": 4, "tall": 0.15},
	{"id": "pampero", "name": "Puerto Pampero", "pos": Vector2(2800, 1500), "nx": 8, "nz": 7, "tall": 0.5},
	{"id": "colonia", "name": "Colonia El Hornero", "pos": Vector2(300, -2900), "nx": 4, "nz": 3, "tall": 0.05},
	{"id": "ceibo", "name": "Paso del Ceibo", "pos": Vector2(-5000, -900), "nx": 3, "nz": 2, "tall": 0.03},
	{"id": "talas", "name": "Los Talas", "pos": Vector2(-4700, 4500), "nx": 2, "nz": 2, "tall": 0.0},
	{"id": "arroyo", "name": "Arroyo Hondo", "pos": Vector2(300, 4700), "nx": 3, "nz": 3, "tall": 0.05},
	{"id": "jacinto", "name": "San Jacinto", "pos": Vector2(5100, 4200), "nx": 3, "nz": 2, "tall": 0.03},
	{"id": "mistol", "name": "Estación Mistol", "pos": Vector2(5300, -1500), "nx": 2, "nz": 3, "tall": 0.0},
	{"id": "palenque", "name": "El Palenque", "pos": Vector2(3400, -5000), "nx": 3, "nz": 2, "tall": 0.03},
	{"id": "quirquincho", "name": "Cerro Quirquincho", "pos": Vector2(-2700, -5000), "nx": 2, "nz": 2, "tall": 0.0}]
const OLD_TOWNS := 3 # los primeros se conocen de entrada; los demás hay que encontrarlos
const BLOCK := 92.0
const STREET := 11.0
const KINDS := {
	"granja": {"label": "Granja", "r": 62.0, "cars": 2}, "casa": {"label": "Casa abandonada", "r": 34.0, "cars": 1},
	"desarmadero": {"label": "Desarmadero", "r": 58.0, "cars": 6}, "corralon": {"label": "Corralón de grúas", "r": 50.0, "cars": 5},
	"estancia": {"label": "Estancia", "r": 75.0, "cars": 2}, "clasicos": {"label": "Concesionaria de clásicos", "r": 34.0, "cars": 4},
	"cochera": {"label": "Garage de pueblo", "r": 26.0, "cars": 2},
	"taller": {"label": "Tu taller", "r": 30.0, "cars": 0}, "pista": {"label": "Pista de picadas", "r": 45.0, "cars": 0}}

static var _one: WorldMap
static func get_map() -> WorldMap:
	if _one == null: _one = WorldMap.new()
	return _one

## {"kind": "ruta"|"tierra"|"calle", "pts": PackedVector2Array, "w": ancho, "box": Rect2}. Los que hay que
## descubrir llevan además "id" (y "poi" si terminan en un lugar) o "town" si son calles de un pueblo nuevo.
var roads: Array = []
var pois: Array = []     # {"id", "kind", "name", "pos", "rot", "r"}
var solids: Array = []   # {"c", "h" (medias), "rot", "tall", "kind", "tint"}
var _low := FastNoiseLite.new()
var _hill := FastNoiseLite.new()
var _tint := FastNoiseLite.new()
var _road_grid := {}
var _solid_grid := {}
var _poi_grid := {}
var _town_h := []
var _town_r := PackedFloat32Array()
var _town_at := PackedVector2Array()

func _init() -> void:
	_low.seed = SEED
	_low.frequency = 0.00032
	_low.fractal_octaves = 2
	_hill.seed = SEED + 1
	_hill.frequency = 0.0022
	_hill.fractal_octaves = 3
	_tint.seed = SEED + 2
	_tint.frequency = 0.006
	for i in TOWNS.size():
		_town_h.append(_low.get_noise_2dv(TOWNS[i]["pos"]) * 34.0)
		_town_r.append(town_radius(i))
		_town_at.append(TOWNS[i]["pos"])
	_make_roads()
	_make_pois()
	_make_buildings()
	_make_streets()

## --- Terreno ---

func _base(p: Vector2) -> float:
	var h := _low.get_noise_2dv(p) * 34.0
	for i in _town_r.size():
		var d := p.distance_to(_town_at[i])
		var r := _town_r[i]
		if d < r + 420.0: h = lerpf(_town_h[i], h, smoothstep(r, r + 420.0, d))
	return h

static func town_radius(i: int) -> float:
	return Vector2(TOWNS[i]["nx"], TOWNS[i]["nz"]).length() * BLOCK / 2.0 + 30.0

func height(p: Vector2) -> float:
	# Los pueblos son planos: ahí se resuelve sin mirar caminos (la gente y el tránsito preguntan mucho)
	var m := 1.0
	for i in _town_r.size():
		var d := p.distance_to(_town_at[i])
		if d <= _town_r[i]: return _town_h[i]
		if d < _town_r[i] + 200.0: m = smoothstep(_town_r[i], _town_r[i] + 200.0, d)
	var base := _base(p)
	var pd := 999.0
	for q in pois_near(p): pd = minf(pd, p.distance_to(q["pos"]) - q["r"])
	m *= smoothstep(0.0, 110.0, pd)
	if m <= 0.0: return base
	m *= smoothstep(28.0, 160.0, road_distance(p, 160.0))
	if m <= 0.0: return base
	return base + m * (_hill.get_noise_2dv(p) * 0.5 + 0.35) * 26.0

## Altura sobre un camino: ahí el terreno nunca tiene lomas, así que alcanza con la base.
func road_height(p: Vector2) -> float: return _base(p)

const POI_CELL := 256.0
func _add_poi(q: Dictionary) -> void:
	pois.append(q)
	var r: float = q["r"] + 115.0
	var lo := Vector2i(((q["pos"] - Vector2(r, r)) / POI_CELL).floor())
	var hi := Vector2i(((q["pos"] + Vector2(r, r)) / POI_CELL).floor())
	for gx in range(lo.x, hi.x + 1):
		for gz in range(lo.y, hi.y + 1):
			var key := Vector2i(gx, gz)
			if not _poi_grid.has(key): _poi_grid[key] = []
			_poi_grid[key].append(q)

## Lugares que pueden estar a menos de 115 m de su borde.
func pois_near(p: Vector2) -> Array: return _poi_grid.get(Vector2i((p / POI_CELL).floor()), [])

func road_distance(p: Vector2, reach := 60.0) -> float: return nearest_road(p, reach)["d"]

## {"d": distancia al eje, "w": ancho, "kind", "road": índice en roads o -1, "on": bool}
func nearest_road(p: Vector2, reach := 60.0) -> Dictionary:
	var best := {"d": reach, "w": 0.0, "kind": "", "road": -1, "on": false}
	var top := 0 # 0 al costado, 1 sobre tierra, 2 sobre asfalto
	var n := int(ceil(reach / CELL))
	var c := Vector2i((p / CELL).floor())
	for gx in range(c.x - n, c.x + n + 1):
		for gz in range(c.y - n, c.y + n + 1):
			for s in _road_grid.get(Vector2i(gx, gz), []):
				var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
				var d := p.distance_to(q)
				if d > s[2] / 2.0 and (top > 0 or d >= best["d"]): continue
				# Donde se cruzan dos caminos manda el asfalto
				var rank := 0 if d > s[2] / 2.0 else 1 if s[3] == "tierra" else 2
				if rank < top or (rank == top and d >= best["d"]): continue
				top = rank
				best["d"] = d
				best["w"] = s[2]
				best["kind"] = s[3]
				best["road"] = s[4]
	best["on"] = top > 0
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

func _add_road(kind: String, pts: PackedVector2Array, w: float, extra := {}) -> void:
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts: box = box.expand(p)
	var road := {"kind": kind, "pts": pts, "w": w, "box": box}
	road.merge(extra)
	roads.append(road)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var lo := Vector2i((a.min(b) / CELL).floor())
		var hi := Vector2i((a.max(b) / CELL).floor())
		for gx in range(lo.x, hi.x + 1):
			for gz in range(lo.y, hi.y + 1):
				var key := Vector2i(gx, gz)
				if not _road_grid.has(key): _road_grid[key] = []
				_road_grid[key].append([a, b, w, kind, roads.size() - 1])

func _edge(i: int, side: Vector2) -> Vector2: ## salida del pueblo, alineada con una calle
	var t: Dictionary = TOWNS[i]
	return t["pos"] + Vector2(side.x * t["nx"] / 2.0, side.y * t["nz"] / 2.0) * BLOCK + Vector2(0.0 if side.x != 0.0 else (BLOCK / 2.0 if int(t["nx"]) % 2 == 1 else 0.0), 0.0 if side.y != 0.0 else (BLOCK / 2.0 if int(t["nz"]) % 2 == 1 else 0.0))

## Identificador de un camino escondido: sale de por dónde pasa, así no depende del orden.
static func _trail(pts: PackedVector2Array) -> String:
	var p := pts[pts.size() / 2]
	return "%d_%d" % [roundi(p.x), roundi(p.y)]

## Si un camino ya se ve en el mapa del jugador. Rutas y ripio, siempre; lo demás, al descubrirlo.
func on_map(r: Dictionary, seen: Dictionary) -> bool:
	if r.has("town"): return r["town"] in seen.get("towns", [])
	if not r.has("id"): return true
	return r.get("poi", "") in seen["known"] or r["id"] in seen.get("trails", [])

func town_known(i: int, seen: Dictionary) -> bool: return i < OLD_TOWNS or TOWNS[i]["id"] in seen.get("towns", [])

func _streets(from: int, to: int) -> void:
	for n in range(from, to):
		var t: Dictionary = TOWNS[n]
		var extra := {} if n < OLD_TOWNS else {"town": t["id"]}
		var hx: float = t["nx"] * BLOCK / 2.0
		var hz: float = t["nz"] * BLOCK / 2.0
		for i in int(t["nx"]) + 1:
			var x: float = t["pos"].x - hx + i * BLOCK
			_add_road("calle", _spline([Vector2(x, t["pos"].y - hz), Vector2(x, t["pos"].y + hz)], 46.0), STREET, extra)
		for i in int(t["nz"]) + 1:
			var z: float = t["pos"].y - hz + i * BLOCK
			_add_road("calle", _spline([Vector2(t["pos"].x - hx, z), Vector2(t["pos"].x + hx, z)], 46.0), STREET, extra)

func _make_roads() -> void:
	_streets(0, OLD_TOWNS)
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
	"granja": ["La Esperanza", "Don Hilario", "Los Teros", "El Ombú", "Santa Elvira", "La Calandria", "El Molino", "San Isidro Labrador", "El Trébol", "La Porfiada", "Los Nogales", "Doña Rosa", "La Lechuza", "El Recuerdo", "Tres Hermanos", "La Invernada", "El Chajá", "La Tranquera", "Los Girasoles", "Don Evaristo", "La Yunta", "El Espinillo", "Santa Lucía", "La Querencia", "El Zorzal", "Los Membrillos", "La Blanqueada", "El Descanso", "Las Totoras", "Don Anselmo", "La Rinconada", "El Jagüel", "Las Acacias", "Buen Retiro", "La Perdiz", "El Algarrobo", "Santa Rita", "Los Paraísos", "El Pampa", "La Milagrosa", "Doña Ercilia", "El Hinojo", "La Victoria", "Los Cardos", "El Sosiego", "La Golondrina", "Las Mercedes"],
	"casa": ["lo de Aguirre", "la casa del ferroviario", "lo de los Benítez", "la tapera del arroyo", "lo de doña Coca", "el rancho quemado", "lo del maestro", "la casa de los postigos verdes", "lo de Sosa", "la casilla del guardavía", "lo de los mellizos", "el almacén viejo", "lo de Farías", "la casa del médico", "lo de Quiroga", "el puesto abandonado", "la casa del capataz", "lo de las hermanas Paz", "la pulpería cerrada", "lo de Medina", "la casa de la loma", "el rancho del alambrador", "lo del herrero", "la casa sin techo", "lo de Ledesma", "el tambo viejo", "la casa de los pinos", "lo del turco", "la escuela cerrada", "lo de Ríos", "la casa del puente", "el puesto del fondo", "lo de doña Nélida", "la casa del apicultor", "lo de Cabrera", "la posta vieja", "lo del mecánico", "la casa de piedra"],
	"desarmadero": ["Fierros Nelson", "Desarme El Paisano", "Chatarra Dos Hermanos", "Repuestos La Curva", "Desarme Cacho", "Fierros del Sur", "El Cementerio de Autos", "Chatarrería Luna", "Desarme La Loma", "Fierros Galíndez", "Chatarra El Zorro", "Repuestos del Oeste", "Desarme Los Primos", "Fierros La Vía", "Desarme Tito", "Chatarra del Litoral", "Repuestos El Yunque", "Desarme Ruta Nueva"],
	"corralon": ["Grúas Mansilla", "Auxilio El Gaucho", "Depósito municipal", "Remolques Ibáñez", "Auxilio Ruta Vieja", "Grúas El Tano", "Playa judicial", "Remolques Funes", "Auxilio La Posta", "Grúas del Norte", "Depósito El Cruce", "Auxilio Roldán", "Grúas Hermanos Paz", "Playa de secuestros", "Remolques El Vasco", "Auxilio Los Andes"],
	"estancia": ["Los Aromos", "La Colorada", "Monte Alto", "Santa Úrsula", "Los Cipreses", "El Retiro", "La Magdalena", "Aguas Claras", "La Herradura", "San Ignacio", "El Mirador", "Las Casuarinas", "La Escondida", "Santa Elena", "Los Alerces", "El Destino", "La Constancia"],
	"cochera": ["lo del Negro Vera", "el galpón de Pocho", "Cochera Central", "lo de Yolanda", "el garage del cura", "lo de Ramón", "el taller cerrado", "lo de la viuda de Ponce", "Cochera San Jacinto", "el galpón del ferrocarril", "lo del Gringo", "lo de Chiche"]}

func _make_pois() -> void:
	var home: Dictionary = TOWNS[0]
	_add_poi({"id": "taller", "kind": "taller", "name": "Tu taller", "pos": home["pos"] + Vector2(-home["nx"] * BLOCK / 2.0 - 42, 0), "rot": PI / 2, "r": 30.0})
	_add_poi({"id": "pista", "kind": "pista", "name": "Aeródromo Villa Quebracho", "pos": home["pos"] + Vector2(BLOCK / 2.0 , home["nz"] * BLOCK / 2.0 + 70), "rot": PI, "r": 45.0})
	var city: Dictionary = TOWNS[1]
	_add_poi({"id": "clasicos", "kind": "clasicos", "name": "Clásicos del Puerto", "pos": city["pos"] + Vector2(city["nx"] * BLOCK / 2.0 + 46, BLOCK / 2.0), "rot": -PI / 2, "r": 34.0})
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var used := {}
	_cross_roads()
	_scatter(roads.filter(_is_main), ["granja", "desarmadero", "casa", "granja", "corralon", "casa", "granja", "estancia"], rng, used, OLD_HALF, [26, 36], 1.0)
	_make_outskirts(used)
	for q in pois: # accesos de los lugares fijos
		if q["id"] == "taller": _add_road("calle", PackedVector2Array([q["pos"], q["pos"] + Vector2(42, 0)]), 8.0)
		elif q["id"] == "pista": _add_road("calle", PackedVector2Array([q["pos"], q["pos"] + Vector2(0, -70)]), 9.0)
		elif q["id"] == "clasicos": _add_road("calle", PackedVector2Array([q["pos"], q["pos"] + Vector2(-46, 0)]), 9.0)
		elif q["kind"] == "cochera":
			var line := PackedVector2Array([q["pos"], to_world(q, Vector2(0, 42))])
			_add_road("calle", line, 8.0, {"id": _trail(line), "poi": q["id"]})

static func _is_main(r: Dictionary) -> bool: return r["kind"] == "ruta" or r["w"] == 6.5

## Reparte lugares a los costados de unos caminos. deep aleja los lugares del camino.
func _scatter(list: Array, order: Array, rng: RandomNumberGenerator, used: Dictionary, limit: float, gap: Array, deep: float) -> void:
	var k := 0
	for road in list:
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
				far *= deep
				var pos: Vector2 = pts[i] + normal * far + dir * rng.randf_range(-60, 60)
				var r: float = KINDS[kind]["r"]
				if absf(pos.x) > limit - 200 or absf(pos.y) > limit - 200 or road_distance(pos, 260.0) < r + 25.0: continue
				if in_town(pos, 260.0) >= 0 or pois.any(func(q): return pos.distance_to(q["pos"]) < r + q["r"] + 120.0): continue
				var gate := pos - normal * r * 0.9
				var turn: Vector2 = normal.rotated(rng.randf_range(-0.3, 0.3))
				var spur := _spline([pts[i], pts[i] + normal * 26.0, pts[i].lerp(gate, 0.55) + turn.orthogonal() * far * 0.08, gate - normal * 14.0, pos - normal * r * 0.25], 9.0)
				if limit > OLD_HALF and not _clear(spur, 6.0): continue
				var n: int = used.get(kind, 0)
				used[kind] = n + 1
				var nm: String = NAMES[kind][n % NAMES[kind].size()]
				var id := "%s_%d" % [kind, n]
				_add_poi({"id": id, "kind": kind, "name": nm, "pos": pos, "rot": atan2(-normal.x, -normal.y), "r": r, "road": roads.size()})
				_add_road("tierra", spur, 5.0, {"id": _trail(spur), "poi": id})
				ok = true
				break
			k += 1
			i += rng.randi_range(gap[0], gap[1]) if ok else 8

## --- Lo que se agregó alrededor del mapa viejo ---

func _make_outskirts(used: Dictionary) -> void:
	_streets(OLD_TOWNS, TOWNS.size())
	for c in [[0, Vector2(-1, 0), -2], [1, Vector2(0, 1), 2], [1, Vector2(0, -1), -3], [2, Vector2(0, -1), 2], [3, Vector2(-1, 0), 0], [4, Vector2(0, 1), 0], [5, Vector2(0, 1), 0], [5, Vector2(0, -1), -1], [6, Vector2(1, 0), 0], [7, Vector2(1, 0), 0], [8, Vector2(0, -1), 0], [9, Vector2(0, -1), 0]]:
		var side: Vector2 = c[1]
		var n: int = used.get("cochera", 0)
		used["cochera"] = n + 1
		var at: Vector2 = _edge(c[0], side) + side.abs().orthogonal().abs() * BLOCK * float(c[2]) + side * 42.0
		_add_poi({"id": "cochera_%d" % n, "kind": "cochera", "name": NAMES["cochera"][n], "pos": at, "rot": atan2(-side.x, -side.y), "r": KINDS["cochera"]["r"]})
	var first := roads.size()
	var E := Vector2(1, 0)
	var N := Vector2(0, -1)
	var ceibo := [_edge(3, E), _edge(3, -N), _edge(3, N)]
	var talas := [_edge(4, N), _edge(4, E)]
	var arroyo := [_edge(5, -E), _edge(5, N), _edge(5, E)]
	var jacinto := [_edge(6, -E), _edge(6, N)]
	var mistol := [_edge(7, -E), _edge(7, N), _edge(7, -N)]
	var palenque := [_edge(8, E), _edge(8, -E), _edge(8, -N)]
	var quirq := [_edge(9, E), _edge(9, -N), _edge(9, -E)]
	for c in [ # la vuelta grande por afuera
			[ceibo[1], ceibo[1] - N * 200, Vector2(-5300, 700), Vector2(-5400, 2200), Vector2(-4900, 3600), talas[0] + N * 200, talas[0]],
			[talas[1], talas[1] + E * 200, Vector2(-3300, 4800), Vector2(-2000, 4300), Vector2(-900, 4900), arroyo[0] - E * 200, arroyo[0]],
			[arroyo[2], arroyo[2] + E * 200, Vector2(1500, 4900), Vector2(3000, 4500), Vector2(4100, 4500), jacinto[0] - E * 200, jacinto[0]],
			[mistol[1], mistol[1] + N * 200, Vector2(5000, -2900), Vector2(5200, -4100), Vector2(4500, -4900), palenque[0] + E * 200, palenque[0]],
			[palenque[1], palenque[1] - E * 200, Vector2(1900, -5300), Vector2(0, -4700), Vector2(-1300, -5200), quirq[0] + E * 200, quirq[0]],
			[quirq[2], quirq[2] - E * 200, Vector2(-4200, -4700), Vector2(-5300, -3200), Vector2(-4900, -2000), ceibo[2] + N * 200, ceibo[2]],
			# y las que la unen con el mapa de adentro
			[Vector2(-3100, 900), Vector2(-3700, 700), Vector2(-4300, -500), ceibo[0] + E * 200, ceibo[0]],
			[Vector2(-500, 2050), Vector2(-200, 2900), Vector2(200, 3800), arroyo[1] + N * 200, arroyo[1]],
			[Vector2(3300, 300), Vector2(4000, 700), Vector2(4700, 1600), Vector2(5000, 3000), jacinto[1] + N * 200, jacinto[1]],
			[Vector2(3000, -900), Vector2(3900, -1100), Vector2(4700, -1500), mistol[0] - E * 200, mistol[0]],
			[Vector2(1300, -2700), Vector2(2200, -3300), Vector2(3100, -4000), palenque[2] - N * 200, palenque[2]],
			[Vector2(-1100, -2500), Vector2(-1900, -3200), Vector2(-2500, -4200), quirq[1] - N * 200, quirq[1]]]:
		_add_road("ruta", _avoid(_spline(c)), 9.0)
	for c in [ # ripio: atajos
			[Vector2(-1500, 2500), Vector2(-1800, 3300), Vector2(-2000, 4300)],
			[Vector2(-2000, -1400), Vector2(-1100, -1500), Vector2(-200, -1100)],
			[Vector2(500, 1250), Vector2(700, 2400), Vector2(1300, 3500), Vector2(1500, 4900)],
			[Vector2(400, 0), Vector2(900, -900), Vector2(2100, -1700)],
			[_edge(1, -N), _edge(1, -N) - N * 200, Vector2(3100, 3200), Vector2(3000, 4500)],
			[Vector2(-2700, -300), Vector2(-3700, -1600), Vector2(-3800, -3200), Vector2(-4200, -4700)],
			[Vector2(1700, -250), Vector2(1800, 500), Vector2(1500, 1150)],
			[mistol[2], mistol[2] - N * 200, Vector2(5650, 200), Vector2(5600, 1800), Vector2(5000, 3000)],
			[Vector2(-1600, -350), Vector2(-1700, 900), Vector2(-1500, 2500)],
			[Vector2(0, -4700), Vector2(200, -3900), _edge(2, N) + N * 200, _edge(2, N)],
			[Vector2(-5400, 2200), Vector2(-4300, 2300), _edge(0, -E) + Vector2(-500, 500), Vector2(-3100, 900)]]:
		c[0] = _snap(c[0])
		c[-1] = _snap(c[-1])
		_add_road("tierra", _avoid(_spline(c)), 6.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 31
	_scatter(roads.slice(first), ["casa", "granja", "desarmadero", "casa", "estancia", "granja", "casa", "corralon", "granja"], rng, used, HALF, [76, 112], 1.25)
	_make_tracks(rng)

## El punto de un camino principal que está más cerca, si hay uno al lado.
func _snap(p: Vector2) -> Vector2:
	var best := 120.0
	var out := p
	for r in roads:
		if not _is_main(r): continue
		for q in r["pts"]:
			if p.distance_to(q) < best:
				best = p.distance_to(q)
				out = q
	return out

## Corre un camino para que pase por al lado de los lugares y no por encima.
func _avoid(pts: PackedVector2Array) -> PackedVector2Array:
	for turn in 4:
		var moved := false
		for q in pois:
			var c: Vector2 = q["pos"]
			var need: float = q["r"] + 20.0
			var rough := INF
			for i in range(0, pts.size(), 8): rough = minf(rough, c.distance_to(pts[i]))
			if rough > need + 70.0: continue
			var at := 0
			for i in pts.size(): if c.distance_to(pts[i]) < c.distance_to(pts[at]): at = i
			var d := c.distance_to(pts[at])
			if d >= need - 4.0 or at < 3 or at > pts.size() - 4: continue
			var dir := (pts[at + 1] - pts[at - 1]).normalized()
			var n := Vector2(-dir.y, dir.x)
			if (pts[at] - c).dot(n) < 0.0: n = -n
			var mid := pts[at]
			for i in pts.size():
				var w := 1.0 - smoothstep(q["r"], q["r"] + 190.0, mid.distance_to(pts[i]))
				pts[i] += n * (need - d + 2.0) * w * minf(1.0, minf(i, pts.size() - 1 - i) / 6.0)
			moved = true
		if not moved: break
	return pts

## Un camino que no pisa lugares ni pueblos ni va encimado a otro.
func _clear(pts: PackedVector2Array, margin: float) -> bool:
	var along := 0
	for i in pts.size():
		var p := pts[i]
		if absf(p.x) > HALF - 60.0 or absf(p.y) > HALF - 60.0 or in_town(p, 12.0) >= 0: return false
		for q in pois_near(p): if p.distance_to(q["pos"]) < q["r"] + margin: return false
		if i > 3 and i < pts.size() - 4 and road_distance(p, 11.0) < 11.0: along += 1
	return along < 8

## Huellas de tierra: unas van de un lugar a otro y otras no llevan a nada.
func _make_tracks(rng: RandomNumberGenerator) -> void:
	var ends := pois.filter(func(q): return q.has("road"))
	var links := {}
	for a in ends:
		var near := ends.filter(func(b): return b["pos"].distance_to(a["pos"]) < 1000.0 and b["pos"].distance_to(a["pos"]) > 300.0 and a["id"] < b["id"] and links.get(b["id"], 0) < 1)
		near.sort_custom(func(b, c): return a["pos"].distance_squared_to(b["pos"]) < a["pos"].distance_squared_to(c["pos"]))
		for b in near:
			if links.get(a["id"], 0) >= 1: break
			var p := _mouth(a)
			var e := _mouth(b)
			var pts := _avoid(_spline([p, (p + e) / 2.0 + (e - p).orthogonal() * rng.randf_range(-0.2, 0.2), e], 10.0))
			if not _clear(pts, 8.0): continue
			links[a["id"]] = links.get(a["id"], 0) + 1
			links[b["id"]] = links.get(b["id"], 0) + 1
			_add_road("tierra", pts, 4.0, {"id": _trail(pts)})
	var mains := roads.filter(_is_main)
	var made := 0
	for attempt in 90:
		if made >= 26: break
		var pts: PackedVector2Array = mains[rng.randi() % mains.size()]["pts"]
		var i := rng.randi_range(20, pts.size() - 21)
		var dir := (pts[i + 1] - pts[i - 1]).normalized()
		var n := Vector2(-dir.y, dir.x) * (1.0 if rng.randf() < 0.5 else -1.0)
		var far := rng.randf_range(300, 780)
		var end := pts[i] + n.rotated(rng.randf_range(-0.5, 0.5)) * far
		if road_distance(end, 110.0) < 110.0: continue
		var line := _spline([pts[i], pts[i] + n * 26.0, pts[i].lerp(end, 0.55) + n.orthogonal() * far * rng.randf_range(-0.2, 0.2), end], 10.0)
		if not _clear(line, 10.0): continue
		_add_road("tierra", line, 4.0, {"id": _trail(line)})
		made += 1

func _mouth(q: Dictionary) -> Vector2: ## dónde se despega una huella de la entrada de un lugar
	var pts: PackedVector2Array = roads[q["road"]]["pts"]
	for i in range(pts.size() - 1, 2, -1): if pts[i].distance_to(q["pos"]) > q["r"] + 34.0: return pts[i]
	return pts[2]

## El desarmadero más cercano al taller: está marcado en el mapa desde el principio.
func first_yard() -> String:
	var home: Vector2 = poi("taller")["pos"]
	var best := {}
	for q in pois: if q["kind"] == "desarmadero" and (best.is_empty() or home.distance_to(q["pos"]) < home.distance_to(best["pos"])): best = q
	return best["id"]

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
			"cochera":
				_put(q, 0, -12, 20, 11, 4.6, "galpon", 0.0, rng.randf())
				for i in 3: _put(q, 12.5 + rng.randf_range(-0.5, 0.5), -11.0 + i * 1.6, 0.8, 0.8, rng.randf_range(0.5, 1.4), "gomas")
				_put(q, -12.5, -9, 0.6, 0.6, 0.9, "tambor", 0.0, rng.randf())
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
		"cochera": [[Vector2(-5.5, -1), 0.25], [Vector2(5.5, 0), -0.3]],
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
	for q in pois_near(p): if p.distance_to(q["pos"]) < q["r"] + 4.0: return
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
