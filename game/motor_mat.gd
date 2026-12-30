class_name MotorMat
## Mallas y materiales de las piezas de motor, por el nombre que traen en los modelos.

const DIR := "res://assets/motores/%s.glb"
static var _mesh := {}
static var _mats := {}

static func mesh(file: String, n: String) -> Mesh:
	if not _mesh.has(file):
		var d := {}
		var s: Node = load(DIR % file).instantiate()
		for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false): d[String(mi.name)] = mi.mesh
		s.free()
		_mesh[file] = d
	return _mesh[file][n]

## [color, metálico, rugosidad, fundición, óxido, pintado, grasa, extras]
const BASE := {
	"pintado": ["2f5d73", 0.0, 0.40, 0.42, 0.55, 1.0, 1.0], "fund": ["565758", 0.85, 0.52, 0.55, 1.0, 0.0, 1.0], "mec": ["b4b7b9", 1.0, 0.30, 0.03, 0.75, 0.0, 0.55, {"lines": 1.0}],
	"camisa": ["97999b", 1.0, 0.27, 0.0, 0.55, 0.0, 0.5, {"hatch": 1.0}], "interior": ["41413f", 0.45, 0.62, 0.60, 0.7, 0.0, 1.0], "alu": ["b3b6b8", 0.9, 0.46, 0.50, 0.0, 0.0, 1.0],
	"acero": ["bdc0c2", 1.0, 0.25, 0.03, 0.7, 0.0, 0.7], "tornillo": ["a7a491", 1.0, 0.34, 0.05, 1.0, 0.0, 0.7], "cincado": ["c4b98a", 0.95, 0.34, 0.03, 0.5, 0.0, 0.7], "laton": ["c49f52", 1.0, 0.28, 0.03, 0.0, 0.0, 0.7],
	"cobre": ["b5683a", 1.0, 0.30, 0.03, 0.0, 0.0, 0.7], "resorte": ["39424c", 0.7, 0.32, 0.05, 1.0, 0.0, 1.0], "balancin": ["8c8e8f", 0.95, 0.38, 0.18, 0.8, 0.0, 1.0], "cadena": ["6f7274", 0.95, 0.32, 0.03, 0.8, 0.0, 1.0],
	"biela": ["74777a", 0.95, 0.40, 0.28, 0.8, 0.0, 0.8], "piston": ["bfc1c2", 0.95, 0.36, 0.12, 0.0, 0.0, 0.8], "aro": ["5d6063", 1.0, 0.30, 0.0, 0.6, 0.0, 0.5], "caliente": ["5f4a3e", 0.45, 0.74, 0.60, 0.8, 0.0, 0.35],
	"inox": ["c4bcb0", 1.0, 0.20, 0.02, 0.0, 0.0, 0.4, {"heat": 1.0}], "negro": ["141516", 0.1, 0.34, 0.08, 0.6, 1.0, 1.0], "carter": ["17181a", 0.1, 0.38, 0.10, 0.7, 1.0, 1.0], "tapa": ["1d1f22", 0.05, 0.36, 0.10, 0.5, 1.0, 0.9],
	"goma": ["121213", 0.0, 0.78, 0.20, 0.0, 0.0, 0.6], "correa": ["161617", 0.0, 0.72, 0.15, 0.0, 0.0, 0.3], "plast": ["101112", 0.0, 0.42, 0.10, 0.0, 0.0, 0.8], "tapadist": ["15120f", 0.0, 0.26, 0.03, 0.0, 0.0, 0.8],
	"junta": ["34373a", 0.1, 0.82, 0.25, 0.0, 0.0, 0.6], "ceram": ["ece9e0", 0.0, 0.16, 0.0, 0.0, 0.0, 0.6], "volante": ["6a6c6e", 0.95, 0.42, 0.30, 1.0, 0.0, 0.5], "prensa": ["75787a", 0.9, 0.42, 0.28, 1.0, 0.0, 0.5],
	"disco": ["4a3f34", 0.1, 0.85, 0.40, 0.0, 0.0, 0.2], "filtro": ["d9772b", 0.05, 0.28, 0.03, 0.3, 1.0, 0.8], "etiqueta": ["ecebe6", 0.0, 0.4, 0.0, 0.0, 0.0, 0.8], "malla": ["6d6f70", 0.9, 0.55, 0.9, 0.3, 0.0, 1.0],
	"silicona": ["1f3f7a", 0.0, 0.46, 0.10, 0.0, 0.0, 0.7], "zamac": ["b19c67", 0.85, 0.40, 0.30, 0.0, 0.0, 0.9], "cromo": ["e6e9ec", 1.0, 0.06, 0.0, 0.5, 0.0, 0.7], "cojinete": ["b0ada6", 1.0, 0.24, 0.0, 0.0, 0.0, 0.5]}

## over: cambia parámetros del shader (col, metal...). old: 0 nueva, 1 abandonada.
static func get_mat(n: String, old := 0.0, over := {}) -> ShaderMaterial:
	old = snappedf(clampf(old, 0.0, 1.0), 0.05)
	var key := "%s:%.2f:%s" % [n, old, over]
	if _mats.has(key): return _mats[key]
	var d: Array = BASE.get(n, BASE["fund"])
	var m := ShaderMaterial.new()
	m.shader = CarMat.shader("motor")
	m.set_shader_parameter("col", Color(d[0]))
	var names := ["metal", "rough", "grain", "rusts", "painted", "oily"]
	for i in 6: m.set_shader_parameter(names[i], d[i + 1])
	if d.size() > 7: for k in d[7]: m.set_shader_parameter(k, d[7][k])
	for k in over: m.set_shader_parameter(k, over[k])
	m.set_shader_parameter("old", old)
	m.set_shader_parameter("cast_n", CarMat.tex("fundicion_n"))
	m.set_shader_parameter("mask", CarMat.tex("mascara"))
	m.set_shader_parameter("rust_c", CarMat.tex("oxido_c"))
	m.set_shader_parameter("rust_n", CarMat.tex("oxido_n"))
	_mats[key] = m
	return m

## Pieza lista para poner. swap: material del modelo -> [material, cambios].
static func put(file: String, n: String, xf := Transform3D.IDENTITY, old := 0.0, swap := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(file, n)
	mi.transform = xf
	mi.lod_bias = 5.0 # se miran de muy cerca
	for s in mi.mesh.get_surface_count():
		var m: String = mi.mesh.surface_get_material(s).resource_name
		var w: Array = swap.get(m, [m, {}])
		mi.set_surface_override_material(s, get_mat(w[0], old, w[1]))
	return mi
