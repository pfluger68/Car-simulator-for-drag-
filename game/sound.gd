class_name Sound
extends Node
## Todo el sonido se sintetiza al arrancar: no hay grabaciones de terceros.

const RATE := 32000
const BASE_RPM := 2400.0

static var _cache := {}
var _low: AudioStreamPlayer
var _high: AudioStreamPlayer
var _tire: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var volume := 1.0
var _load := 0.0

static func _wav(data: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var peak := 0.001
	for s in data: peak = maxf(peak, absf(s))
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size(): bytes.encode_s16(i * 2, int(data[i] / peak * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = data.size()
	return w

## Un golpe por explosión, con la desigualdad propia de cada orden de encendido.
static func engine_loop(cyl: int, loaded: bool) -> AudioStreamWAV:
	var key := "e%d%s" % [cyl, loaded]
	if _cache.has(key): return _cache[key]
	var cycles := 6
	var n := int(RATE * 120.0 / BASE_RPM) * cycles
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = cyl
	var fires := cyl * cycles
	var bank := [1.0, 0.62, 1.0, 1.0, 0.62, 0.62, 1.0, 0.62] # cruce de bancos del V8
	for k in fires:
		var amp := rng.randf_range(0.86, 1.0)
		if cyl == 8: amp *= bank[k % 8]
		var start := int(float(k) / fires * n + rng.randf_range(-6, 6))
		var f0 := (92.0 if cyl == 4 else 78.0 if cyl == 6 else 62.0) * rng.randf_range(0.98, 1.02)
		var len := int(RATE * 0.05)
		for i in len:
			var t := float(i) / RATE
			var s := sin(TAU * f0 * t) * exp(-t * 58.0) + 0.45 * sin(TAU * f0 * 2.7 * t + 0.6) * exp(-t * 85.0)
			s += rng.randf_range(-1, 1) * exp(-t * 190.0) * (0.55 if loaded else 0.18)
			if loaded: s += 0.3 * sin(TAU * f0 * 6.1 * t) * exp(-t * 130.0)
			out[posmod(start + i, n)] += s * amp
	var prev := 0.0
	for pass_i in 2: # suavizado cíclico
		for i in n:
			prev = lerpf(prev, tanh(out[i] * (1.7 if loaded else 1.0)), 0.5 if loaded else 0.26)
			out[i] = prev
	_cache[key] = _wav(out, true)
	return _cache[key]

static func noise(name: String) -> AudioStreamWAV:
	if _cache.has(name): return _cache[name]
	var out := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	match name:
		"tire":
			out.resize(RATE)
			for i in RATE:
				var t := float(i) / RATE
				out[i] = sin(TAU * 760.0 * t + 3.0 * sin(TAU * 13.0 * t)) * 0.5 + sin(TAU * 1130.0 * t + 2.0 * sin(TAU * 7.0 * t)) * 0.3 + rng.randf_range(-0.5, 0.5)
		"click", "ratchet", "place", "beep", "go", "break":
			var len: float = {"click": 0.07, "ratchet": 0.35, "place": 0.18, "beep": 0.14, "go": 0.4, "break": 1.1}[name]
			out.resize(int(RATE * len))
			for i in out.size():
				var t := float(i) / RATE
				match name:
					"click": out[i] = (sin(TAU * 2900 * t) + rng.randf_range(-1, 1)) * exp(-t * 110)
					"ratchet": out[i] = (rng.randf_range(-1, 1) + sin(TAU * 1500 * t)) * exp(-fmod(t, 0.03) * 230) * (1.0 - t / len)
					"place": out[i] = (sin(TAU * 170 * t) + 0.5 * sin(TAU * 1240 * t) * exp(-t * 40) + rng.randf_range(-0.4, 0.4) * exp(-t * 60)) * exp(-t * 24)
					"beep": out[i] = sin(TAU * 620 * t) * minf(1.0, (len - t) * 60)
					"go": out[i] = sin(TAU * 1040 * t) * minf(1.0, (len - t) * 20)
					"break": out[i] = (rng.randf_range(-1, 1) + sin(TAU * 90 * t)) * exp(-t * 5) + rng.randf_range(-1, 1) * exp(-fmod(t, 0.13) * 60) * 0.7
	_cache[name] = _wav(out, name == "tire")
	return _cache[name]

func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = -80.0
	add_child(p)
	return p

func _ready() -> void:
	_low = _player()
	_high = _player()
	_tire = _player()
	_sfx = _player()
	_sfx.volume_db = -8.0
	_sfx.max_polyphony = 4

func start_engine(cyl: int) -> void:
	_low.stream = engine_loop(cyl, false)
	_high.stream = engine_loop(cyl, true)
	_low.play()
	_high.play()

func stop_engine() -> void:
	_low.stop()
	_high.stop()
	_tire.stop()

func update(rpm: float, load: float, dt: float, squeal := 0.0) -> void:
	_load = lerpf(_load, load, 1.0 - exp(-dt * 14.0))
	var pitch := clampf(rpm / BASE_RPM, 0.12, 4.0)
	_low.pitch_scale = pitch
	_high.pitch_scale = pitch
	var on := smoothstep(150.0, 500.0, rpm) * volume
	_low.volume_db = linear_to_db(maxf(on * (0.42 - 0.2 * _load), 0.0001))
	_high.volume_db = linear_to_db(maxf(on * (0.05 + 0.5 * _load), 0.0001))
	if squeal > 0.02 and not _tire.playing:
		_tire.stream = noise("tire")
		_tire.play()
	if _tire.playing:
		_tire.volume_db = linear_to_db(maxf(squeal * 0.16 * volume, 0.0001))

func fx(name: String) -> void:
	_sfx.stream = noise(name)
	_sfx.play()
