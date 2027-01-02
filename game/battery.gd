class_name Battery
## La batería del auto con sus detalles. Centro en el origen, el motor queda hacia +X y la trompa hacia +Z.

const SIZE := Vector3(0.17, 0.17, 0.23)
const POST_X := 0.042 # los bornes van del lado del motor
const POST_Z := 0.07  # adelante el positivo, atrás el negativo

static var _cache := {}

## Los modelos traen una caja dibujada en los bajos: se esconde, porque la de verdad se saca y se pone.
static var _off: ShaderMaterial
static func hidden() -> ShaderMaterial:
	if _off == null:
		_off = ShaderMaterial.new()
		_off.shader = Shader.new()
		_off.shader.code = "shader_type spatial; render_mode unshaded; void vertex() { VERTEX = vec3(0.0); }"
	return _off

static var _mats := [] # [nombre, cuánto la afecta el desgaste] de cada superficie

## La malla se arma una sola vez: cada batería sólo cambia los materiales según su desgaste.
static func make(wear: float) -> MeshInstance3D:
	if not _cache.has("caja"):
		var keys := {} # material de paso -> lugar en _mats
		_cache["caja"] = CarBake._merge(_items(func(n: String, k: float) -> Material:
			var id := "%s %.1f" % [n, k]
			if not keys.has(id):
				keys[id] = StandardMaterial3D.new()
				keys[id].resource_name = id
			return keys[id]))
		for s in _cache["caja"].get_surface_count():
			var id: PackedStringArray = _cache["caja"].surface_get_material(s).resource_name.split(" ")
			_mats.append([id[0], float(id[1])])
	var mi := MeshInstance3D.new()
	mi.mesh = _cache["caja"]
	for s in _mats.size():
		var n: String = _mats[s][0]
		if n == "batok" and wear >= 0.6: n = "trimgloss"
		mi.set_surface_override_material(s, Battery.hidden() if n == "sulfato" and wear < 0.5 else CarMat.worn(n, wear * _mats[s][1]))
	return mi

## Bandeja agarrada al guardabarros: queda puesta aunque se saque la batería.
static func tray() -> MeshInstance3D:
	if not _cache.has("tray"):
		var m := CarMat.worn("chassis", 0.3)
		var it := [[Geo.box(0.188, 0.006, 0.25, 0.002), m, Geo.at(0, -0.089, 0)]]
		for z in [-0.125, 0.125]: it.append([Geo.box(0.19, 0.022, 0.004, 0.001), m, Geo.at(0, -0.079, z)])
		it.append([Geo.box(0.004, 0.022, 0.25, 0.001), m, Geo.at(0.094, -0.079, 0)])
		for z in [-0.08, 0.08]: it.append([Geo.box(0.012, 0.075, 0.02, 0.002), m, Geo.at(-0.088, -0.125, z)])
		_cache["tray"] = CarBake._merge(it)
	var mi := MeshInstance3D.new()
	mi.mesh = _cache["tray"]
	return mi

## Sólo la cara de adelante de las letras: los cantos de TextMesh traen normales vacías que salen como manchas blancas.
static func _text(t: String, height: float) -> ArrayMesh:
	var m := TextMesh.new()
	m.text = t
	m.font = UI.font("Bold")
	m.font_size = 32
	m.pixel_size = height / 23.0 # las mayúsculas ocupan unos 23 de los 32
	m.depth = 0.0
	m.curve_step = 1.0
	var v := m.get_faces()
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.BACK)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out

static func _items(mat: Callable) -> Array: ## mat: nombre y cuánto la afecta el desgaste -> material
	var box: Material = mat.call("battery", 0.6)
	var lid: Material = mat.call("batlid", 0.6)
	var label: Material = mat.call("batlabel", 1.0)
	var red: Material = mat.call("redline", 0.6)
	var ink: Material = mat.call("trimgloss", 0.0)
	var white: Material = mat.call("whitewall", 1.0)
	var lead: Material = mat.call("steel", 0.7)
	var black: Material = mat.call("rubber", 0.0)
	var crust: Material = mat.call("sulfato", 0.0)
	var it := []
	# Caja con nervaduras, y tapa con reborde
	it.append([Geo.box(0.160, 0.128, 0.220, 0.006), box, Geo.at(0, -0.021, 0)])
	it.append([Geo.box(0.168, 0.012, 0.228, 0.003), box, Geo.at(0, -0.079, 0)])
	for i in 8:
		var z := -0.0945 + i * 0.027
		for s in [-1.0, 1.0]: it.append([Geo.box(0.004, 0.092, 0.008, 0.0015), box, Geo.at(s * 0.081, -0.024, z)])
	for i in 5: it.append([Geo.box(0.008, 0.092, 0.004, 0.0015), box, Geo.at(-0.056 + i * 0.028, -0.024, -0.111)])
	it.append([Geo.box(SIZE.x, 0.030, SIZE.z, 0.005), lid, Geo.at(0, 0.058, 0)])
	it.append([Geo.box(0.158, 0.014, 0.218, 0.004), lid, Geo.at(0, 0.078, 0)])
	# Seis tapones de los vasos, cada uno con su ranura
	for i in 6:
		var z := -0.085 + i * 0.034
		it.append([Geo.cyl(0.0125, 0.008, 0.0115, 20), box, Geo.at(-0.05, 0.088, z)])
		it.append([Geo.box(0.017, 0.0016, 0.003, 0.0004), lid, Geo.at(-0.05, 0.0925, z, Vector3(0, 20 + i * 47, 0))])
	# Ojo de carga: verde si está sana
	it.append([Geo.cyl(0.006, 0.003, -1.0, 16), ink, Geo.at(-0.018, 0.086, 0.088)])
	it.append([Geo.cyl(0.004, 0.0036, -1.0, 16), mat.call("batok", 0.0), Geo.at(-0.018, 0.0862, 0.088)])
	# Etiqueta de arriba, entre los bornes
	var top := Vector3(-90, 0, 0)
	it.append([Geo.box(0.084, 0.001, 0.066, 0.0002), label, Geo.at(0.028, 0.0853, 0)])
	it.append([Geo.box(0.084, 0.0012, 0.016, 0.0002), red, Geo.at(0.028, 0.0855, 0.025)])
	it.append([_text("12 V", 0.019), ink, Geo.at(0.028, 0.0862, -0.014, top)])
	it.append([_text("65 Ah", 0.010), ink, Geo.at(0.028, 0.0862, 0.008, top)])
	it.append([_text("PAMPA", 0.0095), white, Geo.at(0.028, 0.0864, 0.025, top)])
	# Etiqueta del frente
	it.append([Geo.box(0.136, 0.080, 0.001, 0.0002), label, Geo.at(0, -0.020, 0.1105)])
	it.append([Geo.box(0.136, 0.030, 0.0012, 0.0002), red, Geo.at(0, 0.005, 0.1107)])
	it.append([_text("PAMPA", 0.019), white, Geo.at(0, 0.005, 0.1118)])
	it.append([_text("12 V  65 Ah", 0.014), ink, Geo.at(0, -0.026, 0.1118)])
	it.append([_text("LIBRE MANTENIMIENTO", 0.0065), ink, Geo.at(0, -0.047, 0.1118)])
	# Bornes, terminales y signos
	for s in [1.0, -1.0]:
		var z: float = s * POST_Z
		it.append([Geo.cyl(0.0145, 0.004, -1.0, 20), red if s > 0.0 else box, Geo.at(POST_X, 0.087, z)])
		it.append([Geo.cyl(0.0095, 0.020, 0.0085, 20), lead, Geo.at(POST_X, 0.095, z)])
		it.append([Geo.cyl(0.0135, 0.010, -1.0, 20), lead, Geo.at(POST_X, 0.095, z)])
		it.append([Geo.box(0.014, 0.010, 0.022, 0.0015), lead, Geo.at(POST_X + 0.016 if s > 0.0 else POST_X, 0.095, z if s > 0.0 else z - 0.016, Vector3(0, 0 if s > 0.0 else 90, 0))])
		it.append([Geo.box(0.014, 0.0014, 0.0032, 0.0003), white, Geo.at(0.014, 0.0858, z)])
		if s > 0.0: it.append([Geo.box(0.0032, 0.0014, 0.014, 0.0003), white, Geo.at(0.014, 0.0858, z)])
	# Cables: el rojo baja hacia el motor y el negro va a la chapa
	var pos := [Vector3(POST_X + 0.018, 0.096, POST_Z), Vector3(0.082, 0.095, POST_Z), Vector3(0.100, 0.070, POST_Z - 0.004), Vector3(0.102, 0.0, POST_Z - 0.02), Vector3(0.106, -0.10, 0.02), Vector3(0.13, -0.17, -0.03)]
	var neg := [Vector3(POST_X, 0.096, -POST_Z - 0.018), Vector3(0.036, 0.095, -0.108), Vector3(0.012, 0.078, -0.128), Vector3(-0.05, 0.045, -0.131), Vector3(-0.078, 0.030, -0.130), Vector3(-0.092, 0.020, -0.126)]
	it.append([Geo.tube(pos, 0.0062, 12, 6), red, Transform3D.IDENTITY])
	it.append([Geo.tube(neg, 0.0062, 12, 6), black, Transform3D.IDENTITY])
	it.append([Geo.tube([pos[0], pos[0].lerp(pos[1], 0.5), pos[1]], 0.0088, 12, 4), red, Transform3D.IDENTITY]) # capuchón
	it.append([Geo.tube([neg[0], neg[0].lerp(neg[1], 0.5), neg[1]], 0.0088, 12, 4), black, Transform3D.IDENTITY])
	# Gastada: le sale sulfato en los bornes
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 16:
		var s := 1.0 if i % 3 > 0 else -1.0
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.003, 0.0058)
		it.append([Geo.cyl(r, r * 1.2, r * 0.5, 8), crust, Geo.at(POST_X + cos(a) * 0.0155, rng.randf_range(0.089, 0.1), s * POST_Z + sin(a) * 0.0155, Vector3(rng.randf() * 50, 0, rng.randf() * 50))])
	return it
