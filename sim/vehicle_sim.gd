class_name VehicleSim
extends RefCounted
## Dinámica longitudinal del auto: motor, embrague, caja, cubiertas y
## transferencia de peso. Es determinista: con el mismo "spec" y los mismos
## controles da el mismo resultado, que es lo que va a usar el modo online.

const DT := 0.0005
const G := 9.81
const AIR := 1.184

var spec := {}
# Controles
var throttle := 0.0
var brake := 0.0
var clutch := 0.0       # 1 = pedal a fondo
var steer := 0.0
var line_lock := false  # frena sólo adelante, para quemar cubiertas
var auto_clutch := true
# Estado
var x := 0.0
var v := 0.0
var y := 0.0
var yaw := 0.0
var accel := 0.0
var engine_w := 90.0    # rad/s
var wheel_w := 0.0
var gear := 0           # 0 = punto muerto
var shift_timer := 0.0
var tire_temp := 0.15
var slip := 0.0
var transfer := 0.0
var stalled := false
var broken := false
var cut := false
var _pull := 0.0
var _acc := 0.0
var _ax := 0.0

static func spec_for(car_id: String, car_parts: Dictionary, curve: PackedFloat32Array, engine_inertia: float, clutch_grip: float, limiter: float) -> Dictionary:
	var c := Catalog.car(car_id)
	var peak := 0.0
	for t in curve: peak = maxf(peak, t)
	var gb := Catalog.part(car_parts["gearbox"])
	var ti := Catalog.part(car_parts["tires"])
	return {"mass": float(c["mass"]) + 75.0, "front": c["front"], "wb": c["wheelbase"], "cg": c["cg"], "cda": c["cda"], "r": c["wheel_r"],
		"mu": ti["mu"], "heat": ti["heat"], "transfer": Catalog.part(car_parts["suspension"])["transfer"],
		"ratios": gb["ratios"], "shift": gb["shift"], "final": Catalog.part(car_parts["diff"])["ratio"],
		"curve": curve, "je": engine_inertia, "clutch_cap": Catalog.engine(c["engine"])["price_mult"] * 128.0 * clutch_grip,
		"limiter": limiter, "drag_tq": peak * 0.16}

## Suma el estado de frenos, cubiertas, suspensión y filtros.
static func with_state(s: Dictionary, e: Dictionary) -> Dictionary:
	s["mu"] *= e["grip"]
	s["transfer"] = e["transfer"]
	s["brake_f"] = e["brake_f"]
	s["brake_r"] = e["brake_r"]
	s["pull"] = e["pull"]
	var c: PackedFloat32Array = s["curve"].duplicate()
	for i in c.size(): c[i] *= e["power"] if c[i] > 0.0 else 1.0
	s["curve"] = c
	return s

static func synth_curve(hp: float, hp_rpm: float) -> PackedFloat32Array:
	var c := PackedFloat32Array()
	var tq := hp * 7024.0 / hp_rpm
	for i in range(0, EngineModel.MAX_RPM + 1, EngineModel.STEP):
		var u := i / hp_rpm
		var shape := 1.0 + 0.34 * (1.0 - u) - 0.62 * pow(maxf(0.0, 0.72 - u), 2) * 2.4
		if u > 1.0: shape = 1.0 - 2.6 * pow(u - 1.0, 1.35)
		c.append(maxf(tq * shape, -30.0))
	return c

func _init(p_spec := {}) -> void:
	spec = p_spec

func rpm() -> float: return engine_w * 9.5493
func kmh() -> float: return v * 3.6
func ratio() -> float: return 0.0 if gear == 0 else spec["ratios"][gear - 1] * spec["final"]

## Qué tan bien se eligió el momento de subir un cambio, contra las vueltas ideales:
## [nombre, cuánto dura el cambio]. En el momento justo la palanca entra más rápido.
static func shift_quality(r: float, ideal: float) -> Array:
	var k := r / ideal
	if k >= 0.955 and k <= 1.03: return ["Perfecto", 0.7]
	if k >= 0.89 and k <= 1.07: return ["Bien", 1.0]
	return ["Temprano" if k < 1.0 else "Tarde", 1.3]

## Sube un cambio con la demora que corresponde. Devuelve la calificación, o "" si no subió.
func shift_up(ideal: float) -> String:
	var g := gear
	var q := shift_quality(rpm(), ideal)
	shift(1)
	if gear == g or shift_timer <= 0.0: return ""
	shift_timer *= q[1]
	return q[0]

func shift(dir: int) -> void:
	var g := clampi(gear + dir, 0, spec["ratios"].size())
	if g != gear:
		if clutch < 0.9 and (gear != 0 or v > 1.0): shift_timer = spec["shift"]
		gear = g

func engine_torque(w: float) -> float:
	var r := w * 9.5493
	var curve: PackedFloat32Array = spec["curve"]
	var f := clampf(r / EngineModel.STEP, 0.0, curve.size() - 1.001)
	var i := int(f)
	var wot := lerpf(curve[i], curve[i + 1], f - i)
	var closed: float = -spec["drag_tq"] * (0.35 + r / 6000.0)
	var th := throttle if shift_timer <= 0.0 else 0.0
	if r < 950.0: th = maxf(th, clampf((950.0 - r) / 350.0, 0.0, 0.5))
	if cut: th = 0.0
	return lerpf(closed, wot, th)

func grip() -> float:
	## La goma rinde más caliente, hasta que se pasa de temperatura.
	var h := 1.0 - pow((tire_temp - 0.72) / 0.72, 2)
	return spec["mu"] * (1.0 + spec["heat"] * h)

func advance(dt: float) -> void:
	_acc += dt
	while _acc >= DT:
		_acc -= DT
		_step()

func _step() -> void:
	var m: float = spec["mass"]
	var r: float = spec["r"]
	var gr := ratio()
	if shift_timer > 0.0: shift_timer -= DT
	# Limitador con histéresis
	if rpm() > spec["limiter"]: cut = true
	elif rpm() < spec["limiter"] - 180.0: cut = false
	# Embrague
	var pedal := clutch
	if shift_timer > 0.0: pedal = 1.0
	if auto_clutch and gear != 0 and rpm() < 1500.0:
		pedal = maxf(pedal, clampf((1500.0 - rpm()) / 600.0, 0.0, 1.0))
	var tc := 0.0
	if gear != 0:
		tc = spec["clutch_cap"] * pow(1.0 - pedal, 1.6) * tanh((engine_w - wheel_w * gr) / 5.0)
	# Motor
	var te := 0.0
	if not stalled and not broken: te = engine_torque(engine_w)
	elif engine_w > 0.0: te = -spec["drag_tq"] * (3.0 if broken else 1.0)
	engine_w = maxf(0.0, engine_w + (te - tc) / spec["je"] * DT)
	if rpm() < 320.0: stalled = true
	# Peso en el eje trasero (propulsión trasera)
	transfer = lerpf(transfer, m * accel * spec["cg"] / spec["wb"] * spec["transfer"], DT * 7.0)
	var nr := clampf(m * G * (1.0 - spec["front"]) + transfer, m * G * 0.2, m * G)
	var nf := m * G - nr
	# Cubierta: fuerza según patinamiento, con pico cerca del 12 %
	slip = (wheel_w * r - v) / maxf(absf(v), 3.0)
	var s := slip / 0.12
	var shape := 2.0 * s / (1.0 + s * s) if absf(s) < 1.0 else signf(s) * maxf(0.74, 1.0 - 0.055 * (absf(s) - 1.0))
	var fx := grip() * nr * shape
	# Ruedas traseras
	var jw := 2.4 + 0.06 * gr * gr
	var tw := tc * gr * 0.93 - fx * r
	var brk: float = 0.0 if line_lock else brake * 1500.0 * spec.get("brake_r", 1.0)
	wheel_w += tw / jw * DT
	if brk > 0.0: wheel_w = move_toward(wheel_w, 0.0, brk / jw * DT)
	# Chasis
	var resist: float = 0.5 * AIR * spec["cda"] * v * v + 0.013 * m * G * clampf(v, 0.0, 1.0)
	_ax = (fx - resist) / m
	var fb := maxf(brake, 1.0 if line_lock else 0.0) * minf(1.15, spec.get("brake_f", 1.0)) * nf / m
	if v < 0.05 and fb > absf(_ax):
		_ax = 0.0
		v = 0.0
	else:
		_ax -= fb * signf(v)
	accel = _ax
	v = maxf(0.0, v + _ax * DT)
	x += v * cos(yaw) * DT
	# Rumbo: patinando, la cola se va y hay que corregir con el volante
	var spin := clampf(absf(slip) - 0.2, 0.0, 1.5)
	_pull = sin(x * 0.11 + 0.8) * spin * 0.10
	yaw += (steer * 0.09 * clampf(v / 6.0, 0.0, 1.0) + _pull * clampf(v / 4.0, 0.0, 1.0) - yaw * 0.35) * DT
	yaw = clampf(yaw, -0.5, 0.5)
	y += v * sin(yaw) * DT
	# Temperatura de cubiertas
	var heat := absf(fx * (wheel_w * r - v)) * 1.6e-6
	tire_temp = clampf(tire_temp + (heat - (tire_temp - 0.15) * 0.012) * DT, 0.0, 1.4)

func snapshot() -> Dictionary: ## estado mínimo para la red
	return {"x": x, "y": y, "v": v, "yaw": yaw, "rpm": rpm(), "gear": gear, "slip": slip, "wheel": wheel_w}
