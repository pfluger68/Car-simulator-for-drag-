class_name DynoChart
extends Control
## Par y potencia en dos gráficos apilados que comparten el eje de vueltas.

const TQ := Color("3987e5")
const HP := Color("d95926")

var curve := PackedFloat32Array()
var best := PackedFloat32Array()  # corrida anterior, para comparar
var limit := 0.0                  # hasta dónde llegó la medición
var max_rpm := 7000.0
var _hover := -1.0

func _ready() -> void:
	mouse_exited.connect(func(): _hover = -1.0; queue_redraw())

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_hover = e.position.x
		queue_redraw()

func sample(c: PackedFloat32Array, rpm: float) -> float:
	var f := clampf(rpm / EngineModel.STEP, 0.0, c.size() - 1.001)
	return lerpf(c[int(f)], c[int(f) + 1], f - int(f))

func _draw() -> void:
	var gap := 46.0
	var h := (size.y - gap - 34.0) / 2.0
	_plot(Rect2(56, 34, size.x - 76, h - 34), "Par motor (Nm)", TQ, false, false)
	_plot(Rect2(56, h + gap + 12, size.x - 76, h - 34), "Potencia (cv)", HP, true, true)

func _val(c: PackedFloat32Array, rpm: float, power: bool) -> float:
	var t := sample(c, rpm)
	return t * rpm / 7024.0 if power else t

func _plot(r: Rect2, title: String, col: Color, power: bool, axis: bool) -> void:
	var f := UI.font()
	var top := 1.0
	for c in [curve, best]:
		if c.size() == 0: continue
		for rpm in range(1000, int(max_rpm), 250): top = maxf(top, _val(c, rpm, power))
	var step: float = [10, 20, 25, 50, 100, 200, 250][0]
	for s in [10, 20, 25, 50, 100, 200, 250]:
		step = s
		if top / s <= 4.0: break
	top = ceilf(top * 1.04 / step) * step
	var X := func(rpm: float) -> float: return r.position.x + (rpm - 1000.0) / (max_rpm - 1000.0) * r.size.x
	var Y := func(v: float) -> float: return r.end.y - clampf(v / top, 0.0, 1.05) * r.size.y
	draw_string(UI.font("SemiBold"), Vector2(r.position.x - 48, r.position.y - 16), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI.INK)
	var v := 0.0
	while v <= top + 0.1:
		draw_line(Vector2(r.position.x, Y.call(v)), Vector2(r.end.x, Y.call(v)), Color(1, 1, 1, 0.16 if v == 0.0 else 0.07), 1.0)
		draw_string(f, Vector2(r.position.x - 50, Y.call(v) + 6), str(int(v)), HORIZONTAL_ALIGNMENT_RIGHT, 42, 16, UI.DIM)
		v += step
	if axis:
		for k in range(1, int(max_rpm / 1000.0) + 1):
			draw_string(f, Vector2(X.call(k * 1000.0) - 30, r.end.y + 22), str(k * 1000), HORIZONTAL_ALIGNMENT_CENTER, 60, 16, UI.DIM)
		draw_string(f, Vector2(r.position.x, r.end.y + 42), "Vueltas por minuto", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, UI.DIM)
	for q in [[best, Color(1, 1, 1, 0.28), max_rpm], [curve, col, limit]]:
		if q[0].size() == 0: continue
		var pts := PackedVector2Array()
		var peak := [0.0, 0.0]
		var rpm := 1000.0
		while rpm <= minf(q[2], max_rpm):
			var val := _val(q[0], rpm, power)
			if val > peak[1]: peak = [rpm, val]
			pts.append(Vector2(X.call(rpm), Y.call(maxf(val, 0.0))))
			rpm += 50.0
		if pts.size() < 2: continue
		draw_polyline(pts, q[1], 2.0, true)
		if q[0] == curve and limit >= max_rpm - 60.0:
			var p := Vector2(X.call(peak[0]), Y.call(peak[1]))
			draw_circle(p, 6.0, UI.PANEL)
			draw_circle(p, 4.5, col)
			draw_string(UI.font("SemiBold"), Vector2(clampf(p.x - 80, r.position.x, r.end.x - 160), p.y - 10), "%d a %d" % [int(peak[1]), int(peak[0])], HORIZONTAL_ALIGNMENT_CENTER, 160, 18, UI.INK)
	if _hover > r.position.x and _hover < r.end.x and curve.size() > 0 and limit >= max_rpm - 60.0:
		var rpm: float = 1000.0 + (_hover - r.position.x) / r.size.x * (max_rpm - 1000.0)
		var val := _val(curve, rpm, power)
		draw_line(Vector2(_hover, r.position.y), Vector2(_hover, r.end.y), Color(1, 1, 1, 0.3), 1.0)
		draw_circle(Vector2(_hover, Y.call(val)), 4.5, col)
		var tx := clampf(_hover + 10, r.position.x, r.end.x - 150)
		draw_rect(Rect2(tx, r.end.y - 34, 150, 26), UI.BG)
		draw_string(f, Vector2(tx + 8, r.end.y - 15), "%d a %d rpm" % [int(val), int(rpm)], HORIZONTAL_ALIGNMENT_LEFT, 140, 18, UI.INK)
