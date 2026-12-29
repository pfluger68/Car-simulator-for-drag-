class_name Studio
## Luz y ambiente compartidos.

static func environment(sky_top: Color, sky_low: Color, ground: Color, energy: float) -> Environment:
	var e := Environment.new()
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = sky_top
	pm.sky_horizon_color = sky_low
	pm.ground_horizon_color = sky_low.lerp(ground, 0.5)
	pm.ground_bottom_color = ground
	pm.sun_angle_max = 8.0
	sky.sky_material = pm
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = energy
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.1
	e.ssao_enabled = true
	e.ssao_radius = 0.25
	e.ssao_intensity = 2.0
	e.glow_enabled = true
	e.glow_intensity = 0.25
	e.glow_hdr_threshold = 2.0
	return e

static func light(world: Node3D) -> void:
	var we := WorldEnvironment.new()
	we.environment = environment(Color("5b646c"), Color("b9b4a8"), Color("2b2723"), 0.75)
	world.add_child(we)
	for l in [[Vector3(1.6, 2.4, 1.6), Color("fff1dc"), 5.0], [Vector3(-2.0, 1.8, -0.6), Color("cfe0ee"), 2.6]]:
		var s := SpotLight3D.new()
		world.add_child(s)
		s.look_at_from_position(l[0], Vector3(0, 0.1, 0))
		s.light_color = l[1]
		s.light_energy = l[2]
		s.spot_range = 9.0
		s.spot_angle = 38.0
		s.shadow_enabled = true
		s.shadow_bias = 0.01
		s.light_size = 0.15
