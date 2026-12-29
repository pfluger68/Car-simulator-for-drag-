class_name Track
## La pista: aeródromo rural al atardecer. Largada en z = 0.

const LANE := 2.3

static func build(w: Node3D) -> Dictionary:
	var we := WorldEnvironment.new()
	var e := Studio.environment(Color("3f5f86"), Color("f0b27a"), Color("5a4a34"), 0.8)
	e.fog_enabled = true
	e.fog_light_color = Color("dba679")
	e.fog_density = 0.0011
	e.fog_sky_affect = 0.15
	e.ssao_enabled = false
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
	var grass: StandardMaterial3D = flat.call("ffffff")
	grass.albedo_texture = _speckle(Color("5f5a33"), Color("8a7a48"), 0.02)
	grass.uv1_triplanar = true
	grass.uv1_scale = Vector3.ONE * 0.05
	put.call(Geo.bx(900, 0.1, 1700), grass, 0, -0.12, 520)
	var road: StandardMaterial3D = flat.call("ffffff", 0.8)
	road.albedo_texture = _speckle(Color("3b3a39"), Color("4b4947"), 0.25)
	road.uv1_triplanar = true
	road.uv1_scale = Vector3.ONE * 0.22
	put.call(Geo.bx(12, 0.1, 1000), road, 0, -0.05, 460)
	var rub: StandardMaterial3D = flat.call("1c1b1bb0", 0.55)
	rub.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for s in [-1.0, 1.0]:
		for t in [-0.72, 0.72]: put.call(Geo.bx(0.42, 0.004, 130), rub, s * LANE + t, 0.003, 55)
	var white: StandardMaterial3D = flat.call("e6e1d3")
	for x in [-5.2, 5.2]: put.call(Geo.bx(0.14, 0.006, 1000), white, x, 0.003, 460)
	var dash := MultiMesh.new()
	dash.transform_format = MultiMesh.TRANSFORM_3D
	dash.mesh = Geo.bx(0.14, 0.006, 3)
	dash.instance_count = 110
	for i in 110: dash.set_instance_transform(i, Geo.at(0, 0.003, i * 8.0))
	_multi(w, dash, white)
	for z in [2.0, DragRace.FINISH + 2.0]: put.call(Geo.bx(10.4, 0.007, 0.35), white, 0, 0.004, z)
	# Muros de hormigón
	var conc: StandardMaterial3D = flat.call("b5aea1")
	var wall := MultiMesh.new()
	wall.transform_format = MultiMesh.TRANSFORM_3D
	wall.mesh = Geo.extrude(PackedVector2Array([Vector2(-0.3, 0), Vector2(0.3, 0), Vector2(0.14, 0.3), Vector2(0.09, 0.85), Vector2(-0.09, 0.85), Vector2(-0.14, 0.3)]), 3.94, 0.02)
	wall.instance_count = 420
	for i in 420: wall.set_instance_transform(i, Geo.at(-6.8 if i % 2 == 0 else 6.8, 0, -20 + (i / 2) * 4.0))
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
		pole.set_instance_transform(i, Geo.at(s * 8.2, 4, (i / 2) * 40.0))
		lamp.set_instance_transform(i, Geo.at(s * 7.7, 8, (i / 2) * 40.0))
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
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 9
	sm.rings = 7
	tree.mesh = sm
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
	var tm: StandardMaterial3D = flat.call("ffffff", 1.0)
	tm.vertex_color_use_as_albedo = true
	_multi(w, tree, tm)
	# Tribunas con público
	var steel := Geo.mat("alu", Color("8b8f91"))
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	var cap := CapsuleMesh.new()
	cap.radius = 0.2
	cap.height = 0.95
	cap.radial_segments = 8
	cap.rings = 3
	crowd.mesh = cap
	var spots := []
	for s in [-1.0, 1.0]:
		for g in 2:
			for r in 6:
				put.call(Geo.box(0.75, 0.1, 26, 0.01), steel, s * (12 + r * 0.8), 0.6 + r * 0.45, 24 + g * 30)
				put.call(Geo.box(0.06, 0.5 + r * 0.45, 26, 0.01), Geo.mat("black"), s * (12.35 + r * 0.8), 0.25 + r * 0.22, 24 + g * 30)
				for k in 42: if rng.randf() < 0.62: spots.append(Vector3(s * (12 + r * 0.8), 1.1 + r * 0.45, 24 + g * 30 - 12.6 + k * 0.61))
	crowd.instance_count = spots.size()
	var shirts := [Color("a83a2c"), Color("e4dcc8"), Color("2f5f8c"), Color("d8a13a"), Color("33383b"), Color("4c7a55")]
	for i in spots.size():
		crowd.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
		crowd.set_instance_color(i, shirts[rng.randi() % shirts.size()])
	_multi(w, crowd, tm)
	var heads := MultiMesh.new()
	heads.transform_format = MultiMesh.TRANSFORM_3D
	heads.use_colors = true
	var hs := SphereMesh.new()
	hs.radius = 0.13
	hs.height = 0.26
	hs.radial_segments = 8
	hs.rings = 5
	heads.mesh = hs
	heads.instance_count = spots.size()
	var skins := [Color("c99b77"), Color("a87450"), Color("e0b795"), Color("6f4a34")]
	for i in spots.size():
		heads.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i] + Vector3(0, 0.6, 0)))
		heads.set_instance_color(i, skins[rng.randi() % 4])
	_multi(w, heads, tm)
	# Hangar, silos y arco de llegada
	put.call(Geo.box(26, 8, 40, 0.1), Geo.mat("alu", Color("9a9489")), 62, 4, 120)
	for k in 3:
		put.call(Geo.cyl(4, 14), Geo.mat("alu", Color("b9b5ab")), -66 - k * 9, 7, 180)
		put.call(Geo.cyl(4.1, 2.6, 0.4), Geo.mat("alu", Color("a7a299")), -66 - k * 9, 15.3, 180)
	var red: StandardMaterial3D = flat.call("a3271f", 0.5)
	for s in [-1.0, 1.0]: put.call(Geo.box(0.5, 7, 0.5, 0.03), red, s * 7.6, 3.5, DragRace.FINISH + 2)
	put.call(Geo.box(15.7, 1.3, 0.5, 0.03), red, 0, 7, DragRace.FINISH + 2)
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
			l.position = Vector3(s * 7.6, 1.7, m * 100.0)
			l.rotation.y = PI
			w.add_child(l)
	# Semáforo de largada
	var bulbs := []
	put.call(Geo.box(0.34, 2.3, 0.2, 0.02), Geo.mat("black"), 0, 1.5, 9)
	put.call(Geo.cyl(0.05, 0.7), Geo.mat("steel"), 0, 0.3, 9)
	for k in 5:
		var m: StandardMaterial3D = flat.call(["ffb21a", "ffb21a", "ffb21a", "35e06a", "ff3b28"][k], 0.2)
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.0
		m.albedo_color = m.albedo_color.darkened(0.7)
		for s in [-1.0, 1.0]: put.call(Geo.cyl(0.07, 0.05, -1.0, 18), m, s * 0.085, 2.4 - k * 0.38, 8.88, Vector3(90, 0, 0))
		bulbs.append(m)
	return {"bulbs": bulbs}

static func _multi(w: Node3D, mm: MultiMesh, mat: Material) -> void:
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = mat
	w.add_child(i)

static func _speckle(a: Color, b: Color, freq: float) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.noise = n
	var g := Gradient.new()
	g.colors = PackedColorArray([a, b])
	t.color_ramp = g
	return t
