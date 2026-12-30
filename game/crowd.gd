class_name Crowd
extends MultiMeshInstance3D
## Personas con piernas y brazos que se mueven en el shader. Un solo dibujo.

const MAX := 160
const CODE := """
shader_type spatial;
varying flat float part; varying flat vec4 look;
void vertex() {
	part = UV.x; look = INSTANCE_CUSTOM;
	float sw = sin(look.r) * look.g;
	float a = 0.0;
	if (part > 0.5 && part < 1.5) a = sw * 0.55;
	else if (part > 1.7 && part < 2.5) a = -sw * 0.55;
	else if (part > 2.5 && part < 3.5) a = -sw * 0.5;
	else if (part > 3.5 && part < 4.5) a = sw * 0.5;
	float y0 = UV.y;
	vec3 p = VERTEX - vec3(0.0, y0, 0.0);
	float c = cos(a), s = sin(a);
	VERTEX = vec3(p.x, p.y * c - p.z * s + y0, p.y * s + p.z * c);
	NORMAL = vec3(NORMAL.x, NORMAL.y * c - NORMAL.z * s, NORMAL.y * s + NORMAL.z * c);
	VERTEX.y += abs(sw) * 0.025;
}
void fragment() {
	vec3 skin = mix(vec3(0.62, 0.36, 0.23), vec3(0.22, 0.11, 0.07), fract(look.b * 7.0));
	vec3 pants = mix(vec3(0.03, 0.045, 0.09), vec3(0.16, 0.12, 0.08), step(0.55, look.b));
	vec3 hair = mix(vec3(0.02, 0.014, 0.01), vec3(0.20, 0.17, 0.14), step(0.72, look.a));
	vec3 shirt = COLOR.rgb * COLOR.rgb;
	float f = fract(part);
	if (f > 0.2 && f < 0.4) ALBEDO = part < 3.0 ? vec3(0.02, 0.015, 0.012) : skin;
	else ALBEDO = part < 0.5 ? shirt : part < 2.5 ? pants : part < 4.5 ? shirt * 0.92 : part < 5.5 ? skin : part < 6.5 ? hair : vec3(0.02);
	ROUGHNESS = 0.9; SPECULAR = 0.2;
}
"""

static func person(far := false) -> ArrayMesh: ## far: menos polígonos, para las tribunas
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var add := func(m: Mesh, xf: Transform3D, part: float, pivot: float):
		var a := m.surface_get_arrays(0)
		var base := v.size()
		v.append_array(xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		for q in a[Mesh.ARRAY_NORMAL]:
			n.append((xf.basis.inverse().transposed() * q).normalized())
			uv.append(Vector2(part, pivot))
		for i in a[Mesh.ARRAY_INDEX]: ix.append(base + i)
	var cap := func(r: float, h: float) -> CapsuleMesh:
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = h
		c.radial_segments = 6 if far else 10
		c.rings = 1 if far else 3
		return c
	var ball := func(r: float) -> SphereMesh:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2
		s.radial_segments = 7 if far else 12
		s.rings = 4 if far else 8
		return s
	add.call(cap.call(0.17, 0.62), Transform3D(Basis.from_scale(Vector3(1.08, 1, 0.72)), Vector3(0, 1.16, 0)), 0.0, 1.0)
	add.call(ball.call(0.15), Transform3D(Basis.from_scale(Vector3(1.45, 0.62, 0.78)), Vector3(0, 1.35, 0)), 0.0, 1.0)
	add.call(ball.call(0.15), Transform3D(Basis.from_scale(Vector3(1.05, 0.75, 0.8)), Vector3(0, 0.93, 0)), 1.6, 0.9)
	for s in [-1.0, 1.0]:
		var leg := 1.0 if s < 0 else 2.0
		add.call(cap.call(0.082, 0.88), Geo.at(s * 0.09, 0.5, 0), leg, 0.9)
		add.call(Geo.bx(0.095, 0.08, 0.25), Geo.at(s * 0.09, 0.04, 0.045), leg + 0.3, 0.9)
		add.call(cap.call(0.052, 0.56), Geo.at(s * 0.222, 1.13, 0, Vector3(0, 0, s * 5)), 3.0 if s < 0 else 4.0, 1.36)
		add.call(ball.call(0.05), Geo.at(s * 0.244, 0.85, 0.01), 3.3 if s < 0 else 4.3, 1.36)
	add.call(cap.call(0.055, 0.2), Geo.at(0, 1.47, 0), 5.0, 1.0)
	add.call(ball.call(0.105), Transform3D(Basis.from_scale(Vector3(0.88, 1.12, 0.98)), Vector3(0, 1.62, 0.01)), 5.0, 1.0)
	add.call(ball.call(0.112), Transform3D(Basis.from_scale(Vector3(0.9, 0.95, 0.98)), Vector3(0, 1.665, -0.018)), 6.0, 1.0)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _ready() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = person()
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-6000, -200, -6000), Vector3(12000, 600, 12000))
	material_override = clothes()

static func clothes() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = CODE
	return m

func show_people(list: Array, map: WorldMap) -> void:
	var n := mini(list.size(), MAX)
	multimesh.visible_instance_count = n
	for i in n:
		var p: Dictionary = list[i]
		var k: float = p["tall"]
		var y := map.height(p["pos"]) + (0.1 if map.in_town(p["pos"]) >= 0 else 0.0)
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, p["yaw"]).scaled(Vector3(k, k, k)), Vector3(p["pos"].x, y, p["pos"].y)))
		multimesh.set_instance_color(i, p["shirt"])
		multimesh.set_instance_custom_data(i, Color(fmod(absf(p["step"]) * 4.2, TAU), clampf(absf(p["v"]) * 0.75, 0, 1.5), p["pants"] * 0.6 + p["skin"] * 0.4, p["hair"]))
