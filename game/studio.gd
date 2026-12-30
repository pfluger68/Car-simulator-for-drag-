class_name Studio
## Luz y ambiente compartidos.

static var _skies := {}

static func world_mat(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://game/shaders/%s.gdshader" % shader)
	for t in {"asf": "asfalto", "rip": "ripio", "pas": "pasto", "rev": "revoque", "lad": "ladrillo", "oxi": "oxido"}.keys():
		var n: String = {"asf": "asfalto", "rip": "ripio", "pas": "pasto", "rev": "revoque", "lad": "ladrillo", "oxi": "oxido"}[t]
		for k in ["c", "n"]: m.set_shader_parameter("%s_%s" % [t, k], CarMat.tex("%s_%s" % [n, k]))
	m.set_shader_parameter("mask", preload("res://assets/texturas/mascara.webp"))
	return m

## Cielo con una foto de luz real, para que la pintura y los cromados reflejen algo.
static func photo_sky(name: String) -> Sky:
	if not _skies.has(name):
		var pm := PanoramaSkyMaterial.new()
		pm.panorama = load("res://assets/luz/%s.exr" % name)
		var s := Sky.new()
		s.sky_material = pm
		s.radiance_size = Sky.RADIANCE_SIZE_256
		_skies[name] = s
	return _skies[name]

static func photo(name: String, energy := 1.0) -> Environment:
	var e := environment(Color.WHITE, Color.WHITE, Color.WHITE, 1.0)
	e.sky = photo_sky(name)
	e.background_energy_multiplier = energy
	return e

static func environment(sky_top: Color, sky_low: Color, ground: Color, energy: float) -> Environment:
	var e := Environment.new()
	var sky := Sky.new()
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://game/shaders/cielo.gdshader")
	pm.set_shader_parameter("noise", preload("res://assets/texturas/nubes.webp"))
	pm.set_shader_parameter("top", sky_top)
	pm.set_shader_parameter("low", sky_low)
	pm.set_shader_parameter("ground_far", sky_low.lerp(ground, 0.5))
	pm.set_shader_parameter("ground_near", ground)
	sky.sky_material = pm
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = energy
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 5.0
	e.tonemap_exposure = 1.0
	e.ssao_enabled = true
	e.ssao_radius = 0.25
	e.ssao_intensity = 2.0
	e.glow_enabled = true
	e.glow_intensity = 0.12
	e.glow_hdr_threshold = 1.6
	Gfx.tune(e)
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
