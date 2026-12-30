class_name Roam
extends RefCounted
## Auto de otro jugador en el mapa abierto, suavizado igual que en la pista.

const FIELDS := 10
var buf: Array = []

static func pack(c: RoadSim, t: float) -> PackedFloat32Array:
	var ms := int(t * 1000.0)
	return PackedFloat32Array([ms / 65536, ms % 65536, c.pos.x, c.pos.y, c.yaw, c.v, c.vy, c.rpm(), c.delta, c.throttle])

## A pie se manda con acelerador -1: posición y rumbo de la persona.
static func pack_walk(p: Vector2, yaw: float, v: float, t: float) -> PackedFloat32Array:
	var ms := int(t * 1000.0)
	return PackedFloat32Array([ms / 65536, ms % 65536, p.x, p.y, yaw, v, 0, 0, 0, -1])

static func valid(p: PackedFloat32Array) -> bool:
	if p.size() != FIELDS: return false
	for f in p: if not is_finite(f): return false
	return absf(p[2]) <= WorldMap.HALF + 5.0 and absf(p[3]) <= WorldMap.HALF + 5.0 and absf(p[5]) < 200.0 and p[7] >= 0.0 and p[7] < 15000.0

func push(p: PackedFloat32Array) -> void:
	var t := (p[0] * 65536.0 + p[1]) / 1000.0
	if not buf.is_empty() and t <= buf[-1][0]: return
	buf.append([t, p])
	if buf.size() > 30: buf.pop_front()

## {"pos", "yaw", "v", "rpm", "delta", "throttle", "age"} o vacío.
func at(now: float) -> Dictionary:
	if buf.is_empty(): return {}
	var t := now - Ghost.DELAY
	var a: Array = buf[0]
	var b: Array = buf[0]
	for i in range(buf.size() - 1, -1, -1):
		if buf[i][0] <= t:
			a = buf[i]
			b = buf[mini(i + 1, buf.size() - 1)]
			break
	var k := clampf(inverse_lerp(a[0], b[0], t), 0, 1) if b[0] > a[0] else 0.0
	if (a[1][9] < -0.5) != (b[1][9] < -0.5): k = 0.0 # al subir o bajar no se mezcla
	var p: PackedFloat32Array = a[1]
	var q: PackedFloat32Array = b[1]
	var pos := Vector2(p[2], p[3]).lerp(Vector2(q[2], q[3]), k)
	var yaw := lerp_angle(p[4], q[4], k)
	if a[0] == b[0] and t > a[0]: pos += Vector2(sin(yaw), cos(yaw)) * p[5] * minf(t - a[0], 0.35)
	return {"pos": pos, "yaw": yaw, "v": lerpf(p[5], q[5], k), "rpm": lerpf(p[7], q[7], k), "delta": lerpf(p[8], q[8], k), "throttle": p[9], "age": t - buf[-1][0]}
