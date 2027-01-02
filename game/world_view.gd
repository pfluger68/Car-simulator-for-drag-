class_name WorldView
extends Node3D
## Dibuja el mapa abierto por sectores alrededor de un punto.

const SIZE := 256.0
const NEAR := 850.0
const FAR := 3000.0

var map := WorldMap.get_map()
var chunks := {}      # Vector2i -> {"lod", "node", "trees"}
var _jobs := {}       # Vector2i -> [tarea, lod, resultado]
var _ground: ShaderMaterial
var _grass_mat: ShaderMaterial
var _blade: ArrayMesh
var patches := {}     # pasto cercano
var _gjobs := {}
var _leaf: ShaderMaterial
var _crown: ArrayMesh
var _blob: ArrayMesh
var _trunk: Mesh
var _bark: StandardMaterial3D
var _t := 0.0
var _facade: ShaderMaterial
var _bulb: StandardMaterial3D
var _lamps: Array = []       # posición de cada farol
var _pool: Array[OmniLight3D] = []
var _sheet: ShaderMaterial
var _parked := []            # autos estacionados del mapa
var _shown := {}             # índice -> CarBake
var _water: StandardMaterial3D

const PATCH := 32.0

func setup(focus: Vector2) -> void:
	_ground = Studio.world_mat("suelo")
	_blade = _make_tuft()
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = Shader.new()
	_grass_mat.shader.code = "shader_type spatial;\nrender_mode cull_disabled;\nvoid fragment() { ALBEDO = COLOR.rgb * COLOR.rgb * 1.1; ROUGHNESS = 1.0; SPECULAR = 0.05; NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); }"
	_leaf = leaf_mat()
	_crown = crown(46, 0.62)
	_bark = _flat(Color("5a4a3a"))
	_trunk = Geo.cyl(0.16, 1.0, 0.1, 6)
	_blob = crown(16, 1.0) # de lejos, menos tarjetas y más grandes
	Loading.step("Abriendo los caminos", 0.05)
	_roads()
	Loading.step("Levantando los pueblos", 0.15)
	_buildings()
	_sidewalks()
	Loading.step("Poniendo los carteles", 0.35)
	_signs()
	_plazas()
	Loading.step("Estacionando los autos", 0.4)
	_park(focus, 999)
	# Lo cercano se arma antes de mostrar nada
	_want(focus)
	var near := PI * pow(NEAR / SIZE, 2.0)
	while _jobs.values().any(func(j): return j[1] == 0):
		_collect(99)
		Loading.step("Armando el terreno", 0.5 + 0.3 * minf(1.0, chunks.size() / near))
		OS.delay_msec(2)
		_want(focus)

func _exit_tree() -> void:
	for j in _gjobs.values(): WorkerThreadPool.wait_for_task_completion(j[0])
	for j in _jobs.values(): WorkerThreadPool.wait_for_task_completion(j[0])

func _flat(col: Color, rough := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic_specular = 0.2
	return m

func update(focus: Vector2, dt: float) -> void:
	_collect(2)
	_grass_collect()
	_t -= dt
	if _t > 0.0: return
	_t = 0.15
	_want(focus)
	_grass_want(focus)
	_park(focus, 2)

func trees_near(p: Vector2) -> Array:
	var out := []
	var c := Vector2i((p / SIZE).floor())
	for x in range(c.x - 1, c.x + 2):
		for z in range(c.y - 1, c.y + 2):
			for t in chunks.get(Vector2i(x, z), {}).get("trees", []): if p.distance_squared_to(t[0]) < 900.0: out.append(t)
	return out

func _want(focus: Vector2) -> void:
	var c := Vector2i((focus / SIZE).floor())
	var n := int(FAR / SIZE) + 1
	var list := []
	for x in range(c.x - n, c.x + n + 1):
		for z in range(c.y - n, c.y + n + 1):
			var key := Vector2i(x, z)
			var d := focus.distance_to((Vector2(key) + Vector2(0.5, 0.5)) * SIZE)
			if d > FAR: continue
			var lod := 0 if d < NEAR else 1
			if _jobs.has(key) or (chunks.has(key) and (chunks[key]["lod"] == lod or (lod == 1 and d < NEAR + 200.0))): continue
			list.append([d, key, lod])
	list.sort_custom(func(a, b): return a[0] < b[0])
	for q in list:
		if _jobs.size() >= 8: break
		var res := []
		var key: Vector2i = q[1]
		var lod: int = q[2]
		_jobs[key] = [WorkerThreadPool.add_task(func(): res.append(_compute(key, lod))), lod, res]
	for key in chunks.keys():
		if focus.distance_to((Vector2(key) + Vector2(0.5, 0.5)) * SIZE) > FAR + 400.0:
			chunks[key]["node"].queue_free()
			chunks.erase(key)

func _collect(most: int) -> void:
	for key in _jobs.keys():
		var j: Array = _jobs[key]
		if most <= 0: return
		if not WorkerThreadPool.is_task_completed(j[0]): continue
		WorkerThreadPool.wait_for_task_completion(j[0])
		_jobs.erase(key)
		if chunks.has(key): chunks[key]["node"].queue_free()
		chunks[key] = _mount(j[2][0], j[1])
		most -= 1

## --- Pasto alrededor del auto ---

static func leaf_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/shaders/hojas.gdshader")
	m.set_shader_parameter("leaf", preload("res://assets/texturas/hojas.webp"))
	return m

## Copa de radio 1 hecha con n tarjetas de hojas.
static func crown(n: int, size: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in n:
		var y := 1.0 - 2.0 * (i + 0.5) / n
		var a := i * 2.39996
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var at := d * rng.randf_range(0.42, 0.80)
		var b := Basis.looking_at((d + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))).normalized(), Vector3(0.13, 1, 0.07)).rotated(d, rng.randf() * TAU)
		var s := size * rng.randf_range(0.75, 1.15)
		var shade := lerpf(0.55, 1.0, clampf(y * 0.5 + 0.5, 0.0, 1.0)) * rng.randf_range(0.85, 1.0)
		for q in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
			var p: Vector3 = at + b * Vector3(q[0] * s, q[1] * s, 0)
			st.set_normal((p.normalized() + Vector3(0, 0.35, 0)).normalized())
			st.set_uv(Vector2(q[0], q[1]) * 0.5 + Vector2(0.5, 0.5))
			st.set_color(Color(shade, shade, shade))
			st.add_vertex(p)
	return st.commit()

func _make_tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 22:
		var a := rng.randf() * TAU
		var root := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.02, 0.30)
		var side := Vector3(-sin(a), 0, cos(a)) * rng.randf_range(0.006, 0.011)
		var tip := root * 1.9 + Vector3(0, rng.randf_range(0.10, 0.42), 0)
		for q in [root - side, tip, root + side]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(0.62, 0.62, 0.62) if q != tip else Color.WHITE)
			st.add_vertex(q)
	return st.commit()

func _grass_want(focus: Vector2) -> void:
	var c := Vector2i((focus / PATCH).floor())
	for x in range(c.x - 2, c.x + 3):
		for z in range(c.y - 2, c.y + 3):
			var key := Vector2i(x, z)
			if patches.has(key) or _gjobs.has(key) or _gjobs.size() > 5: continue
			var res := []
			_gjobs[key] = [WorkerThreadPool.add_task(func(): res.append(_grass_compute(key))), res]
	for key in patches.keys():
		if focus.distance_to((Vector2(key) + Vector2(0.5, 0.5)) * PATCH) > PATCH * 4.5:
			patches[key].queue_free()
			patches.erase(key)

func _grass_compute(key: Vector2i) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var xf := []
	var co := []
	var near_poi := map.pois.filter(func(q): return ((Vector2(key) + Vector2(0.5, 0.5)) * PATCH).distance_to(q["pos"]) < q["r"] + 60.0)
	for i in [500, 700, 1100, 1300][clampi(Gfx.level, 0, 3)]:
		var p := (Vector2(key) + Vector2(rng.randf(), rng.randf())) * PATCH
		var s := rng.randf_range(0.6, 1.5)
		if map.in_town(p, 6.0) >= 0: continue
		var r := map.nearest_road(p, 12.0)
		if r["d"] < r["w"] / 2.0 + 0.7: continue
		if near_poi.any(func(q): return p.distance_to(q["pos"]) < q["r"] and rng.randf() < 0.93): continue
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.3), s)), Vector3(p.x, map.height(p) - 0.03, p.y)))
		co.append(map.ground_color(p).lerp(Color("a39a58"), rng.randf() * 0.5).lightened(0.05))
	return [xf, co]

func _grass_collect() -> void:
	for key in _gjobs.keys():
		if not WorkerThreadPool.is_task_completed(_gjobs[key][0]): continue
		WorkerThreadPool.wait_for_task_completion(_gjobs[key][0])
		var d: Array = _gjobs[key][1][0]
		_gjobs.erase(key)
		var mi: Node3D = _multi(self, _blade, _grass_mat, d[0], d[1]) if not d[0].is_empty() else Node3D.new()
		if d[0].is_empty(): add_child(mi)
		else: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patches[key] = mi
		return

func color_at(p: Vector2, near_poi: Array) -> Color:
	var t := map.in_town(p, 8.0)
	if t >= 0:
		var town: Dictionary = WorldMap.TOWNS[t]
		var o: Vector2 = town["pos"] - Vector2(town["nx"], town["nz"]) * WorldMap.BLOCK / 2.0
		var cell := ((p - o) / WorldMap.BLOCK).floor()
		return Color("66703a") if cell == Vector2(int(town["nx"]) / 2, int(town["nz"]) / 2) else Color("7f7a6f")
	var col := map.ground_color(p)
	for q in near_poi: col = col.lerp(Color("8a7355"), 0.8 * (1.0 - smoothstep(q["r"] * 0.8, q["r"] + 22.0, p.distance_to(q["pos"]))))
	return col

## Corre en otro hilo: sólo cálculos.
func _compute(key: Vector2i, lod: int) -> Dictionary:
	var n := 16 if lod == 0 else 4
	var step := SIZE / n
	var o := Vector2(key) * SIZE
	var mid := o + Vector2(SIZE, SIZE) / 2.0
	var near_poi := map.pois.filter(func(q): return mid.distance_to(q["pos"]) < 330.0)
	var hs := {}
	for i in range(-1, n + 2): for j in range(-1, n + 2): hs[Vector2i(i, j)] = map.height(o + Vector2(i, j) * step)
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var co := PackedColorArray()
	var ix := PackedInt32Array()
	var w := n + 3
	for i in range(-1, n + 2):
		for j in range(-1, n + 2):
			# El anillo de afuera es una pollera que tapa las rendijas entre sectores
			var c := Vector2i(clampi(i, 0, n), clampi(j, 0, n))
			var p := o + Vector2(c) * step
			var rim := i != c.x or j != c.y
			v.append(Vector3(p.x, hs[c] - (9.0 if rim else 0.0), p.y))
			nr.append(Vector3(hs[c + Vector2i(-1, 0)] - hs[c + Vector2i(1, 0)], 2.0 * step, hs[c + Vector2i(0, -1)] - hs[c + Vector2i(0, 1)]).normalized())
			co.append(color_at(p, near_poi))
			if i <= n and j <= n:
				var a := (i + 1) * w + j + 1
				for q in [a, a + w, a + w + 1, a, a + w + 1, a + 1]: ix.append(q)
	return {"v": v, "n": nr, "c": co, "i": ix, "trees": map.trees_in(key, SIZE), "seed": hash(key)}

func _mount(d: Dictionary, lod: int) -> Dictionary:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = d["v"]
	arr[Mesh.ARRAY_NORMAL] = d["n"]
	arr[Mesh.ARRAY_COLOR] = d["c"]
	arr[Mesh.ARRAY_INDEX] = d["i"]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var node := Geo.inst(m, _ground)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	if not d["trees"].is_empty(): _trees(node, d["trees"], d["seed"], lod)
	return {"lod": lod, "node": node, "trees": d["trees"]}

func _trees(parent: Node3D, list: Array, sd: int, lod: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var leaf := []
	var trunk := []
	for t in list:
		var p: Vector2 = t[0]
		var h: float = t[1]
		var y := map.height(p) - 0.15
		var base := Vector3(p.x, y, p.y)
		var col: Color = [Color("5d6b2e"), Color("5b6a4a"), Color("4c5a2a")][t[2]].lerp(Color("84803a"), rng.randf() * 0.4)
		var th := h * (0.3 if t[2] == 0 else 0.55)
		trunk.append(Transform3D(Basis.from_scale(Vector3(h / 7.0, th, h / 7.0)), base + Vector3(0, th / 2, 0)))
		var blobs: Array = [[0.0, 0.42, 0.13, 0.27, 0.0], [0.0, 0.68, 0.1, 0.32, 0.0]] if t[2] == 0 else [[0.10, 0.62, 0.2, 0.18, 1.0], [-0.12, 0.76, 0.2, 0.17, 2.0], [0.02, 0.89, 0.15, 0.13, 3.0]] if t[2] == 1 else [[0.18, 0.55, 0.33, 0.26, 0.4], [-0.2, 0.6, 0.32, 0.27, 2.0], [0.05, 0.76, 0.3, 0.24, 4.0]]
		if lod == 1: blobs = [blobs[0], blobs[-1]]
		var turn := rng.randf() * TAU
		for b in blobs:
			var off := Vector3(cos(turn + b[4]) * b[0] * h, b[1] * h, sin(turn + b[4]) * b[0] * h)
			leaf.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(b[2], b[3], b[2]) * h * rng.randf_range(0.88, 1.12)), base + off), col.darkened(rng.randf() * 0.18)])
	_multi(parent, _crown if lod == 0 else _blob, _leaf, leaf.map(func(q): return q[0]), leaf.map(func(q): return q[1]))
	if lod == 0: _multi(parent, _trunk, _bark, trunk)

func _multi(parent: Node, mesh: Mesh, mat: Material, xfs: Array, colors: Array = [], custom: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.use_custom_data = not custom.is_empty()
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if mm.use_colors: mm.set_instance_color(i, colors[i])
		if mm.use_custom_data: mm.set_instance_custom_data(i, custom[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	parent.add_child(mi)
	return mi

## --- Rutas ---

func _roads() -> void:
	var lift := {"tierra": 0.035, "calle": 0.05, "ruta": 0.075}
	var mats := {}
	for r in map.roads:
		var pts: PackedVector2Array = r["pts"]
		var chunk := 60
		for from in range(0, pts.size() - 1, chunk):
			Loading.beat()
			var v := PackedVector3Array()
			var uv := PackedVector2Array()
			var nr := PackedVector3Array()
			var ix := PackedInt32Array()
			var dist := 0.0
			for i in range(from, mini(from + chunk + 1, pts.size())):
				if i > from: dist += pts[i].distance_to(pts[i - 1])
				var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
				var side: Vector2 = Vector2(-dir.y, dir.x) * r["w"] / 2.0
				for s in [-1.0, 0.0, 1.0]:
					var p: Vector2 = pts[i] + side * s
					v.append(Vector3(p.x, map.road_height(p) + lift[r["kind"]], p.y))
					uv.append(Vector2(0.5 + s * 0.5, dist / 9.0))
					nr.append(Vector3.UP)
				if i > from:
					var a := (i - from) * 3
					for s in 2: for q in [a - 3 + s, a + 1 + s, a - 2 + s, a - 3 + s, a + s, a + 1 + s]: ix.append(q)
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = nr
			arr[Mesh.ARRAY_TEX_UV] = uv
			arr[Mesh.ARRAY_INDEX] = ix
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var key: String = "%s:%s" % [r["kind"], r["w"]]
			if not mats.has(key):
				mats[key] = Studio.world_mat("camino" if r["kind"] != "calle" else "calle")
				mats[key].set_shader_parameter("kind", ["tierra", "calle", "ruta"].find(r["kind"]))
				mats[key].set_shader_parameter("width", float(r["w"]))
				mats[key].set_shader_parameter("towns", WorldMap.TOWNS.map(func(t): return Vector4(t["pos"].x, t["pos"].y, t["nx"] * WorldMap.BLOCK / 2.0, t["nz"] * WorldMap.BLOCK / 2.0)))
			var mat: ShaderMaterial = mats[key]
			var mi := Geo.inst(m, mat)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 2600.0
			add_child(mi)

## --- Edificios ---

func night(amount: float, eye: Vector3) -> void:
	_facade.set_shader_parameter("night", amount)
	_bulb.emission_energy_multiplier = amount * 6.0
	_sheet.set_shader_parameter("night", amount)
	if amount < 0.05:
		for o in _pool: o.visible = false
		return
	var near := []
	for l in _lamps:
		var d: float = l.distance_squared_to(eye)
		if d < 12000.0: near.append([d, l])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in _pool.size():
		_pool[i].visible = i < near.size()
		if i >= near.size(): continue
		_pool[i].position = near[i][1] - Vector3(0, 0.15, 0)
		_pool[i].light_energy = amount * 7.0 * (1.0 - smoothstep(70.0, 105.0, sqrt(near[i][0])))

func _sidewalks() -> void:
	var m := Studio.world_mat("vereda")
	m.set_shader_parameter("horm_c", CarMat.tex("hormigon_c"))
	var w := WorldMap.BLOCK - WorldMap.STREET
	for t in WorldMap.TOWNS:
		var xf := []
		for x in int(t["nx"]):
			for z in int(t["nz"]):
				var c: Vector2 = t["pos"] + (Vector2(x, z) + Vector2(0.5, 0.5) - Vector2(t["nx"], t["nz"]) / 2.0) * WorldMap.BLOCK
				for s in 4: xf.append(Transform3D(Basis(Vector3.UP, s * PI / 2), Vector3(c.x, map.height(c) + 0.02, c.y)) * Geo.at(0, 0, w / 2 - 1.5))
		_multi(self, Geo.bx(w, 0.16, 3.0), m, xf)

func _gable() -> ArrayMesh: ## techo a dos aguas de 1 x 1 x 1, apoyado en y = 0
	return Geo.extrude(PackedVector2Array([Vector2(-0.53, -0.02), Vector2(0.53, -0.02), Vector2(0.53, 0.02), Vector2(0, 1), Vector2(-0.53, 0.02)]), 1.06)

func _buildings() -> void:
	var fac := Studio.world_mat("fachada")
	_facade = fac
	var tint := _flat(Color.WHITE, 0.8)
	tint.vertex_color_use_as_albedo = true
	tint.vertex_color_is_srgb = true
	var box := Geo.bx(1, 1, 1)
	var gable := _gable()
	var junk := Studio.world_mat("chatarra")
	var heap := (load("res://assets/autos/chatarra.glb") as PackedScene).instantiate()
	var hulls: Array = heap.find_children("*", "MeshInstance3D", true, false).map(func(m): return m.mesh)
	heap.free()
	var silo := Geo.cyl(0.5, 1.0, -1.0, 20)
	var cone := Geo.cyl(0.52, 1.0, 0.04, 20)
	var groups := {}
	var bulbs := []
	var fine := {}
	var signs := {}
	_sheet = ShaderMaterial.new()
	_sheet.shader = load("res://game/shaders/cartel.gdshader")
	_sheet.set_shader_parameter("sheet", load("res://assets/texturas/carteles.webp"))
	_bulb = CarBake.glow(Color("ffc37a"), Color("e8e2d0"))
	var style := {"casa": 0.0, "edificio": 0.0, "casco": 0.0, "casilla": 0.0, "salon": 2.0, "tapera": 3.0, "galpon": 1.0, "granero": 1.0, "chapa": 1.0}
	var roofs := {"casa": Color("8a4a34"), "casco": Color("8c4b36"), "tapera": Color("6d5a4a"), "granero": Color("77706a"), "galpon": Color("868b8c"), "casilla": Color("7c8284")}
	var rusty := [Color("7a4b33"), Color("5d6b74"), Color("8b7a5e"), Color("4d5a48"), Color("6d3529"), Color("9a958a")]
	var pole := {} # el poste anterior, para tender los cables
	for s in map.solids:
		Loading.beat()
		var c: Vector2 = s["c"]
		var g := Vector2i((c / 500.0).floor())
		if not groups.has(g): groups[g] = {"box": [[], []], "roof": [[], []], "wreck": [[], []], "silo": [[], []], "cone": [[], []], "plain": [[], []], "leaf": [[], []]}
		var y := map.height(c)
		var h: Vector2 = s["h"]
		var b := Basis(Vector3.UP, s["rot"])
		var tall: float = s["tall"]
		var kind: String = s["kind"]
		var G: Dictionary = groups[g]
		var add := func(to: String, size: Vector3, off: Vector3, data: Variant):
			G[to][0].append(Transform3D(b * Basis.from_scale(size), Vector3(c.x, y, c.y) + b * off))
			G[to][1].append(data)
		var g2 := Vector2i((c / 160.0).floor())
		var trim := func(size: Vector3, off: Vector3, col: Color, tilt := 0.0):
			if not fine.has(g2): fine[g2] = [[], []]
			fine[g2][0].append(Transform3D(b * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(size), Vector3(c.x, y, c.y) + b * off))
			fine[g2][1].append(col)
		var sign := func(size: Vector2, off: Vector3, n: int, lit: float, turn := 0.0):
			if not signs.has(g2): signs[g2] = [[], []]
			signs[g2][0].append(Transform3D(b * Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(size.x, size.y, 1)), Vector3(c.x, y, c.y) + b * off))
			signs[g2][1].append(Color(n, lit, 0, 0))
		var look: float = style.get(kind, 0.0)
		if kind == "edificio" and map.in_town(c) >= 0: look = _dress(s, trim, sign)
		if kind == "casa": _house(s, trim)
		if style.has(kind):
			var foot := 0.8 if kind != "chapa" else 0.3
			add.call("box", Vector3(h.x * 2, tall + foot, h.y * 2), Vector3(0, (tall - foot) / 2, 0), Color(h.x * 2, tall + foot, h.y * 2, look + clampf(s["tint"], 0, 0.98)))
			if roofs.has(kind): add.call("roof", Vector3(h.x * 2, minf(h.x, h.y) * 0.55, h.y * 2), Vector3(0, tall, 0), roofs[kind].lerp(Color("5b4a40"), s["tint"] * 0.6))
		match kind:
			"auto": _parked.append(s)
			"fuente":
				add.call("silo", Vector3(5.2, 0.55, 5.2), Vector3(0, 0.27, 0), Color("b9b2a2"))
				add.call("silo", Vector3(1.0, 1.5, 1.0), Vector3(0, 0.75, 0), Color("a9a294"))
				add.call("silo", Vector3(2.2, 0.16, 2.2), Vector3(0, 1.5, 0), Color("b9b2a2"))
				add.call("silo", Vector3(0.4, 0.9, 0.4), Vector3(0, 2.0, 0), Color("a9a294"))
			"cesto":
				trim.call(Vector3(0.38, 0.6, 0.38), Vector3(0, 0.62, 0), Color("2e5a43"))
				trim.call(Vector3(0.42, 0.05, 0.42), Vector3(0, 0.94, 0), Color("23272a"))
				trim.call(Vector3(0.06, 0.5, 0.06), Vector3(0, 0.25, 0), Color("23272a"))
			"esquina":
				trim.call(Vector3(0.06, tall, 0.06), Vector3(0, tall / 2, 0), Color("6f7679"))
				var cx := int(s["tint"]) / 31
				var cz := int(s["tint"]) % 31
				for e in [[30 + cx % 9, PI / 2, tall - 0.12], [39 + cz % 6, 0.0, tall - 0.32]]:
					trim.call(Vector3(0.02, 0.19, 1.05) if e[1] > 1.0 else Vector3(1.05, 0.19, 0.02), Vector3(0, e[2], 0), Color("17457a"))
					for q in 2: sign.call(Vector2(1.05, 0.19), Vector3(0, e[2], 0) + Basis(Vector3.UP, e[1] + q * PI) * Vector3(0, 0, 0.014), e[0], 0.0, e[1] + q * PI)
			"silo":
				add.call("silo", Vector3(h.x * 2, tall, h.x * 2), Vector3(0, tall / 2, 0), Color("b7b6ae"))
				add.call("cone", Vector3(h.x * 2, 1.8, h.x * 2), Vector3(0, tall + 0.9, 0), Color("9d9c95"))
			"pila":
				for k in int(round(tall / 1.3)): add.call("wreck", Vector3(1.0, 1.0, 1.0), Vector3(sin(k * 2.1 + s["tint"] * 9) * 0.15, k * 1.12 - 0.1, 0), rusty[int(s["tint"] * 40 + k * 2) % 6])
			"grua":
				add.call("plain", Vector3(7.2, 0.35, 2.1), Vector3(0, 0.85, 0), Color("3a3b3c"))
				add.call("plain", Vector3(1.9, 1.75, 2.2), Vector3(2.5, 1.85, 0), Color("c98d2b"))
				add.call("plain", Vector3(1.0, 0.7, 2.24), Vector3(2.75, 2.15, 0), Color("20282c"))
				add.call("plain", Vector3(4.6, 0.12, 2.3), Vector3(-1.2, 1.1, 0), Color("8b4a30"))
				add.call("plain", Vector3(0.2, 1.7, 0.2), Vector3(-1.6, 1.9, 0), Color("c98d2b"))
				for q in [2.4, -1.4, -2.5]: add.call("plain", Vector3(0.85, 0.85, 2.3), Vector3(q, 0.42, 0), Color("181818"))
			"gomas":
				for k in int(tall / 0.22): add.call("silo", Vector3(0.68, 0.2, 0.68), Vector3(sin(k * 2.3) * 0.06, 0.12 + k * 0.22, cos(k * 1.7) * 0.06), Color("1d1d1e"))
			"tambor": add.call("silo", Vector3(0.6, tall, 0.6), Vector3(0, tall / 2, 0), [Color("3f5f7a"), Color("8c3a25"), Color("6d6a45")][int(s["tint"] * 2.99)])
			"arbol":
				if map.in_town(c) >= 0: # cantero con cordón
					trim.call(Vector3(1.06, 0.10, 1.06), Vector3(0, 0.09, 0), Color("9b968b"))
					trim.call(Vector3(0.88, 0.10, 0.88), Vector3(0, 0.105, 0), Color("4a3a2a"))
				add.call("silo", Vector3(0.24, tall * 0.6, 0.24), Vector3(0, tall * 0.3, 0), Color("5a4a3a"))
				for k in 3: add.call("leaf", Vector3(tall * 0.24, tall * 0.2, tall * 0.24), Vector3(cos(k * 2.1 + s["tint"] * 6) * tall * 0.12, tall * (0.62 + k * 0.11), sin(k * 2.1 + s["tint"] * 6) * tall * 0.12), Color("56682f").lerp(Color("7f7d38"), fposmod(s["tint"] * 7 + k * 0.2, 1.0) * 0.6))
			"molino":
				for q in 4: add.call("plain", Vector3(0.1, tall, 0.1), Vector3(0.7 * (1 if q % 2 else -1), tall / 2, 0.7 * (1 if q > 1 else -1)), Color("8d8f8f"))
				for q in 3: add.call("plain", Vector3(1.5, 0.08, 1.5), Vector3(0, 2.8 + q * 3.2, 0), Color("85888a"))
			"farol":
				var lh := y + 5.7
				var lamp := Vector3(c.x, lh, c.y) + b * Vector3(0, 0, 1.5)
				_lamps.append(lamp)
				bulbs.append(Transform3D(b, lamp))
				add.call("plain", Vector3(0.11, tall - 0.2, 0.11), Vector3(0, tall / 2, 0), Color("4b5052"))
				add.call("plain", Vector3(0.08, 0.08, 1.7), Vector3(0, tall - 0.2, 0.8), Color("4b5052"))
			"poste":
				add.call("plain", Vector3(0.2, tall, 0.2), Vector3(0, tall / 2, 0), Color("6b5a47"))
				add.call("plain", Vector3(1.9, 0.12, 0.12), Vector3(0, tall - 0.5, 0), Color("6b5a47"))
				var tip := Transform3D(b, Vector3(c.x, y + tall - 0.36, c.y))
				for x in [-0.85, 0.0, 0.85]:
					trim.call(Vector3(0.07, 0.14, 0.07), Vector3(x, tall - 0.37, 0), Color("7d8a86")) # aisladores
					if pole.is_empty() or pole["c"].distance_to(c) > 80.0: continue
					var from: Vector3 = pole["tip"] * Vector3(x, 0, 0)
					var to: Vector3 = tip * Vector3(x, 0, 0)
					for k in 6: # cable con comba
						var p0 := from.lerp(to, k / 6.0) - Vector3(0, 0.9 * sin(PI * k / 6.0), 0)
						var p1 := from.lerp(to, (k + 1) / 6.0) - Vector3(0, 0.9 * sin(PI * (k + 1) / 6.0), 0)
						fine[g2][0].append(Transform3D(Basis.looking_at(p1 - p0) * Basis.from_scale(Vector3(0.022, 0.022, p0.distance_to(p1))), (p0 + p1) / 2.0))
						fine[g2][1].append(Color("1c1e20"))
				pole = {"c": c, "tip": tip}
	_multi(self, Geo.bx(0.24, 0.1, 0.55), _bulb, bulbs)
	for g in fine: _multi(self, box, tint, fine[g][0], fine[g][1]).visibility_range_end = 420.0
	var card := QuadMesh.new()
	for g in signs:
		var mi := _multi(self, card, _sheet, signs[g][0], [], signs[g][1])
		mi.visibility_range_end = 340.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 18:
		var o := OmniLight3D.new()
		o.light_color = Color("ffbe78")
		o.omni_range = 22.0
		o.omni_attenuation = 1.2
		o.visible = false
		add_child(o)
		_pool.append(o)
	for g in groups:
		Loading.beat()
		var G: Dictionary = groups[g]
		for k in {"roof": gable, "wreck": null, "silo": silo, "cone": cone, "plain": box, "leaf": _crown}:
			if G[k][0].is_empty(): continue
			if k == "wreck": # se reparten entre los modelos aplastados
				for w in hulls.size():
					var own := range(G[k][0].size()).filter(func(i): return i % hulls.size() == w)
					if not own.is_empty(): _multi(self, hulls[w], junk, own.map(func(i): return G[k][0][i]), own.map(func(i): return G[k][1][i])).visibility_range_end = 900.0
				continue
			var mi := _multi(self, {"roof": gable, "silo": silo, "cone": cone, "plain": box, "leaf": _crown}[k], {"wreck": junk, "leaf": _leaf}.get(k, tint), G[k][0], G[k][1])
			mi.visibility_range_end = 2600.0
		if not G["box"][0].is_empty(): _multi(self, box, fac, G["box"][0], [], G["box"][1]).visibility_range_end = 2600.0
	for q in map.pois: # rueda de los molinos
		if q["kind"] != "granja": continue
		var p := WorldMap.to_world(q, Vector2(-42, 6))
		var fan := Node3D.new()
		fan.position = Vector3(p.x, map.height(p) + 10.4, p.y)
		add_child(fan)
		for k in 12: fan.add_child(Geo.inst(Geo.bx(0.34, 1.35, 0.03), Geo.mat("alu"), Transform3D(Basis(Vector3.BACK, TAU * k / 12), Vector3.ZERO) * Geo.at(0, 0.95, 0, Vector3(0, 28, 0))))
		var tw := fan.create_tween().set_loops()
		tw.tween_property(fan, "rotation:z", TAU, 5.0).from(0.0)

const CLOTH := ["#8c2f25", "#2e5a43", "#24466b", "#c29a3d", "#5b2a3a", "#d8d2c0"]

## Molduras, balcones, toldo y cartel de un edificio. Devuelve el estilo de su fachada.
func _dress(s: Dictionary, trim: Callable, sign: Callable) -> float:
	var h: Vector2 = s["h"]
	var tall: float = s["tall"]
	var t: float = s["tint"]
	var pick := func(k: float) -> float: return fposmod(t * k + s["c"].x * 0.137 + s["c"].y * 0.071, 1.0)
	var floors := int(round((tall - 0.7) / 3.2))
	var light := Color("cfc6b4").lerp(Color("9d9384"), pick.call(3.0))
	trim.call(Vector3(h.x * 2 + 0.26, 0.2, h.y * 2 + 0.26), Vector3(0, tall + 0.02, 0), light)
	if floors > 1:
		trim.call(Vector3(h.x * 2 + 0.1, 0.16, h.y * 2 + 0.1), Vector3(0, 3.2, 0), light)
		for q in 2: # tanque de agua y caja del ascensor
			if q == 0: trim.call(Vector3(2.2, 1.9, 2.4), Vector3(-h.x * 0.4, tall + 1.0, -h.y * 0.3), Color("a89e8e"))
			elif pick.call(5.0) > 0.4:
				trim.call(Vector3(1.3, 1.3, 1.3), Vector3(h.x * 0.45, tall + 1.5, 0), Color("7f8b92"))
				trim.call(Vector3(1.1, 0.8, 1.1), Vector3(h.x * 0.45, tall + 0.5, 0), Color("6e675d"))
	var shop: bool = floors > 1 or pick.call(9.0) < 0.72
	if not shop: return 0.0
	var wide := h.x * 2
	var broad := minf(wide * 0.74, 6.4 if floors == 1 else 3.3) # con piso arriba, que entre debajo del balcón
	var up := 3.22 if floors == 1 else 2.87
	var shop_name := int(pick.call(13.0) * 29.99)
	trim.call(Vector3(broad + 0.10, broad * 0.15 + 0.10, 0.12), Vector3(0, up, h.y + 0.06), Color("2b2d2f")) # cajón del cartel
	sign.call(Vector2(broad, broad * 0.15), Vector3(0, up, h.y + 0.128), shop_name, 1.0)
	if pick.call(37.0) < 0.5: # cartel saliente, se lee caminando o manejando
		var out := Vector3(wide * 0.5 - 0.7, 3.45 if floors > 1 else 2.95, h.y + 1.02)
		trim.call(Vector3(0.07, 0.34, 1.96), out, Color("2b2d2f"))
		for q in [-1.0, 1.0]: sign.call(Vector2(1.9, 0.285), out + Vector3(q * 0.042, 0, 0), shop_name, 1.0, q * PI / 2)
	if pick.call(17.0) < 0.6:
		var col := Color(CLOTH[int(pick.call(19.0) * 5.99)])
		trim.call(Vector3(wide * 0.94, 0.04, 1.35), Vector3(0, 2.52, h.y + 0.62), col, 0.36)
		trim.call(Vector3(wide * 0.94, 0.17, 0.03), Vector3(0, 2.2, h.y + 1.25), col.darkened(0.15))
	if floors < 3 or pick.call(23.0) < 0.4: return 4.0
	var n := int(maxf(1.0, floorf((wide - 0.8) / 2.9)))
	var rail := light if pick.call(29.0) > 0.5 else Color("3b4144")
	for f in range(1, floors):
		for k in n:
			var x := ((k + 0.5) / n - 0.5) * wide
			var y := f * 3.2
			trim.call(Vector3(2.1, 0.14, 1.0), Vector3(x, y + 0.02, h.y + 0.5), light)
			if rail == light: trim.call(Vector3(2.1, 0.85, 0.07), Vector3(x, y + 0.5, h.y + 0.96), light)
			else:
				trim.call(Vector3(2.1, 0.05, 0.05), Vector3(x, y + 1.0, h.y + 0.97), rail)
				for i in 8: trim.call(Vector3(0.025, 0.92, 0.025), Vector3(x - 1.03 + i * 0.294, y + 0.54, h.y + 0.97), rail)
			for e in [-1.03, 1.03]: trim.call(Vector3(0.05, 0.05 if rail != light else 0.85, 0.95), Vector3(x + e, y + (1.0 if rail != light else 0.5), h.y + 0.5), rail)
	return 5.0

func _house(s: Dictionary, trim: Callable) -> void: ## alero, escalón, chimenea y aire acondicionado
	var h: Vector2 = s["h"]
	var t: float = s["tint"]
	var n := maxf(1.0, floorf((h.x * 2 - 0.8) / 2.9))
	var x := ((floorf(n * 0.5) + 0.5) / n - 0.5) * h.x * 2
	trim.call(Vector3(1.5, 0.16, 0.7), Vector3(x, 0.06, h.y + 0.35), Color("a59c8c"))
	trim.call(Vector3(1.7, 0.08, 0.9), Vector3(x, 2.55, h.y + 0.42), Color("8a4a34").lerp(Color("5b4a40"), t * 0.6))
	trim.call(Vector3(0.6, 1.5, 0.6), Vector3(h.x * 0.55, s["tall"] + minf(h.x, h.y) * 0.4, -h.y * 0.35), Color("8f7565"))
	if fposmod(t * 31.0, 1.0) > 0.5: trim.call(Vector3(0.8, 0.52, 0.32), Vector3(h.x + 0.17, 2.6, 0).rotated(Vector3.UP, 0.0), Color("c9c8c2"))

func _plazas() -> void: ## senderos cruzados, bancos y el agua de la fuente
	_water = _flat(Color("2c4a50"), 0.05)
	_water.metallic_specular = 0.6
	var walk := []
	var wood := []
	var iron := []
	var pool := []
	for t in WorldMap.TOWNS:
		var c: Vector2 = t["pos"] + (Vector2(int(t["nx"]) / 2, int(t["nz"]) / 2) + Vector2(0.5, 0.5) - Vector2(t["nx"], t["nz"]) / 2.0) * WorldMap.BLOCK
		var at := Vector3(c.x, map.height(c), c.y)
		pool.append(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.56, 0)))
		var long := (WorldMap.BLOCK - WorldMap.STREET) / 2.0 - 3.0
		for k in 4:
			var b := Basis(Vector3.UP, k * PI / 2)
			walk.append(Transform3D(b * Basis.from_scale(Vector3(4.0, 0.12, long)), at + b * Vector3(0, 0.0, long / 2.0)))
			for z in [9.0, 16.0, 23.0]:
				for side in [-1.0, 1.0]:
					var f := Transform3D(b, at) * Transform3D(Basis(Vector3.UP, -side * PI / 2), Vector3(side * 2.7, 0, z))
					for i in 3: wood.append(f * Transform3D(Basis.from_scale(Vector3(1.7, 0.04, 0.12)), Vector3(0, 0.46, -0.05 + i * 0.15)))
					for i in 2: wood.append(f * Transform3D(Basis.from_scale(Vector3(1.7, 0.13, 0.04)), Vector3(0, 0.64 + i * 0.18, -0.16 - i * 0.03)))
					for x in [-0.7, 0.7]: iron.append(f * Transform3D(Basis.from_scale(Vector3(0.06, 0.88, 0.05)), Vector3(x, 0.44, -0.19)))
					for x in [-0.7, 0.7]: iron.append(f * Transform3D(Basis.from_scale(Vector3(0.06, 0.44, 0.05)), Vector3(x, 0.22, 0.24)))
	_multi(self, Geo.bx(1, 1, 1), Geo.tex("ripio", 0.5, Color("d9b98f")), walk)
	_multi(self, Geo.bx(1, 1, 1), _flat(Color("7a5230"), 0.7), wood)
	_multi(self, Geo.bx(1, 1, 1), _flat(Color("2a2e30"), 0.6), iron)
	_multi(self, Geo.cyl(2.35, 0.02, -1.0, 32), _water, pool)

## Autos estacionados: se arman de a poco los cercanos y se sueltan los lejanos.
func _park(focus: Vector2, most: int) -> void:
	var reach: float = [70.0, 100.0, 130.0, 160.0][clampi(Gfx.level, 0, 3)]
	for i in _parked.size():
		var s: Dictionary = _parked[i]
		var d := focus.distance_to(s["c"])
		if _shown.has(i):
			if d > reach + 25.0:
				_shown[i].queue_free()
				_shown.erase(i)
		elif d < reach and most > 0:
			most -= 1
			var n := CarBake.new()
			add_child(n)
			n.setup(s["model"], Color(Traffic.COLORS[int(s["tint"] * 9.99)]))
			n.beam.queue_free()
			(n.get_child(0) as MeshInstance3D).lod_bias = [0.6, 0.8, 1.2, 1.5][clampi(Gfx.level, 0, 3)]
			n.head.emission_energy_multiplier = 0.05
			n.brake.emission_energy_multiplier = 0.05
			n.position = Vector3(s["c"].x, map.height(s["c"]) + 0.06, s["c"].y)
			n.rotation.y = s["rot"]
			_shown[i] = n

func _board(p: Vector2, yaw: float, lines: String, col: Color, size := 0.0052, up := 2.6) -> void:
	var n := Node3D.new()
	n.position = Vector3(p.x, map.height(p), p.y)
	n.rotation.y = yaw
	add_child(n)
	var rows := lines.split("\n")
	var longest := 0
	for r in rows: longest = maxi(longest, r.length())
	var w := maxf(1.6, longest * 48 * size + 0.4)
	var h := rows.size() * 118 * size + 0.25
	n.add_child(Geo.inst(Geo.rbox(w + 0.10, h + 0.10, 0.05, 0.10, 0.006), _flat(Color("e9e6da"), 0.45), Geo.at(0, up, 0))) # borde claro
	n.add_child(Geo.inst(Geo.rbox(w, h, 0.05, 0.07, 0.004), _flat(col, 0.45), Geo.at(0, up, 0.012)))
	for s in [-1.0, 1.0]: n.add_child(Geo.inst(Geo.bx(0.09, up, 0.09), _bark, Geo.at(s * w * 0.36, up / 2, -0.06)))
	var l := Label3D.new()
	l.text = lines
	l.font = UI.font("Bold")
	l.font_size = 200
	l.pixel_size = size / 2.0
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.outline_size = 0
	l.modulate = Color("f4efe0")
	l.position = Vector3(0, up, 0.045)
	l.double_sided = false
	n.add_child(l)
	for c in n.get_children(): c.visibility_range_end = 420.0

func _signs() -> void:
	for q in map.pois:
		var fixed: bool = q["kind"] in ["taller", "pista", "clasicos"]
		var at: Vector2 = WorldMap.to_world(q, Vector2(9.0 if not fixed else 11.0, q["r"] * (0.95 if not fixed else 0.55)))
		_board(at, q["rot"], ("%s\n%s" % [WorldMap.KINDS[q["kind"]]["label"], q["name"]]) if not fixed else q["name"], Color("5b3f2a") if not fixed else Color("8c2f22"))
	# En la ruta: cartel de cada entrada y nombre de cada pueblo
	for r in map.roads:
		var pts: PackedVector2Array = r["pts"]
		if r["kind"] == "tierra":
			var q: Dictionary = {}
			for o in map.pois: if o["pos"].distance_to(pts[-1]) < o["r"]: q = o
			if q.is_empty(): continue
			var d: Vector2 = (pts[2] - pts[0]).normalized()
			var side: Vector2 = Vector2(-d.y, d.x)
			for s in [-1.0, 1.0]: _board(pts[0] + d * 8.0 + side * s * 7.0, atan2(side.x * s, side.y * s), q["name"], Color("2f5a43"), 0.0045, 2.1)
		elif r["kind"] == "ruta":
			for e in [[0, 14, 1.0], [pts.size() - 1, pts.size() - 15, -1.0]]:
				var near := map.in_town(pts[e[0]], 12.0)
				var d2: Vector2 = (pts[e[1]] - pts[e[0]]).normalized()
				if near < 0: # cruce en el campo: dice a qué pueblo lleva
					var to := map.in_town(pts[-1] if e[0] == 0 else pts[0], 12.0)
					if to >= 0: _board(pts[e[1]] + Vector2(-d2.y, d2.x) * 8.0, atan2(-d2.x, -d2.y), "%s\n%d km" % [WorldMap.TOWNS[to]["name"], maxi(1, roundi(pts.size() * 0.012))], Color("23507a"), 0.007, 3.0)
					continue
				var town: Dictionary = WorldMap.TOWNS[near]
				_board(pts[e[1]] + Vector2(d2.y, -d2.x) * 8.0, atan2(d2.x, d2.y), town["name"], Color("23507a"), 0.007, 3.0)
