class_name CarMat
## Materiales de los autos, por el nombre que traen en los modelos.

static var _sh := {}
static var _shared := {}
static var _tex := {}
static var _plates := {}

static func tex(n: String) -> Texture2D:
	if not _tex.has(n): _tex[n] = load("res://assets/texturas/%s.webp" % n)
	return _tex[n]

static func shader(n: String) -> Shader:
	if not _sh.has(n): _sh[n] = load("res://game/shaders/%s.gdshader" % n)
	return _sh[n]

static func _new(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(n)
	m.set_shader_parameter("mask", tex("mascara"))
	if n != "vidrio":
		m.set_shader_parameter("rust_c", tex("oxido_c"))
		m.set_shader_parameter("rust_n", tex("oxido_n"))
	return m

## [color, metálico, rugosidad, se oxida, grano, escala del grano]
const BASE := {
	"trim": ["17181a", 0.0, 0.62, 0.0, 0.25, 9.0], "trimgloss": ["08090a", 0.0, 0.12, 0.0, 0.0, 1.0], "carbon": ["0d0e10", 0.35, 0.22, 0.0, 0.0, 1.0], "jamb": ["0c0c0d", 0.0, 0.85, 0.0, 0.0, 1.0], "inner": ["1c1d1f", 0.0, 0.8, 1.0, 0.0, 1.0],
	"liner": ["070707", 0.0, 0.95, 0.0, 0.0, 1.0], "chrome": ["e6e9ec", 1.0, 0.05, 1.0, 0.0, 1.0], "alu": ["b9bcbf", 0.95, 0.34, 0.4, 0.1, 8.0], "headliner": ["8f8a80", 0.0, 0.95, 0.0, 0.3, 12.0], "carpet": ["1a1a1b", 0.0, 1.0, 0.0, 0.6, 14.0],
	"seat": ["241f1c", 0.0, 0.55, 0.0, 0.25, 10.0], "seatside": ["2b2521", 0.0, 0.5, 0.0, 0.25, 10.0], "dash": ["1b1b1c", 0.0, 0.6, 0.0, 0.3, 14.0], "gauge": ["e9e4d3", 0.0, 0.4, 0.0, 0.0, 1.0], "leather": ["15120f", 0.0, 0.45, 0.0, 0.3, 14.0], "doorcard": ["282321", 0.0, 0.7, 0.0, 0.25, 10.0],
	"under": ["1d1e1f", 0.2, 0.8, 1.0, 0.3, 5.0], "chassis": ["202123", 0.4, 0.55, 1.0, 0.2, 8.0], "battery": ["16181b", 0.0, 0.5, 0.0, 0.1, 8.0], "batlid": ["24272b", 0.0, 0.42, 0.0, 0.08, 8.0], "batlabel": ["e2b21f", 0.0, 0.38, 0.0, 0.0, 1.0], "batok": ["2fae4a", 0.0, 0.15, 0.0, 0.0, 1.0], "sulfato": ["a9cfc4", 0.0, 0.95, 0.0, 0.6, 30.0],
	"tank": ["2c2e30", 0.5, 0.5, 1.0, 0.1, 8.0], "exhaust": ["8c857c", 0.95, 0.42, 1.0, 0.1, 8.0], "steel": ["b4b7ba", 1.0, 0.3, 1.0, 0.05, 9.0],
	"rimgold": ["b08a3a", 0.95, 0.28, 0.2, 0.04, 9.0], "rimwhite": ["e4e3dd", 0.1, 0.3, 0.6, 0.04, 9.0], "rimbronze": ["6a4a2c", 0.9, 0.34, 0.3, 0.04, 9.0], "rimred": ["9c1c16", 0.2, 0.3, 0.6, 0.04, 9.0], "whitewall": ["dedbd0", 0.0, 0.75, 0.0, 0.1, 9.0], "redline": ["b3201a", 0.0, 0.7, 0.0, 0.0, 1.0],
	"vinilo": ["141415", 0.0, 0.55, 0.0, 0.6, 16.0], "lona": ["b9a987", 0.0, 0.95, 0.0, 0.7, 18.0], "wood": ["6b4526", 0.0, 0.5, 0.0, 0.5, 6.0], "bolso": ["6e4a2b", 0.0, 0.7, 0.0, 0.5, 10.0],
	"tire": ["161617", 0.0, 0.88, 0.0, 0.55, 9.0], "tirelogo": ["202021", 0.0, 0.7, 0.0, 0.0, 1.0], "rimsteel": ["9ea2a5", 0.7, 0.42, 1.0, 0.08, 9.0], "rimalu": ["c9ccd0", 1.0, 0.22, 0.35, 0.04, 9.0], "rimdark": ["26282b", 0.85, 0.32, 0.35, 0.04, 9.0],
	"disc": ["a7a9ab", 1.0, 0.3, 1.0, 0.12, 12.0], "cast": ["55575a", 0.75, 0.62, 1.0, 0.5, 9.0], "caliper": ["6b6e71", 0.6, 0.5, 1.0, 0.35, 9.0], "caliper_red": ["a8130d", 0.1, 0.25, 0.2, 0.05, 9.0], "padlining": ["3a3531", 0.1, 0.9, 0.3, 0.5, 14.0], "padback": ["5b5e60", 0.8, 0.5, 1.0, 0.1, 9.0],
	"spring": ["1c2126", 0.3, 0.35, 1.0, 0.05, 9.0], "springred": ["b5170f", 0.1, 0.25, 0.4, 0.0, 9.0], "shockblk": ["1a1c1e", 0.3, 0.35, 1.0, 0.0, 9.0], "shockyel": ["e0a516", 0.1, 0.25, 0.4, 0.0, 9.0], "rubber": ["121213", 0.0, 0.9, 0.0, 0.3, 9.0], "alucast": ["a3a6a8", 0.85, 0.5, 0.3, 0.45, 8.0], "mirror": ["d5d9dd", 1.0, 0.02, 0.0, 0.0, 1.0]}

## Material gastado. Se comparte entre los que tienen el mismo estado.
static func worn(n: String, bad := 0.0, own := false) -> ShaderMaterial:
	bad = snappedf(clampf(bad, 0.0, 1.0), 0.05)
	var key := "%s:%.2f" % [n, bad]
	if not own and _shared.has(key): return _shared[key]
	var d: Array = BASE.get(n, BASE["trim"])
	var m := _new("gastado")
	m.set_shader_parameter("col", Color(d[0]))
	m.set_shader_parameter("metal", d[1])
	m.set_shader_parameter("rough", d[2])
	m.set_shader_parameter("rusts", d[3])
	m.set_shader_parameter("bad", bad * (0.75 if d[3] > 0.6 else 0.3))
	m.set_shader_parameter("grain", d[4])
	m.set_shader_parameter("grain_scale", d[5])
	m.set_shader_parameter("grain_n", tex("goma_n"))
	if not own: _shared[key] = m
	return m

static func paint(col: Color, d := {}, look := {}, size := Vector4(4.2, 1.3, 0.9, 0.0)) -> ShaderMaterial:
	var m := _new("pintura")
	m.set_shader_parameter("col", col)
	## Los claros van lisos, los oscuros y medios con escamas.
	m.set_shader_parameter("metallic_paint", clampf(1.1 - col.get_luminance() * 1.5, 0.05, 0.75))
	m.set_shader_parameter("design", int(look.get("kind", 0)))
	m.set_shader_parameter("stripe_col", Color(look.get("col", "#e9e4d6")))
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("num", int(look.get("num", -1)))
	if int(look.get("num", -1)) >= 0: m.set_shader_parameter("digits", tex("numeros"))
	for k in d: m.set_shader_parameter(k, d[k])
	return m

static func glass(dirt := 0.0, crack := 0.0) -> ShaderMaterial:
	var m := _new("vidrio")
	m.set_shader_parameter("dirt", dirt)
	m.set_shader_parameter("crack", crack)
	return m

static func light(base: Color, em: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = base
	m.roughness = 0.12
	m.emission_enabled = true
	m.emission = em
	m.emission_energy_multiplier = energy
	return m

static func clear(col: Color, rough := 0.03) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = rough
	m.metallic_specular = 0.7
	return m

## Patente con número propio. La altura de cada una sale de la malla.
static func plate(mesh: Mesh, surface: int, sd: int) -> ShaderMaterial:
	var key := "%d:%d" % [mesh.get_instance_id(), surface]
	if not _plates.has(key):
		var at := [Vector2.ZERO, Vector2.ZERO] # adelante y atrás: suma de alturas y cantidad
		for v: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if absf(v.x) > 0.17 and absf(v.x) < 0.21: at[0 if v.z > 0.0 else 1] += Vector2(v.y, 1)
		_plates[key] = at.map(func(q): return q.x / maxf(q.y, 1.0))
	var m := ShaderMaterial.new()
	m.shader = shader("patente")
	m.set_shader_parameter("sheet", tex("patentes"))
	m.set_shader_parameter("front", _plates[key][0])
	m.set_shader_parameter("back", _plates[key][1])
	m.set_shader_parameter("num", absi(sd) % 32)
	return m

static func fixed(n: String) -> Material: ## los que no cambian con el estado
	if not _shared.has(n):
		match n:
			"lens": _shared[n] = clear(Color(0.9, 0.95, 1.0, 0.08))
			"lensrib": _shared[n] = clear(Color(0.93, 0.95, 0.95, 0.30), 0.08)
			"tailglass": _shared[n] = clear(Color(0.45, 0.01, 0.01, 0.45), 0.05)
			"reflector":
				var r := StandardMaterial3D.new()
				r.albedo_color = Color("9da3a9")
				r.metallic = 1.0
				r.roughness = 0.22
				_shared[n] = r
			"amber": _shared[n] = light(Color("c4640c"), Color("ff8a1c"), 0.1)
			"reverse": _shared[n] = light(Color("d8d8d4"), Color.WHITE, 0.05)
			"plate":
				var p := StandardMaterial3D.new()
				p.albedo_color = Color("d9d8d0")
				p.roughness = 0.45
				_shared[n] = p
			_: return null
	return _shared[n]
