class_name RaceHud
extends Control
## Cuentavueltas, velocidad, marcha, cubiertas y semáforo.

var car: VehicleSim
var race: DragRace
var lane := 0
var shift_rpm := 5000.0
var mode := 0
var place := ""   # en un torneo: puesto durante la carrera
var _word := ""
var _word_t := 0.0

func praise(q: String) -> void:
	_word = q
	_word_t = 1.0

func _process(d: float) -> void:
	_word_t = maxf(0.0, _word_t - d)
	queue_redraw()

func _draw() -> void:
	if car == null: return
	var c := Vector2(size.x - 190, size.y - 180)
	var top := ceilf(car.spec["limiter"] / 1000.0 + 0.3) * 1000.0
	var a0 := deg_to_rad(140)
	var sweep := deg_to_rad(260)
	var A := func(r: float) -> float: return a0 + sweep * clampf(r / top, 0.0, 1.0)
	draw_circle(c, 156, Color("101213d8"))
	draw_arc(c, 142, A.call(shift_rpm), A.call(top), 40, UI.RED, 9, true)
	draw_arc(c, 142, A.call(shift_rpm * 0.955), A.call(minf(shift_rpm * 1.03, top)), 24, UI.GREEN, 13, true) # momento justo
	for k in range(0, int(top / 500) + 1):
		var a: float = A.call(k * 500.0)
		var d := Vector2(cos(a), sin(a))
		draw_line(c + d * (126 if k % 2 == 0 else 134), c + d * 146, UI.INK, 3 if k % 2 == 0 else 1.5, true)
		if k % 2 == 0: draw_string(UI.font("SemiBold"), c + d * 106 + Vector2(-15, 8), str(k / 2), HORIZONTAL_ALIGNMENT_CENTER, 30, 24, UI.INK)
	var n: float = A.call(car.rpm())
	var nd := Vector2(cos(n), sin(n))
	draw_line(c - nd * 20, c + nd * 130, UI.YELLOW if car.rpm() < shift_rpm else UI.RED, 4, true)
	draw_circle(c, 11, UI.INK)
	draw_string(UI.font("Bold"), c + Vector2(-60, 86), "N" if car.gear == 0 else str(car.gear), HORIZONTAL_ALIGNMENT_CENTER, 120, 62, UI.INK)
	draw_string(UI.font(), c + Vector2(-60, 118), "%d km/h" % int(car.kmh()), HORIZONTAL_ALIGNMENT_CENTER, 120, 26, UI.INK)
	if mode != 1 and race.phase >= DragRace.TREE:
		var up: bool = car.gear > 0 and car.gear < car.spec["ratios"].size() and car.rpm() > shift_rpm * 0.955
		if up and car.shift_timer <= 0.0 and car.v > 1.0:
			draw_circle(c + Vector2(0, -206), 34, UI.GREEN if car.rpm() <= shift_rpm * 1.03 else UI.RED)
			draw_string(UI.font("Bold"), c + Vector2(-34, -192), "E", HORIZONTAL_ALIGNMENT_CENTER, 68, 42, Color("101213"))
		elif _word_t > 0.0: draw_string(UI.font("Bold"), c + Vector2(-150, -188), _word, HORIZONTAL_ALIGNMENT_CENTER, 300, 46, Color({"Perfecto": UI.GREEN, "Bien": UI.INK}.get(_word, UI.YELLOW), minf(1.0, _word_t * 2.0)))
	# Temperatura de cubiertas: óptimo marcado
	var bx := Rect2(size.x - 620, size.y - 62, 230, 14)
	draw_rect(bx.grow(3), Color("101213d8"))
	draw_rect(Rect2(bx.position + Vector2(bx.size.x * 0.42, 0), Vector2(bx.size.x * 0.24, bx.size.y)), Color("6cc07a66"))
	draw_rect(Rect2(bx.position + Vector2(clampf(car.tire_temp / 1.3, 0, 1) * bx.size.x - 2, -4), Vector2(4, 22)), UI.INK)
	draw_string(UI.font(), bx.position + Vector2(0, -12), "Cubiertas: %s" % ("frías" if car.tire_temp < 0.5 else "a punto" if car.tire_temp < 0.9 else "pasadas"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UI.INK)
	if car.slip > 0.25 and car.v > 0.5: draw_string(UI.font("Bold"), bx.position + Vector2(0, -44), "Patina", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UI.YELLOW)
	if place != "": draw_string(UI.font("Bold"), Vector2(size.x - 330, 70), place, HORIZONTAL_ALIGNMENT_RIGHT, 300, 48, UI.YELLOW)
	# Semáforo
	if race.phase >= DragRace.TREE and race.since_green() < 1.2:
		var t := Vector2(size.x / 2, 60)
		draw_rect(Rect2(t - Vector2(34, 24), Vector2(68, 268)), Color("101213e0"))
		for k in 3: draw_circle(t + Vector2(0, 14 + k * 52), 21, Color("ffb21a") if race.ambers() > k else Color("3a2f18"))
		var foul: bool = race.lanes[lane]["foul"]
		draw_circle(t + Vector2(0, 172), 21, Color("35e06a") if race.since_green() >= 0 and not foul else Color("17301e"))
		draw_circle(t + Vector2(0, 220), 17, Color("ff3b28") if foul else Color("33191a"))
