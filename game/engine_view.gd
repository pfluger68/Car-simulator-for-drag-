class_name EngineView
extends Node3D
## Dibuja un EngineBuild en 3D. Eje del cigüeñal = Z, frente del motor = +Z.

const THROWS := {4: [0, 180, 180, 0], 6: [0, 120, 240, 240, 120, 0], 8: [0, 90, 270, 180], 10: [0, 144, 216, 288, 72], 12: [0, 120, 240, 240, 120, 0]}

var build: EngineBuild
var nodes := {}       # slot -> Node3D
var bolts := {}       # slot -> [MeshInstance3D]
var ghost: Node3D
var ghost_slot := ""
var theta := 0.0
var pickable := true
var _block: Node3D
var _spin: Array = []  # nodos que giran con el cigüeñal
var _mesh_cache := {}

# Medidas derivadas (m)
var bore: float
var stroke: float
var per: int
var banks: Array
var sp: float
var length: float
var rod_len: float
var deck: float
var v8: bool

func setup(b: EngineBuild) -> void:
	build = b
	var d := b.def()
	bore = d["bore"] / 1000.0
	stroke = d["stroke"] / 1000.0
	per = int(d["per_bank"])
	banks = d["banks"]
	v8 = banks.size() > 1
	sp = bore + 0.014
	length = sp * per + 0.03
	rod_len = stroke * 1.62
	deck = stroke / 2.0 + rod_len + 0.034
	rebuild()

func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	nodes.clear()
	bolts.clear()
	_spin.clear()
	ghost = null
	ghost_slot = ""
	_block = _make_block()
	add_child(_block)
	if pickable: _name(_block, "Block")
	for s in build.slots():
		Loading.beat()
		if build.has_slot(s["id"]): _show(s["id"])
	set_crank(theta)

func cz(i: int) -> float: return (per - 1) / 2.0 * sp - (i % per) * sp
func mz(i: int) -> float: return (per / 2.0 - i) * sp
func bank_basis(b: int) -> Basis: return Basis(Vector3.BACK, deg_to_rad(-float(banks[b])))
func bank_xf(b: int, x := 0.0, y := 0.0, z := 0.0, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(bank_basis(b), Vector3.ZERO) * Geo.at(x, y, z, rot)
func out_side(b: int) -> float: return 1.0 if not v8 else (-1.0 if b == 0 else 1.0)

func add_slot(id: String, animate := true) -> void:
	hide_ghost()
	var n := _show(id)
	set_crank(theta)
	if animate and n:
		var dir := approach(id)
		n.position += dir
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(n, "position", n.position - dir, 0.55)

func remove_slot(id: String) -> void:
	if not nodes.has(id): return
	var n: Node3D = nodes[id]
	nodes.erase(id)
	bolts.erase(id)
	_spin.erase(n)
	for c in n.find_children("*", "StaticBody3D", true, false): c.queue_free()
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(n, "position", n.position + approach(id), 0.35)
	tw.tween_callback(n.queue_free)

func approach(id: String) -> Vector3:
	var s := build.slot(id)
	match s["type"]:
		"timing_set", "timing_cover", "water_pump", "alternator", "damper": return Vector3(0, 0, 0.3)
		"cam": if not dohc(): return Vector3(0, 0, 0.3)
		"starter": return Vector3(0.12, 0, 0.18)
		"turbo": return Vector3(0.25, 0.06, 0)
		"flywheel", "clutch": return Vector3(0, 0, -0.3)
		"main_bearings", "crank", "main_caps", "rod_caps", "oil_pump", "oil_pan": return Vector3(0, -0.28, 0)
		"header": return Vector3(0.28 * out_side(s["bank"]), 0, 0)
		"spark_plugs": return Vector3(0.15 * out_side(s["bank"]), 0.1, 0)
		"intake", "carb": return Vector3(0, 0.25, 0) if v8 or s["type"] == "carb" else Vector3(-0.25, 0, 0)
		"oil_filter": return Vector3(-0.2, 0, 0)
	return bank_basis(s["bank"]) * Vector3(0, 0.28, 0)

func center_of(id: String) -> Vector3:
	var s := build.slot(id)
	match s["type"]:
		"main_caps": return Vector3(0, 0, mz(s["index"]))
		"pistons", "rod_caps": return bank_basis(s["index"] / per) * Vector3(0, deck * (0.7 if s["type"] == "pistons" else 0.0), 0) + Vector3(0, 0, cz(s["index"]))
		"timing_set", "timing_cover", "water_pump", "alternator", "damper": return Vector3(0, 0.05, length / 2)
		"cam_caps": return bank_basis(s["bank"]) * Vector3(0, deck + 0.09, 0) + Vector3(0, 0, cz(s["index"]))
		"starter": return Vector3(0.14, 0, -length / 2)
		"turbo": return Vector3(0.20, 0.05, -length / 4)
		"flywheel", "clutch": return Vector3(0, 0, -length / 2)
		"crank", "main_bearings", "oil_pump", "oil_pan": return Vector3(0, -0.05, 0)
	return bank_basis(s["bank"]) * Vector3(0, deck, 0)

func show_ghost(id: String) -> void:
	if ghost_slot == id: return
	hide_ghost()
	if id == "" or build.has_slot(id): return
	ghost_slot = id
	ghost = _make(id, true)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.76, 0.2, 0.34)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.9, 0.62, 0.1)
	m.emission_energy_multiplier = 0.35
	for c in ghost.find_children("*", "MeshInstance3D", true, false):
		c.material_override = m
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.set_meta("slot", id)
	add_child(ghost)
	_pickable(ghost, id)
	if ghost.has_meta("spin") or build.slot(id)["type"] in ["pistons", "rod_caps"]: _pose(id, ghost)

func hide_ghost() -> void:
	if ghost:
		ghost.queue_free()
		ghost = null
	ghost_slot = ""

func _show(id: String) -> Node3D:
	var n := _make(id, false)
	nodes[id] = n
	add_child(n)
	if n.has_meta("spin"): _spin.append(n)
	var s := build.slot(id)
	var list := []
	for i in s["bolts"]:
		var b := _bolt(id, i)
		n.add_child(b)
		list.append(b)
	bolts[id] = list
	refresh_bolts(id)
	if pickable: _pickable(n, id)
	return n

func _pickable(n: Node3D, id: String) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("bolt"): continue
		var body := StaticBody3D.new()
		body.set_meta("slot", id)
		var cs := CollisionShape3D.new()
		if n == ghost: # zona generosa: hay piezas de 2 mm de espesor
			var bs := BoxShape3D.new()
			bs.size = mi.mesh.get_aabb().size + Vector3.ONE * 0.012
			cs.shape = bs
			cs.position = mi.mesh.get_aabb().get_center()
		elif mi.mesh.get_faces().size() > 2400: cs.shape = mi.mesh.create_convex_shape()
		else: cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)

## Nombres al pasar el mouse. Van en una capa aparte: no se pueden tocar ni tapan lo que sí se toca.
const NAMES := 4
const SAY := {"oil_filter": "Filtro de aceite", "header": "Múltiple de escape", "distributor": "Distribuidor", "damper": "Polea del cigüeñal"}

static func name_body(text: String, shape: Shape3D, motor := false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = NAMES
	body.collision_mask = 0
	body.set_meta("name", text)
	body.set_meta("motor", motor)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	return body

func _name(n: Node3D, text: String) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("bolt"): continue
		if not mi.mesh.has_meta("tri"): mi.mesh.set_meta("tri", _rough(mi.mesh))
		mi.add_child(name_body(mi.get_meta("say", text), mi.mesh.get_meta("tri"), true))

## Forma para el mouse, con la versión de lejos de cada malla (error de hasta 1 cm): con la entera
## la entrada al taller tardaba medio segundo más.
static func _rough(mesh: Mesh) -> Shape3D:
	var out := PackedVector3Array()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array()
		if mesh is ArrayMesh:
			var d := PackedByteArray()
			for l in RenderingServer.mesh_get_surface(mesh.get_rid(), s).get("lods", []):
				if l["edge_length"] <= 0.01: d = l["index_data"]
			if v.size() > 65536: ix = d.to_int32_array()
			else:
				ix.resize(d.size() / 2)
				for i in ix.size(): ix[i] = d.decode_u16(i * 2)
		if ix.is_empty() and a[Mesh.ARRAY_INDEX] != null: ix = a[Mesh.ARRAY_INDEX]
		if ix.is_empty(): out.append_array(v)
		else: for i in ix: out.append(v[i])
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(out)
	return sh

## Para el motor puesto en el auto, donde las piezas no se sacan.
func name_parts() -> void:
	_name(_block, "Block")
	for id in nodes:
		var s := build.slot(id)
		_name(nodes[id], SAY.get(s["type"], s["label"]))

func _bolt(id: String, i: int) -> MeshInstance3D:
	var s := build.slot(id)
	var xf := bolt_xf(id, i)
	var k: float = {"head": 1.0, "main_caps": 1.05, "cam_caps": 0.62}.get(s["type"], 0.72)
	var b := MotorMat.put("comunes", "hbolt", xf * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO), build.age(build.set_type(id)))
	b.set_meta("bolt", i)
	var line := Geo.inst(Geo.bx(0.0162, 0.0004, 0.0030), Geo.mat("steel"), Geo.at(0, 0.0120, 0, Vector3(0, 25, 0))) # raya de pintura al torquear
	line.set_meta("bolt", i)
	b.add_child(line)
	if pickable:
		var body := StaticBody3D.new()
		body.set_meta("slot", id)
		body.set_meta("bolt", i)
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.016 / k if s["type"] != "cam_caps" else 0.011 / k
		cs.shape = sh
		body.add_child(cs)
		b.add_child(body)
	return b

func bolt_xf(id: String, i: int) -> Transform3D:
	var s := build.slot(id)
	var side := -1.0 if i % 2 == 0 else 1.0
	match s["type"]:
		"main_caps": return Geo.at(side * 0.052, -0.0465, mz(s["index"]), Vector3(180, 0, 0))
		"rod_caps": return Geo.at(side * 0.031, -0.036, 0, Vector3(180, 0, 0))
		"head":
			var cols: int = s["bolts"] / 2
			if dohc(): return bank_xf(s["bank"], side * (bore / 2 + 0.013), deck + 0.0595, ((cols - 1) / 2.0 - i / 2) * sp * per / (cols - 1.0) * 0.985)
			return bank_xf(s["bank"], side * (bore / 2 + 0.013), deck + 0.0895, ((cols - 1) / 2.0 - i / 2) * sp * per / (cols - 1.0) * 0.985)
		"cam_caps": return bank_xf(s["bank"], (-CAM_X if i < 2 else CAM_X) + side * 0.017, deck + 0.1015, cz(s["index"]))
	return Transform3D.IDENTITY

## Marca de pintura: gris = suelto, amarillo = a medias, verde = a torque, rojo = estirado.
func refresh_bolts(id: String) -> void:
	var s := build.slot(id)
	for i in bolts.get(id, []).size():
		var f: float = build.installed[id]["bolts"][i] / s["spec"]
		var col := Color(0, 0, 0, 0)
		if f > 1.3: col = Color("d23b2a")
		elif f >= 1.0 - EngineBuild.TORQUE_TOL: col = Color("4fae5a")
		elif f > 0.05: col = Color("e0b23a")
		bolts[id][i].material_override = null
		var line: MeshInstance3D = bolts[id][i].get_child(0)
		line.visible = col.a > 0.0
		line.material_override = _mark(col)

static var _marks := {}
static func _mark(col: Color) -> StandardMaterial3D:
	if not _marks.has(col):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.5
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.25
		_marks[col] = m
	return _marks[col]

func highlight_bolt(id: String, i: int) -> void:
	bolts[id][i].material_override = _glow_mat()

static var _glow: StandardMaterial3D
static func _glow_mat() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.albedo_color = Color("f2c230")
		_glow.emission_enabled = true
		_glow.emission = Color("f2a51e")
		_glow.emission_energy_multiplier = 1.6
	return _glow

## --- Movimiento ---

func set_crank(t: float) -> void:
	theta = t
	for n in _spin: if is_instance_valid(n): n.rotation.z = n.get_meta("spin") * -theta
	for id in nodes: if build.slot(id)["type"] in ["pistons", "rod_caps"]: _pose(id, nodes[id])

func throw_angle(i: int) -> float:
	return deg_to_rad(THROWS[build.cylinders()][i % per])

func _pose(id: String, n: Node3D) -> void:
	var s := build.slot(id)
	if n.has_meta("spin"):
		n.rotation.z = n.get_meta("spin") * -theta
		return
	var i: int = s["index"]
	var b := i / per
	var a := throw_angle(i) + theta
	var pin := Vector3(sin(a), cos(a), 0) * stroke / 2.0
	var local := bank_basis(b).inverse() * pin
	var top := Vector3(0, local.y + sqrt(rod_len * rod_len - local.x * local.x), 0)
	var tilt := atan2(local.x, top.y - local.y)
	var z := cz(i) + (0.0115 * (1.0 if b == 0 else -1.0) if v8 else 0.0)
	n.transform = Transform3D(bank_basis(b), Vector3(0, 0, z)) * Transform3D(Basis(Vector3.BACK, tilt), local)
	if s["type"] == "pistons":
		var head: Node3D = n.get_node("piston")
		head.transform = Transform3D(Basis(Vector3.BACK, -tilt), Vector3(0, rod_len, 0))

## --- Piezas ---

func _g(n: Node3D, mesh: Mesh, m: Material, xf := Transform3D.IDENTITY) -> void:
	n.add_child(Geo.inst(mesh, m, xf))

## Pieza propia de este motor.
func _own(n: Node3D, part: String, xf := Transform3D.IDENTITY, swap := {}) -> MeshInstance3D:
	var mi := MotorMat.put(build.engine_id, part, xf, _old, swap)
	n.add_child(mi)
	return mi

## Pieza común a todos los motores.
func _com(n: Node3D, part: String, xf := Transform3D.IDENTITY, swap := {}) -> MeshInstance3D:
	var mi := MotorMat.put("comunes", part, xf, _old, swap)
	n.add_child(mi)
	return mi

var _old := 0.0
func dohc() -> bool: return build.dohc()
func paint_over() -> Dictionary: return {"pintado": ["pintado", {"col": Color(build.def()["paint"])}]}

## Lugar de la tapa de cada banco. En los motores en V la izquierda es la misma pieza dada vuelta.
func head_xf(b: int) -> Transform3D:
	var x := bank_xf(b, 0, deck + 0.0025, 0)
	return x * Geo.at(0, 0, 0, Vector3(0, 180, 0)) if v8 and b == 0 else x

func _make_block() -> Node3D:
	var n := Node3D.new()
	_old = build.age("block")
	_own(n, "block", Transform3D.IDENTITY, paint_over())
	return n

func cam_pos() -> Vector2:
	return Vector2(0, 0.128) if v8 else Vector2(-0.083, 0.098) if bore > 0.09 else Vector2(-0.08, 0.095)

const CAM_X := 0.034 # separación de los árboles de levas en la tapa

func plug_xf(i: int) -> Transform3D:
	var h := head_xf(i / per)
	var z := cz(i) * (-1.0 if v8 and i / per == 0 else 1.0) # la tapa izquierda está girada
	if dohc(): return h * Geo.at(0, 0.024, z)
	return h * Geo.at(bore / 2 + 0.033 - 0.0035, 0.055 - 0.002, z - sp * 0.2, Vector3(0, 0, -60))

func _make(id: String, _is_ghost: bool) -> Node3D:
	var s := build.slot(id)
	var type := build.set_type(id)
	# La silueta de un lugar vacío no tiene pieza elegida todavía: se dibuja la común. Sin esto,
	# al sacar el carburador o los pistones se pedía una malla sin nombre y el juego se cerraba.
	var part: Dictionary = build.item_part(type) if build.items.has(type) else Catalog.parts()[type][0]
	var pid: String = part["id"]
	var n := Node3D.new()
	var b: int = s["bank"]
	_old = build.age(build.set_type(id))
	var back := -length / 2
	match s["type"]:
		"main_bearings":
			for i in build.mains(): _g(n, _shell(0.0328, 0.0305, 0.024), MotorMat.get_mat("cojinete", _old * 0.5), Geo.at(0, 0, mz(i)))
		"crank":
			n.set_meta("spin", 1.0)
			_own(n, "crank", Transform3D.IDENTITY, {"fund": ["fund", {"col": Color("8c8f92"), "grain": 0.2}]} if pid == "crank_forged" else {})
		"main_caps": _com(n, "maincap", Geo.at(0, 0, mz(s["index"])), {"fund": ["acero", {"rough": 0.36}]} if pid == "caps_steel" else {})
		"cam":
			if dohc(): _own(n, "cam_%d" % b)
			else: _own(n, "cam")
		"cam_caps":
			var h := head_xf(b)
			_own(n, "camcap", Transform3D(h.basis, bank_xf(b, 0, deck + 0.0025, cz(s["index"])).origin))
		"rod_bearings":
			n.set_meta("spin", 1.0)
			for i in per:
				var a := throw_angle(i)
				_g(n, Geo.cyl(0.0262, 0.021 if not v8 else 0.043), MotorMat.get_mat("cojinete", _old * 0.5), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(sin(a), cos(a), 0) * stroke / 2.0 + Vector3(0, 0, cz(i))))
		"rings":
			## Presentados en la boca del cilindro, para medir la luz entre puntas.
			if not build.has_slot("piston_0"):
				for i in build.cylinders():
					for k in 3: _g(n, _open_ring(bore / 2 - 0.0045, bore / 2 - 0.0002, 0.0018), MotorMat.get_mat("aro", _old), bank_xf(i / per, 0, deck + 0.004 + k * 0.007, cz(i), Vector3(0, k * 120.0, 0)))
			else: _g(n, Geo.bx(0.0001, 0.0001, 0.0001), MotorMat.get_mat("aro"))
		"pistons":
			_own(n, "rod_h" if pid == "pist_forged" else "rod", Transform3D.IDENTITY, {"biela": ["biela", {"col": Color("a3a6a9"), "grain": 0.04, "rough": 0.3}]} if pid == "pist_forged" else {})
			_own(n, pid).name = "piston"
		"rod_caps": _own(n, "rodcap", Transform3D.IDENTITY, {"biela": ["biela", {"col": Color("a3a6a9"), "grain": 0.04, "rough": 0.3}]} if pid == "pist_forged" else {})
		"timing_set":
			if pid == "ts_double": for dz in [-0.0042, 0.0042]: _own(n, "timing", Geo.at(0, 0, dz))
			else: _own(n, "timing")
		"timing_cover": _own(n, "tcover")
		"oil_pump": _com(n, "oilpump", Geo.at(0.03, -0.074, back + 0.07), {"fund": ["alu", {}]} if pid == "op_high" else {})
		"oil_pan": _own(n, "pan_deep" if pid == "pan_deep" else "pan", Transform3D.IDENTITY, {"carter": ["alu", {}]} if pid == "pan_deep" else {})
		"head_gasket": _own(n, "gasket", head_xf(b), {"junta": ["cobre", {"rough": 0.42}]} if pid == "hg_mls" else {})
		"head":
			var sw := {"pintado": ["alu", {}]} if part.get("alu", false) or dohc() else {"pintado": ["fund", {"col": Color("7e8082")}]} if pid == "head_ported" else paint_over()
			_own(n, "head", head_xf(b), sw)
		"valvetrain": _own(n, "valvetrain", head_xf(b), {} if pid == "vt_std" else {"resorte": ["resorte", {"col": Color("2f5f9a") if pid == "vt_sport" else Color("8a2f2a")}], "balancin": ["alu", {"grain": 0.05, "col": Color("c9b27a") if pid == "vt_race" else Color("b3b6b8")}]})
		"valve_cover":
			var sw := {"tapa": ["cromo", {}]} if pid == "vc_chrome" else {"tapa": ["tapa", {"col": Color("8f1d17"), "grain": 0.75, "rough": 0.5}]} if dohc() else {"tapa": ["tapa", {"col": Color(part.get("color", "#1d1f22"))}]}
			_own(n, "cover", head_xf(b), sw)
			if b == banks.size() - 1: _own(n, "oilcap", head_xf(b)).set_meta("say", "Tapa para cargar el aceite")
		"intake": _own(n, "intake_s" if pid == "in_single" else "intake")
		"carb": _com(n, pid, Transform3D(Basis.IDENTITY, carb_pos()))
		"header": _own(n, ("header_t_%d" if pid == "ex_tubular" else "header_%d") % b)
		"spark_plugs": for i in range(b * per, (b + 1) * per): _com(n, "plug", plug_xf(i))
		"distributor": _make_distributor(n, pid)
		"water_pump": _own(n, "wpump")
		"alternator": _own(n, "alternator")
		"turbo": _own(n, "turbo", Transform3D.IDENTITY, {} if pid == "tb_std" else {"fund": ["negro", {}], "silicona": ["silicona", {"col": Color("a3241c")}]})
		"damper":
			var h := Node3D.new()
			n.add_child(h)
			_own(h, "damper")
			_own(n, "belt").set_meta("say", "Correa")
		"flywheel":
			n.set_meta("spin", 1.0)
			_com(n, "flywheel_l" if pid == "fw_light" else "flywheel", Geo.at(0, 0, back - 0.034), {"volante": ["acero", {"rough": 0.34}]} if pid == "fw_light" else {})
		"clutch":
			n.set_meta("spin", 1.0)
			_com(n, "clutch", Geo.at(0, 0, back - 0.0535), {} if pid == "cl_std" else {"prensa": ["alu" if pid == "cl_race" else "negro", {}], "disco": ["cobre", {"rough": 0.6}]})
		"starter": _com(n, "starter", Geo.at(0.158 if not v8 else 0.174, -0.012, back - 0.002))
		"oil_filter": _com(n, "oilfilter", Geo.at(-0.119 if not v8 else -0.136, 0.0245, -length * 0.22, Vector3(0, 0, 100)), {"filtro": ["filtro", {"col": Color("2f6fb0")}]} if pid == "oil_synth" else {})
	return n

func carb_pos() -> Vector3:
	return Vector3(0, deck * 0.707 + 0.155, 0) if v8 else Vector3(-bore / 2 - 0.135, deck + 0.105, 0)

func _make_distributor(n: Node3D, pid: String) -> void:
	var cyls := build.cylinders()
	var xf: Transform3D
	if dohc(): xf = head_xf(0) * Geo.at(0, 0, 0) # atrás de la tapa, en la punta del árbol de admisión
	elif v8: xf = Transform3D(Basis.IDENTITY, Vector3(0, deck * 0.72 + 0.02, -length / 2 + 0.035))
	else: xf = Transform3D(Basis(Vector3.BACK, 0.38), Vector3(-bore / 2 - 0.065, 0.13, length * 0.16))
	if dohc(): xf = Transform3D(Basis(Vector3.RIGHT, -PI / 2), bank_xf(0, -CAM_X * out_side(0), deck + 0.0895, -length / 2 - 0.045).origin)
	var red := pid == "di_elec"
	_com(n, "dist_%d" % cyls, xf, {"tapadist": ["tapadist", {"col": Color("7c1d14")}]} if red else {})
	var r := 0.0245 if cyls < 12 else 0.0275
	var wire := MotorMat.get_mat("goma", _old, {"col": Color("8e2018") if red else Color("17171a"), "rough": 0.45, "grain": 0.0})
	for i in cyls:
		var a := TAU * i / cyls
		var st := xf * Vector3(cos(a) * r, 0.118, sin(a) * r)
		var bk := i / per
		var o := out_side(bk)
		var p := plug_xf(i)
		var top := 0.064 if not dohc() else 0.090
		_com(n, "boot_d" if dohc() else "boot", p).set_meta("say", "Cables de bujías")
		_com(n, "boot", Transform3D(xf.basis * Basis(Vector3.RIGHT, PI), xf * Vector3(cos(a) * r, 0.158, sin(a) * r)) * Geo.at(0, 0, 0)).set_meta("say", "Cables de bujías")
		var e := p * Vector3(0, top, 0)
		var up := xf.basis.y
		var s0 := xf * Vector3(cos(a) * r, 0.146, sin(a) * r)
		var lane := (i % per) * 0.0085 # los cables van peinados, uno al lado del otro
		var pts := []
		if dohc():
			var y := p * Vector3(0, top + 0.012, 0)
			var tail := bank_xf(bk, (lane - per * 0.004) * 1.0, deck + 0.131, -length / 2 + 0.02).origin
			pts = [s0, s0 + up * 0.022 + Vector3(0, 0.01, 0), tail + Vector3(0, 0.012, -0.045), tail, Vector3(tail.x, tail.y, 0).lerp(Vector3(y.x, y.y, 0), 0.5) + Vector3(0, 0, lerpf(tail.z, y.z, 0.8)), y, e]
		elif v8:
			var rail := bank_xf(bk, o * (0.030 + lane * 0.6), deck + 0.0025 + 0.156, 0).origin
			pts = [s0, s0 + up * 0.030 + Vector3(o * 0.02, 0, 0), Vector3(rail.x, rail.y + 0.004, clampf(s0.z + 0.05 + lane, -length / 2, e.z)), Vector3(rail.x, rail.y, lerpf(s0.z, e.z, 0.85)), p * Vector3(0, top + 0.040, 0) + bank_basis(bk) * Vector3(0, 0.018, 0), p * Vector3(0, top + 0.012, 0), e]
		else:
			var rail := Vector3(-0.030 + lane * 0.9, deck + 0.0025 + 0.153, 0)
			pts = [s0, s0 + up * 0.030, Vector3(rail.x - 0.05, rail.y - 0.01, lerpf(s0.z, e.z, 0.35)), Vector3(rail.x, rail.y, lerpf(s0.z, e.z, 0.6)), Vector3(bore / 2 + 0.012, rail.y - 0.012, lerpf(s0.z, e.z, 0.95)), p * Vector3(0, top + 0.022, 0), e]
		_g(n, Geo.tube(pts, 0.0036, 10, 8), wire)
		n.get_child(-1).set_meta("say", "Cables de bujías")

func _shell(ro: float, ri: float, w: float) -> ArrayMesh:
	var p := PackedVector2Array()
	for k in 17: p.append(Vector2(cos(PI * k / 16), sin(PI * k / 16)) * ro)
	for k in 17: p.append(Vector2(cos(PI * (16 - k) / 16), sin(PI * (16 - k) / 16)) * ri)
	return Geo.extrude(p, w)

func _open_ring(ri: float, ro: float, h: float) -> ArrayMesh:
	var p := PackedVector2Array()
	for k in 41: p.append(Vector2.from_angle(deg_to_rad(2.0 + 356.0 * k / 40.0)) * ro)
	for k in 41: p.append(Vector2.from_angle(deg_to_rad(358.0 - 356.0 * k / 40.0)) * ri)
	var m := Geo.extrude(p, h)
	var st := SurfaceTool.new()
	st.append_from(m, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	return st.commit()
