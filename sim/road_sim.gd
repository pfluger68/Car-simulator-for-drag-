class_name RoadSim
extends VehicleSim
## Manejo libre: el mismo motor, embrague y caja de las picadas, más dirección,
## marcha atrás, pendiente y distinto agarre en asfalto, ripio y pasto.

const SURFACE := {"ruta": [1.0, 0.0], "calle": [1.0, 0.0], "tierra": [0.68, 0.03], "": [0.55, 0.07]}

var map: WorldMap
var pos := Vector2.ZERO
var vy := 0.0       # velocidad lateral, + a la izquierda
var yaw_rate := 0.0
var handbrake := 0.0
var auto_box := true
var surface := ""
var slope := 0.0
var trees: Array = []
var extra: Array = []
var bump := 0.0     # golpe del último cuadro, m/s
var bump_dir := Vector2.ZERO # x + izquierda, y + adelante
var delta := 0.0
var _g := [1.0, 0.0]
var _box_t := 0.0

func ratio() -> float:
	if gear == -1: return -spec["ratios"][0] * 1.08 * spec["final"]
	return super.ratio()

func steer_in() -> float: return clampf(steer + spec.get("pull", 0.0) * (0.12 + brake * 0.5) * clampf(absf(v) / 12.0, 0.0, 1.0), -1.0, 1.0)
func forward() -> Vector2: return Vector2(sin(yaw), cos(yaw))
func left() -> Vector2: return Vector2(cos(yaw), -sin(yaw))

func shift(dir: int) -> void:
	var g := clampi(gear + dir, -1, spec["ratios"].size())
	if g == gear or (g == -1 and v > 2.0) or (gear == -1 and v < -2.0): return
	if absf(v) > 1.0: shift_timer = spec["shift"]
	gear = g

func advance(dt: float) -> void:
	var road := map.nearest_road(pos, 30.0)
	surface = road["kind"] if road["on"] else ("calle" if map.in_town(pos) >= 0 else "")
	_g = SURFACE[surface]
	var f := forward()
	slope = (map.height(pos + f * 1.5) - map.height(pos - f * 1.5)) / 3.0
	if auto_box: _automatic(dt)
	super.advance(dt)
	_collide()

func _automatic(dt: float) -> void:
	_box_t -= dt
	if _box_t > 0.0 or shift_timer > 0.0 or gear < 1: return
	var top: float = spec["limiter"]
	if rpm() > lerpf(top * 0.45, top * 0.86, throttle) and gear < spec["ratios"].size() and slip < 0.3:
		shift(1)
		_box_t = 0.7
	elif gear > 1 and rpm() < lerpf(top * 0.22, top * 0.42, throttle):
		shift(-1)
		_box_t = 0.5

func _step() -> void:
	var m: float = spec["mass"]
	var r: float = spec["r"]
	var gr := ratio()
	if shift_timer > 0.0: shift_timer -= DT
	if rpm() > spec["limiter"]: cut = true
	elif rpm() < spec["limiter"] - 180.0: cut = false
	var pedal := 1.0 if shift_timer > 0.0 else clutch
	if auto_clutch and gear != 0 and rpm() < 1500.0: pedal = maxf(pedal, clampf((1500.0 - rpm()) / 600.0, 0.0, 1.0))
	var tc := 0.0
	if gear != 0: tc = spec["clutch_cap"] * pow(1.0 - pedal, 1.6) * tanh((engine_w - wheel_w * gr) / 5.0)
	var te := 0.0
	if not stalled and not broken: te = engine_torque(engine_w)
	elif engine_w > 0.0: te = -spec["drag_tq"]
	engine_w = maxf(0.0, engine_w + (te - tc) / spec["je"] * DT)
	if rpm() < 320.0: stalled = true
	transfer = lerpf(transfer, m * accel * spec["cg"] / spec["wb"], DT * 7.0)
	var nr := clampf(m * G * (1.0 - spec["front"]) + transfer, m * G * 0.2, m * G * 0.85)
	var nf := m * G - nr
	var mu: float = spec["mu"] * _g[0]
	# Eje trasero: fuerza de avance según patinamiento
	slip = (wheel_w * r - v) / maxf(absf(v), 3.0)
	var s := slip / 0.12
	var shape := 2.0 * s / (1.0 + s * s) if absf(s) < 1.0 else signf(s) * maxf(0.74, 1.0 - 0.055 * (absf(s) - 1.0))
	var fx := mu * nr * shape
	var jw := 2.4 + 0.06 * gr * gr
	wheel_w += (tc * gr * 0.93 - fx * r) / jw * DT
	var brk: float = brake * 1300.0 * spec.get("brake_r", 1.0) + handbrake * 2600.0
	if brk > 0.0: wheel_w = move_toward(wheel_w, 0.0, brk / jw * DT)
	# Dirección: menos ángulo a mayor velocidad
	delta = move_toward(delta, steer_in() * lerpf(0.58, 0.09, clampf(absf(v) / 38.0, 0.0, 1.0)), 1.5 * DT)
	var la: float = spec["wb"] * (1.0 - spec["front"])
	var lb: float = spec["wb"] * spec["front"]
	var fbrake: float = brake * mu * nf * minf(1.06, 0.92 * spec.get("brake_f", 1.0)) * signf(v)
	var ax := 0.0
	var res: float = 0.5 * AIR * spec["cda"] * v * absf(v) + (0.013 + _g[1]) * m * G * clampf(v, -1.0, 1.0) + m * G * slope
	var ay := 0.0
	if absf(v) > 3.0:
		var af := atan2(vy + la * yaw_rate, absf(v)) - delta * signf(v)
		var ar := atan2(vy - lb * yaw_rate, absf(v))
		var room := sqrt(maxf(0.06, 1.0 - pow(fx / maxf(mu * nr, 1.0), 2)))
		var yf := -mu * nf * sin(1.35 * atan(9.0 * af)) * sqrt(maxf(0.1, 1.0 - pow(brake * 0.8, 2)))
		var yr := -mu * nr * 1.06 * sin(1.35 * atan(10.5 * ar)) * room * (1.0 - 0.55 * handbrake)
		ay = (yf + yr) / m - yaw_rate * v
		yaw_rate += (la * yf - lb * yr) / (m * la * lb * 1.1) * DT
		yaw_rate *= 1.0 - 0.6 * DT
		ax = (fx - res - fbrake - yf * sin(delta)) / m + yaw_rate * vy
	else: # a paso de hombre: gira sin deslizar
		var want: float = v * tan(delta) / spec["wb"]
		yaw_rate = lerpf(yaw_rate, want, minf(1.0, DT * 25.0))
		vy = lerpf(vy, 0.0, minf(1.0, DT * 18.0))
		ax = (fx - res - fbrake) / m
	# Frenado y quieto: la goma sostiene el auto en la pendiente
	if absf(v) < 0.06 and (brake > 0.05 or handbrake > 0.05 or gear == 0 or throttle < 0.02) and absf(fx) < m * 0.4:
		v = 0.0
		ax = 0.0
	accel = ax
	var before := v
	v += ax * DT
	if brake > 0.3 and before * v < 0.0: v = 0.0
	vy += ay * DT
	yaw += yaw_rate * DT
	pos += (forward() * v + left() * vy) * DT
	x += absf(v) * DT

func _collide() -> void:
	bump = 0.0
	var f := forward()
	for o in [1.35, 0.0, -1.35]:
		var c: Vector2 = pos + f * o
		var res := map.push_out(c, 0.88, trees, extra)
		if not res["hit"]: continue
		var n: Vector2 = res["normal"]
		pos += res["pos"] - c
		var vel := forward() * v + left() * vy
		var into := -vel.dot(n)
		if into > 0.0:
			if into > bump:
				bump = into
				bump_dir = Vector2(-n.dot(left()), -n.dot(f))
			vel += n * into * 1.15
			vel *= 0.97
			v = vel.dot(forward())
			vy = vel.dot(left())
			wheel_w = v / spec["r"]
			yaw_rate += clampf(f.cross(n) * o * into * 0.05, -0.8, 0.8)
	if absf(pos.x) > WorldMap.HALF or absf(pos.y) > WorldMap.HALF:
		pos = pos.clamp(Vector2(-WorldMap.HALF, -WorldMap.HALF), Vector2(WorldMap.HALF, WorldMap.HALF))
		v *= 0.9
