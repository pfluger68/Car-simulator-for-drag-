class_name WorldHud
extends Control
## Velocímetro, hora, plata y mapa chico.

const R := 108.0
const ZOOM := 0.13 # píxeles por metro
var screen: WorldScreen
var goal := Vector2.INF
var _segs: Array = []
var _at := Vector2.INF

func _process(_dt: float) -> void:
	if goal != Vector2.INF and screen.here().distance_to(goal) < 45.0:
		goal = Vector2.INF
		screen.say("Llegaste al destino.")
	# Los tramos cercanos se juntan cada tanto y no en cada cuadro
	if _at == Vector2.INF or _at.distance_to(screen.here()) > 120.0:
		_at = screen.here()
		_segs = []
		for r in screen.map.roads:
			var pts: PackedVector2Array = r["pts"]
			for i in pts.size() - 1: if pts[i].distance_to(_at) < R / ZOOM + 180.0: _segs.append([pts[i], pts[i + 1], r["kind"]])
	queue_redraw()

func _text(p: Vector2, t: String, s: int, col := UI.INK, w := "Bold", right := false) -> void:
	var f := UI.font(w)
	if right: p.x -= f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 6, Color(0.05, 0.05, 0.06, 0.75))
	draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)

func _speed(car: RoadSim, br: Vector2) -> void:
	_text(br, "km/h", 24, UI.DIM, "Medium", true)
	_text(br - Vector2(56, 0), str(int(round(absf(car.v) * 3.6))), 84, UI.INK, "Bold", true)
	var g := "R" if car.gear < 0 else "N" if car.gear == 0 else str(car.gear)
	_text(br - Vector2(218, 0), g, 52, UI.YELLOW, "Bold", true)
	var top: float = car.spec["limiter"]
	var bar := Rect2(br + Vector2(-260, -88), Vector2(260, 8))
	draw_rect(bar, Color(0.05, 0.05, 0.06, 0.7))
	var k := clampf(car.rpm() / top, 0, 1)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, 8)), UI.RED if k > 0.9 else UI.INK)

func _draw() -> void:
	if screen.busy(): return
	var car := screen.car
	var br := size - Vector2(34, 30)
	if not screen.on_foot: _speed(car, br)
	var h := screen.hour()
	_text(Vector2(size.x - 34, 46), UI.money(screen.career.money), 32, UI.YELLOW, "Bold", true)
	_text(Vector2(size.x - 34, 76), "Día %d, %02d:%02d" % [int(screen.career.world["day"]) + 1, int(h), int(fmod(h, 1.0) * 6) * 10], 22, UI.INK, "Medium", true)
	var y := 112.0
	for j in screen.career.world["jobs"]:
		if j["kind"] != "flete": continue
		var q := screen.map.poi(j["to"] if j["loaded"] else j["from"])
		_text(Vector2(size.x - 34, y), ("Entregar en " if j["loaded"] else "Cargar en ") + q["name"], 20, UI.INK, "Medium", true)
		y += 26
	if screen.on_foot: _text(size - Vector2(34, 30), "A pie", 34, UI.INK, "Bold", true)
	# Mapa chico, orientado hacia donde mira la cámara
	var c := Vector2(34 + R, size.y - 34 - R)
	draw_circle(c, R + 3, UI.LINE)
	draw_circle(c, R, Color("343b2cf2"))
	var a := screen.cam_yaw + PI
	var px := func(p: Vector2) -> Vector2: return c + (p - screen.here()).rotated(a) * ZOOM
	for s in _segs:
		var p: Vector2 = px.call(s[0])
		var q: Vector2 = px.call(s[1])
		var cut := Geometry2D.segment_intersects_circle(p, q, c, R)
		var inside := p.distance_to(c) < R
		if not inside and q.distance_to(c) >= R: continue
		if not inside: p = p.lerp(q, cut) if cut >= 0.0 else p
		elif q.distance_to(c) >= R and cut >= 0.0: q = p.lerp(q, cut)
		draw_line(p, q, {"tierra": Color("a08a62"), "calle": Color("a5a59c"), "ruta": Color("e3d9bb")}[s[2]], {"tierra": 2.0, "calle": 2.5, "ruta": 4.0}[s[2]], true)
	for q in screen.map.pois:
		if not q["id"] in screen.career.world["known"]: continue
		var p: Vector2 = px.call(q["pos"])
		if p.distance_to(c) < R - 5: draw_circle(p, 5, UI.YELLOW if q["kind"] in ["taller", "pista"] else UI.INK)
	for j in screen.career.world["jobs"]:
		if j["kind"] == "flete": draw_circle(c + (px.call(screen.map.poi(j["to"] if j["loaded"] else j["from"])["pos"]) - c).limit_length(R - 8), 6, UI.GREEN)
	for id in screen.others:
		if not screen.others[id].has("pos"): continue
		draw_circle(c + (px.call(screen.others[id]["pos"]) - c).limit_length(R - 6), 6, Color("6fb7e8"))
	if goal != Vector2.INF:
		var p: Vector2 = c + (px.call(goal) - c).limit_length(R - 8)
		draw_circle(p, 7, UI.YELLOW)
		draw_circle(p, 3.5, Color("343b2c"))
		_text(c + Vector2(-R, -R - 14), "Destino a %s km" % UI.num(screen.here().distance_to(goal) / 1000.0, 1), 21, UI.YELLOW, "SemiBold")
	var yaw: float = screen.feet["yaw"] if screen.on_foot else car.yaw
	if screen.on_foot: draw_circle(px.call(screen.car.pos), 5, UI.RED.darkened(0.2))
	var d := Vector2(sin(yaw), cos(yaw)).rotated(a)
	var n := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([c + d * 11, c - d * 7 + n * 7, c - d * 3, c - d * 7 - n * 7]), UI.RED)
