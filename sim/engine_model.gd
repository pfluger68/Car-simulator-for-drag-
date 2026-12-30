class_name EngineModel
## Convierte un armado en curva de par y en daño. Modelo de valores medios:
## par = llenado x energía x rendimiento térmico - fricción.

const STEP := 250
const MAX_RPM := 10500
const OCTANE := 98.0

static func _p(b: EngineBuild, type: String, key: String, fallback: float) -> float:
	return float(b.item_part(type).get(key, fallback))

## Régimen al que se ahoga cada restricción; se combinan como resistencias en serie.
static func choke_rpm(b: EngineBuild) -> float:
	var ref: float = b.def()["redline_ref"] * 1.3 * (1.0 + 0.6 * sport(b))
	var r := 0.0
	for t in [["head", 0.42], ["carb", 0.23], ["intake", 0.13], ["header", 0.22]]:
		r += t[1] / pow(_p(b, t[0], "flow", 1.0), 2)
	var bore_gain := pow(b.bore() / b.def()["bore"], 2)
	return ref / sqrt(r) / bore_gain

## Cuánto de fábrica está pensado para girar alto, de 0 a 1.
static func sport(b: EngineBuild) -> float: return float(b.def().get("sport", 0.0))

## Régimen que aguanta el encendido.
static func spark_rpm(b: EngineBuild) -> float: return _p(b, "distributor", "max_rpm", 5800.0) * maxf(1.0, b.def()["redline_ref"] / 5800.0)

static func effective_duration(b: EngineBuild) -> float:
	return _p(b, "cam", "duration", 208.0) + 40.0 * sport(b) - maxf(0.0, b.adjust["lash"] - 0.3) * 60.0

static func torque_peak_rpm(b: EngineBuild) -> float:
	## Más duración corre el par hacia arriba. Atrasar la leva también.
	var small: float = lerpf(1.0, 1.12, clampf((95.0 - b.def()["bore"]) / 10.0, 0.0, 1.0))
	return (2850.0 + (effective_duration(b) - 208.0) * 62.0 - b.adjust["cam_phase"] * 45.0) * small

static func ideal_jet(b: EngineBuild) -> float:
	var f := (_p(b, "head", "flow", 1.0) - 1.0) * 14.0 + (_p(b, "header", "flow", 1.0) - 1.0) * 12.0
	return 100.0 + f + (_p(b, "carb", "flow", 1.0) - 1.0) * 6.0

static func best_advance(b: EngineBuild) -> float:
	return clampf(36.0 - (b.compression() - 9.0) * 1.1 + (effective_duration(b) - 208.0) * 0.04, 24.0, 42.0)

## Mayor que 0 = detonación.
static func knock(b: EngineBuild, advance := -1.0) -> float:
	var adv: float = b.adjust["advance"] if advance < 0.0 else advance
	var alu: float = 0.6 if b.item_part("head").get("alu", false) else 0.0
	var limit := 10.3 + (OCTANE - 95.0) * 0.14 + alu + (_p(b, "spark_plugs", "heat", 1.0) - 1.0) * 3.0
	var load_cr := b.compression() + _p(b, "turbo", "boost", 0.0) * 3.2 - (effective_duration(b) - 208.0) * 0.022 + (adv - 34.0) * 0.11
	var lean: float = maxf(0.0, 1.0 - b.adjust["jet"] / ideal_jet(b)) * 6.0
	return maxf(0.0, load_cr + lean - limit)

static func safe_advance(b: EngineBuild) -> float:
	var a := best_advance(b)
	while a > 12.0 and knock(b, a) > 0.0:
		a -= 1.0
	return a

## Presión del turbo en bar: sube recién cuando hay gases para moverlo.
static func boost(b: EngineBuild, rpm: float) -> float:
	if not b.has_slot("turbo"): return 0.0
	return _p(b, "turbo", "boost", 0.0) / (1.0 + exp((_p(b, "turbo", "spool", 2500.0) - rpm) / 330.0))

static func float_rpm(b: EngineBuild) -> float:
	return _p(b, "valvetrain", "float_rpm", 1.0) * b.def()["redline_ref"] * (0.9 + 0.1 * b.health["valves"])

static func piston_speed(b: EngineBuild, rpm: float) -> float:
	return 2.0 * b.def()["stroke"] / 1000.0 * rpm / 60.0

## Régimen máximo que aguantan pistones y bielas con seguridad.
static func safe_rpm(b: EngineBuild) -> float:
	var by_speed: float = _p(b, "pistons", "speed", 18.0) * (1.0 + 0.28 * sport(b)) * 60.0 / (2.0 * b.def()["stroke"] / 1000.0)
	return minf(minf(by_speed, float_rpm(b)), spark_rpm(b))

static func sealing(b: EngineBuild) -> float:
	var s := _p(b, "rings", "seal", 0.96)
	s -= maxf(0.0, b.ring_gap() - b.ring_gap_spec()[1]) * 0.22
	s -= maxf(0.0, b.piston_clearance() - 0.09) * 0.9
	s -= (1.0 - b.health["rings"]) * 0.3 + (1.0 - b.health["valves"]) * 0.25 + (1.0 - b.health["gasket"]) * 0.4
	s -= (1.0 - b.type_quality("head")) * 0.45
	s -= maxf(0.0, b.head_warp() - EngineBuild.MAX_WARP) * 0.9
	if b.adjust["lash"] < 0.2: s -= (0.2 - b.adjust["lash"]) * 1.2
	return clampf(s, 0.0, 1.0)

static func friction_bar(b: EngineBuild, rpm: float) -> float:
	var k := rpm / 1000.0
	var f := 0.92 + 0.14 * k + 0.033 * k * k
	f *= _p(b, "oil_filter", "friction", 1.0) * (0.94 + 0.06 * _p(b, "pistons", "mass", 1.0))
	f += _p(b, "oil_pump", "drag", 0.0) + _p(b, "water_pump", "drag", 0.0)
	if b.main_clearance() < 0.025 or b.rod_clearance() < 0.025: f += 1.2
	return f

static func torque_at(b: EngineBuild, rpm: float) -> float:
	var disp := b.displacement() / 1000.0
	var tp := torque_peak_rpm(b)
	var dur := effective_duration(b)
	## Llenado: pico en tp, cae despacio a los lados, y se ahoga por caudal.
	var x := (rpm - tp) / (tp + 1300.0)
	var ve := (0.92 + (dur - 208.0) * 0.0022 + minf(choke_rpm(b) / b.def()["redline_ref"] - 1.3, 1.0) * 0.14) * (1.0 - (0.24 if x > 0.0 else 0.42) * x * x)
	ve += (_p(b, "header", "flow", 1.0) - 1.0) * 0.07 * exp(-pow((rpm - tp * 1.15) / 1500.0, 2))
	ve += 0.14 * sport(b) # cuatro válvulas por cilindro
	ve = maxf(ve, 0.15) * (1.0 + 0.8 * boost(b, rpm))
	ve /= pow(1.0 + pow(rpm / choke_rpm(b), 5.0), 0.25)
	var cr := maxf(b.compression(), 4.0)
	var eta := 0.605 * (1.0 - pow(cr, -0.4))
	var adv_err: float = b.adjust["advance"] - best_advance(b)
	eta *= maxf(0.4, 1.0 - 0.0007 * adv_err * adv_err)
	eta *= maxf(0.6, 1.0 - knock(b) * 0.05)
	var jr: float = b.adjust["jet"] / ideal_jet(b)
	eta *= clampf(1.0 - 4.5 * pow(jr - 1.0, 2) * (2.2 if jr < 1.0 else 1.0), 0.3, 1.0)
	eta *= 1.0 - clampf(absf(b.adjust["plug_gap"] - 0.8) - 0.15, 0.0, 0.5) * 0.3
	eta *= sealing(b)
	var spark := spark_rpm(b)
	eta *= 1.0 / (1.0 + exp((rpm - spark * 1.06) / 130.0))
	eta *= 1.0 / (1.0 + exp((rpm - float_rpm(b) * 1.07) / 160.0))
	eta *= 1.0 - _p(b, "timing_set", "scatter", 1.0) * 0.005
	var imep := ve * 1.184 * 2.95e6 * eta
	var bmep := imep - friction_bar(b, rpm) * 1e5
	return bmep * disp / (4.0 * PI)

static func curve(b: EngineBuild) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in range(0, MAX_RPM + 1, STEP):
		out.append(torque_at(b, maxf(i, 500.0)))
	return out

static func summary(b: EngineBuild) -> Dictionary:
	var c := curve(b)
	var r := {"curve": c, "tq": 0.0, "tq_rpm": 0, "hp": 0.0, "hp_rpm": 0, "safe_rpm": safe_rpm(b), "cr": b.compression(), "liters": b.displacement()}
	for i in range(4, c.size()):
		var hp := c[i] * i * STEP / 7024.0
		if c[i] > r["tq"]:
			r["tq"] = c[i]
			r["tq_rpm"] = i * STEP
		if hp > r["hp"]:
			r["hp"] = hp
			r["hp_rpm"] = i * STEP
	return r

static func inertia(b: EngineBuild) -> float:
	return b.def()["inertia"] * (0.45 + 0.55 * _p(b, "flywheel", "inertia", 1.0))

static func oil_pressure(b: EngineBuild, rpm: float) -> float: ## bar
	var c := maxf(maxf(b.main_clearance(), b.rod_clearance()), 0.02)
	return clampf(rpm / 1000.0 * 1.25 * _p(b, "oil_pump", "flow", 1.0) * pow(0.045 / c, 1.3), 0.0, 5.2)

## Daño por segundo a cada grupo con el motor a "rpm" y carga 0..1.
static func damage_rates(b: EngineBuild, rpm: float, load: float, accel_g := 0.0) -> Dictionary:
	var d := {"rings": 0.00004, "bearings": 0.00003, "valves": 0.00003, "gasket": 0.00002, "rods": 0.00001}
	var k := knock(b) * load
	var tq := maxf(0.0, torque_at(b, clampf(rpm, 500.0, MAX_RPM))) * load
	var spec_tq := b.displacement() * (78.0 if not b.has_slot("turbo") else 112.0)
	d["rings"] += k * 0.012 + maxf(0.0, b.ring_gap_spec()[0] - 0.02 - b.ring_gap()) * 0.35 * load
	var over := maxf(0.0, rpm / safe_rpm(b) - 1.0)
	d["valves"] += maxf(0.0, rpm / float_rpm(b) - 1.0) * 1.1
	if b.adjust["lash"] < 0.2: d["valves"] += (0.2 - b.adjust["lash"]) * 0.12 * load
	var need := 0.65 * rpm / 1000.0
	var oil := oil_pressure(b, rpm) * _p(b, "oil_filter", "film", 1.0) * b.oil_film
	oil *= 1.0 - clampf(accel_g - 0.55, 0.0, 0.8) * 0.5 * _p(b, "oil_pan", "surge", 1.0)
	var bl := minf(_p(b, "main_bearings", "load", 1.0), _p(b, "rod_bearings", "load", 1.0))
	d["bearings"] += maxf(0.0, need - oil) * 0.03 / bl + maxf(0.0, tq / spec_tq / bl - 1.35) * 0.02
	if b.dohc(): d["valves"] += (1.0 - b.type_quality("cam_caps")) * 0.06 * (0.2 + load)
	d["bearings"] += (1.0 - b.type_quality("main_caps")) * 0.08 * (0.2 + load)
	if b.main_clearance() < 0.022 or b.rod_clearance() < 0.022: d["bearings"] += 0.05
	var seal: float = _p(b, "head_gasket", "seal", 1.0) * b.type_quality("head")
	d["gasket"] += maxf(0.0, tq / spec_tq * (1.0 + k * 0.4) - seal * 1.42) * 0.09 + (1.0 - b.type_quality("head")) * 0.05 * load
	d["gasket"] += maxf(0.0, b.head_warp() - EngineBuild.MAX_WARP) * 0.06 * load
	var strength := minf(_p(b, "pistons", "strength", 1.0), _p(b, "crank", "strength", 1.0) * 1.15)
	d["rods"] += pow(over, 2) * 6.0 + maxf(0.0, tq / spec_tq / strength - 1.45) * 0.08
	d["rods"] += (1.0 - b.type_quality("rod_caps")) * 0.16 * (0.2 + load) * rpm / 5000.0
	return d

static func apply_damage(b: EngineBuild, rates: Dictionary, dt: float) -> void:
	for h in rates:
		b.health[h] = clampf(b.health[h] - rates[h] * dt, 0.0, 1.0)
