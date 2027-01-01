class_name MapView
extends Control
## Mapa a pantalla completa. Un clic marca el destino y la rueda acerca.

var screen: WorldScreen

var zoom := 1.0
var center := Vector2.ZERO
var _ground: Ground

## Fondo y caminos: son miles de puntos, así que se dibujan sólo cuando cambia la vista.
class Ground extends Control:
	func _draw() -> void:
		var m: MapView = get_parent()
		draw_rect(Rect2(Vector2.ZERO, size), Color("14171aee"))
		draw_rect(Rect2(m.to_px(-Vector2.ONE * WorldMap.HALF), Vector2.ONE * WorldMap.HALF * 2.0 * m._scale()), Color("3c4431"))
		MapView.draw_roads(self, m.screen.map, m.to_px, sqrt(m.zoom), m.screen.career.world)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ground = Ground.new()
	_ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.show_behind_parent = true
	add_child(_ground)

func _process(_dt: float) -> void: queue_redraw()

func _scale() -> float: return minf(size.x, size.y) * 0.92 / (WorldMap.HALF * 2.0) * zoom
func to_px(p: Vector2) -> Vector2: return size / 2.0 + (p - center) * _scale()
func from_px(p: Vector2) -> Vector2: return center + (p - size / 2.0) / _scale()

func _zoom(k: float, at: Vector2) -> void: ## lo que está bajo el cursor queda quieto
	var hold := from_px(at)
	zoom = clampf(zoom * k, 1.0, 7.0)
	var lim := Vector2.ONE * WorldMap.HALF * (1.0 - 1.0 / zoom)
	center = (hold - (at - size / 2.0) / _scale()).clamp(-lim, lim)
	_ground.queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT: screen.hud.goal = snap(from_px(e.position))
		elif e.button_index == MOUSE_BUTTON_RIGHT: screen.hud.goal = Vector2.INF
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom(1.25, e.position)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom(0.8, e.position)
		accept_event()

func snap(p: Vector2) -> Vector2: ## engancha en un lugar conocido si se hace clic cerca
	for q in screen.map.pois:
		if q["id"] in screen.career.world["known"] and p.distance_to(q["pos"]) < 12.0 / _scale(): return q["pos"]
	return p.clamp(Vector2(-WorldMap.HALF, -WorldMap.HALF), Vector2(WorldMap.HALF, WorldMap.HALF))

func _draw() -> void:
	var f := UI.font("Bold")
	var yard := screen.map.first_yard()
	var towns := 0
	for i in WorldMap.TOWNS.size():
		if not screen.map.town_known(i, screen.career.world): continue
		towns += 1
		var t: Dictionary = WorldMap.TOWNS[i]
		var w := f.get_string_size(t["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		var at := to_px(t["pos"] - Vector2(0, t["nz"] * WorldMap.BLOCK / 2.0)) + Vector2(-w / 2, -24)
		draw_string_outline(f, at, t["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, Color("14171a"))
		draw_string(f, at, t["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UI.INK)
	var m := get_local_mouse_position()
	var tip := ""
	for q in screen.map.pois:
		if not q["id"] in screen.career.world["known"]: continue
		var p := to_px(q["pos"])
		var home: bool = q["kind"] in ["taller", "pista"] or q["id"] == yard
		draw_circle(p, 7.0, Color("14171a"))
		draw_circle(p, 5.0, UI.YELLOW if home else UI.INK)
		if m.distance_to(p) < 12.0 or q["id"] in ["taller", yard]:
			var s: String = q["name"] if q["kind"] in ["taller", "pista"] else "%s, %s" % [WorldMap.KINDS[q["kind"]]["label"], q["name"]]
			var up: bool = q["id"] == "taller"
			var at := p + Vector2(12, -6 if up else 6)
			if q["id"] == yard: at.x = p.x - 12.0 - f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x # a la derecha está el taller
			draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 7, Color("14171a"))
			draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI.YELLOW)
	draw_people(self, screen, to_px)
	var known: int = screen.career.world["known"].size()
	draw_string(f, Vector2(28, 48), "Mapa", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UI.INK)
	draw_string(UI.font(), Vector2(28, 78), "Pueblos: %d de %d. Lugares: %d de %d" % [towns, WorldMap.TOWNS.size(), known, screen.map.pois.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.DIM)
	draw_string(UI.font(), Vector2(28, 104), "Clic marca un destino, clic derecho lo borra, la rueda acerca", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.DIM)
	draw_string(UI.font(), Vector2(28, 130), "M cierra el mapa", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.DIM)

static func draw_roads(c: Control, map: WorldMap, px: Callable, k: float, seen: Dictionary) -> void:
	for kind in ["tierra", "calle", "ruta"]:
		for r in map.roads:
			if r["kind"] != kind or not map.on_map(r, seen): continue
			var line := PackedVector2Array()
			var pts: PackedVector2Array = r["pts"]
			for i in range(0, pts.size(), 3): line.append(px.call(pts[i]))
			line.append(px.call(pts[-1]))
			if kind == "ruta": c.draw_polyline(line, Color("14171a"), 7.0 * k, true)
			c.draw_polyline(line, {"tierra": Color("8d7a58"), "calle": Color("a5a59c"), "ruta": Color("e3d9bb")}[kind], {"tierra": 1.5, "calle": 2.0, "ruta": 4.0}[kind] * k, true)

static func draw_people(c: Control, s: WorldScreen, px: Callable) -> void:
	if s.hud.goal != Vector2.INF:
		var g: Vector2 = px.call(s.hud.goal)
		c.draw_arc(g, 10, 0, TAU, 24, UI.YELLOW, 3.0, true)
		c.draw_circle(g, 3, UI.YELLOW)
	var f := UI.font("Bold")
	for id in s.others:
		if not s.others[id].has("pos"): continue
		var p: Vector2 = px.call(s.others[id]["pos"])
		c.draw_circle(p, 6, Color("6fb7e8"))
		c.draw_string(f, p + Vector2(10, 6), s.main.net.name_of(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("6fb7e8"))
	var me: Vector2 = px.call(s.here())
	var yaw: float = s.feet["yaw"] if s.on_foot else s.car.yaw
	var d := Vector2(sin(yaw), cos(yaw))
	var n := Vector2(-d.y, d.x)
	c.draw_colored_polygon(PackedVector2Array([me + d * 13, me - d * 8 + n * 8, me - d * 4, me - d * 8 - n * 8]), UI.RED)
