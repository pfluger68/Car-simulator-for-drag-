class_name Workshop
## El galpón: ladrillo, ventanales, elevador, banco, cajoneras y herramientas.

const BAY := Vector3(3.1, 0, 0.3)   # centro del elevador
const STAND := Vector3(-3.4, 1.12, -0.6)
const HALF := Vector2(8.0, 6.5)
const TALL := 4.6
const EAST := 16.4 # hasta dónde llega la nave de los otros dos elevadores
const OTHERS := [Vector3(8.6, 0, 0.3), Vector3(13.0, 0, 0.3)]

static func build(w: Node3D) -> void:
	var we := WorldEnvironment.new()
	var e := Studio.photo("park", 1.6)
	e.sky_rotation = Vector3(0, 2.2, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("cfd3d6")
	e.ambient_light_energy = 0.30
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_exposure = 1.15
	we.environment = e
	w.add_child(we)
	var put := func(m: Mesh, mat: Material, x: float, y: float, z: float, r := Vector3.ZERO) -> void:
		w.add_child(Geo.inst(m, mat, Geo.at(x, y, z, r)))
		Loading.beat()
	var floor_m := Geo.tex("hormigon", 0.23, Color("b9b6b0"), 0.5, 0.8)
	var brick := Geo.tex("ladrillo", 0.55, Color("c9b9ac"), 1.0)
	var wall := Geo.tex("revoque", 0.35, Color("cdc7b6"), 0.6)
	var low := Geo.tex("revoque", 0.35, Color("4e6a6e"), 0.5, 0.65)
	var steel := CarMat.worn("chassis", 0.15)
	var hx := HALF.x
	var full := hx + EAST
	var mx := (EAST - hx) / 2
	var hz := HALF.y
	put.call(Geo.bx(full, 0.1, hz * 2), floor_m, mx, -0.05, 0)
	# Pared del fondo: ladrillo con ventanal
	put.call(Geo.bx(full, 2.1, 0.25), brick, mx, 1.05, -hz - 0.12)
	put.call(Geo.bx(full, 0.75, 0.25), brick, mx, TALL - 0.37, -hz - 0.12)
	for x in [-hx + 0.4, -2.6, 2.6, hx - 0.4, 12.2, EAST - 0.2]: put.call(Geo.bx(0.8, 1.75, 0.25), brick, x, 2.97, -hz - 0.12)
	for c in [[-4.7 - 0.4, 4.2], [0.0, 4.4], [4.7 + 0.4, 4.2], [9.9, 3.8], [14.4, 3.7]]: _window(w, Vector3(c[0], 2.97, -hz - 0.06), c[1], 1.75, 0.0)
	# Lateral izquierdo con ventanas, derecho liso con pintura de taller
	put.call(Geo.bx(0.25, 2.1, hz * 2), brick, -hx - 0.12, 1.05, 0)
	put.call(Geo.bx(0.25, 0.75, hz * 2), brick, -hx - 0.12, TALL - 0.37, 0)
	for z in [-hz + 0.5, 0.0, hz - 0.5]: put.call(Geo.bx(0.25, 1.75, 1.0), brick, -hx - 0.12, 2.97, z)
	for z in [-3.2, 3.2]: _window(w, Vector3(-hx - 0.06, 2.97, z), 5.0, 1.75, PI / 2)
	put.call(Geo.bx(0.2, TALL - 1.3, hz * 2), wall, EAST + 0.1, 1.3 + (TALL - 1.3) / 2, 0)
	put.call(Geo.bx(0.23, 1.3, hz * 2), low, EAST + 0.1, 0.65, 0)
	put.call(Geo.bx(0.24, 0.05, hz * 2), Geo.mat("plastic", Color("d9b13c")), EAST + 0.1, 1.32, 0)
	# Frente con portón
	put.call(Geo.bx(6.4, TALL, 0.2), wall, -4.8, TALL / 2, hz + 0.1)
	put.call(Geo.bx(2.6, TALL, 0.2), wall, 6.7, TALL / 2, hz + 0.1)
	put.call(Geo.bx(EAST - 8.0, TALL, 0.2), wall, (EAST + 8.0) / 2, TALL / 2, hz + 0.1)
	put.call(Geo.bx(7.0, 1.1, 0.2), wall, 2.0, TALL - 0.55, hz + 0.1)
	for i in 17: put.call(Geo.box(7.0, 0.205, 0.05, 0.012), CarMat.worn("alu", 0.25), 2.0, 0.1 + i * 0.207, hz + 0.06)
	for s in [-1.0, 1.0]:
		put.call(Geo.bx(full + 0.4, 0.45, 0.2), wall, mx, TALL + 0.2, s * (hz + 0.1))
		put.call(Geo.bx(0.2, 0.45, hz * 2), wall, EAST + 0.1 if s > 0 else -hx - 0.1, TALL + 0.2, 0)
	# Techo de chapa con cabriadas
	put.call(Geo.bx(full, 0.06, hz * 2), Geo.tex("metal", 0.4, Color("5e6264"), 0.4), mx, TALL + 0.35, 0)
	for i in 61: put.call(Geo.cyl(0.02, hz * 2, -1.0, 8), CarMat.worn("alu", 0.35), -hx + 0.2 + i * 0.4, TALL + 0.31, 0, Vector3(90, 0, 0))
	for i in 5:
		var z := -5.2 + i * 2.6
		put.call(Geo.box(full, 0.10, 0.06, 0.004), steel, mx, TALL + 0.22, z)
		put.call(Geo.box(full, 0.07, 0.06, 0.004), steel, mx, TALL - 0.25, z)
		for k in 24: put.call(Geo.box(0.035, 0.56, 0.035, 0.002), steel, -hx + 0.5 + k, TALL - 0.02, z, Vector3(0, 0, 32 if k % 2 else -32))
	# Columnas donde estaba la medianera, bandas pintadas y cajoneras de la otra nave
	for z in [-hz + 0.3, hz - 0.3]:
		for q in [[0.18, 0.02, 0.0], [0.02, 0.2, 0.09], [0.02, 0.2, -0.09]]: put.call(Geo.box(q[0], TALL - 0.25, q[1], 0.003), steel, 10.8 + q[2], (TALL - 0.25) / 2, z)
	var paint := Geo.mat("plastic", Color("c9a227"))
	for x in [5.85, 10.8, 15.1]: put.call(Geo.box(0.09, 0.003, 7.0, 0.001), paint, x, 0.002, 0.3)
	_chest(w, Vector3(8.6, 0, -6.05), 1.25)
	_chest(w, Vector3(13.2, 0, -6.05), 0.95)
	# Banco, tablero y herramientas
	var wood := Geo.tex("madera", 0.7, Color("c9b79f"), 0.7)
	put.call(Geo.box(4.8, 0.08, 0.8, 0.01), wood, -4.6, 0.92, -6.0)
	for i in 4: put.call(Geo.box(0.08, 0.88, 0.7, 0.006), steel, -6.9 + i * 1.53, 0.44, -6.0)
	put.call(Geo.box(4.6, 0.03, 0.6, 0.006), steel, -4.6, 0.22, -6.0)
	put.call(Geo.box(4.7, 1.0, 0.035, 0.006), Geo.tex("madera", 0.5, Color("8fa09f"), 0.3), -4.6, 1.52, -6.47)
	var chrome := CarMat.worn("chrome", 0.08)
	for i in 14:
		var h := 0.42 - i * 0.019
		var x := -6.7 + i * 0.17
		put.call(Geo.box(0.022, h, 0.009, 0.003), chrome, x, 1.9 - h / 2, -6.44)
		put.call(Geo.ring(0.014, 0.028, 16), chrome, x, 1.9, -6.44, Vector3(90, 0, 0))
		put.call(Geo.cyl(0.026, 0.012, -1.0, 6), chrome, x, 1.9 - h, -6.44, Vector3(90, 0, 0))
	for i in 6:
		put.call(Geo.cyl(0.016, 0.1), Geo.mat("plastic", [Color("b7261a"), Color("d8a13a"), Color("2b63a5")][i % 3]), -4.1 + i * 0.13, 1.86, -6.43)
		put.call(Geo.cyl(0.005, 0.2 - i * 0.015), chrome, -4.1 + i * 0.13, 1.72, -6.43)
	for i in 3:
		put.call(Geo.tube([Vector3(0, 0, 0), Vector3(0, -0.34, 0)], 0.011 + i * 0.002), wood, -3.05 + i * 0.22, 1.86, -6.43)
		put.call(Geo.box(0.11, 0.035, 0.035, 0.006), CarMat.worn("steel", 0.2), -3.05 + i * 0.22, 1.86, -6.43)
	put.call(Geo.rbox(0.13, 0.13, 0.26, 0.02, 0.01), CarMat.worn("tank", 0.2), -2.7, 1.04, -5.8) # morsa
	put.call(Geo.box(0.17, 0.05, 0.05, 0.006), CarMat.worn("steel", 0.2), -2.7, 1.12, -5.68)
	put.call(Geo.box(0.17, 0.05, 0.05, 0.006), CarMat.worn("steel", 0.2), -2.7, 1.12, -5.78)
	put.call(Geo.cyl(0.008, 0.2), CarMat.worn("steel"), -2.7, 1.0, -5.55, Vector3(0, 0, 90))
	for i in 7: put.call(Geo.cyl(0.05, 0.17 + 0.03 * (i % 2)), Geo.mat("plastic", [Color("a33a2a"), Color("d9b13c"), Color("3a6f9a"), Color("39424a")][i % 4]), -6.6 + i * 0.13, 1.05, -6.25)
	put.call(Geo.box(0.5, 0.012, 0.35, 0.004), CarMat.worn("rubber"), -4.6, 0.965, -5.9)
	for i in 4: put.call(Geo.cyl(0.017 + i * 0.004, 0.05), chrome, -4.75 + i * 0.09, 0.995, -5.85)
	# Cajoneras rojas
	for c in [[0.35, 1.25, 0.0], [1.75, 0.95, 0.0]]: _chest(w, Vector3(c[0], 0, -6.05), c[1])
	_chest(w, Vector3(0.45, 0, -0.9), 0.75, 1.9)
	# Compresor, estante, gomas, tambores
	put.call(Geo.cyl(0.24, 1.05), CarMat.paint(Color("27507a"), {"fade": 0.3, "dirt": 0.3}), 15.7, 0.62, -5.75, Vector3(90, 0, 0))
	put.call(Geo.box(0.32, 0.26, 0.42, 0.02), CarMat.worn("cast", 0.2), 15.7, 1.0, -5.75)
	for i in 3: for s in [-1.0, 1.0]: put.call(Geo.box(0.04, 2.0, 0.04, 0.003), steel, 16.15 + 0.0 * s, 1.0, -3.6 + i * 1.3)
	for y in [0.35, 0.95, 1.55, 2.0]: put.call(Geo.box(0.5, 0.03, 2.8, 0.004), steel, 16.05, y, -2.3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for y in [0.365, 0.965, 1.565]:
		var z := -3.55
		while z < -1.1:
			var bw := rng.randf_range(0.16, 0.34)
			var bh := rng.randf_range(0.10, 0.30)
			put.call(Geo.box(0.32, bh, bw, 0.006), [Geo.tex("madera", 1.2, Color("d8c09a"), 0.2), Geo.mat("plastic", Color("31506b")), CarMat.worn("tank", 0.2), Geo.mat("plastic", Color("8c2b20"))][rng.randi() % 4], 16.02, y + bh / 2, z + bw / 2)
			z += bw + rng.randf_range(0.02, 0.1)
	for p in [[15.75, 3.4, 4], [15.75, 4.2, 5], [15.0, 5.6, 4], [-7.3, 5.3, 4], [-6.6, 5.7, 3]]:
		for k in p[2]: for q in CarView.wheel({"id": "ti_street", "rim": "ri_chapa", "wear": 0.5}, Transform3D.IDENTITY, 0.19, 0.31).slice(0, 1 if k < p[2] - 1 or int(p[2]) != 5 else 2):
			q.transform = Geo.at(p[0] + sin(k * 7.0 + p[0]) * 0.02, 0.1 + k * 0.19, p[1], Vector3(0, k * 40, 90)) * q.transform
			w.add_child(q)
	for i in 3: put.call(Geo.lathe([Vector2(0.0001, 0), Vector2(0.285, 0), Vector2(0.285, 0.27), Vector2(0.295, 0.29), Vector2(0.285, 0.31), Vector2(0.285, 0.57), Vector2(0.295, 0.59), Vector2(0.285, 0.61), Vector2(0.285, 0.87), Vector2(0.27, 0.87), Vector2(0.27, 0.85), Vector2(0.0001, 0.85)], 40), CarMat.paint([Color("27507a"), Color("8a2018"), Color("3d5a34")][i], {"rust": 0.12, "fade": 0.5, "dirt": 0.4, "seed": i * 1.7}), [-7.4, -7.4, -6.75][i], 0, [2.6, 3.3, 2.9][i])
	# Extintor y carteles
	put.call(Geo.cyl(0.075, 0.45), CarMat.paint(Color("b5170f")), 16.25, 1.2, 1.2)
	put.call(Geo.box(0.02, 0.8, 1.6, 0.004), Geo.mat("plastic", Color("e6dfca")), 16.38, 2.6, 1.2)
	put.call(Geo.box(0.022, 0.14, 1.4, 0.002), Geo.mat("plastic", Color("a3271f")), 16.38, 2.78, 1.2)
	for i in 3: put.call(Geo.box(0.022, 0.05, 1.1 - i * 0.2, 0.002), Geo.mat("plastic", Color("2b2f36")), 16.38, 2.56 - i * 0.11, 1.2)
	# Tubos de luz
	var tube := StandardMaterial3D.new()
	tube.albedo_color = Color.WHITE
	tube.emission_enabled = true
	tube.emission = Color("fff4e2")
	tube.emission_energy_multiplier = 6.0
	for z in [-3.9, -1.3, 1.3, 3.9]:
		for x in [-5.0, -1.7, 1.75, 4.45, 7.2, 9.9, 12.0, 14.6]:
			put.call(Geo.box(0.2, 0.06, 1.7, 0.01), CarMat.worn("alu"), x, 4.02, z)
			for s in [-1.0, 1.0]: put.call(Geo.cyl(0.016, 1.6, -1.0, 10), tube, x + s * 0.05, 3.975, z, Vector3(90, 0, 0))
	for l in [[BAY.x, BAY.z, 7.5, true], [STAND.x, STAND.z, 7.0, true], [-0.2, 3.9, 3.0, false], [0.6, -4.6, 3.0, false], [8.6, 0.3, 5.5, false], [13.0, 0.3, 5.5, false]]:
		var o := SpotLight3D.new()
		o.position = Vector3(l[0], 4.0, l[1])
		o.rotation_degrees.x = -90
		o.spot_range = 9.0
		o.spot_angle = 68.0
		o.spot_attenuation = 0.9
		o.light_energy = l[2]
		o.light_color = Color("fff3e2")
		o.light_specular = 0.0 # el brillo sale del reflejo de los tubos
		o.light_size = 0.9
		o.shadow_enabled = l[3]
		w.add_child(o)
	# Sol que entra por las ventanas
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -118, 0)
	sun.light_color = Color("ffe2b8")
	sun.light_energy = 3.2
	sun.light_specular = 0.0
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	w.add_child(sun)
	# Una sonda de reflejos por nave: el margen de más es para que el borde no tome el color del cielo
	for q in [[-hx - 1.0, 8.6, 0.0], [4.8, EAST + 1.0, 10.8]]:
		var rp := ReflectionProbe.new()
		rp.position = Vector3((q[0] + q[1]) / 2, 1.5, 0)
		rp.origin_offset = Vector3(q[2] - rp.position.x, 0, 0)
		rp.size = Vector3(q[1] - q[0], 9.4, hz * 2 + 2.0)
		rp.interior = true
		rp.box_projection = true
		rp.max_distance = 40.0
		rp.cull_mask = 1
		rp.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		rp.ambient_color = Color("cbc6bb")
		rp.ambient_color_energy = 0.42
		w.add_child(rp)

static func _window(w: Node3D, at: Vector3, wide: float, tall: float, ry: float) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = ry
	w.add_child(n)
	var fr := CarMat.worn("tank", 0.25)
	var cols := int(round(wide / 0.72))
	for i in cols + 1: n.add_child(Geo.inst(Geo.box(0.045, tall, 0.06, 0.004), fr, Geo.at(-wide / 2 + wide * i / cols, 0, 0)))
	for i in 4: n.add_child(Geo.inst(Geo.box(wide, 0.045, 0.06, 0.004), fr, Geo.at(0, -tall / 2 + tall * i / 3.0, 0)))
	n.add_child(Geo.inst(Geo.box(wide + 0.1, 0.06, 0.3, 0.006), Geo.tex("hormigon", 0.5), Geo.at(0, -tall / 2 - 0.02, 0.05)))
	var g := Geo.inst(Geo.bx(wide, tall, 0.008), CarMat.glass(0.30))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(g)

static func _chest(w: Node3D, at: Vector3, wide: float, ry := 0.0) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = ry
	w.add_child(n)
	var red := CarMat.paint(Color("a3130f"), {"fade": 0.15, "dirt": 0.2, "seed": wide})
	n.add_child(Geo.inst(Geo.box(wide, 0.88, 0.52, 0.012), red, Geo.at(0, 0.58, 0)))
	n.add_child(Geo.inst(Geo.box(wide + 0.03, 0.035, 0.56, 0.01), CarMat.worn("trim"), Geo.at(0, 1.035, 0)))
	var y := 0.19
	for h in [0.22, 0.16, 0.13, 0.10, 0.08, 0.08]:
		n.add_child(Geo.inst(Geo.box(wide - 0.06, h - 0.012, 0.02, 0.006), red, Geo.at(0, y + h / 2, 0.262)))
		n.add_child(Geo.inst(Geo.box(wide - 0.14, 0.016, 0.022, 0.004), CarMat.worn("chrome"), Geo.at(0, y + h - 0.022, 0.276)))
		y += h
	for x in [-1.0, 1.0]: for z in [-0.2, 0.2]:
		n.add_child(Geo.inst(Geo.cyl(0.06, 0.035), CarMat.worn("rubber"), Geo.at(x * (wide / 2 - 0.08), 0.06, z, Vector3(0, 0, 90))))
		n.add_child(Geo.inst(Geo.box(0.06, 0.05, 0.07, 0.006), CarMat.worn("steel"), Geo.at(x * (wide / 2 - 0.08), 0.12, z)))
