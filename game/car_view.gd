class_name CarView
extends Node3D
## Auto armado con los modelos de assets/autos (salen de tools/autos). Frente
## = +Z, piso en y = 0. Cada chapa y cada pieza muestra su estado.

const DIR := "res://assets/autos/%s.glb"
const RIM := 0.66
const KEEP := 20 # modelos que quedan en memoria aunque no se vean

static var _scenes := {}
static var _pieces := {}

var car_id := ""
var parts := {}
var state: CarBuild
var c := {}
var body := {}
var L: float
var W: float
var R: float  # rueda trasera
var Rf: float # rueda delantera
var front_z: float
var rear_z: float
var wheels: Array[Node3D] = []
var hood_pivot: Node3D
var engine_view: EngineView
var smoke: Array[GPUParticles3D] = []
var brake_mat: StandardMaterial3D
var head_mat: StandardMaterial3D
var hull: Node3D
var pickable := false
var panels := {}   # chapa -> MeshInstance3D
var slots := {}    # pieza -> Node3D
var bolts := {}    # pieza -> [Node3D]
var _wheel_at: Array[Node3D] = []
var _glow := {}
var ghosts := [] # piezas sueltas que faltan y se ven como silueta
var _nuts := []
var _eng := AABB(Vector3(-0.2, -0.12, -0.3), Vector3(0.4, 0.57, 0.6)) # lugar que ocupa el motor

## cond: estado de la chapa 0..1, o un CarBuild con todo el detalle.
func setup(id: String, p_parts: Dictionary, color := Color(0, 0, 0, 0), cond: Variant = 1.0) -> void:
	car_id = id
	parts = p_parts
	c = Catalog.car(id)
	body = c["body"]
	L = body["length"]
	W = body["width"] / 2.0
	R = c["wheel_r"]
	Rf = c.get("wheel_f", R)
	front_z = L / 2 - body["front_axle"]
	rear_z = front_z - c["wheelbase"]
	if cond is CarBuild: state = cond
	else: state = CarBuild.generate(id, hash(id) + int(float(cond) * 997.0), float(cond), clampf(0.7 - float(cond) * 0.7, 0.0, 0.7), "#" + (color if color.a > 0.0 else Color(c["color"])).to_html(false), parts.get("rims", "ri_chapa"), parts.get("tires", "ti_street"))
	if not cond is CarBuild: state.design = CarBuild.clean_design(parts.get("design"))
	if hull == null:
		hull = Node3D.new()
		add_child(hull)
		head_mat = CarMat.light(Color("e9e6de"), Color("ffe9bd"), 0.25)
		brake_mat = CarMat.light(Color("7d0a08"), Color("ff2010"), 0.5)
		_shell()
		for i in 4:
			var n := Node3D.new()
			add_child(n)
			_wheel_at.append(n)
			var sp := Node3D.new()
			n.add_child(sp)
			wheels.append(sp)
			if i >= 2: _smoke(n)
	for p in panels: refresh_panel(p)
	refresh_slots()

static func scene(n: String) -> PackedScene:
	var s: PackedScene = _scenes.get(n)
	if s == null: s = load(DIR % n)
	_scenes.erase(n) # al final de la lista: el último usado
	_scenes[n] = s
	if _scenes.size() > KEEP: _scenes.erase(_scenes.keys()[0])
	return s

## Malla suelta de piezas.glb.
static func piece(n: String) -> Mesh:
	if _pieces.is_empty():
		var s := scene("piezas").instantiate()
		for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false): _pieces[String(mi.name)] = mi.mesh
		s.free()
	return _pieces[n]

static func put(n: String, xf: Transform3D, bad := 0.0, swap := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = piece(n)
	mi.transform = xf
	for s in mi.mesh.get_surface_count():
		var m: String = mi.mesh.surface_get_material(s).resource_name
		mi.set_surface_override_material(s, CarMat.worn(swap.get(m, m), bad))
	return mi

func _shell() -> void:
	var s := scene(car_id).instantiate()
	hood_pivot = Node3D.new()
	var lid := "trunk" if mid() else "hood" # la tapa del motor
	hood_pivot.position = Vector3(0, body["belt"] + 0.02, L / 2 - body["hood"] * L + 0.04) if not mid() else Vector3(0, body["belt"] + 0.01, L / 2 - body["deck"] * L)
	hull.add_child(hood_pivot)
	for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		mi.get_parent().remove_child(mi)
		mi.owner = null
		var n := String(mi.name)
		panels[n] = mi
		if n == lid:
			hood_pivot.add_child(mi)
			mi.position = -hood_pivot.position
		else: hull.add_child(mi)
		if n in ["interior", "under", "frame"]: mi.visibility_range_end = 60.0 if n != "frame" else 0.0
		if n in ["interior", "under"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if n == "interior" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if n == "muffler": mi.visible = false
		if n == "under": _read_under(mi)
		if pickable and CarBuild.PANEL_LABEL.has(n): _body(mi, "panel", n, 2)
	s.free()

func _body(mi: MeshInstance3D, key: String, val: String, layer: int) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	b.set_meta(key, val)
	var sh := CollisionShape3D.new()
	sh.shape = mi.mesh.create_trimesh_shape()
	b.add_child(sh)
	mi.add_child(b)

func _wide(id: String, radius: float) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.set_meta("slot", id)
	var sh := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = radius
	sh.shape = sp
	b.add_child(sh)
	slots[id].add_child(b)

## De los bajos salen el lugar de la batería y el radiador, el depósito, el tanque y el escape, que son una sola malla.
var _under := {} # material -> AABB
func _read_under(mi: MeshInstance3D) -> void:
	var by := {} # nombre -> caras
	for s in mi.mesh.get_surface_count():
		var n: String = mi.mesh.surface_get_material(s).resource_name
		if not n in (["battery", "tank", "alu", "trim", "exhaust"] if pickable else ["battery"]): continue
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if n == "battery":
			var b := AABB(v[0], Vector3.ZERO)
			for q in v: b = b.expand(q)
			_under[n] = b
			continue
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var q := v[ix[i]]
			var t := "Caño de escape" if n == "exhaust" else "Tanque de nafta" if q.z < 0.0 else "Depósito de refrigerante" if n == "tank" or q.z < L / 2 - 0.35 else "Radiador"
			if not by.has(t): by[t] = PackedVector3Array()
			for k in 3: by[t].append(v[ix[i + k]])
	for t in by:
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(by[t])
		mi.add_child(EngineView.name_body(t, sh))

func refresh_panel(p: String) -> void:
	var mi: MeshInstance3D = panels[p]
	var d: Dictionary = state.panels.get(p, {})
	var low := 1.0 - state.body()
	var bad: float = d.get("rust", low * 0.8)
	var sd := float(hash(car_id + p) % 100) * 0.1
	var pm: ShaderMaterial
	for s in mi.mesh.get_surface_count():
		var n: String = mi.mesh.surface_get_material(s).resource_name
		var m: Material
		match n if p != "under" or not n in ["battery", "chrome"] else "off":
			"off": m = Battery.hidden()
			"paint", "paintin":
				if pm == null or n == "paintin":
					pm = CarMat.paint(Color(d.get("color", state.color)), {"rust": bad if d.has("rust") else low * 0.5, "dent": d.get("dent", 0.0), "fade": d.get("fade", low * 0.8), "stage": int(d.get("stage", 0)), "dirt": state.dirt * 0.8, "seed": sd}, state.look() if n == "paint" else {}, Vector4(L, body["height"], body["belt"], (front_z + rear_z) / 2.0))
				m = pm
			"glass": m = CarMat.glass(clampf(state.dirt * 0.9, 0.0, 1.0), clampf(d.get("wear", 0.0) * 1.3 - 0.35, 0.0, 1.0))
			"plate": m = CarMat.plate(mi.mesh, s, hash(car_id))
			"headlight", "drl": m = head_mat
			"tail": m = brake_mat
			"lens", "lensrib": m = CarMat.fixed(n) if d.get("wear", 0.0) < 0.35 else CarMat.clear(Color(0.72, 0.64, 0.45, 0.25 + d["wear"] * 0.6), 0.6)
			_: m = CarMat.fixed(n) if CarMat.fixed(n) != null else CarMat.worn(n, clampf(maxf(bad, state.dirt * 0.5 if n in ["trim", "carpet", "seat", "seatside", "dash", "under", "chassis"] else 0.0), 0.0, 1.0))
		mi.set_surface_override_material(s, m)

## --- Ruedas, frenos y suspensión ---

func _r(i: int) -> float: return R if i >= 2 else Rf

func _track(i: int) -> float: ## ancho de cubierta de esa rueda
	return float(c.get("wide_r" if i >= 2 else "wide_f", 0.0)) + Catalog.part(state.parts["wheel_" + CarBuild.CORNERS[i]]["id"])["width"] if state.parts.has("wheel_" + CarBuild.CORNERS[i]) else 0.185

func refresh_slots() -> void:
	for s in slots.values() + _nuts: s.queue_free()
	_nuts = []
	slots = {}
	bolts = {}
	var drop := 0.0
	for i in 4:
		var q: String = CarBuild.CORNERS[i]
		var s := 1.0 if i % 2 == 0 else -1.0
		var tw := _track(i) if i >= 2 else minf(_track(i), 0.205 + float(c.get("wide_f", 0.0)))
		var side := Transform3D(Basis.from_scale(Vector3.ONE) if s > 0 else Basis(Vector3.UP, PI), Vector3.ZERO)
		_wheel_at[i].position = Vector3(s * (W - 0.03 + float(c.get("out", 0.0)) - tw / 2), _r(i), rear_z if i >= 2 else front_z)
		var sp := wheels[i]
		drop += float(state.part("spring_" + q).get("low", 0.0)) / 4
		_corner(q, _wheel_at[i], sp, side, tw, i >= 2)
	hull.position.y = -drop
	set_meta("drop", drop)
	if not slots.has("puente"):
		var ax := put("puente", Transform3D(Basis.from_scale(Vector3(2.0 * (W - 0.20), 1, 1)), Vector3(0, R, rear_z)), 0.25)
		add_child(ax)
		slots["puente"] = ax
	# En el taller, lo que falta se dibuja como silueta amarilla en su lugar, igual que en el motor.
	ghosts = CarBuild.LOOSE.filter(func(s): return not state.parts.has(s)) if pickable else []
	for id in ghosts: state.parts[id] = CarBuild.item(CarBuild.DEFAULTS[id])
	_loose()
	for id in ghosts:
		state.parts.erase(id)
		if slots.has(id): _as_ghost(slots[id])
	if pickable:
		for id: String in slots: for mi: MeshInstance3D in ([slots[id]] if slots[id] is MeshInstance3D else slots[id].find_children("*", "MeshInstance3D", true, false)):
			if id.begins_with("puente"): mi.add_child(EngineView.name_body("Puente trasero" if id == "puente" else "Punta de eje", mi.mesh.create_trimesh_shape())) # no se sacan
			else: _body(mi, "slot", id, 1)
		_wide("drain", 0.035) # es muy chico para acertarle con el mouse
		for id in slots: if CarBuild.BOLTS.has(CarBuild.type_of(id)) and not id in ghosts: _bolts(id)

func _as_ghost(n: Node3D) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.76, 0.2, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.9, 0.62, 0.1)
	m.emission_energy_multiplier = 0.8
	for mi: MeshInstance3D in ([n] if n is MeshInstance3D else n.find_children("*", "MeshInstance3D", true, false)):
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _add(id: String, parent: Node3D, list: Array) -> void:
	var n := Node3D.new()
	for m in list: n.add_child(m)
	parent.add_child(n)
	slots[id] = n

func _corner(q: String, at: Node3D, spin: Node3D, side: Transform3D, tw: float, rear: bool) -> void:
	var r := R if rear else Rf
	var k := r * 0.49 / 0.14 # el cáliper está dibujado para un disco de 28 cm
	var rd := r * 0.49
	var dx := 0.10 * tw - 0.052
	var drum := rear and state.drums()
	var got := func(t: String) -> bool: return state.parts.has("%s_%s" % [t, q])
	var bad := func(t: String) -> float: return state.wear("%s_%s" % [t, q])
	var lv := func(t: String) -> String: return state.parts["%s_%s" % [t, q]]["id"]
	at.add_child(_deco(q, put("punta", side * Transform3D(Basis.IDENTITY, Vector3(dx - 0.05, 0, 0)), 0.3)))
	if got.call("arm"): _add("arm_" + q, at, [put("parrilla", side * Transform3D(Basis.IDENTITY, Vector3(dx - 0.07, -0.125, 0)), bad.call("arm"), {"chassis": "springred"} if lv.call("arm") == "ar_sport" else {})])
	var sx := dx - 0.155
	if got.call("shock"):
		var sport: bool = lv.call("shock") != "sh_std"
		_add("shock_" + q, at, [put("amortiguador_sport" if sport else "amortiguador", side * Transform3D(Basis.from_euler(Vector3(0, 0, 0.10)), Vector3(sx, -0.105, 0)), bad.call("shock"))])
	if got.call("spring"):
		var low: bool = lv.call("spring") == "es_low"
		_add("spring_" + q, at, [put("espiral_corto" if low else "espiral", side * Transform3D(Basis.from_euler(Vector3(0, 0, 0.10)), Vector3(sx - 0.008, -0.02 if low else 0.0, 0)), bad.call("spring"))])
	if got.call("disc"):
		if drum: _add("disc_" + q, spin, [put("campana", side * Transform3D(Basis.from_scale(Vector3(0.14, rd * 0.86, rd * 0.86)), Vector3(dx - 0.01, 0, 0)), bad.call("disc"))])
		else: _add("disc_" + q, spin, [put("disco", side * Transform3D(Basis.from_scale(Vector3(0.147, rd, rd)), Vector3(dx, 0, 0)), bad.call("disc") * 0.8)])
	if got.call("pads"):
		if drum: _add("pads_" + q, at, [put("cintas", side * Transform3D(Basis.from_scale(Vector3(0.14, rd * 0.84, rd * 0.84)), Vector3(dx - 0.012, 0, 0)), bad.call("pads"))])
		else: _add("pads_" + q, at, [put("pastillas", side * Transform3D(Basis(Vector3.RIGHT, -PI / 2 if not rear else PI / 2).scaled(Vector3(1, k, k)), Vector3(dx, 0, 0)), bad.call("pads"))])
	if got.call("caliper"):
		if drum: _add("caliper_" + q, at, [put("pinza", side * Transform3D(Basis.from_scale(Vector3(0.45, 0.45, 0.45)), Vector3(dx - 0.015, rd * 0.62 - 0.053, 0)), bad.call("caliper"))])
		else: _add("caliper_" + q, at, [put("pinza", side * Transform3D(Basis(Vector3.RIGHT, -PI / 2 if not rear else PI / 2).scaled(Vector3(1, k, k)), Vector3(dx, 0, 0)), bad.call("caliper"), {"caliper": "caliper_red"} if lv.call("caliper") == "bc_sport" else {})])
	if got.call("wheel"):
		var it: Dictionary = state.parts["wheel_" + q]
		_add("wheel_" + q, spin, wheel(it, side, tw, r, car_id))

func _deco(q: String, m: MeshInstance3D) -> Node3D:
	slots["puente_" + q] = m
	return m

## La llanta de fábrica es distinta en cada modelo: id dice cuál.
static func wheel(it: Dictionary, xf: Transform3D, tw: float, r: float, id := "") -> Array:
	var kind: String = {"ti_semi": "semi", "ti_slick": "slick"}.get(it["id"], "calle")
	var st: String = Catalog.part(it.get("rim", "ri_chapa"))["style"]
	var own: Dictionary = Catalog.car(id) if id != "" else {}
	var ts := {}
	var rs := {}
	if own.get("tire", "") != "" and kind == "calle":
		if own["tire"] == "banda": kind = "banda"
		else: ts = {"tirelogo": own["tire"]}
	if st == "fabrica":
		st = own.get("rim", "chapa")
		if own.has("rim_col"): for m in ["rimalu", "rimsteel", "rimdark"]: rs[m] = own["rim_col"]
	var b := xf * Transform3D(Basis.from_scale(Vector3(tw, r, r)), Vector3.ZERO)
	return [put("cubierta_" + kind, b, it["wear"] * 0.8, ts), put("llanta_" + st, b, clampf(it["wear"] * 1.2 - 0.2, 0.0, 1.0), rs)]

## Altura de los ojos en la cámara del conductor: por encima de lo que asome del capot.
func eye_y() -> float: return clampf(panels["hood"].mesh.get_aabb().end.y + 0.05, 1.12, maxf(1.12, body["height"] - 0.08)) if panels.has("hood") else 1.12

func mid() -> bool: return c.get("mid", false) # motor central, detrás de los asientos
func engine_z() -> float: return rear_z + 0.06 if mid() else L / 2 - body["hood"] * L + 0.12

func _loose() -> void:
	var zf: float = L / 2 - body["hood"] * L - 0.03
	if state.parts.has("muffler"):
		var m: MeshInstance3D = _extra("muffler", "exhaust" if state.parts["muffler"]["id"] == "mf_std" else "chrome", state.wear("muffler"))
		hull.add_child(m)
		slots["muffler"] = m
	var ez := engine_z()
	var len_ := engine_view.length if engine_view else 0.6
	if state.parts.has("air_filter"):
		var sport: bool = state.parts["air_filter"]["id"] == "af_sport"
		var top := minf(ey() + _eng.end.y, hood_y(ez + len_ * 0.5) - 0.075)
		var n := [Geo.inst(Geo.lathe([Vector2(0.03, -0.028), Vector2(0.135, -0.028), Vector2(0.135, 0.024), Vector2(0.03, 0.03)], 40), CarMat.worn("rubber" if not sport else "springred", state.wear("air_filter")))]
		for y in [-0.032, 0.03]: n.append(Geo.inst(Geo.lathe([Vector2(0.0001, y + 0.008), Vector2(0.142, y + 0.006), Vector2(0.147, y), Vector2(0.142, y - 0.006), Vector2(0.0001, y - 0.006)], 40), CarMat.worn("chrome" if sport else "trimgloss", state.wear("air_filter") * 0.5)))
		_add("air_filter", hull, n)
		slots["air_filter"].position = Vector3(0, top, ez + len_ * 0.5)
		if engine_view and engine_view.nodes.has("turbo"): # filtro cónico en la boca del turbo
			slots["air_filter"].transform = Transform3D(Basis(Vector3.RIGHT, PI / 2).scaled(Vector3(0.52, 0.52, 1.0)), engine_view.position + Vector3(0.265, -0.016, -engine_view.length / 2 + 0.17))
	if state.parts.has("fuel_filter"):
		_add("fuel_filter", hull, [Geo.inst(Geo.cyl(0.024, 0.075), CarMat.worn("alu", state.wear("fuel_filter"))), Geo.inst(Geo.cyl(0.006, 0.14), CarMat.worn("steel"))])
		slots["fuel_filter"].transform = Geo.at(W - 0.58, 0.56, zf + 0.42 if not mid() else rear_z - R - 0.18, Vector3(90, 0, 0))
	var tray := Battery.tray()
	tray.position = battery_at()
	hull.add_child(tray)
	_nuts.append(tray)
	if state.parts.has("battery"):
		_add("battery", hull, [Battery.make(state.wear("battery"))])
		slots["battery"].position = battery_at()
	if state.parts.has("belt"):
		var z := ez + len_ + 0.012
		var pts := []
		for i in 25:
			var a := TAU * i / 24.0
			pts.append(Vector3(cos(a) * 0.075, ey() + sin(a) * 0.12 + 0.15, z))
		_add("belt", hull, [Geo.inst(Geo.tube(pts, 0.006, 6, 2), CarMat.worn("rubber", state.wear("belt")))])
	if pickable: # tapón del cárter
		_add("drain", hull, [Geo.inst(Geo.cyl(0.013, 0.016, -1.0, 6), CarMat.worn("steel")), Geo.inst(Geo.cyl(0.018, 0.005), CarMat.worn("alu"), Geo.at(0, 0.01, 0))])
		slots["drain"].position = Vector3(0.0, ey() - -_eng.position.y, ez + len_ * 0.35)
		if state.oil["plug"] < 0.0: # afuera: queda la marca amarilla de dónde va
			_as_ghost(slots["drain"])

## Contra el torpedo, como la dibuja el modelo, si el motor deja lugar al costado. Si no, adelante del motor.
## Con motor central va atrás, al lado de la caja.
func battery_at() -> Vector3:
	if mid(): return Vector3(-(W - 0.60), 0.575, rear_z - R - 0.20)
	var at := _beside()
	if _room: return at
	var ahead := engine_z() + (engine_view.length if engine_view else 0.6) + 0.18
	var most := L / 2 - 0.345 # el radiador
	if ahead > most + 0.09: return at # en los muy chicos no entra
	at.z = minf(ahead, most)
	at.y = minf(at.y, hood_y(at.z + 0.11) - 0.19)
	return at

var _room := true # entra al costado del motor
func _beside() -> Vector3:
	var at: Vector3 = _under["battery"].get_center() if _under.has("battery") else Vector3(0, 0.60, L / 2 - body["hood"] * L + 0.19)
	at.x = -(W - 0.58) # pegada al guardabarros
	return at

func _check_room() -> void:
	var box := AABB(_beside() - Vector3(0.085, 0.09, 0.125), Vector3(0.20, 0.205, 0.25))
	_room = true
	for mi: MeshInstance3D in engine_view.find_children("*", "MeshInstance3D", true, false):
		var xf := hull.global_transform.affine_inverse() * mi.global_transform if is_inside_tree() else engine_view.transform * mi.transform
		if not (xf * mi.get_aabb()).intersects(box): continue
		for q in mi.mesh.get_faces():
			if box.has_point(xf * q):
				_room = false
				return

func hood_y(z: float) -> float: return lerpf(body["belt"] + 0.01, body["tail"], clampf((L / 2 - body["deck"] * L - z) / 1.2, 0.0, 1.0)) if mid() else lerpf(body["belt"] + 0.02, body["nose"], clampf((z - (L / 2 - body["hood"] * L)) / (body["hood"] * L), 0.0, 1.0))

func _extra(n: String, mat: String, bad: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = panels[n].mesh
	for s in m.mesh.get_surface_count(): m.set_surface_override_material(s, CarMat.worn(mat, bad))
	return m

func center_of(id: String) -> Vector3: ## centro de la pieza o chapa, en coordenadas del auto
	var n: Node3D = slots.get(id, panels.get(id))
	if n == null:
		var cr := CarBuild.corner_of(id)
		return _wheel_at[CarBuild.CORNERS.find(cr)].position if cr != "" else Vector3(0, 0.5, L / 4)
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in ([n] if n is MeshInstance3D else n.find_children("*", "MeshInstance3D", true, false)):
		var b: AABB = (global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box.get_center()

## Tornillos que se pueden tocar. Se ven del color de su estado.
func _bolts(id: String) -> void:
	var t := CarBuild.type_of(id)
	var q := CarBuild.corner_of(id)
	var i := CarBuild.CORNERS.find(q)
	var s := 1.0 if i % 2 == 0 else -1.0
	var tw := _track(i) if i >= 2 else minf(_track(maxi(i, 0)), 0.205 + float(c.get("wide_f", 0.0)))
	var R := _r(maxi(i, 0))
	var pos := []
	match t:
		"wheel": for k in 5:
			var a := TAU * (k + 0.5) / 5.0
			pos.append(Vector3(s * (0.27 * tw), cos(a) * 0.155 * R, s * sin(a) * 0.155 * R))
		"caliper": for z in [-0.045, 0.045]: pos.append(Vector3(s * (-0.03), z, (1.0 if i < 2 else -1.0) * R * 0.40) if not (i >= 2 and state.drums()) else Vector3(s * -0.06, R * 0.3, z * 0.6))
		"shock": for k in 3: pos.append(Vector3(s * (-0.17 + cos(TAU * k / 3) * 0.028), 0.305, sin(TAU * k / 3) * 0.028))
		"arm": for z in [-0.13, 0.13]: pos.append(Vector3(s * -0.37, -0.125, z * 1.28))
		"muffler": for z in [-0.27, 0.27]: pos.append(center_of(id) + Vector3(0.05, 0, z))
		"battery": for z in [-Battery.POST_Z, Battery.POST_Z]: pos.append(slots[id].position + Vector3(Battery.POST_X, 0.108, z))
	var list := []
	for k in pos.size():
		var n := MeshInstance3D.new()
		n.mesh = Geo.cyl(0.0115 if t != "battery" else 0.008, 0.016, -1.0, 6)
		(wheels[i] if t == "wheel" else _wheel_at[i] if q != "" else hull).add_child(n)
		n.position = pos[k]
		if t in ["wheel", "arm", "muffler", "caliper"]: n.rotation = Vector3(0, 0, PI / 2) if t != "arm" else Vector3(PI / 2, 0, 0)
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		b.set_meta("slot", id)
		b.set_meta("bolt", k)
		var sh := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.022
		sh.shape = sp
		b.add_child(sh)
		n.add_child(b)
		_nuts.append(n)
		list.append(n)
	bolts[id] = list
	refresh_bolts(id)

func refresh_bolts(id: String, next := -1) -> void:
	if not bolts.has(id): return
	for k in bolts[id].size():
		var v: float = state.parts[id]["bolts"][k]
		var ok: bool = absf(v - CarBuild.spec(id)[1]) <= CarBuild.spec(id)[1] * 0.15
		var m := StandardMaterial3D.new()
		m.metallic = 0.9
		m.roughness = 0.3
		m.albedo_color = Color("b4b7ba") if ok else Color("e0b63a") if v == 0.0 else Color("d9603c")
		if k == next or not ok:
			m.emission_enabled = true
			m.emission = Color("f2c230") if k == next else m.albedo_color
			m.emission_energy_multiplier = 1.6 if k == next else 0.35
		bolts[id][k].material_override = m

## Resalta la pieza o chapa elegida.
func highlight(id: String) -> void:
	for mi in _glow: if is_instance_valid(mi): mi.material_overlay = null
	_glow = {}
	var n: Node3D = slots.get(id, panels.get(id))
	if n == null: return
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/shaders/resalte.gdshader")
	for mi: MeshInstance3D in ([n] if n is MeshInstance3D else n.find_children("*", "MeshInstance3D", true, false)):
		mi.material_overlay = m
		_glow[mi] = true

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

## Altura del cigüeñal: en los autos chicos y bajos el motor va más hundido.
func ey() -> float: return Catalog.car(car_id).get("engine_y", 0.32)

func mount_engine(b: EngineBuild) -> void:
	if engine_view: engine_view.queue_free()
	engine_view = EngineView.new()
	engine_view.pickable = false
	hull.add_child(engine_view)
	engine_view.setup(b)
	var first := true
	for mi: MeshInstance3D in engine_view.find_children("*", "MeshInstance3D", true, false):
		var q := (engine_view.global_transform.affine_inverse() * mi.global_transform if is_inside_tree() else mi.transform) * mi.get_aabb()
		_eng = q if first else _eng.merge(q)
		first = false
	engine_view.position = Vector3(0, ey(), engine_z() + engine_view.length / 2)
	_check_room()
	if pickable: engine_view.name_parts()
	var bx := put("caja", Transform3D(Basis.IDENTITY, Vector3(0, 0, -engine_view.length / 2)), 0.2)
	engine_view.add_child(bx)
	if pickable: bx.add_child(EngineView.name_body("Caja de cambios", bx.mesh.create_trimesh_shape()))
	var z0 := engine_z() - 0.68
	if not mid():
		var shaft := Geo.inst(Geo.tube([Vector3(0, 0, z0) - engine_view.position + Vector3(0, ey(), 0), Vector3(0, R, rear_z + 0.18) - engine_view.position], 0.032), CarMat.worn("chassis", 0.2))
		engine_view.add_child(shaft)
		if pickable: shaft.add_child(EngineView.name_body("Cardán", shaft.mesh.create_trimesh_shape()))
	refresh_slots()

func open_hood(on: bool, animate := true) -> void:
	var a := (0.95 if mid() else -1.05) if on else 0.0
	if animate: create_tween().set_trans(Tween.TRANS_SINE).tween_property(hood_pivot, "rotation:x", a, 0.7)
	else: hood_pivot.rotation.x = a

## Acomoda el auto según el estado de la simulación.
func apply(sim: VehicleSim, lane_x: float, dt: float) -> void:
	position = Vector3(lane_x + sim.y, 0, sim.x)
	rotation.y = sim.yaw
	var g := clampf(sim.accel / 9.81, -1.2, 1.6)
	hull.rotation.x = lerpf(hull.rotation.x, -g * 0.035, 1.0 - exp(-dt * 7.0))
	hull.position.y = lerpf(hull.position.y, absf(g) * 0.012 - get_meta("drop", 0.0), 1.0 - exp(-dt * 7.0))
	for i in 4:
		wheels[i].rotation.x += (sim.wheel_w if i >= 2 else sim.v / Rf) * dt
	for p in smoke: p.emitting = sim.slip > 0.35 and sim.wheel_w * R > 4.0
	brake_mat.emission_energy_multiplier = 3.0 if sim.brake > 0.1 or sim.line_lock else 0.25

static func paint(col: Color) -> Material: return CarMat.paint(col)
