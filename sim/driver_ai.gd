class_name DriverAI
extends RefCounted
## Rival: larga, dosifica el acelerador y pasa cambios según su habilidad.

var car: VehicleSim
var skill := 0.5
var reaction := 0.2
var launch_rpm := 3000.0
var shift_rpm := 5000.0
var _t := 0.0
var _rng: RandomNumberGenerator
var _next := 0.0 # vueltas a las que va a cambiar esta vez

func _init(p_car: VehicleSim, p_skill: float, p_shift_rpm: float, rng: RandomNumberGenerator) -> void:
	car = p_car
	skill = p_skill
	shift_rpm = p_shift_rpm
	launch_rpm = clampf(p_shift_rpm * lerpf(0.5, 0.62, skill), 1800.0, 6500.0)
	_rng = rng
	_plan()
	reaction = clampf(rng.randfn(lerpf(0.32, 0.06, skill), 0.035), 0.008, 0.6)

## Cuanto menos hábil, más lejos del punto justo hace el cambio.
func _plan() -> void: _next = minf(shift_rpm * (1.0 + _rng.randf_range(-1.0, 0.5) * (1.0 - skill) * 0.22), car.spec["limiter"] - 60.0)

func update(dt: float, since_green: float) -> void:
	if since_green < reaction:
		car.clutch = 1.0
		if car.gear == 0: car.shift(1)
		car.brake = 1.0
		car.throttle = clampf((launch_rpm - car.rpm()) / 500.0, 0.0, 1.0)
		return
	_t += dt
	car.brake = 0.0
	car.clutch = move_toward(car.clutch, 0.0, dt / lerpf(0.55, 0.3, skill))
	var target := lerpf(0.42, 0.15, skill)
	var want := 1.0 if car.slip < target else clampf(1.0 - (car.slip - target) * 2.2, 0.25, 1.0)
	car.throttle = move_toward(car.throttle, want, dt * 9.0)
	if car.rpm() > _next and car.gear < car.spec["ratios"].size() and car.shift_timer <= 0.0 and car.slip < 0.5:
		car.shift_up(shift_rpm)
		_plan()
	car.steer = clampf(-car.yaw * 5.0 - car.y * 0.4, -1.0, 1.0)
