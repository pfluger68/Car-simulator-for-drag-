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
var _leaf: StandardMaterial3D
var _blob: ArrayMesh
var _trunk: Mesh
var _bark: StandardMaterial3D
var _t := 0.0
var _facade: ShaderMaterial
var _bulb: StandardMaterial3D
var _lamps: Array = []       # posición de cada farol
var _pool: Array[OmniLight3D] = []

const PATCH := 32.0
const GROUND := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fine : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	float a = texture(fine, wp.xz * 0.011).r;
	float b = texture(fine, wp.zx * 0.13 + 0.3).r;
	float c = texture(fine, wp.xz * 0.9).r;
	vec3 base = COLOR.rgb * COLOR.rgb;
	float v = 0.55 + 0.35 * a + 0.35 * b + 0.45 * (c - 0.5);
	ALBEDO = mix(base * v, base * vec3(1.12, 0.98, 0.8) * v, smoothstep(0.5, 0.7, b));
	ROUGHNESS = 1.0; SPECULAR = 0.05;
}
"""
const FACADE := """
shader_type spatial;
varying vec3 lp; varying flat vec3 sz; varying vec3 ln; varying flat float style; varying flat float tint;
uniform float night = 0.0;
void vertex() {
	sz = INSTANCE_CUSTOM.xyz; style = floor(INSTANCE_CUSTOM.w); tint = fract(INSTANCE_CUSTOM.w);
	lp = VERTEX * sz; ln = NORMAL;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
void fragment() {
	float h = lp.y + sz.y * 0.5;
	bool side = abs(ln.y) < 0.5;
	bool xf = abs(ln.x) > 0.5;
	float u = xf ? lp.z : lp.x;
	float wide = xf ? sz.z : sz.x;
	vec3 pal[6] = vec3[](vec3(0.72,0.66,0.54), vec3(0.62,0.42,0.32), vec3(0.75,0.73,0.68), vec3(0.50,0.56,0.55), vec3(0.72,0.58,0.36), vec3(0.58,0.50,0.45));
	vec3 col = pal[int(tint * 5.99)];
	float rough = 0.9; float metal = 0.0; vec3 glow = vec3(0.0);
	if (style == 1.0) { // chapa acanalada
		float w = mix(0.5, sin(u * 22.0) * 0.5 + 0.5, clamp(1.5 - fwidth(u) * 14.0, 0.0, 1.0));
		vec3 tin[3] = vec3[](vec3(0.50,0.52,0.52), vec3(0.42,0.22,0.16), vec3(0.32,0.42,0.38));
		col = tin[int(tint * 2.99)] * (0.75 + 0.25 * w);
		col = mix(col, vec3(0.32, 0.18, 0.11), smoothstep(0.55, 0.9, hash(vec2(floor(u * 1.1), tint))) * (1.0 - h / sz.y) * 0.8);
		rough = 0.75;
		if (sz.y > 2.9 && side && !xf && ln.z > 0.5 && abs(u) < min(2.6, wide * 0.36) && h < min(3.4, sz.y * 0.75)) { col = vec3(0.035); rough = 1.0; metal = 0.0; }
	} else if (side) {
		float n = max(1.0, floor((wide - 0.8) / 2.9));
		float cell = (u / wide + 0.5) * n;
		float cw = wide / n;
		vec2 w = vec2((fract(cell) - 0.5) * cw, mod(h, 3.2));
		bool top = floor(h / 3.2) * 3.2 + 2.6 < sz.y;
		bool front = !xf && ln.z > 0.5;
		bool win = abs(w.x) < 0.62 && w.y > 1.0 && w.y < 2.25 && top;
		bool frame = abs(w.x) < 0.72 && w.y > 0.92 && w.y < 2.35 && top;
		if (style == 2.0 && front) { win = h > 0.35 && h < sz.y - 1.3 && abs(fract(u / 3.0) - 0.5) < 0.47; frame = false; }
		if (style == 3.0) { frame = false; if (win) { win = false; col = vec3(0.03); } }
		if (frame) col = mix(col, vec3(0.85, 0.82, 0.75), 0.6);
		if (win) {
			float k = hash(vec2(floor(cell), floor(h / 3.2)) + tint * 40.0);
			col = mix(vec3(0.05, 0.07, 0.08), vec3(0.30, 0.27, 0.20), step(0.7, k) * 0.7); if (k > 0.55 || (style == 2.0 && front)) glow = vec3(1.0, 0.62, 0.28) * night * (0.5 + fract(k * 13.0)) * 0.8; rough = 0.12; metal = 0.2;
			if (style != 2.0 && k < 0.35 && w.y > 1.5) { col = vec3(0.34, 0.30, 0.24); rough = 0.8; metal = 0.0; }
		}
		if (front && style != 2.0 && abs(u) < 0.5 && h < 2.15) { col = mix(vec3(0.24, 0.14, 0.08), vec3(0.12, 0.22, 0.2), step(0.5, tint)); }
		if (!win) col *= mix(0.55, 1.0, smoothstep(0.0, 0.7, h));
		if (h > sz.y - 0.22) col *= 0.8;
		if (style == 3.0) col = mix(col, vec3(0.33, 0.30, 0.22), 0.5 * hash(floor(vec2(u, h) * 2.0)));
	} else col = vec3(0.36, 0.34, 0.32);
	EMISSION = glow;
	ALBEDO = col * col; ROUGHNESS = rough; METALLIC = metal; SPECULAR = 0.35;
}
"""

func setup(focus: Vector2) -> void:
	_ground = ShaderMaterial.new()
	_ground.shader = Shader.new()
	_ground.shader.code = GROUND
	_ground.set_shader_parameter("fine", _noise_tex(0.045, 5))
	_blade = _make_tuft()
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = Shader.new()
	_grass_mat.shader.code = "shader_type spatial;\nrender_mode cull_disabled;\nvoid fragment() { ALBEDO = COLOR.rgb * COLOR.rgb * 1.1; ROUGHNESS = 1.0; SPECULAR = 0.05; NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); }"
	_leaf = _flat(Color.WHITE)
	_leaf.vertex_color_use_as_albedo = true
	_leaf.vertex_color_is_srgb = true
	_bark = _flat(Color("5a4a3a"))
	_trunk = Geo.cyl(0.16, 1.0, 0.1, 6)
	_blob = _make_blob()
	_roads()
	_buildings()
	_sidewalks()
	_signs()
	# Lo cercano se arma antes de mostrar nada
	_want(focus)
	while _jobs.values().any(func(j): return j[1] == 0):
		_collect(99)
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

func _noise_tex(freq: float, oct: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = oct
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	return t

func _make_tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 11:
		var a := rng.randf() * TAU
		var root := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.02, 0.24)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.022
		var tip := root * 1.9 + Vector3(0, rng.randf_range(0.22, 0.5), 0)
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
	for i in 420:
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
		return Color("66703a") if cell == Vector2(int(town["nx"]) / 2, int(town["nz"]) / 2) else Color("8d877b")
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

func _make_blob() -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 6
	var arr := sm.get_mesh_arrays()
	var n := FastNoiseLite.new()
	n.frequency = 0.9
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in vs.size(): vs[i] *= 1.0 + 0.55 * n.get_noise_3dv(vs[i] * 1.3)
	arr[Mesh.ARRAY_VERTEX] = vs
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out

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
	_multi(parent, _blob, _leaf, leaf.map(func(q): return q[0]), leaf.map(func(q): return q[1]))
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

func _road_tex(kind: String) -> ImageTexture:
	var img := Image.create(128, 256, true, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.frequency = 0.05
	for y in 256:
		for x in 128:
			var u := absf(x - 63.5) / 64.0
			var g := n.get_noise_2d(x, y) * 0.05 + randf_range(-0.03, 0.03)
			var c: Color
			if kind == "tierra":
				c = Color("8b7352").lerp(Color("a38b68"), clampf(1.0 - absf(u - 0.45) * 4.0, 0, 1) * 0.8).lerp(Color("8a7f4e"), clampf(1.0 - u * 6.0, 0, 1) * 0.6).lightened(maxf(g, 0.0)).darkened(maxf(-g, 0.0))
				c.a = clampf((1.0 - u) * 5.0 + g * 6.0, 0, 1)
			else:
				var v := (0.36 if kind == "ruta" else 0.41) + g - 0.05 * clampf(1.0 - absf(u - 0.5) * 6.0, 0, 1)
				c = Color(v, v * 0.985, v * 0.96)
				if kind == "ruta":
					if u > 0.90 and u < 0.935: c = Color(0.78, 0.76, 0.7)
					if u < 0.02 and y < 110: c = Color(0.82, 0.68, 0.25)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _roads() -> void:
	var lift := {"tierra": 0.035, "calle": 0.05, "ruta": 0.075}
	var mats := {}
	for k in lift:
		var m := _flat(Color.WHITE, 0.88)
		m.albedo_texture = _road_tex(k)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if k == "tierra": m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mats[k] = m
	for r in map.roads:
		var pts: PackedVector2Array = r["pts"]
		var chunk := 60
		for from in range(0, pts.size() - 1, chunk):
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
					v.append(Vector3(p.x, map.height(p) + lift[r["kind"]], p.y))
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
			var mat: StandardMaterial3D = mats[r["kind"]]
			var mi := Geo.inst(m, mat)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 2600.0
			add_child(mi)

## --- Edificios ---

func night(amount: float, eye: Vector3) -> void:
	_facade.set_shader_parameter("night", amount)
	_bulb.emission_energy_multiplier = amount * 6.0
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
	var m := _flat(Color("a39d90"), 0.9)
	m.albedo_texture = Track._speckle(Color("c9c9c9"), Color("ffffff"), 0.05)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.4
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

static func hulk() -> ArrayMesh: ## auto prensado
	return Geo.extrude(PackedVector2Array([Vector2(-2.2, 0.15), Vector2(2.2, 0.15), Vector2(2.25, 0.62), Vector2(1.0, 0.8), Vector2(0.55, 1.2), Vector2(-0.8, 1.22), Vector2(-1.4, 0.85), Vector2(-2.2, 0.78)]), 1.65, 0.07)

func _buildings() -> void:
	var fac := ShaderMaterial.new()
	_facade = fac
	fac.shader = Shader.new()
	fac.shader.code = FACADE
	var tint := _flat(Color.WHITE, 0.8)
	tint.vertex_color_use_as_albedo = true
	tint.vertex_color_is_srgb = true
	var box := Geo.bx(1, 1, 1)
	var gable := _gable()
	var wreck := hulk()
	var silo := Geo.cyl(0.5, 1.0, -1.0, 20)
	var cone := Geo.cyl(0.52, 1.0, 0.04, 20)
	var groups := {}
	var bulbs := []
	_bulb = CarBake.glow(Color("ffc37a"), Color("e8e2d0"))
	var style := {"casa": 0.0, "edificio": 0.0, "casco": 0.0, "casilla": 0.0, "salon": 2.0, "tapera": 3.0, "galpon": 1.0, "granero": 1.0, "chapa": 1.0}
	var roofs := {"casa": Color("8a4a34"), "casco": Color("8c4b36"), "tapera": Color("6d5a4a"), "granero": Color("77706a"), "galpon": Color("868b8c"), "casilla": Color("7c8284")}
	var rusty := [Color("7a4b33"), Color("5d6b74"), Color("8b7a5e"), Color("4d5a48"), Color("6d3529"), Color("9a958a")]
	for s in map.solids:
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
		if style.has(kind):
			var foot := 0.8 if kind != "chapa" else 0.3
			add.call("box", Vector3(h.x * 2, tall + foot, h.y * 2), Vector3(0, (tall - foot) / 2, 0), Color(h.x * 2, tall + foot, h.y * 2, style[kind] + clampf(s["tint"], 0, 0.98)))
			if roofs.has(kind): add.call("roof", Vector3(h.x * 2, minf(h.x, h.y) * 0.55, h.y * 2), Vector3(0, tall, 0), roofs[kind].lerp(Color("5b4a40"), s["tint"] * 0.6))
		match kind:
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
	_multi(self, Geo.bx(0.24, 0.1, 0.55), _bulb, bulbs)
	for i in 18:
		var o := OmniLight3D.new()
		o.light_color = Color("ffbe78")
		o.omni_range = 22.0
		o.omni_attenuation = 1.2
		o.visible = false
		add_child(o)
		_pool.append(o)
	for g in groups:
		var G: Dictionary = groups[g]
		for k in {"roof": gable, "wreck": wreck, "silo": silo, "cone": cone, "plain": box, "leaf": _blob}:
			if G[k][0].is_empty(): continue
			var mi := _multi(self, {"roof": gable, "wreck": wreck, "silo": silo, "cone": cone, "plain": box, "leaf": _blob}[k], tint, G[k][0], G[k][1])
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
	n.add_child(Geo.inst(Geo.box(w, h, 0.06, 0.01), _flat(col, 0.6), Geo.at(0, up, 0)))
	for s in [-1.0, 1.0]: n.add_child(Geo.inst(Geo.bx(0.09, up, 0.09), _bark, Geo.at(s * w * 0.36, up / 2, -0.06)))
	var l := Label3D.new()
	l.text = lines
	l.font = UI.font("Bold")
	l.font_size = 100
	l.pixel_size = size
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
				var town: Dictionary = WorldMap.TOWNS[0]
				for t in WorldMap.TOWNS: if pts[e[0]].distance_to(t["pos"]) < pts[e[0]].distance_to(town["pos"]): town = t
				var d2: Vector2 = (pts[e[1]] - pts[e[0]]).normalized()
				_board(pts[e[1]] + Vector2(d2.y, -d2.x) * 8.0, atan2(d2.x, d2.y), town["name"], Color("23507a"), 0.007, 3.0)
