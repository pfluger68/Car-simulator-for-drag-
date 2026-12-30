class_name MapView
extends Control
## Mapa a pantalla completa. Un clic marca el destino.

var screen: WorldScreen

func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_STOP

func _process(_dt: float) -> void: queue_redraw()

func _scale() -> float: return minf(size.x, size.y) * 0.92 / (WorldMap.HALF * 2.0)
func to_px(p: Vector2) -> Vector2: return size / 2.0 + p * _scale()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT: screen.hud.goal = snap((e.position - size / 2.0) / _scale())
		elif e.button_index == MOUSE_BUTTON_RIGHT: screen.hud.goal = Vector2.INF
		accept_event()

func snap(p: Vector2) -> Vector2: ## engancha en un lugar conocido si se hace clic cerca
	for q in screen.map.pois:
		if q["id"] in screen.career.world["known"] and p.distance_to(q["pos"]) < 170.0: return q["pos"]
	return p.clamp(Vector2(-WorldMap.HALF, -WorldMap.HALF), Vector2(WorldMap.HALF, WorldMap.HALF))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("14171aee"))
	var half := WorldMap.HALF * _scale()
	draw_rect(Rect2(size / 2 - Vector2(half, half), Vector2(half, half) * 2), Color("3c4431"))
	draw_roads(self, screen.map, to_px, 1.0)
	var f := UI.font("Bold")
	for t in WorldMap.TOWNS:
		var w := f.get_string_size(t["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		var at := to_px(t["pos"] - Vector2(0, t["nz"] * WorldMap.BLOCK / 2.0)) + Vector2(-w / 2, -24)
		draw_string_outline(f, at, t["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, Color("14171a"))
		draw_string(f, at, t["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UI.INK)
	var m := get_local_mouse_position()
	var tip := ""
	for q in screen.map.pois:
		if not q["id"] in screen.career.world["known"]: continue
		var p := to_px(q["pos"])
		var home: bool = q["kind"] in ["taller", "pista"]
		draw_circle(p, 7.0, Color("14171a"))
		draw_circle(p, 5.0, UI.YELLOW if home else UI.INK)
		if m.distance_to(p) < 12.0 or q["kind"] == "taller": 
			var s: String = q["name"] if home else "%s, %s" % [WorldMap.KINDS[q["kind"]]["label"], q["name"]]
			var up: bool = q["id"] == "taller"
			draw_string_outline(f, p + Vector2(12, -6 if up else 6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 7, Color("14171a"))
			draw_string(f, p + Vector2(12, -6 if up else 6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI.YELLOW)
	draw_people(self, screen, to_px)
	var known: int = screen.career.world["known"].size()
	draw_string(f, Vector2(28, 48), "Mapa", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UI.INK)
	draw_string(UI.font(), Vector2(28, 78), "Lugares descubiertos: %d de %d" % [known, screen.map.pois.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.DIM)
	draw_string(UI.font(), Vector2(28, 104), "Clic marca un destino, clic derecho lo borra", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.DIM)
	draw_string(UI.font(), Vector2(28, 130), "M cierra el mapa", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.DIM)

static func draw_roads(c: Control, map: WorldMap, px: Callable, k: float) -> void:
	for kind in ["tierra", "calle", "ruta"]:
		for r in map.roads:
			if r["kind"] != kind: continue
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
	for j in s.career.world["jobs"]:
		if j["kind"] != "flete": continue
		var q := s.map.poi(j["to"] if j["loaded"] else j["from"])
		var g: Vector2 = px.call(q["pos"])
		c.draw_circle(g, 8, UI.GREEN)
		c.draw_string_outline(f, g + Vector2(12, 6), "Entregar" if j["loaded"] else "Cargar", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 7, Color("14171a"))
		c.draw_string(f, g + Vector2(12, 6), "Entregar" if j["loaded"] else "Cargar", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI.GREEN)
	var me: Vector2 = px.call(s.here())
	var yaw: float = s.feet["yaw"] if s.on_foot else s.car.yaw
	var d := Vector2(sin(yaw), cos(yaw))
	var n := Vector2(-d.y, d.x)
	c.draw_colored_polygon(PackedVector2Array([me + d * 13, me - d * 8 + n * 8, me - d * 4, me - d * 8 - n * 8]), UI.RED)
