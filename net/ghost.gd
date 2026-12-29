class_name Ghost
extends RefCounted
## Auto de otro jugador: guarda los últimos estados que llegaron por red y los
## muestra con 100 ms de retraso para que se muevan parejo.

const DELAY := 0.1
const FIELDS := 10
var buf: Array = []

static func pack(c: VehicleSim, t: float) -> PackedFloat32Array:
	# El tiempo va en milisegundos, partido en dos, para no perder precisión en 32 bits
	var ms := int(t * 1000.0)
	return PackedFloat32Array([ms / 65536, ms % 65536, c.x, c.v, c.y, c.yaw, c.rpm(), c.gear, c.slip, c.throttle])

static func valid(p: PackedFloat32Array) -> bool:
	if p.size() != FIELDS: return false
	for f in p: if not is_finite(f): return false
	return absf(p[2]) < 3000.0 and p[3] >= 0.0 and p[3] < 200.0 and p[6] < 15000.0

func push(p: PackedFloat32Array) -> void:
	var t := (p[0] * 65536.0 + p[1]) / 1000.0
	if not buf.is_empty() and t <= buf[-1][0]: return
	buf.append([t, p])
	if buf.size() > 30: buf.pop_front()

func at(now: float) -> PackedFloat32Array:
	if buf.is_empty(): return PackedFloat32Array()
	var t := now - DELAY
	for i in range(buf.size() - 1, 0, -1):
		if buf[i - 1][0] <= t and t <= buf[i][0]:
			var k := inverse_lerp(buf[i - 1][0], buf[i][0], t)
			var out: PackedFloat32Array = buf[i][1].duplicate()
			for f in [2, 3, 4, 5, 6, 8, 9]: out[f] = lerpf(buf[i - 1][1][f], buf[i][1][f], k)
			return out
	var last: Array = buf[-1] if t > buf[-1][0] else buf[0]
	var o: PackedFloat32Array = last[1].duplicate()
	if t > last[0]: o[2] += o[3] * minf(t - last[0], 0.35) # se estima si se corta la señal
	return o

func apply(c: VehicleSim, now: float) -> void:
	var p := at(now)
	if p.is_empty(): return
	c.accel = lerpf(c.accel, clampf((p[3] - c.v) * 120.0, -12, 14), 0.08)
	c.x = p[2]
	c.v = p[3]
	c.y = p[4]
	c.yaw = p[5]
	c.engine_w = p[6] / 9.5493
	c.gear = clampi(int(p[7]), 0, 5)
	c.slip = p[8]
	c.throttle = p[9]
	c.wheel_w = c.v / c.spec["r"] + c.slip * maxf(c.v, 3.0) / c.spec["r"]
