class_name Geo
## Mallas y materiales generados por código. No se usan modelos de terceros.

static var _mats := {}
static var _noise: NoiseTexture2D

static func _rough_normal() -> NoiseTexture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.09
		n.fractal_octaves = 3
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.as_normal_map = true
		_noise.bump_strength = 3.0
		_noise.noise = n
	return _noise

static func mat(name: String, tint := Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var key := name + tint.to_html()
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	var d: Array = {
		"iron": [Color("6b6c6d"), 0.75, 0.62, 0.8], "paint_cast": [Color("2f5d73"), 0.1, 0.48, 0.7],
		"steel": [Color("b4b7ba"), 0.95, 0.27, 0.0], "alu": [Color("c3c6c8"), 0.85, 0.42, 0.45],
		"chrome": [Color("e8ebee"), 1.0, 0.07, 0.0], "black": [Color("191b1d"), 0.2, 0.45, 0.3],
		"copper": [Color("b06a3c"), 0.9, 0.38, 0.0], "gasket": [Color("3a3d40"), 0.3, 0.7, 0.0],
		"rubber": [Color("141414"), 0.0, 0.9, 0.3], "brass": [Color("b99a4b"), 0.9, 0.35, 0.0],
		"ceramic": [Color("f1efe8"), 0.0, 0.2, 0.0], "rust": [Color("7a4a33"), 0.4, 0.8, 0.9],
		"bearing": [Color("a9a6a0"), 0.9, 0.3, 0.0], "plastic": [Color("7c2d1f"), 0.0, 0.35, 0.0],
	}[name]
	m.albedo_color = d[0] if tint.a == 0.0 else tint
	m.metallic = d[1]
	m.roughness = d[2]
	if d[3] > 0.0:
		m.normal_enabled = true
		m.normal_texture = _rough_normal()
		m.normal_scale = d[3] * 0.6
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 9.0
	_mats[key] = m
	return m

## Material con textura propia (color, relieve y rugosidad) que repite por metro.
static func tex(name: String, per_meter := 0.5, tint := Color.WHITE, bump := 1.0, rough := 1.0) -> StandardMaterial3D:
	var key := "t:%s:%s:%s:%s:%s" % [name, per_meter, tint.to_html(), bump, rough]
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = CarMat.tex(name + "_c")
	m.normal_enabled = true
	m.normal_texture = CarMat.tex(name + "_n")
	m.normal_scale = bump
	m.roughness_texture = CarMat.tex(name + "_r")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * per_meter
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m

static func inst(mesh: Mesh, material: Material, xf := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.transform = xf
	return mi

static func at(x: float, y: float, z: float, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot * PI / 180.0), Vector3(x, y, z))

static func cyl(r: float, h: float, r2 := -1.0, seg := 28) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if r2 < 0.0 else r2
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

static func ring(r_in: float, r_out: float, seg := 28) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r_in
	t.outer_radius = r_out
	t.rings = seg
	t.ring_segments = 8
	return t

## Extruye un perfil (horario o antihorario) a lo largo de Z, centrado, con chaflán.
static func extrude(profile: PackedVector2Array, depth: float, bevel := 0.0) -> ArrayMesh:
	var p := profile.duplicate()
	if Geometry2D.is_polygon_clockwise(p): p.reverse()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var inner := p
	if bevel > 0.0:
		var off := Geometry2D.offset_polygon(p, -bevel, Geometry2D.JOIN_MITER)
		if off.size() == 1 and off[0].size() == p.size():
			inner = off[0]
			if Geometry2D.is_polygon_clockwise(inner): inner.reverse()
			var best := 0
			for i in inner.size():
				if inner[i].distance_to(p[0]) < inner[best].distance_to(p[0]): best = i
			var rot := PackedVector2Array()
			for i in inner.size(): rot.append(inner[(i + best) % inner.size()])
			inner = rot
	var h := depth / 2.0
	var hs := h - bevel
	var n := p.size()
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3):
		for q in [a, c, b, a, d, c]: st.add_vertex(q)
	for i in n:
		var j := (i + 1) % n
		quad.call(Vector3(p[i].x, p[i].y, hs), Vector3(p[i].x, p[i].y, -hs), Vector3(p[j].x, p[j].y, -hs), Vector3(p[j].x, p[j].y, hs))
		if bevel > 0.0:
			quad.call(Vector3(inner[i].x, inner[i].y, h), Vector3(p[i].x, p[i].y, hs), Vector3(p[j].x, p[j].y, hs), Vector3(inner[j].x, inner[j].y, h))
			quad.call(Vector3(p[i].x, p[i].y, -hs), Vector3(inner[i].x, inner[i].y, -h), Vector3(inner[j].x, inner[j].y, -h), Vector3(p[j].x, p[j].y, -hs))
	var tri := Geometry2D.triangulate_polygon(inner)
	for k in range(0, tri.size(), 3):
		var a := inner[tri[k]]
		var b := inner[tri[k + 1]]
		var c := inner[tri[k + 2]]
		if (b - a).cross(c - a) > 0.0:
			var t := b
			b = c
			c = t
		for q in [a, b, c]: st.add_vertex(Vector3(q.x, q.y, h))
		for q in [a, c, b]: st.add_vertex(Vector3(q.x, q.y, -h))
	st.generate_normals()
	return st.commit()

static func rect(w: float, h: float, r := 0.0, seg := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	if r <= 0.0:
		return PackedVector2Array([Vector2(-w / 2, -h / 2), Vector2(w / 2, -h / 2), Vector2(w / 2, h / 2), Vector2(-w / 2, h / 2)])
	for c in [[w / 2 - r, h / 2 - r, 0], [-w / 2 + r, h / 2 - r, 90], [-w / 2 + r, -h / 2 + r, 180], [w / 2 - r, -h / 2 + r, 270]]:
		for i in seg + 1:
			var a := deg_to_rad(c[2] + 90.0 * i / seg)
			out.append(Vector2(c[0] + cos(a) * r, c[1] + sin(a) * r))
	return out

static func box(w: float, h: float, d: float, bevel := 0.004) -> ArrayMesh:
	return extrude(rect(w, h), d, minf(bevel, minf(w, minf(h, d)) * 0.3))

static func rbox(w: float, h: float, d: float, r: float, bevel := 0.004) -> ArrayMesh:
	return extrude(rect(w, h, r), d, bevel)

## Revolución de un perfil (radio, altura) alrededor de Y.
static func lathe(profile: Array, seg := 32) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var t := (b - a).normalized()
		var nr := Vector2(t.y, -t.x)
		for s in seg:
			var c0 := TAU * s / seg
			var c1 := TAU * (s + 1) / seg
			var pt := func(p: Vector2, ang: float):
				st.set_normal(Vector3(cos(ang) * nr.x, nr.y, sin(ang) * nr.x))
				st.add_vertex(Vector3(cos(ang) * p.x, p.y, sin(ang) * p.x))
			for q in [[a, c0], [a, c1], [b, c1], [a, c0], [b, c1], [b, c0]]: pt.call(q[0], q[1])
	return st.commit()

## Caño a lo largo de una curva suave que pasa por los puntos.
static func tube(points: Array, r: float, seg := 12, sub := 8, r_end := -1.0) -> ArrayMesh:
	var pts: Array[Vector3] = []
	for i in points.size() - 1:
		var p0: Vector3 = points[maxi(i - 1, 0)]
		var p1: Vector3 = points[i]
		var p2: Vector3 = points[i + 1]
		var p3: Vector3 = points[mini(i + 2, points.size() - 1)]
		for s in sub: pts.append(p1.cubic_interpolate(p2, p0, p3, float(s) / sub))
	pts.append(points[-1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	var side := Vector3.ZERO
	for i in pts.size():
		var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - dir * side.dot(dir)).normalized()
		var up := dir.cross(side)
		var rr := r if r_end < 0.0 else lerpf(r, r_end, float(i) / (pts.size() - 1))
		var ring_pts := []
		for s in seg + 1:
			var a := TAU * s / seg
			var nn := side * cos(a) + up * sin(a)
			ring_pts.append([pts[i] + nn * rr, nn])
		rings.append(ring_pts)
	for i in rings.size() - 1:
		for s in seg:
			for q in [rings[i][s], rings[i + 1][s], rings[i + 1][s + 1], rings[i][s], rings[i + 1][s + 1], rings[i][s + 1]]:
				st.set_normal(q[1])
				st.add_vertex(q[0])
	return st.commit()

## Resta y suma de sólidos: shapes = [[op, Mesh, Transform3D], ...], op "+" o "-".
static func csg(shapes: Array, parent: Node) -> ArrayMesh:
	var root := CSGCombiner3D.new()
	for s in shapes:
		var m := CSGMesh3D.new()
		if s[1] is CylinderMesh:
			m.free()
			var cy := CSGCylinder3D.new()
			cy.radius = s[1].bottom_radius
			cy.height = s[1].height
			cy.sides = 36
			cy.operation = CSGShape3D.OPERATION_SUBTRACTION if s[0] == "-" else CSGShape3D.OPERATION_UNION
			cy.transform = s[2]
			root.add_child(cy)
		else:
			var bx := CSGBox3D.new()
			m.free()
			bx.size = s[1].size
			bx.operation = CSGShape3D.OPERATION_SUBTRACTION if s[0] == "-" else CSGShape3D.OPERATION_UNION
			bx.transform = s[2]
			root.add_child(bx)
	parent.get_tree().root.add_child(root)
	root.call("_update_shape") # si no, la malla recién existe en el cuadro siguiente
	var out := root.bake_static_mesh()
	assert(out != null)
	root.queue_free()
	return out

static func bx(w: float, h: float, d: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(w, h, d)
	return b

## Aro macizo (cabeza de biela), eje Z.
static func csg_ring(ro: float, ri: float, w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	var m := lathe([Vector2(ri, -w / 2), Vector2(ro, -w / 2), Vector2(ro, w / 2), Vector2(ri, w / 2), Vector2(ri, -w / 2)], 32)
	st.append_from(m, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	return st.commit()
