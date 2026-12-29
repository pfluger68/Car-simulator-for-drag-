class_name EngineView
extends Node3D
## Dibuja un EngineBuild en 3D. Eje del cigüeñal = Z, frente del motor = +Z.

const THROWS := {4: [0, 180, 180, 0], 6: [0, 120, 240, 240, 120, 0], 8: [0, 90, 270, 180], 12: [0, 120, 240, 240, 120, 0]}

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
	for s in build.slots():
		if build.has_slot(s["id"]): _show(s["id"])
	set_crank(theta)

func cz(i: int) -> float: return (per - 1) / 2.0 * sp - (i % per) * sp
func mz(i: int) -> float: return (per / 2.0 - i) * sp
func bank_basis(b: int) -> Basis: return Basis(Vector3.BACK, deg_to_rad(-float(banks[b])))
func bank_xf(b: int, x := 0.0, y := 0.0, z := 0.0, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(bank_basis(b), Vector3.ZERO) * Geo.at(x, y, z, rot)
func paint() -> Material: return Geo.mat("paint_cast", Color(build.def()["paint"]))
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
		"cam", "timing_set", "timing_cover", "water_pump", "damper": return Vector3(0, 0, 0.3)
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
		"timing_set", "timing_cover", "water_pump", "damper": return Vector3(0, 0.05, length / 2)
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

func _bolt(id: String, i: int) -> MeshInstance3D:
	var s := build.slot(id)
	var xf := bolt_xf(id, i)
	var r := 0.0085 if s["type"] == "head" else 0.0075
	var b := Geo.inst(Geo.cyl(r, 0.012, -1.0, 6), Geo.mat("steel"), xf * Geo.at(0, 0.006, 0))
	b.set_meta("bolt", i)
	b.add_child(Geo.inst(Geo.cyl(r * 1.35, 0.002, -1.0, 20), Geo.mat("steel"), Geo.at(0, -0.006, 0)))
	b.get_child(0).set_meta("bolt", i)
	if pickable:
		var body := StaticBody3D.new()
		body.set_meta("slot", id)
		body.set_meta("bolt", i)
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.016
		cs.shape = sh
		body.add_child(cs)
		b.add_child(body)
	return b

func bolt_xf(id: String, i: int) -> Transform3D:
	var s := build.slot(id)
	var side := -1.0 if i % 2 == 0 else 1.0
	match s["type"]:
		"main_caps": return Geo.at(side * 0.052, -0.046, mz(s["index"]), Vector3(180, 0, 0))
		"rod_caps": return Geo.at(side * 0.031, -0.036, 0, Vector3(180, 0, 0))
		"head":
			var cols: int = s["bolts"] / 2
			return bank_xf(s["bank"], side * (bore / 2 + 0.013), deck + 0.0895, ((cols - 1) / 2.0 - i / 2) * sp * per / (cols - 1.0) * 0.985)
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
		bolts[id][i].material_override = Geo.mat("steel", col) if col.a > 0.0 else Geo.mat("steel")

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

func _make_block() -> Node3D:
	var n := Node3D.new()
	var sh := []
	var w := bore + 0.05
	var cw := 0.235 if not v8 else 0.27
	var top := 0.075
	sh.append(["+", Geo.bx(cw, top + 0.045, length), Geo.at(0, (top - 0.045) / 2, 0)])
	for b in banks.size():
		sh.append(["+", Geo.bx(w, deck - 0.03, length), bank_xf(b, 0, (deck + 0.03) / 2, 0)])
		sh.append(["+", Geo.bx(w + 0.012, 0.014, length), bank_xf(b, 0, deck - 0.007, 0)])
		for i in per: # tapones de agua y nervios
			var ox := out_side(b)
			sh.append(["+", Geo.bx(0.008, deck * 0.42, 0.01), bank_xf(b, ox * (w / 2 + 0.002), deck * 0.66, cz(i) + sp / 2)])
	if not v8: sh.append(["+", Geo.bx(0.062, 0.09, length), Geo.at(cam_pos().x + 0.004, 0.1, 0)]) # galería de levas
	if v8: sh.append(["+", Geo.bx(0.12, 0.15, length), Geo.at(0, 0.085, 0)])
	sh.append(["+", Geo.cyl(0.165, 0.02), Geo.at(0, 0.035, -length / 2 - 0.008, Vector3(90, 0, 0))])
	sh.append(["-", Geo.bx(0.5, 0.2, 0.06), Geo.at(0, -0.145, -length / 2 - 0.008)])
	for i in per:
		sh.append(["-", Geo.bx(cw - 0.03, 0.13, sp - 0.026), Geo.at(0, -0.005, cz(i))])
	for i in build.cylinders():
		sh.append(["-", Geo.cyl(bore / 2, deck), bank_xf(i / per, 0, deck / 2 + 0.045, cz(i), Vector3.ZERO)])
	for i in build.mains():
		sh.append(["-", Geo.bx(0.135, 0.05, 0.04), Geo.at(0, -0.025, mz(i))])
	sh.append(["-", Geo.cyl(0.033, length + 0.1), Geo.at(0, 0, 0, Vector3(90, 0, 0))])
	var cp := cam_pos()
	sh.append(["-", Geo.cyl(0.024, length + 0.1), Geo.at(cp.x, cp.y, 0, Vector3(90, 0, 0))])
	_g(n, Geo.csg(sh, self), paint())
	for i in build.cylinders(): # camisas bruñidas
		var liner := Geo.lathe([Vector2(bore / 2 - 0.0008, deck - 0.0002), Vector2(bore / 2 - 0.0008, 0.09)], 40)
		_g(n, liner, Geo.mat("steel", Color("8d9092")), bank_xf(i / per, 0, 0, cz(i)))
		_g(n, Geo.ring(bore / 2 - 0.0008, bore / 2 + 0.003, 40), Geo.mat("steel"), bank_xf(i / per, 0, deck - 0.0016, cz(i)))
	for b in banks.size():
		for i in per:
			_g(n, Geo.lathe([Vector2(0, 0.003), Vector2(0.016, 0.003), Vector2(0.019, 0.008), Vector2(0.021, 0.0)], 24), Geo.mat("brass"), bank_xf(b, out_side(b) * (w / 2 + 0.0005), deck * 0.55, cz(i), Vector3(0, 0, -90 * out_side(b))))
	return n

func cam_pos() -> Vector2:
	return Vector2(0, 0.128) if v8 else Vector2(-0.083, 0.098) if bore > 0.09 else Vector2(-0.08, 0.095)

func _make(id: String, _is_ghost: bool) -> Node3D:
	var s := build.slot(id)
	var part: Dictionary = build.item_part(build.set_type(id))
	var pid: String = part.get("id", "")
	var n := Node3D.new()
	var b: int = s["bank"]
	var steel := Geo.mat("steel")
	var alu := Geo.mat("alu")
	var hl := length - 0.006
	var hw := bore + 0.066
	match s["type"]:
		"main_bearings":
			for i in build.mains():
				_g(n, _shell(0.0328, 0.0305, 0.024), Geo.mat("bearing"), Geo.at(0, 0, mz(i)))
		"crank":
			n.set_meta("spin", 1.0)
			_g(n, Geo.cyl(0.030, 0.05), steel, Geo.at(0, 0, length / 2 + 0.02, Vector3(90, 0, 0)))
			_g(n, Geo.cyl(0.042, 0.014), steel, Geo.at(0, 0, -length / 2 - 0.008, Vector3(90, 0, 0)))
			var iron := Geo.mat("iron", Color("85878a") if pid == "crank_forged" else Color("6b6c6d"))
			for i in build.mains(): _g(n, Geo.cyl(0.030, 0.03), steel, Geo.at(0, 0, mz(i), Vector3(90, 0, 0)))
			for i in per:
				var a := throw_angle(i)
				var pin := Vector3(sin(a), cos(a), 0) * stroke / 2.0
				_g(n, Geo.cyl(0.025, sp - 0.05), steel, Transform3D(Basis(Vector3.RIGHT, PI / 2), pin + Vector3(0, 0, cz(i))))
				for sd in [-1.0, 1.0]:
					var web := PackedVector2Array()
					for k in 9: web.append(Vector2(cos(PI * k / 8.0), sin(PI * k / 8.0)) * 0.034 + Vector2(0, stroke / 2))
					for k in 11:
						var q := deg_to_rad(lerpf(200, 340, k / 10.0))
						web.append(Vector2(cos(q), sin(q)) * (stroke / 2 + 0.022))
					_g(n, Geo.extrude(web, 0.013, 0.002), iron, Transform3D(Basis(Vector3.BACK, -a), Vector3(0, 0, cz(i) + sd * (sp / 2 - 0.0215))))
		"main_caps":
			var cap := PackedVector2Array([Vector2(0.066, 0), Vector2(0.066, -0.034), Vector2(0.056, -0.046), Vector2(-0.056, -0.046), Vector2(-0.066, -0.034), Vector2(-0.066, 0)])
			for k in 13: cap.append(Vector2(-cos(PI * k / 12.0), -sin(PI * k / 12.0)) * 0.0325)
			_g(n, Geo.extrude(cap, 0.026, 0.0), steel if pid == "caps_steel" else Geo.mat("iron"), Geo.at(0, 0, mz(s["index"])))
		"cam":
			var c := cam_pos()
			var h := Node3D.new()
			h.position = Vector3(c.x, c.y, 0)
			n.add_child(h)
			_g(h, Geo.cyl(0.0135, length + 0.02), steel, Geo.at(0, 0, 0, Vector3(90, 0, 0)))
			var lift: float = part.get("lift", 10.2) / 1000.0
			var lobe := PackedVector2Array()
			for k in 28:
				var a := TAU * k / 28.0
				lobe.append(Vector2(cos(a), sin(a)) * (0.0145 + lift * 0.55 * exp(-pow(angle_difference(a, PI / 2) / 0.6, 2))))
			var lm := Geo.extrude(lobe, 0.013)
			for i in per * 2: _g(h, lm, steel, Geo.at(0, 0, length / 2 - 0.03 - i * (length - 0.06) / (per * 2 - 1), Vector3(0, 0, i * 137.0)))
			for i in build.mains(): _g(h, Geo.cyl(0.0225, 0.014), steel, Geo.at(0, 0, mz(i) * 0.95, Vector3(90, 0, 0)))
		"rod_bearings":
			n.set_meta("spin", 1.0)
			for i in per:
				var a := throw_angle(i)
				_g(n, Geo.cyl(0.0262, 0.021 if not v8 else 0.043), Geo.mat("bearing"), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(sin(a), cos(a), 0) * stroke / 2.0 + Vector3(0, 0, cz(i))))
		"rings":
			## Presentados en la boca del cilindro, para medir la luz entre puntas.
			if not build.has_slot("piston_0"):
				for i in build.cylinders():
					for k in 3: _g(n, _open_ring(bore / 2 - 0.0045, bore / 2 - 0.0002, 0.0018), Geo.mat("steel", Color("4b4e52") if k == 1 else Color("9da1a4")), bank_xf(i / per, 0, deck + 0.004 + k * 0.007, cz(i), Vector3(0, k * 120.0, 0)))
			else: _g(n, Geo.bx(0.0001, 0.0001, 0.0001), steel)
		"pistons":
			var rod := Geo.mat("steel", Color("7d8083")) if pid != "pist_forged" else steel
			_g(n, Geo.csg_ring(0.034, 0.0265, 0.021), rod, Geo.at(0, 0, 0))
			_g(n, Geo.extrude(PackedVector2Array([Vector2(-0.017, 0.028), Vector2(0.017, 0.028), Vector2(0.0095, rod_len - 0.012), Vector2(-0.0095, rod_len - 0.012)]), 0.011, 0.002), rod)
			_g(n, Geo.cyl(0.017, 0.022), rod, Geo.at(0, rod_len, 0, Vector3(90, 0, 0)))
			var p := Node3D.new()
			p.name = "piston"
			n.add_child(p)
			var r := bore / 2 - 0.0012
			var dome: float = 0.006 if pid == "pist_forged" else (0.003 if pid == "pist_dome" else 0.0)
			var prof := [Vector2(r, -0.028), Vector2(r, 0.006)]
			for k in 3:
				var yy := 0.010 + k * 0.0065
				prof.append_array([Vector2(r, yy), Vector2(r + 0.0009, yy), Vector2(r + 0.0009, yy + 0.002), Vector2(r, yy + 0.002)])
			prof.append_array([Vector2(r, 0.031), Vector2(r - 0.002, 0.033), Vector2(r * 0.72, 0.033 + dome * 0.4), Vector2(r * 0.5, 0.033 + dome), Vector2(0.0001, 0.033 + dome)])
			_g(p, Geo.lathe(prof, 40), Geo.mat("alu", Color("b9bcbd")))
			_g(p, Geo.cyl(0.0115, bore * 0.86), steel, Geo.at(0, 0, 0, Vector3(90, 0, 0)))
		"rod_caps":
			var cap := PackedVector2Array([Vector2(0.041, 0), Vector2(0.041, -0.016), Vector2(0.031, -0.036), Vector2(-0.031, -0.036), Vector2(-0.041, -0.016), Vector2(-0.041, 0)])
			for k in 13: cap.append(Vector2(-cos(PI * k / 12.0), -sin(PI * k / 12.0)) * 0.0268)
			_g(n, Geo.extrude(cap, 0.021, 0.0), Geo.mat("steel", Color("7d8083")))
		"timing_set":
			var c := cam_pos()
			var z := length / 2 + 0.014
			var cols: Array = [0.0] if pid != "ts_double" else [-0.004, 0.004]
			_g(n, _gear(0.028, 18, 0.012), steel, Geo.at(0, 0, z))
			_g(n, _gear(0.054, 36, 0.012), Geo.mat("iron"), Geo.at(c.x, c.y, z))
			_g(n, Geo.cyl(0.012, 0.012, -1.0, 6), steel, Geo.at(c.x, c.y, z + 0.01, Vector3(90, 0, 0)))
			var dir := c.normalized()
			var nn := Vector2(-dir.y, dir.x)
			var loop := []
			for k in 9:
				var a := PI * k / 8.0
				loop.append(c + (nn * cos(a) + dir * sin(a)) * 0.056)
			for k in 9:
				var a := PI * k / 8.0
				loop.append((-nn * cos(a) - dir * sin(a)) * 0.030)
			loop.append(loop[0])
			for off in cols:
				var pts := []
				for q in loop: pts.append(Vector3(q.x, q.y, z + off))
				_g(n, Geo.tube(pts, 0.0035, 6, 3), Geo.mat("steel", Color("55585b")))
		"timing_cover":
			var c := cam_pos()
			var pts := PackedVector2Array()
			for k in 13:
				var a := deg_to_rad(lerpf(-10, 190, k / 12.0))
				pts.append(c + Vector2(cos(a), sin(a)) * 0.072)
			pts.append_array([Vector2(-0.105 if not v8 else -0.085, 0.0), Vector2(-0.09, -0.043), Vector2(0.09, -0.043), Vector2(0.075, 0.03)])
			_g(n, Geo.extrude(Geometry2D.convex_hull(pts).slice(1), 0.03, 0.006), alu, Geo.at(0, 0, length / 2 + 0.019))
			_g(n, Geo.lathe([Vector2(0.044, 0), Vector2(0.041, 0.012), Vector2(0.031, 0.012), Vector2(0.031, 0.0)]), Geo.mat("black"), Geo.at(0, 0, length / 2 + 0.034, Vector3(90, 0, 0)))
		"oil_pump":
			_g(n, Geo.rbox(0.07, 0.05, 0.05, 0.012), Geo.mat("iron"), Geo.at(0.03, -0.078, -length / 2 + 0.07))
			_g(n, Geo.tube([Vector3(0.03, -0.09, -length / 2 + 0.08), Vector3(0.02, -0.125, -length / 2 + 0.11), Vector3(0, -0.135, -length / 2 + 0.17)], 0.009), steel)
			_g(n, Geo.cyl(0.033, 0.012), steel, Geo.at(0, -0.14, -length / 2 + 0.18))
		"oil_pan":
			var pw := 0.235 if not v8 else 0.27
			var dp := 0.15 if pid != "pan_deep" else 0.185
			var m := Geo.mat("black") if pid != "pan_deep" else alu
			_g(n, Geo.box(pw + 0.024, 0.006, length + 0.01, 0.002), Geo.mat("gasket"), Geo.at(0, -0.048, 0))
			_g(n, Geo.box(pw + 0.02, 0.006, length + 0.008, 0.002), m, Geo.at(0, -0.054, 0))
			var side := PackedVector2Array([Vector2(-length / 2, 0), Vector2(length / 2, 0), Vector2(length / 2 - 0.01, -0.05), Vector2(length * 0.12, -0.062), Vector2(length * 0.04, -dp + 0.012), Vector2(length * 0.02, -dp), Vector2(-length / 2 + 0.03, -dp), Vector2(-length / 2 + 0.012, -dp + 0.012)])
			_g(n, Geo.extrude(side, pw, 0.012), m, Geo.at(0, -0.055, 0, Vector3(0, -90, 0)))
			_g(n, Geo.cyl(0.011, 0.012, -1.0, 6), steel, Geo.at(0, -0.055 - dp - 0.004, -length * 0.25))
		"head_gasket":
			var sh := [["+", Geo.bx(hw - 0.004, 0.0024, hl), Transform3D.IDENTITY]]
			for i in per: sh.append(["-", Geo.cyl(bore / 2 + 0.001, 0.02), Geo.at(0, 0, cz(i))])
			_g(n, Geo.csg(sh, self), Geo.mat("copper") if pid == "hg_mls" else Geo.mat("gasket"), bank_xf(b, 0, deck + 0.0012, 0))
			for i in per: _g(n, Geo.ring(bore / 2, bore / 2 + 0.004, 36), steel, bank_xf(b, 0, deck + 0.0014, cz(i)))
		"head":
			var o := out_side(b)
			var sh := [["+", Geo.bx(hw, 0.087, hl), Geo.at(0, 0.0435, 0)]]
			sh.append(["-", Geo.bx(bore * 0.62, 0.03, hl - 0.03), Geo.at(0, 0.082, 0)])
			for i in per:
				sh.append(["-", Geo.bx(0.02, 0.026, 0.034), Geo.at(o * hw / 2, 0.036, cz(i) + sp * 0.2)])
				sh.append(["-", Geo.bx(0.02, 0.034, 0.034), Geo.at(-o * hw / 2, 0.042, cz(i) - sp * 0.18)])
				sh.append(["-", Geo.cyl(0.013, 0.03), Geo.at(o * hw / 2, 0.055, cz(i) - sp * 0.2, Vector3(0, 0, 60 * o))])
			_g(n, Geo.csg(sh, self), alu if part.get("alu", false) else (Geo.mat("iron", Color("8b8d8e")) if pid == "head_ported" else paint()), bank_xf(b, 0, deck + 0.0025, 0))
		"valvetrain":
			var spring := Geo.ring(0.0085, 0.0125, 16)
			var smat := Geo.mat("steel", Color("6d7f8f")) if pid != "vt_std" else steel
			_g(n, Geo.cyl(0.008, hl - 0.05), steel, bank_xf(b, 0, deck + 0.108, 0, Vector3(90, 0, 0)))
			for i in per * 2:
				var z := cz(i / 2) + (sp * 0.22 if i % 2 == 0 else -sp * 0.22)
				for k in 5: _g(n, spring, smat, bank_xf(b, out_side(b) * 0.024, deck + 0.075 + k * 0.0062, z))
				_g(n, Geo.cyl(0.011, 0.004), steel, bank_xf(b, out_side(b) * 0.024, deck + 0.105, z))
				_g(n, Geo.rbox(0.062, 0.012, 0.014, 0.005, 0.002), alu if pid == "vt_race" else Geo.mat("iron"), bank_xf(b, 0, deck + 0.112, z, Vector3(0, 0, -5 * out_side(b))))
				_g(n, Geo.cyl(0.004, 0.08), steel, bank_xf(b, -out_side(b) * 0.025, deck + 0.066, z))
		"valve_cover":
			var prof := PackedVector2Array([Vector2(-hw * 0.42, 0), Vector2(hw * 0.42, 0), Vector2(hw * 0.40, 0.032), Vector2(hw * 0.27, 0.052), Vector2(-hw * 0.27, 0.052), Vector2(-hw * 0.40, 0.032)])
			var col := Color(part.get("color", "#1d1f22"))
			var m := Geo.mat("chrome") if pid == "vc_chrome" else Geo.mat("black", col)
			_g(n, Geo.extrude(prof, hl - 0.004, 0.012), m, bank_xf(b, 0, deck + 0.0935, 0))
			_g(n, Geo.box(hw * 0.88, 0.006, hl, 0.002), m, bank_xf(b, 0, deck + 0.0925, 0))
			for k in 3: _g(n, Geo.box(0.008, 0.006, hl * 0.8, 0.002), m, bank_xf(b, (k - 1) * 0.02, deck + 0.147, 0))
			if b == 0: _g(n, Geo.lathe([Vector2(0.0, 0.016), Vector2(0.016, 0.016), Vector2(0.019, 0.01), Vector2(0.019, 0), Vector2(0.012, 0)].map(func(q): return Vector2(q.x, 0.016 - q.y)), 20), Geo.mat("black"), bank_xf(b, 0, deck + 0.147, hl * 0.32))
		"intake": _make_intake(n, pid)
		"carb":
			var c := carb_pos()
			var barrels: int = {"carb_1": 1, "carb_2": 2, "carb_4": 4}.get(pid, 1)
			var w := 0.07 if barrels < 2 else 0.1
			var d := 0.08 if barrels < 4 else 0.15
			_g(n, Geo.rbox(w + 0.02, 0.012, d + 0.02, 0.01), alu, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.006, 0)) * Geo.at(0, 0, 0))
			_g(n, Geo.rbox(w, 0.058, d, 0.01), Geo.mat("alu", Color("b89f6a")), Transform3D(Basis.IDENTITY, c + Vector3(0, 0.04, 0)))
			_g(n, Geo.rbox(w * 0.8, 0.04, 0.03, 0.008), Geo.mat("alu", Color("b89f6a")), Transform3D(Basis.IDENTITY, c + Vector3(0, 0.035, d / 2 + 0.014)))
			for k in barrels:
				var q := Vector3((k % 2 - 0.5) * 0.046 if barrels > 1 else 0.0, 0.069, (k / 2 - 0.5) * 0.06 if barrels > 2 else 0.0)
				_g(n, Geo.lathe([Vector2(0.018, -0.03), Vector2(0.019, 0.012), Vector2(0.022, 0.014), Vector2(0.0225, 0.0)], 24), alu, Transform3D(Basis.IDENTITY, c + q))
				_g(n, Geo.cyl(0.018, 0.001), Geo.mat("brass"), Transform3D(Basis(Vector3.RIGHT, 0.5), c + q - Vector3(0, 0.008, 0)))
		"header": _make_header(n, pid, b)
		"spark_plugs":
			var o := out_side(b)
			for i in per:
				var xf := bank_xf(b, o * hw / 2, deck + 0.0575, cz(i) - sp * 0.2, Vector3(0, 0, -60 * o))
				_g(n, Geo.cyl(0.0105, 0.012, -1.0, 6), steel, xf * Geo.at(0, 0.004, 0))
				_g(n, Geo.cyl(0.0065, 0.03, 0.005), Geo.mat("ceramic"), xf * Geo.at(0, 0.024, 0))
				_g(n, Geo.cyl(0.003, 0.008), Geo.mat("brass"), xf * Geo.at(0, 0.042, 0))
		"distributor":
			var base := Vector3(0, deck * 0.72, -length / 2 + 0.03) if v8 else Vector3(-bore / 2 - 0.065, 0.13, length * 0.16)
			var lean := Basis(Vector3.BACK, 0.0 if v8 else 0.38)
			var xf := Transform3D(lean, base)
			_g(n, Geo.cyl(0.014, 0.11), alu, xf)
			_g(n, Geo.lathe([Vector2(0.014, 0.04), Vector2(0.036, 0.055), Vector2(0.037, 0.085)]), alu, xf)
			var cap := Geo.mat("plastic") if pid == "di_elec" else Geo.mat("black")
			_g(n, Geo.lathe([Vector2(0.037, 0.085), Vector2(0.036, 0.11), Vector2(0.03, 0.122), Vector2(0.0001, 0.124)]), cap, xf)
			for i in build.cylinders():
				var a := TAU * i / build.cylinders()
				var st := xf * Vector3(cos(a) * 0.024, 0.128, sin(a) * 0.024)
				_g(n, Geo.cyl(0.006, 0.02), cap, Transform3D(lean, st))
				var bk := i / per
				var plug := bank_xf(bk, out_side(bk) * (hw / 2 + 0.036), deck + 0.08, cz(i) - sp * 0.2).origin
				var mid := bank_xf(bk, out_side(bk) * 0.012, deck + 0.172 + (i % per) * 0.004, lerpf(st.z, plug.z, 0.75)).origin
				_g(n, Geo.tube([st, st + lean * Vector3(cos(a) * 0.012, 0.05, sin(a) * 0.012), mid, plug + bank_basis(bk) * Vector3(out_side(bk) * 0.015, 0.03, 0), plug], 0.0036, 8, 7), Geo.mat("rubber", Color("a32c20") if pid == "di_elec" else Color("1c1c1e")))
		"water_pump":
			var y := 0.125 if not v8 else 0.17
			var z := length / 2 + 0.034
			_g(n, Geo.rbox(0.12, 0.09, 0.03, 0.035), alu, Geo.at(0.0, y, z + 0.012))
			_g(n, Geo.tube([Vector3(0.03, y, z + 0.015), Vector3(0.085, y - 0.02, z + 0.02), Vector3(0.12, y - 0.05, z + 0.03)], 0.018), alu)
			_g(n, _pulley(0.06), Geo.mat("black"), Geo.at(0, y, z + 0.052, Vector3(90, 0, 0)))
			_g(n, Geo.cyl(0.02, 0.04), steel, Geo.at(0, y, z + 0.035, Vector3(90, 0, 0)))
		"damper":
			var y := 0.125 if not v8 else 0.17
			var z := length / 2 + 0.086
			var h := Node3D.new()
			n.add_child(h)
			_g(h, _pulley(0.075), Geo.mat("iron"), Geo.at(0, 0, z, Vector3(90, 0, 0)))
			_g(h, Geo.cyl(0.05, 0.03), Geo.mat("black"), Geo.at(0, 0, z - 0.02, Vector3(90, 0, 0)))
			_g(h, Geo.cyl(0.014, 0.012, -1.0, 6), steel, Geo.at(0, 0, z + 0.016, Vector3(90, 0, 0)))
			var pts := []
			for k in 9: pts.append(Vector3(cos(PI * k / 8.0) * 0.0585, y + sin(PI * k / 8.0) * 0.0585, z))
			for k in 9: pts.append(Vector3(-cos(PI * k / 8.0) * 0.0735, -sin(PI * k / 8.0) * 0.0735, z))
			pts.append(pts[0])
			_g(n, Geo.tube(pts, 0.0055, 6, 3), Geo.mat("rubber"))
		"flywheel":
			n.set_meta("spin", 1.0)
			var m := steel if pid == "fw_light" else Geo.mat("iron")
			var z := -length / 2 - 0.034
			_g(n, Geo.lathe([Vector2(0.0001, -0.012), Vector2(0.142, -0.012), Vector2(0.142, 0.012), Vector2(0.05, 0.012), Vector2(0.048, 0.004), Vector2(0.0001, 0.004)], 48), m, Geo.at(0, 0, z, Vector3(-90, 0, 0)))
			_g(n, _gear(0.145, 110, 0.011), steel, Geo.at(0, 0, z + 0.003))
			for k in 6: _g(n, Geo.cyl(0.008, 0.008, -1.0, 6), steel, Geo.at(cos(TAU * k / 6) * 0.03, sin(TAU * k / 6) * 0.03, z - 0.008, Vector3(90, 0, 0)))
		"clutch":
			n.set_meta("spin", 1.0)
			var z := -length / 2 - 0.046
			_g(n, Geo.cyl(0.112, 0.008, -1.0, 48), Geo.mat("copper" if pid != "cl_std" else "gasket"), Geo.at(0, 0, z - 0.004, Vector3(90, 0, 0)))
			_g(n, Geo.lathe([Vector2(0.125, 0), Vector2(0.125, 0.012), Vector2(0.108, 0.034), Vector2(0.07, 0.038), Vector2(0.07, 0.03)], 48), Geo.mat("alu") if pid == "cl_race" else Geo.mat("iron"), Geo.at(0, 0, z - 0.006, Vector3(-90, 0, 0)))
			for k in 18:
				var a := TAU * k / 18
				_g(n, Geo.box(0.011, 0.05, 0.003, 0.001), steel, Transform3D(Basis(Vector3.BACK, a), Vector3(-sin(a), cos(a), 0) * 0.05 + Vector3(0, 0, z - 0.038)))
		"oil_filter":
			var pw := 0.12 if not v8 else 0.137
			var col := Color("d9772b") if pid != "oil_synth" else Color("2f6fb0")
			_g(n, Geo.lathe([Vector2(0.034, 0), Vector2(0.038, 0.006), Vector2(0.038, 0.085), Vector2(0.03, 0.095), Vector2(0.0001, 0.096)]), Geo.mat("black", col), Geo.at(-pw, 0.02, -length * 0.22, Vector3(0, 0, 100)))
	return n

func carb_pos() -> Vector3:
	return Vector3(0, deck * 0.707 + 0.155, 0) if v8 else Vector3(-bore / 2 - 0.135, deck + 0.105, 0)

func _make_intake(n: Node3D, pid: String) -> void:
	var m := Geo.mat("alu") if pid == "in_single" else Geo.mat("alu", Color("9a9d9f"))
	var c := carb_pos()
	_g(n, Geo.rbox(0.09, 0.05, 0.17 if v8 or pid == "in_single" else 0.1, 0.012), m, Transform3D(Basis.IDENTITY, c - Vector3(0, 0.025, 0)))
	var hw := bore + 0.066
	for i in build.cylinders():
		var b := i / per
		var o := out_side(b)
		var port := bank_xf(b, -o * hw / 2, deck + 0.0445, cz(i) - sp * 0.18).origin
		var out := bank_basis(b) * Vector3(-o * 0.035, 0.006, 0)
		var pl := Vector3(clampf(port.x - c.x, -0.03, 0.03), -0.03, clampf(port.z * 0.45, -0.07, 0.07))
		_g(n, Geo.tube([port, port + out, c + pl], 0.0185 if pid != "in_single" else 0.0215, 14, 8), m)
		_g(n, Geo.box(0.008, 0.05, 0.05), m, bank_xf(b, -o * (hw / 2 + 0.004), deck + 0.0445, cz(i) - sp * 0.18))
	if v8: _g(n, Geo.box(0.15, 0.012, length - 0.04), m, Geo.at(0, deck * 0.707 + 0.03, 0))

func _make_header(n: Node3D, pid: String, b: int) -> void:
	var o := out_side(b)
	var hw := bore + 0.066
	var tubular := pid == "ex_tubular"
	var m := Geo.mat("steel", Color("a89f94")) if tubular else Geo.mat("rust")
	var end := bank_xf(b, o * (hw / 2 + 0.11), 0, 0).origin
	end = Vector3(o * (absf(end.x) if not v8 else 0.245), -0.03 if tubular else 0.10, -length / 2 + 0.02)
	for i in per:
		var p := bank_xf(b, o * hw / 2, deck + 0.0385, cz(i) + sp * 0.2).origin
		var out := bank_basis(b) * Vector3(o, 0, 0)
		_g(n, Geo.box(0.008, 0.044, 0.05), m, bank_xf(b, o * (hw / 2 + 0.004), deck + 0.0385, cz(i) + sp * 0.2))
		if tubular:
			var spread := Vector3((i % 2 - 0.5) * 0.034, (i / 2 - (per / 2 - 1) / 2.0) * 0.034, 0.05)
			_g(n, Geo.tube([p, p + out * 0.05, p + out * 0.075 + Vector3(0, -0.05, -0.02), end + spread + Vector3(0, 0.03, 0.05), end + spread * Vector3(0.6, 0.6, 0)], 0.0165, 14, 8), m)
		else:
			_g(n, Geo.tube([p, p + out * 0.035, p + out * 0.055 + Vector3(0, -0.02, -0.02)], 0.02, 12, 5), m)
	if tubular:
		_g(n, Geo.tube([end + Vector3(0, 0, 0.01), end + Vector3(0, -0.01, -0.06), end + Vector3(0, -0.02, -0.14)], 0.042, 18, 6, 0.03), m)
	else:
		var a := bank_xf(b, o * (hw / 2 + 0.052), deck + 0.022, length / 2 - 0.03).origin
		var z := bank_xf(b, o * (hw / 2 + 0.052), deck + 0.012, -length / 2 + 0.05).origin
		_g(n, Geo.tube([a, (a + z) / 2, z, end + Vector3(0, 0.02, 0), end + Vector3(0, -0.06, -0.03)], 0.027, 14, 7), m)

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

func _gear(r: float, teeth: int, w: float) -> ArrayMesh:
	var p := PackedVector2Array()
	for i in teeth:
		for q in [[0.0, 0.0], [0.25, 0.0], [0.4, 0.005], [0.75, 0.005]]:
			p.append(Vector2.from_angle(TAU * (i + q[0]) / teeth) * (r - 0.003 + q[1] * minf(1.0, r / 0.03)))
	return Geo.extrude(p, w)

func _pulley(r: float) -> ArrayMesh:
	return Geo.lathe([Vector2(0.0001, -0.004), Vector2(r * 0.7, -0.004), Vector2(r * 0.75, -0.013), Vector2(r, -0.013), Vector2(r, -0.009), Vector2(r - 0.01, 0), Vector2(r, 0.009), Vector2(r, 0.013), Vector2(r * 0.75, 0.013), Vector2(r * 0.7, 0.004), Vector2(0.0001, 0.004)], 40)
