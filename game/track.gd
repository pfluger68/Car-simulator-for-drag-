class_name Track
## La pista: aeródromo rural al atardecer. Largada en z = 0.

const LANE := 2.3 # medio carril

## Centro del carril i de n.
static func lane_x(i: int, n: int) -> float: return (n - 1 - 2 * i) * LANE

## Con más de dos carriles, todo lo que rodea a la pista se corre "o" metros.
static func build(w: Node3D, lanes := 2) -> Dictionary:
	var o := (lanes - 2) * LANE
	var we := WorldEnvironment.new()
	var e := Studio.environment(Color("3f5f86"), Color("f0b27a"), Color("5a4a34"), 0.8)
	e.fog_enabled = true
	e.fog_light_color = Color("dba679")
	e.fog_density = 0.0011
	e.fog_sky_affect = 0.15
	e.ssao_enabled = false
	(e.sky.sky_material as ShaderMaterial).set_shader_parameter("cloud_lit", Color("ffc48e"))
	(e.sky.sky_material as ShaderMaterial).set_shader_parameter("cloud_dark", Color("7f6a7c"))
	(e.sky.sky_material as ShaderMaterial).set_shader_parameter("cover", 0.46)
	we.environment = e
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-13, 128, 0)
	sun.light_color = Color("ffcf9a")
	sun.light_energy = 1.7
	sun.light_specular = 0.4
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90
	w.add_child(sun)
	var put := func(m: Mesh, mat: Material, x: float, y: float, z: float, r := Vector3.ZERO) -> MeshInstance3D:
		var i := Geo.inst(m, mat, Geo.at(x, y, z, r))
		w.add_child(i)
		return i
	var flat := func(col: String, rough := 0.95) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(col)
		m.roughness = rough
		return m
	var grass := Geo.tex("pasto", 0.33, Color("c9b98c"))
	put.call(Geo.bx(900, 0.1, 1700), grass, 0, -0.12, 520)
	var road := Geo.tex("asfalto", 0.75, Color("d8d4cc"))
	put.call(Geo.bx(12 + o * 2, 0.1, 1000), road, 0, -0.05, 460)
	var rub: StandardMaterial3D = flat.call("1c1b1bb0", 0.55)
	rub.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in lanes:
		for t in [-0.72, 0.72]: put.call(Geo.bx(0.42, 0.004, 130), rub, lane_x(i, lanes) + t, 0.003, 55)
	var white: StandardMaterial3D = flat.call("e6e1d3")
	for x in [-5.2 - o, 5.2 + o]: put.call(Geo.bx(0.14, 0.006, 1000), white, x, 0.003, 460)
	var dash := MultiMesh.new()
	dash.transform_format = MultiMesh.TRANSFORM_3D
	dash.mesh = Geo.bx(0.14, 0.006, 3)
	dash.instance_count = 110 * (lanes - 1)
	for i in dash.instance_count: dash.set_instance_transform(i, Geo.at(lane_x(i / 110, lanes) - LANE, 0.003, i % 110 * 8.0))
	_multi(w, dash, white)
	for z in [2.0, DragRace.FINISH + 2.0]: put.call(Geo.bx(10.4 + o * 2, 0.007, 0.35), white, 0, 0.004, z)
	# Muros de hormigón
	var conc := Geo.tex("hormigon", 0.45, Color("d9d2c4"))
	var wall := MultiMesh.new()
	wall.transform_format = MultiMesh.TRANSFORM_3D
	wall.mesh = Geo.extrude(PackedVector2Array([Vector2(-0.3, 0), Vector2(0.3, 0), Vector2(0.14, 0.3), Vector2(0.09, 0.85), Vector2(-0.09, 0.85), Vector2(-0.14, 0.3)]), 3.94, 0.02)
	wall.instance_count = 420
	for i in 420: wall.set_instance_transform(i, Geo.at(-6.8 - o if i % 2 == 0 else 6.8 + o, 0, -20 + (i / 2) * 4.0))
	_multi(w, wall, conc)
	# Postes de luz
	var pole := MultiMesh.new()
	pole.transform_format = MultiMesh.TRANSFORM_3D
	pole.mesh = Geo.cyl(0.09, 8.0, 0.06, 10)
	pole.instance_count = 32
	var lamp := MultiMesh.new()
	lamp.transform_format = MultiMesh.TRANSFORM_3D
	lamp.mesh = Geo.box(1.3, 0.14, 0.35, 0.02)
	lamp.instance_count = 32
	for i in 32:
		var s := -1.0 if i % 2 == 0 else 1.0
		pole.set_instance_transform(i, Geo.at(s * (8.2 + o), 4, (i / 2) * 40.0))
		lamp.set_instance_transform(i, Geo.at(s * (7.7 + o), 8, (i / 2) * 40.0))
	_multi(w, pole, Geo.mat("alu"))
	var lit: StandardMaterial3D = flat.call("fff4d8")
	lit.emission_enabled = true
	lit.emission = Color("ffe2ac")
	lit.emission_energy_multiplier = 3.0
	_multi(w, lamp, lit)
	# Álamos en hilera y monte al fondo
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var tree := MultiMesh.new()
	tree.transform_format = MultiMesh.TRANSFORM_3D
	tree.use_colors = true
	tree.mesh = WorldView.crown(46, 0.62)
	tree.instance_count = 420
	for i in 420:
		var s := -1.0 if i % 2 == 0 else 1.0
		var tall := i < 260
		var h := rng.randf_range(6, 9) if tall else rng.randf_range(3, 5)
		var r := rng.randf_range(1.0, 1.5) if tall else rng.randf_range(3, 5.5)
		var x := s * (46 + rng.randf_range(-2, 2)) if tall else s * rng.randf_range(80, 260)
		var z := -80 + (i / 2) * 8.4 if tall else rng.randf_range(-100, 1150)
		tree.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(r, h, r)), Vector3(x, h * 0.92, z)))
		tree.set_instance_color(i, Color("4b5a2c").lerp(Color("8a7a34"), rng.randf()))
	_multi(w, tree, WorldView.leaf_mat())
	# Tribunas con público
	var steel := Geo.mat("alu", Color("8b8f91"))
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.use_custom_data = true
	crowd.mesh = Crowd.person(true)
	var spots := []
	for s in [-1.0, 1.0]:
		for g in 2:
			for r in 6:
				put.call(Geo.box(0.75, 0.1, 26, 0.01), steel, s * (12 + o + r * 0.8), 0.6 + r * 0.45, 24 + g * 30)
				put.call(Geo.box(0.06, 0.5 + r * 0.45, 26, 0.01), Geo.mat("black"), s * (12.35 + o + r * 0.8), 0.25 + r * 0.22, 24 + g * 30)
				for k in 42: if rng.randf() < 0.62: spots.append(Vector3(s * (12 + o + r * 0.8), 0.65 + r * 0.45, 24 + g * 30 - 12.6 + k * 0.61))
	crowd.instance_count = spots.size()
	var shirts := [Color("a83a2c"), Color("e4dcc8"), Color("2f5f8c"), Color("d8a13a"), Color("33383b"), Color("4c7a55")]
	for i in spots.size():
		var tall := rng.randf_range(0.9, 1.06)
		var face := Basis(Vector3.UP, -signf(spots[i].x) * PI / 2 + rng.randf_range(-0.5, 0.5))
		crowd.set_instance_transform(i, Transform3D(face.scaled(Vector3(tall, tall, tall)), spots[i] + Vector3(rng.randf_range(-0.1, 0.1), 0, 0)))
		crowd.set_instance_color(i, shirts[rng.randi() % shirts.size()].lerp(Color("8a8478"), rng.randf() * 0.5))
		crowd.set_instance_custom_data(i, Color(rng.randf() * TAU, rng.randf_range(0.0, 0.9), rng.randf(), rng.randf()))
	_multi(w, crowd, Crowd.clothes())
	# Hangar, silos y arco de llegada
	put.call(Geo.box(26, 8, 40, 0.1), Geo.mat("alu", Color("9a9489")), 62, 4, 120)
	for k in 3:
		put.call(Geo.cyl(4, 14), Geo.mat("alu", Color("b9b5ab")), -66 - k * 9, 7, 180)
		put.call(Geo.cyl(4.1, 2.6, 0.4), Geo.mat("alu", Color("a7a299")), -66 - k * 9, 15.3, 180)
	var red: StandardMaterial3D = flat.call("a3271f", 0.5)
	for s in [-1.0, 1.0]: put.call(Geo.box(0.5, 7, 0.5, 0.03), red, s * (7.6 + o), 3.5, DragRace.FINISH + 2)
	put.call(Geo.box(15.7 + o * 2, 1.3, 0.5, 0.03), red, 0, 7, DragRace.FINISH + 2)
	var txt := Label3D.new()
	txt.text = "LLEGADA"
	txt.font = UI.font("Bold")
	txt.font_size = 160
	txt.pixel_size = 0.0068
	txt.modulate = Color("f4efe0")
	txt.position = Vector3(0, 7, DragRace.FINISH + 1.72)
	txt.rotation.y = PI
	w.add_child(txt)
	for m in range(1, 4):
		for s in [-1.0, 1.0]:
			var l := Label3D.new()
			l.text = "%d m" % (m * 100)
			l.font = UI.font("Bold")
			l.font_size = 120
			l.pixel_size = 0.007
			l.position = Vector3(s * (7.6 + o), 1.7, m * 100.0)
			l.rotation.y = PI
			w.add_child(l)
	# Semáforo de largada, siempre entre dos carriles
	var tx := LANE if lanes % 2 == 1 else 0.0
	var bulbs := []
	put.call(Geo.box(0.34, 2.3, 0.2, 0.02), Geo.mat("black"), tx, 1.5, 9)
	put.call(Geo.cyl(0.05, 0.7), Geo.mat("steel"), tx, 0.3, 9)
	for k in 5:
		var m: StandardMaterial3D = flat.call(["ffb21a", "ffb21a", "ffb21a", "35e06a", "ff3b28"][k], 0.2)
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.0
		m.albedo_color = m.albedo_color.darkened(0.7)
		for s in [-1.0, 1.0]: put.call(Geo.cyl(0.07, 0.05, -1.0, 18), m, tx + s * 0.085, 2.4 - k * 0.38, 8.88, Vector3(90, 0, 0))
		bulbs.append(m)
	return {"bulbs": bulbs}

static func _multi(w: Node3D, mm: MultiMesh, mat: Material) -> void:
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = mat
	w.add_child(i)
