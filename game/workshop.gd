class_name Workshop
## El galpón: piso de cemento, paredes, banco, tablero de herramientas y tubos.

static func build(w: Node3D) -> void:
	var we := WorldEnvironment.new()
	var e := Studio.environment(Color("8a9399"), Color("cfccc4"), Color("4a443c"), 0.42)
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("15161a")
	we.environment = e
	w.add_child(we)
	var floor_m := Geo.mat("black", Color("5d5c59")).duplicate()
	floor_m.metallic = 0.0
	floor_m.roughness = 0.5
	floor_m.uv1_scale = Vector3.ONE * 0.8
	floor_m.normal_scale = 0.05
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color("b9b3a2")
	wall.roughness = 0.95
	var low := StandardMaterial3D.new()
	low.albedo_color = Color("4d6a66")
	low.roughness = 0.6
	var put := func(m: Mesh, mat: Material, x: float, y: float, z: float, r := Vector3.ZERO) -> void:
		w.add_child(Geo.inst(m, mat, Geo.at(x, y, z, r)))
	put.call(Geo.bx(16, 0.1, 13), floor_m, 0, -0.05, 0)
	for s in [-1.0, 1.0]:
		put.call(Geo.bx(16, 3.2, 0.1), wall, 0, 2.8, s * 6.5)
		put.call(Geo.bx(16, 1.2, 0.12), low, 0, 0.6, s * 6.5)
		put.call(Geo.bx(0.1, 3.2, 13), wall, s * 8, 2.8, 0)
		put.call(Geo.bx(0.12, 1.2, 13), low, s * 8, 0.6, 0)
	put.call(Geo.bx(16, 0.1, 13), Geo.mat("black"), 0, 4.45, 0)
	for i in 4: put.call(Geo.box(0.12, 0.25, 13, 0.01), Geo.mat("iron"), -6 + i * 4, 4.25, 0)
	# Portón
	for i in 14: put.call(Geo.box(4.4, 0.21, 0.05, 0.012), Geo.mat("alu", Color("8d9190")), 3.6, 0.12 + i * 0.22, 6.42)
	# Banco de trabajo
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("80613f")
	wood.roughness = 0.75
	put.call(Geo.box(5.4, 0.08, 0.8, 0.01), wood, -3, 0.92, -5.95)
	for i in 4: put.call(Geo.box(0.09, 0.9, 0.7, 0.01), Geo.mat("iron"), -5.6 + i * 1.73, 0.45, -5.95)
	put.call(Geo.box(5.2, 1.5, 0.04, 0.01), Geo.mat("black", Color("3a4a4a")), -3, 2.05, -6.4)
	# Llaves colgadas, de mayor a menor
	for i in 13:
		var h := 0.5 - i * 0.024
		var x := -5.2 + i * 0.2
		put.call(Geo.box(0.028, h, 0.012, 0.003), Geo.mat("chrome"), x, 2.55 - h / 2, -6.35)
		put.call(Geo.ring(0.018, 0.036, 16), Geo.mat("chrome"), x, 2.55, -6.35, Vector3(90, 0, 0))
		put.call(Geo.cyl(0.032, 0.014, -1.0, 6), Geo.mat("chrome"), x, 2.55 - h, -6.35, Vector3(90, 0, 0))
	for i in 5:
		put.call(Geo.cyl(0.018, 0.24), Geo.mat("plastic", [Color("c0392b"), Color("d8a13a"), Color("2f6fb0")][i % 3]), -2.2 + i * 0.16, 2.48, -6.33)
		put.call(Geo.cyl(0.006, 0.22), Geo.mat("chrome"), -2.2 + i * 0.16, 2.26, -6.33)
	# Morsa, latas, cajonera
	put.call(Geo.rbox(0.16, 0.16, 0.3, 0.02, 0.01), Geo.mat("paint_cast", Color("2e5e4e")), -1.0, 1.05, -5.8)
	for i in 6: put.call(Geo.cyl(0.055, 0.2), Geo.mat("black", [Color("a33a2a"), Color("d9b13c"), Color("3a6f9a")][i % 3]), -4.9 + i * 0.16, 1.06, -6.15)
	var red := CarView.paint(Color("8f2219"))
	put.call(Geo.box(1.1, 1.05, 0.55, 0.015), red, 1.6, 0.62, -5.95)
	for i in 6:
		put.call(Geo.box(1.0, 0.135, 0.02, 0.006), red, 1.6, 0.22 + i * 0.16, -5.665)
		put.call(Geo.box(0.8, 0.018, 0.025, 0.004), Geo.mat("chrome"), 1.6, 0.26 + i * 0.16, -5.645)
	# Cubiertas apiladas
	for p in [[6.9, -5.4, 4], [6.2, -5.7, 3], [-7.2, 5.2, 4]]:
		for k in p[2]: put.call(Geo.lathe([Vector2(0.19, -0.08), Vector2(0.29, -0.09), Vector2(0.32, -0.06), Vector2(0.32, 0.06), Vector2(0.29, 0.09), Vector2(0.19, 0.08), Vector2(0.19, -0.08)], 36), Geo.mat("rubber"), p[0], 0.1 + k * 0.185, p[1])
	put.call(Geo.cyl(0.29, 0.88), Geo.mat("black", Color("27507a")), -7.2, 0.44, -5.6)
	# Tubos de luz
	var tube := StandardMaterial3D.new()
	tube.albedo_color = Color.WHITE
	tube.emission_enabled = true
	tube.emission = Color("fff3dd")
	tube.emission_energy_multiplier = 3.0
	for z in [-3.4, 0.4, 4.0]:
		for x in [-3.6, 0.0, 3.6]:
			put.call(Geo.box(1.5, 0.05, 0.16, 0.01), Geo.mat("alu"), x, 3.95, z)
			put.call(Geo.box(1.4, 0.03, 0.07, 0.005), tube, x, 3.915, z)
	for l in [[0.0, 0.4, 5.0], [-3.6, -3.4, 2.6], [3.6, 3.4, 2.6]]:
		var o := SpotLight3D.new()
		o.position = Vector3(l[0], 3.85, l[1])
		o.rotation_degrees.x = -90
		o.spot_range = 9.0
		o.spot_angle = 72.0
		o.spot_attenuation = 0.8
		o.light_energy = l[2]
		o.light_color = Color("fff5e6")
		o.light_specular = 0.12
		o.light_size = 0.4
		o.shadow_enabled = true
		w.add_child(o)
	var rp := ReflectionProbe.new()
	rp.position.y = 1.4
	rp.size = Vector3(15.8, 8, 12.8)
	rp.interior = true
	rp.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	rp.ambient_color = Color("b7b0a2")
	rp.ambient_color_energy = 0.35
	w.add_child(rp)
