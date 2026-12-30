class_name CarView
extends Node3D
## Carrocería paramétrica. Frente = +Z, piso en y = 0. Los modelos son
## originales: salen de las proporciones de data/cars.json.

const ACROSS := 15  # filas de medio perfil

var car_id := ""
var parts := {}
var c := {}
var body := {}
var L: float
var W: float
var R: float
var front_z: float
var rear_z: float
var wheels: Array[Node3D] = []
var hood_pivot: Node3D
var engine_view: EngineView
var smoke: Array[GPUParticles3D] = []
var brake_mat: StandardMaterial3D
var head_mat: StandardMaterial3D
var paint_mat: Material
var hull: Node3D

var cond := 1.0 # estado de la chapa

func setup(id: String, p_parts: Dictionary, color := Color(0, 0, 0, 0), p_cond := 1.0) -> void:
	cond = p_cond
	car_id = id
	parts = p_parts
	c = Catalog.car(id)
	body = c["body"]
	L = body["length"]
	W = body["width"] / 2.0
	R = c["wheel_r"]
	front_z = L / 2 - body["front_axle"]
	rear_z = front_z - c["wheelbase"]
	hull = Node3D.new()
	add_child(hull)
	_build(color if color.a > 0.0 else Color(c["color"]))

static func paint(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = 0.15
	m.roughness = 0.32
	m.clearcoat_enabled = true
	m.clearcoat = 0.8
	m.clearcoat_roughness = 0.14
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Pintura gastada: se apaga, y el óxido sale en manchas que empiezan abajo.
const WORN := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 col : source_color; uniform float bad; uniform float seed;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec2 q = vec2(p.z + p.x * 0.6, p.y + p.x * 0.35) + seed;
	float a = texture(noise, q * 0.32).r;
	float b = texture(noise, q.yx * 1.7).r;
	float r = a * 0.58 + b * 0.42;
	float low = 1.0 - smoothstep(0.22, 0.95, p.y);
	float t = 0.87 - bad * 0.24 - low * bad * 0.24;
	float rust = smoothstep(t, t + 0.045, r);
	float edge = smoothstep(t - 0.07, t, r) * (1.0 - rust);
	vec3 old = mix(col, vec3(dot(col, vec3(0.35)) + 0.12), bad * 0.45) * (0.82 + 0.3 * b);
	old = mix(old, vec3(0.24, 0.17, 0.10), low * bad * 0.55 * (0.4 + b)); // barro y polvo
	old *= 1.0 - edge * 0.35;
	vec3 ox = mix(vec3(0.075, 0.03, 0.014), vec3(0.23, 0.085, 0.03), b);
	ALBEDO = mix(old, ox, rust);
	ROUGHNESS = mix(mix(0.35, 0.85, bad), 0.97, rust);
	METALLIC = 0.0;
	CLEARCOAT = 0.7 * max(0.0, 1.0 - bad * 2.2) * (1.0 - rust);
	CLEARCOAT_ROUGHNESS = 0.2;
}
"""
static var _worn: Shader
static var _worn_noise: NoiseTexture2D

static func worn_paint(col: Color, state: float) -> Material:
	if state > 0.93: return paint(col)
	if _worn == null:
		_worn = Shader.new()
		_worn.code = WORN
		var n := FastNoiseLite.new()
		n.frequency = 0.014
		n.fractal_octaves = 5
		_worn_noise = NoiseTexture2D.new()
		_worn_noise.width = 512
		_worn_noise.height = 512
		_worn_noise.seamless = true
		_worn_noise.generate_mipmaps = true
		_worn_noise.noise = n
	var m := ShaderMaterial.new()
	m.shader = _worn
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("bad", 1.0 - state)
	m.set_shader_parameter("seed", fmod(state * 137.0, 10.0))
	m.set_shader_parameter("noise", _worn_noise)
	return m

static func _curve(pts: Array, u: float) -> float:
	for i in pts.size() - 1:
		if u <= pts[i + 1][0]:
			var t := inverse_lerp(pts[i][0], pts[i + 1][0], u)
			var a: float = pts[maxi(i - 1, 0)][1]
			var d: float = pts[mini(i + 2, pts.size() - 1)][1]
			return cubic_interpolate(pts[i][1], pts[i + 1][1], a, d, t) if pts[i].size() < 3 else lerpf(pts[i][1], pts[i + 1][1], t)
	return pts[-1][1]

func top_y(u: float) -> float:
	return _curve([[0.0, body["nose"] - 0.05, 0], [0.025, body["nose"], 0], [body["hood"], body["belt"], 0], [body["deck"], body["belt"] + 0.01, 0], [0.985, body["tail"], 0], [1.0, body["tail"] - 0.05, 0]], u)

func half_w(u: float) -> float:
	return W * _curve([[0.0, 0.88], [0.08, 0.945], [0.25, 0.99], [0.55, 1.0], [0.8, 0.985], [0.95, 0.94], [1.0, 0.89]], u)

func bottom_y(z: float) -> float:
	var y: float = 0.21
	for a in [front_z, rear_z]:
		var ar: float = R + 0.055
		var d := absf(z - a)
		if d < ar: y = maxf(y, R + sqrt(ar * ar - d * d) - 0.015)
	return y

## Punto de la chapa: u a lo largo, k = fila 0 (zócalo) .. ACROSS-1 (centro).
func skin(u: float, k: int, side: float) -> Vector3:
	var w := half_w(u)
	var z0 := L / 2 - u * L
	var yt := top_y(u)
	var yb := minf(bottom_y(z0), yt - 0.14)
	var sh := yt - 0.055
	var x := 0.0
	var y := 0.0
	if k <= 7:
		var t := k / 7.0
		y = lerpf(yb, sh, t)
		var h := inverse_lerp(0.2, sh, y)
		x = w * (0.955 + 0.045 * sin(clampf(h * 1.15, 0.0, 1.0) * PI)) - 0.012 * clampf((h - 0.62) * 8.0, 0.0, 1.0)
	elif k <= 11:
		var a := (k - 7) / 4.0 * PI / 2
		x = w * 0.955 - 0.012 - 0.075 * (1.0 - cos(a))
		y = sh + 0.045 * sin(a)
	else:
		x = (w * 0.955 - 0.087) * (1.0 - (k - 11) / float(ACROSS - 12))
		y = sh + 0.045 + 0.022 * (1.0 - pow(x / w, 2))
	var bow := 0.09 * pow(x / W, 2)
	var z := z0 - bow * clampf(1.0 - u * 8.0, 0.0, 1.0) + bow * clampf(1.0 - (1.0 - u) * 8.0, 0.0, 1.0)
	return Vector3(x * side, y, z)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, d: Vector3, e: Vector3, side: float) -> void:
	for q in ([a, b, d, a, d, e] if side < 0.0 else [a, d, b, a, e, d]): st.add_vertex(q)

func _finish(st: SurfaceTool, m: Material, parent: Node3D, smooth := true) -> MeshInstance3D:
	if smooth: st.index()
	st.generate_normals()
	var mi := Geo.inst(st.commit(), m)
	parent.add_child(mi)
	return mi

func _surface(smooth := true) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0 if smooth else -1)
	return st

func _build(col: Color) -> void:
	var pm := worn_paint(col, cond)
	paint_mat = pm
	var dark := Geo.mat("black")
	var chrome := Geo.mat("chrome")
	var rubber := Geo.mat("rubber")
	var us := []
	for i in 121: us.append(i / 120.0)
	for e in [0.025, 0.035, body["hood"] - 0.012, body["hood"], body["deck"], 0.985]: us.append(e)
	for a in [front_z, rear_z]:
		for s in [-1.0, 1.0]:
			for f in [1.0, 0.985, 0.95]: us.append((L / 2 - (a + s * f * (R + 0.055))) / L)
	us.sort()
	var shell := _surface()
	var hood := _surface()
	var hood_u0 := 0.035
	var hood_u1: float = body["hood"] - 0.012
	for side in [-1.0, 1.0]:
		for i in us.size() - 1:
			var u0: float = us[i]
			var u1: float = us[i + 1]
			if u1 - u0 < 0.0004: continue
			for k in ACROSS - 1:
				if k >= 11 and u0 > body["hood"] + 0.004 and u1 < (0.978 if c.get("style", "") == "pickup" else body["deck"] - 0.004): continue # hueco del habitáculo
				var st := hood if k >= 11 and u0 >= hood_u0 - 0.0005 and u1 <= hood_u1 + 0.0005 else shell
				_quad(st, skin(u0, k, side), skin(u1, k, side), skin(u1, k + 1, side), skin(u0, k + 1, side), side)
	_finish(shell, pm, hull)
	hood_pivot = Node3D.new()
	hood_pivot.position = Vector3(0, top_y(hood_u1), L / 2 - hood_u1 * L)
	hull.add_child(hood_pivot)
	var hm := _finish(hood, pm, hood_pivot)
	hm.position = -hood_pivot.position
	# Trompa y cola
	for e in [[0.0, 1.0], [1.0, -1.0]]:
		var st := _surface(false)
		for k in ACROSS - 1:
			var a := skin(e[0], k, 1.0)
			var b := skin(e[0], k + 1, 1.0)
			_quad(st, a, b, Vector3(-b.x, b.y, b.z), Vector3(-a.x, a.y, a.z), e[1])
		_finish(st, pm, hull, false)
	_greenhouse(pm)
	_underbody(dark)
	_details(pm, dark, chrome, rubber)
	_wheels()

func roof_y(u: float) -> float:
	var H: float = body["height"]
	var b: float = body["belt"] - 0.012
	return _curve([[body["hood"], b, 0], [body["roof_a"], H - 0.03, 0], [(body["roof_a"] + body["roof_b"]) / 2, H, 0], [body["roof_b"], H - 0.025, 0], [body["deck"], b + 0.01, 0]], u)

func _cab(u: float, k: int, side: float) -> Vector3:
	## k 0..5 lateral, 5..8 esquina, 8..11 techo
	var b: float = body["belt"] - 0.012
	var g := maxf(roof_y(u), b + 0.002)
	var wb := half_w(u) * 0.955 - 0.075
	var full: float = body["height"] - b
	var h := g - b
	var c0 := minf(0.05, h * 0.5)
	var x: float
	var y: float
	if k <= 5:
		y = b + (h - c0) * k / 5.0
		x = wb - (y - b) / full * 0.17 * W / 0.8
	else:
		var xs := wb - (h - c0) / full * 0.17 * W / 0.8
		if k <= 8:
			var a := (k - 5) / 3.0 * PI / 2
			x = xs - 0.07 * (1.0 - cos(a)) * c0 / 0.05
			y = g - c0 + (c0 - 0.012 * h / full) * sin(a)
		else:
			var xe := xs - 0.07 * c0 / 0.05
			x = xe * (1.0 - (k - 8) / 3.0)
			y = g - 0.012 * h / full * pow(x / maxf(xe, 0.01), 2)
	return Vector3(x * side, y, L / 2 - u * L)

func _greenhouse(pm: Material) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.05, 0.07, 0.075, 0.62)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.3
	glass.roughness = 0.04
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var h0: float = body["hood"]
	var ra: float = body["roof_a"]
	var rb: float = body["roof_b"]
	var dk: float = body["deck"]
	var mid := lerpf(ra, rb, 0.62)
	var us := [h0, h0 + 0.012, ra - 0.012, ra, ra + 0.012, mid - 0.009, mid + 0.009, rb - 0.02, rb, rb + 0.014, dk - 0.012, dk]
	for i in 7:
		us.append(lerpf(h0 + 0.012, ra - 0.012, (i + 1) / 8.0))
		us.append(lerpf(ra + 0.012, mid - 0.009, (i + 1) / 8.0))
		us.append(lerpf(rb + 0.014, dk - 0.012, (i + 1) / 8.0))
	for i in 3: us.append(lerpf(mid + 0.009, rb - 0.02, (i + 1) / 4.0))
	us.sort()
	var metal := _surface()
	var gl := _surface()
	for side in [-1.0, 1.0]:
		for i in us.size() - 1:
			var u0: float = us[i]
			var u1: float = us[i + 1]
			var m := (u0 + u1) / 2
			for k in 11:
				var is_glass := false
				if k < 5:
					is_glass = (m > lerpf(h0, ra, 0.3) and m < mid - 0.009) or (m > mid + 0.009 and m < rb - 0.0)
				elif k >= 8:
					is_glass = (m > h0 + 0.012 and m < ra - 0.012) or (m > rb + 0.014 and m < dk - 0.012)
				_quad(gl if is_glass else metal, _cab(u0, k, side), _cab(u1, k, side), _cab(u1, k + 1, side), _cab(u0, k + 1, side), side)
	_finish(metal, pm, hull)
	_finish(gl, glass, hull)
	# Marcos cromados
	var ch := Geo.mat("chrome")
	for side in [-1.0, 1.0]:
		var pts := []
		for i in 9: pts.append(_cab(lerpf(h0 + 0.03, rb + 0.02, i / 8.0), 0, side) + Vector3(0.003 * side, 0.004, 0))
		hull.add_child(Geo.inst(Geo.tube(pts, 0.006, 6, 2), ch))

func _underbody(dark: Material) -> void:
	var fl := Geo.inst(Geo.bx(W * 1.5, 0.03, L * 0.94), dark, Geo.at(0, 0.2, 0))
	hull.add_child(fl)
	var fw: float = L / 2 - body["hood"] * L
	hull.add_child(Geo.inst(Geo.bx(W * 1.62, 0.5, 0.02), dark, Geo.at(0, 0.45, fw + 0.02)))
	hull.add_child(Geo.inst(Geo.bx(W * 1.62, 0.5, 0.02), dark, Geo.at(0, 0.45, L / 2 - body["deck"] * L)))
	for a in [front_z, rear_z]: # guardabarros interiores
		for s in [-1.0, 1.0]:
			var pts := []
			for k in 9: pts.append(Vector2.from_angle(PI * k / 8.0) * (R + 0.053))
			var st := _surface()
			for k in 8:
				var p0 := Vector3(0, pts[k].y + R - 0.015, pts[k].x + a)
				var p1 := Vector3(0, pts[k + 1].y + R - 0.015, pts[k + 1].x + a)
				var x0: float = s * W * 0.95
				var x1: float = s * (W - 0.42)
				_quad(st, Vector3(x0, p0.y, p0.z), Vector3(x0, p1.y, p1.z), Vector3(x1, p1.y, p1.z), Vector3(x1, p0.y, p0.z), 1.0)
			var m: StandardMaterial3D = dark.duplicate()
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			_finish(st, m, hull)
	if c.get("style", "") == "pickup": # caja de carga
		var z0: float = L / 2 - body["deck"] * L
		var z1 := -L / 2 + 0.06
		var inner := (W - 0.09) * 2.0
		hull.add_child(Geo.inst(Geo.bx(inner, 0.03, z0 - z1), dark, Geo.at(0, 0.62, (z0 + z1) / 2)))
		for s in [-1.0, 1.0]: hull.add_child(Geo.inst(Geo.bx(0.02, 0.3, z0 - z1), dark, Geo.at(s * inner * 0.49, 0.76, (z0 + z1) / 2)))
		hull.add_child(Geo.inst(Geo.bx(inner, 0.3, 0.03), dark, Geo.at(0, 0.76, z1)))
		hull.add_child(Geo.inst(Geo.bx(inner, 0.5, 0.03), dark, Geo.at(0, 0.74, z0)))
	# Interior
	var seat := Geo.mat("rubber", Color("2a2522"))
	var sz := L / 2 - lerpf(body["roof_a"], body["roof_b"], 0.35) * L
	for s in [-1.0, 1.0]:
		hull.add_child(Geo.inst(Geo.rbox(0.46, 0.16, 0.46, 0.05, 0.03), seat, Geo.at(s * W * 0.42, 0.4, sz)))
		hull.add_child(Geo.inst(Geo.rbox(0.46, 0.55, 0.13, 0.08, 0.03), seat, Geo.at(s * W * 0.42, 0.7, sz - 0.27, Vector3(-14, 0, 0))))
	hull.add_child(Geo.inst(Geo.rbox(W * 1.6, 0.16, 0.24, 0.05, 0.02), dark, Geo.at(0, body["belt"] - 0.13, fw - 0.16)))
	hull.add_child(Geo.inst(Geo.ring(0.165, 0.19), dark, Geo.at(W * 0.42, body["belt"] - 0.04, fw - 0.42, Vector3(68, 0, 0))))

func _details(pm: Material, dark: Material, chrome: Material, rubber: Material) -> void:
	# Paragolpes
	for e in [[0.0, 1.0, 0.40], [1.0, -1.0, 0.43]]:
		var pts := []
		for i in 11:
			var x := lerpf(-1.02, 1.02, i / 10.0) * half_w(e[0])
			pts.append(Vector3(x, e[2], e[1] * (L / 2 + 0.05 - 0.13 * pow(absf(x) / W, 3))))
		hull.add_child(Geo.inst(Geo.tube(pts, 0.05, 12, 3), chrome))
	# Parrilla y faros
	var ny: float = body["nose"]
	var gy := (ny + 0.42) / 2 + 0.03
	var gh := clampf(ny - 0.52, 0.1, 0.2)
	var hl := half_w(0.0)
	hull.add_child(Geo.inst(Geo.rbox(hl * 1.72, gh + 0.03, 0.03, 0.03, 0.008), dark, Geo.at(0, gy, L / 2 - 0.012)))
	for i in 4: hull.add_child(Geo.inst(Geo.box(hl * 1.0, 0.007, 0.012, 0.002), chrome, Geo.at(0, gy - gh / 2 + gh * (i + 0.5) / 4.0, L / 2 + 0.008)))
	var lens := StandardMaterial3D.new()
	head_mat = lens
	lens.albedo_color = Color("f4efe0")
	lens.roughness = 0.08
	lens.emission_enabled = true
	lens.emission = Color("ffe9bd")
	lens.emission_energy_multiplier = 0.25
	var twin: bool = c["twin"]
	for s in [-1.0, 1.0]:
		for k in (2 if twin else 1):
			var x: float = s * (hl * 0.74 - k * 0.165)
			var r := 0.072 if twin else 0.088
			var xf := Geo.at(x, gy, L / 2 + 0.004, Vector3(90, 0, 0))
			hull.add_child(Geo.inst(Geo.lathe([Vector2(r + 0.012, 0), Vector2(r + 0.012, 0.012), Vector2(r, 0.018), Vector2(r, 0.006)]), chrome, xf))
			hull.add_child(Geo.inst(Geo.lathe([Vector2(r, 0.004), Vector2(r * 0.8, 0.016), Vector2(r * 0.45, 0.023), Vector2(0.0001, 0.026)]), lens, xf))
	# Luces traseras, patente
	brake_mat = StandardMaterial3D.new()
	brake_mat.albedo_color = Color("7a1410")
	brake_mat.roughness = 0.15
	brake_mat.emission_enabled = true
	brake_mat.emission = Color("ff2a14")
	brake_mat.emission_energy_multiplier = 0.25
	var ty: float = body["tail"] - 0.15
	for s in [-1.0, 1.0]:
		if c["tail"] == "triple":
			for k in 3: hull.add_child(Geo.inst(Geo.rbox(0.09, 0.1, 0.03, 0.012, 0.006), brake_mat, Geo.at(s * (hl * 0.80 - k * 0.11), ty, -L / 2 - 0.0)))
		elif c["tail"] == "round":
			for k in 2: hull.add_child(Geo.inst(Geo.cyl(0.055, 0.03), brake_mat, Geo.at(s * (hl * 0.76 - k * 0.13), ty, -L / 2, Vector3(90, 0, 0))))
		else: hull.add_child(Geo.inst(Geo.rbox(0.13, 0.19, 0.03, 0.02, 0.006), brake_mat, Geo.at(s * hl * 0.80, ty - 0.02, -L / 2)))
	hull.add_child(Geo.inst(Geo.rbox(0.38, 0.11, 0.012, 0.01, 0.003), Geo.mat("ceramic"), Geo.at(0, ty - 0.02, -L / 2 - 0.006)))
	# Puertas, zócalo, manijas, espejos
	var du0: float = body["hood"] + 0.025
	var du1 := lerpf(body["roof_a"], body["roof_b"], 0.62)
	for s in [-1.0, 1.0]:
		for u in ([du0, du1] if c.get("doors", 2) != 4 else [du0, du1, body["roof_b"] + 0.045]):
			var pts := []
			for k in 8: pts.append(skin(u, k, s) + Vector3(s * 0.0005, 0, 0))
			hull.add_child(Geo.inst(Geo.tube(pts, 0.0032, 6, 2), dark))
		var h := skin(du1 - 0.03, 6, s)
		hull.add_child(Geo.inst(Geo.rbox(0.02, 0.018, 0.12, 0.006, 0.004), chrome, Transform3D(Basis.IDENTITY, h + Vector3(s * 0.012, -0.03, 0))))
		var m := _cab(lerpf(body["hood"], body["roof_a"], 0.55), 0, s)
		hull.add_child(Geo.inst(Geo.rbox(0.15, 0.085, 0.04, 0.03, 0.01), chrome, Transform3D(Basis.IDENTITY, m + Vector3(s * 0.12, 0.05, 0))))
		var trim := []
		for i in 13:
			var u := lerpf((L / 2 - front_z + R + 0.08) / L, (L / 2 - rear_z - R - 0.08) / L, i / 12.0)
			trim.append(skin(u, 3, s) + Vector3(s * 0.003, 0, 0))
		hull.add_child(Geo.inst(Geo.tube(trim, 0.008, 6, 2), chrome))
	# Escape
	hull.add_child(Geo.inst(Geo.tube([Vector3(-W * 0.55, 0.23, -L / 2 + 0.5), Vector3(-W * 0.55, 0.235, -L / 2 - 0.05)], 0.028), chrome))
	# Franjas del Carancho
	if c.get("stripes", false):
		var sm := paint(Color("e9e4d6"))
		for s in [-1.0, 1.0]:
			var st := _surface()
			for i in 24:
				var u0 := lerpf(0.037, body["hood"] - 0.014, i / 24.0)
				var u1 := lerpf(0.037, body["hood"] - 0.014, (i + 1) / 24.0)
				var y := func(u: float, x: float) -> Vector3: return Vector3(x, top_y(u) + 0.0145 - 0.022 * pow(x / W, 2), L / 2 - u * L)
				_quad(st, y.call(u0, s * 0.30), y.call(u1, s * 0.30), y.call(u1, s * 0.09), y.call(u0, s * 0.09), s)
			var mi := _finish(st, sm, hood_pivot)
			mi.position = -hood_pivot.position

func _wheels() -> void:
	var tire := Catalog.part(parts["tires"])
	for i in 4:
		var rear := i >= 2
		var s := 1.0 if i % 2 == 0 else -1.0
		var tw: float = tire["width"] if rear else 0.165
		var n := Node3D.new()
		n.position = Vector3(s * (W - 0.035 - tw / 2), R, rear_z if rear else front_z)
		add_child(n)
		var sp := Node3D.new()
		n.add_child(sp)
		var rim := R * 0.62
		var h := tw / 2
		var rubber := Geo.mat("rubber", Color("1a1a1b"))
		var xf := Geo.at(0, 0, 0, Vector3(0, 0, -90 * s))
		sp.add_child(Geo.inst(Geo.lathe([Vector2(rim, -h * 0.85), Vector2(R * 0.86, -h), Vector2(R * 0.97, -h * 0.9), Vector2(R, -h * 0.7), Vector2(R, h * 0.7), Vector2(R * 0.97, h * 0.9), Vector2(R * 0.86, h), Vector2(rim, h * 0.85)], 48), rubber, xf))
		var alloy := Geo.mat("alu") if parts["tires"] != "ti_street" else Geo.mat("steel", Color("8f9294"))
		sp.add_child(Geo.inst(Geo.lathe([Vector2(rim * 0.94, -h * 0.8), Vector2(rim * 0.94, h * 0.5), Vector2(rim, h * 0.86), Vector2(rim * 1.03, h * 0.86)].map(func(q): return q), 40), alloy, xf))
		sp.add_child(Geo.inst(Geo.lathe([Vector2(rim * 1.03, h * 0.86), Vector2(rim * 0.94, h * 0.8), Vector2(rim * 0.92, h * 0.1)], 40), alloy, xf))
		sp.add_child(Geo.inst(Geo.cyl(rim * 0.93, 0.01, -1.0, 40), Geo.mat("black"), xf * Geo.at(0, h * 0.05, 0)))
		for k in 5:
			var a := TAU * k / 5
			sp.add_child(Geo.inst(Geo.box(rim * 0.30, 0.022, rim * 0.92, 0.006), alloy, xf * Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * rim * 0.48 + Vector3(0, h * 0.42, 0))))
			sp.add_child(Geo.inst(Geo.cyl(0.009, 0.014, -1.0, 6), Geo.mat("steel"), xf * Geo.at(cos(a) * rim * 0.24, h * 0.42 + 0.018, sin(a) * rim * 0.24)))
		sp.add_child(Geo.inst(Geo.lathe([Vector2(rim * 0.30, h * 0.3), Vector2(rim * 0.28, h * 0.42 + 0.014), Vector2(rim * 0.15, h * 0.42 + 0.03), Vector2(0.0001, h * 0.42 + 0.032)], 24), Geo.mat("chrome"), xf))
		wheels.append(sp)
		if rear: _smoke(n)

func _smoke(n: Node3D) -> void:
	var p := GPUParticles3D.new()
	p.amount = 60
	p.lifetime = 2.2
	p.emitting = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-12, -2, -25), Vector3(24, 12, 50))
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0, 0.45, -1)
	m.spread = 28.0
	m.initial_velocity_min = 1.0
	m.initial_velocity_max = 3.5
	m.gravity = Vector3(0, 0.6, 0)
	m.damping_min = 0.8
	m.damping_max = 1.6
	m.scale_min = 0.7
	m.scale_max = 1.5
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.25))
	sc.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = sc
	m.scale_curve = ct
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.13), Color(1, 1, 1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(1.7, 1.7)
	var sm := StandardMaterial3D.new()
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.albedo_color = Color(0.62, 0.61, 0.62)
	var rg := Gradient.new()
	rg.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	rg.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var tx := GradientTexture2D.new()
	tx.gradient = rg
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	sm.albedo_texture = tx
	q.material = sm
	p.draw_pass_1 = q
	p.position = Vector3(0, -R + 0.12, -0.2)
	n.add_child(p)
	smoke.append(p)

func mount_engine(b: EngineBuild) -> void:
	if engine_view: engine_view.queue_free()
	engine_view = EngineView.new()
	engine_view.pickable = false
	hull.add_child(engine_view)
	engine_view.setup(b)
	var fw: float = L / 2 - body["hood"] * L
	engine_view.position = Vector3(0, 0.32, fw + 0.12 + engine_view.length / 2)

func open_hood(on: bool, animate := true) -> void:
	var a := -1.05 if on else 0.0
	if animate: create_tween().set_trans(Tween.TRANS_SINE).tween_property(hood_pivot, "rotation:x", a, 0.7)
	else: hood_pivot.rotation.x = a

## Acomoda el auto según el estado de la simulación.
func apply(sim: VehicleSim, lane_x: float, dt: float) -> void:
	position = Vector3(lane_x + sim.y, 0, sim.x)
	rotation.y = sim.yaw
	var g := clampf(sim.accel / 9.81, -1.2, 1.6)
	hull.rotation.x = lerpf(hull.rotation.x, -g * 0.035, 1.0 - exp(-dt * 7.0))
	hull.position.y = lerpf(hull.position.y, absf(g) * 0.012, 1.0 - exp(-dt * 7.0))
	for i in 4:
		wheels[i].rotation.x += (sim.wheel_w if i >= 2 else sim.v / R) * dt
	for p in smoke: p.emitting = sim.slip > 0.35 and sim.wheel_w * R > 4.0
	brake_mat.emission_energy_multiplier = 3.0 if sim.brake > 0.1 or sim.line_lock else 0.25
