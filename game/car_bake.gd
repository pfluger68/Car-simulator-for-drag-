class_name CarBake
extends Node3D
## Vehículo liviano para el tránsito: la misma carrocería de CarView, pero unida
## en pocas mallas compartidas entre todos los del mismo modelo.

static var _cache := {}
var wheels: Array = []
var brake: StandardMaterial3D
var head: StandardMaterial3D
var beam: SpotLight3D
var radius := 0.3

static func _merge(items: Array) -> ArrayMesh: ## [[Mesh, Material, Transform3D]]
	var by := {}
	for it in items:
		var m: Mesh = it[0]
		var xf: Transform3D = it[2]
		if not by.has(it[1]): by[it[1]] = [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
		var to: Array = by[it[1]]
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var base: int = to[0].size()
			to[0].append_array(xf * v)
			to[1].append_array(Transform3D(xf.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			if a[Mesh.ARRAY_INDEX] == null or a[Mesh.ARRAY_INDEX].is_empty(): for i in v.size(): to[2].append(base + i)
			else: for i in a[Mesh.ARRAY_INDEX]: to[2].append(base + i)
	var out := ArrayMesh.new()
	for mat in by:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = by[mat][0]
		arr[Mesh.ARRAY_NORMAL] = by[mat][1]
		arr[Mesh.ARRAY_INDEX] = by[mat][2]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out

static func _find(m: ArrayMesh, mat: Material) -> int:
	for i in m.get_surface_count(): if m.surface_get_material(i) == mat: return i
	return -1

static func _bake(model: String) -> Dictionary:
	if _cache.has(model): return _cache[model]
	var d := {}
	if model in ["colectivo", "camion"]: d = _big(model)
	else:
		var n: Node = CarView.scene("t_" + model).instantiate()
		var src: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
		d["body"] = src.mesh
		n.free()
		var c := Catalog.car(model)
		var b: Dictionary = c["body"]
		var r: float = c["wheel_r"]
		var fz: float = b["length"] / 2 - b["front_axle"]
		d["r"] = r
		d["nose"] = Vector3(0, b["nose"], b["length"] / 2)
		d["mats"] = []
		for s in d["body"].get_surface_count(): d["mats"].append(String(d["body"].surface_get_material(s).resource_name))
		d["id"] = model
		d["wheels"] = []
		for i in 4: d["wheels"].append([null, Vector3((1.0 if i % 2 == 0 else -1.0) * (b["width"] / 2 - 0.12 + float(c.get("out", 0.0))), r if i >= 2 else float(c.get("wheel_f", r)), fz if i < 2 else fz - c["wheelbase"])])
	_cache[model] = d
	return d

static func _big(kind: String) -> Dictionary:
	var paint := CarView.paint(Color.WHITE)
	var white := CarView.paint(Color("e4e0d4"))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("12181b")
	glass.roughness = 0.08
	var dark := Geo.mat("black")
	var br := StandardMaterial3D.new()
	var hd := StandardMaterial3D.new()
	var it := []
	var put := func(m: Mesh, mat: Material, x: float, y: float, z: float): it.append([m, mat, Geo.at(x, y, z)])
	put.call(Geo.box(2.2, 0.25, 8.2, 0.02), dark, 0, 0.62, 0)
	if kind == "colectivo":
		put.call(Geo.box(2.4, 1.15, 8.6, 0.08), paint, 0, 1.15, 0)
		put.call(Geo.box(2.36, 1.1, 8.5, 0.08), white, 0, 2.25, 0)
		put.call(Geo.box(2.2, 0.2, 7.6, 0.06), paint, 0, 2.85, 0)
		for s in [-1.0, 1.0]: for k in 6: put.call(Geo.box(0.03, 0.72, 1.12, 0.01), glass, s * 1.18, 2.22, 3.1 - k * 1.27)
		put.call(Geo.box(2.1, 0.95, 0.03, 0.01), glass, 0, 2.2, 4.25)
		put.call(Geo.box(1.9, 0.6, 0.03, 0.01), glass, 0, 2.3, -4.25)
	else:
		put.call(Geo.box(2.3, 1.95, 1.9, 0.12), paint, 0, 1.75, 3.25)
		put.call(Geo.box(2.05, 0.75, 0.04, 0.01), glass, 0, 2.15, 4.2)
		for s in [-1.0, 1.0]: put.call(Geo.box(0.04, 0.65, 0.95, 0.01), glass, s * 1.15, 2.15, 3.4)
		put.call(Geo.box(2.44, 2.3, 6.2, 0.04), white, 0, 2.0, -1.1)
	put.call(Geo.box(2.42, 0.28, 0.16, 0.03), dark, 0, 0.72, 4.3)
	put.call(Geo.box(2.42, 0.22, 0.12, 0.03), dark, 0, 0.72, -4.28)
	for s in [-1.0, 1.0]:
		put.call(Geo.box(0.34, 0.2, 0.05, 0.01), hd, s * 0.9, 1.02, 4.31)
		put.call(Geo.box(0.16, 0.3, 0.05, 0.01), br, s * 1.05, 1.05, -4.32)
	var body := _merge(it)
	var wheel := _merge([[Geo.cyl(0.48, 0.3, -1.0, 24), Geo.mat("rubber"), Geo.at(0, 0, 0, Vector3(0, 0, 90))], [Geo.cyl(0.26, 0.32, -1.0, 16), Geo.mat("alu"), Geo.at(0, 0, 0, Vector3(0, 0, 90))]])
	return {"body": body, "paint": _find(body, paint), "brake": _find(body, br), "head": _find(body, hd), "r": 0.48, "nose": Vector3(0, 1.0, 4.3),
		"wheels": [[wheel, Vector3(1.0, 0.48, 2.75)], [wheel, Vector3(-1.0, 0.48, 2.75)], [wheel, Vector3(1.0, 0.48, -2.6)], [wheel, Vector3(-1.0, 0.48, -2.6)]]}

static func glow(col: Color, base: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = base
	m.roughness = 0.12
	m.emission_enabled = true
	m.emission = col
	return m

## Arma de antemano todos los modelos, para que no haya tirones al manejar.
static func warm() -> void:
	for m in ["tero", "nandu", "benteveo", "churrinche", "aguilucho", "picaflor", "hornero", "calandria", "chimango", "cardenal", "martineta", "cascarudo", "huron", "coipo", "colectivo", "camion"]: _bake(m)

func setup(model: String, color: Color) -> void:
	var d := _bake(model)
	var mi := MeshInstance3D.new()
	mi.mesh = d["body"]
	brake = glow(Color("ff2a14"), Color("7a1410"))
	head = glow(Color("ffe9bd"), Color("f4efe0"))
	if d.has("mats"):
		var age := float(hash(color.to_html()) % 100) / 100.0
		for k in d["mats"].size():
			var m: String = d["mats"][k]
			mi.set_surface_override_material(k, head if m in ["headlight", "drl"] else brake if m == "tail" else CarMat.paint(color, {"dirt": 0.1 + age * 0.4, "fade": age * 0.4, "rust": maxf(0.0, age - 0.7) * 0.4}) if m in ["paint", "paintin"] else CarMat.glass(0.1 + age * 0.3) if m == "glass" else CarMat.plate(d["body"], k, hash(model + color.to_html())) if m == "plate" else CarMat.fixed(m) if CarMat.fixed(m) != null else CarMat.worn(m, 0.1))
		mi.visibility_range_end = 700.0
	else:
		mi.set_surface_override_material(d["paint"], CarView.paint(color))
		mi.set_surface_override_material(d["brake"], brake)
		mi.set_surface_override_material(d["head"], head)
	add_child(mi)
	for w in d["wheels"]:
		var pivot := Node3D.new()
		pivot.position = w[1]
		add_child(pivot)
		var wm := Node3D.new()
		if w[0] == null: for p in CarView.wheel({"id": "ti_street", "rim": "ri_chapa", "wear": 0.2}, Transform3D(Basis.IDENTITY if w[1].x > 0 else Basis(Vector3.UP, PI), Vector3.ZERO), 0.185, w[1].y, d["id"]): wm.add_child(p)
		else: wm.add_child(Geo.inst(w[0], null))
		pivot.add_child(wm)
		wheels.append(wm)
	radius = d["r"]
	beam = headlight(d["nose"], false)
	add_child(beam)

static func headlight(at: Vector3, shadow: bool) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = at + Vector3(0, 0, 0.12)
	l.rotation = Vector3(deg_to_rad(-5.0), PI, 0)
	l.light_color = Color("ffe6bf")
	l.spot_range = 80.0
	l.spot_angle = 31.0
	l.spot_angle_attenuation = 0.7
	l.spot_attenuation = 0.75
	l.light_energy = 0.0
	l.shadow_enabled = shadow
	l.visible = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 140.0
	l.distance_fade_length = 40.0
	return l

func lights(on: float, braking: bool) -> void:
	head.emission_energy_multiplier = 0.2 + on * 5.0
	brake.emission_energy_multiplier = 3.5 if braking else 0.2 + on * 1.1
	beam.visible = on > 0.05
	beam.light_energy = on * 9.0
