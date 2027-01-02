class_name UI
## Estilo y piezas de interfaz compartidas.

const BG := Color("17191bf0")
const PANEL := Color("212426f4")
const LINE := Color("3b3f42")
const INK := Color("ece7da")
const DIM := Color("a5a59c")
const YELLOW := Color("f2c230")
const RED := Color("e8604c")
const GREEN := Color("6cc07a")

static var _fonts := {}
static func font(w := "Medium") -> Font:
	if not _fonts.has(w): _fonts[w] = load("res://assets/fonts/BarlowCondensed-%s.ttf" % w)
	return _fonts[w]

static func sb(col: Color, border := Color(0, 0, 0, 0), pad := 10, radius := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad + 4
	s.content_margin_right = pad + 4
	s.content_margin_top = pad * 0.7
	s.content_margin_bottom = pad * 0.7
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(1)
	return s

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 20
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", sb(PANEL, LINE, 12))
	t.set_stylebox("normal", "Button", sb(Color("2e3235"), LINE, 9))
	t.set_stylebox("hover", "Button", sb(Color("3a3f43"), Color("6b7074"), 9))
	t.set_stylebox("pressed", "Button", sb(YELLOW, YELLOW, 9))
	t.set_stylebox("hover_pressed", "Button", sb(YELLOW.lightened(0.15), YELLOW, 9))
	t.set_stylebox("disabled", "Button", sb(Color("232628"), Color("2d3032"), 9))
	t.set_stylebox("focus", "Button", sb(Color(0, 0, 0, 0), YELLOW, 9))
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color("1a1a18"))
	t.set_color("font_hover_pressed_color", "Button", Color("1a1a18"))
	t.set_color("font_disabled_color", "Button", Color("6d706f"))
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("separation", "HBoxContainer", 8)
	t.set_stylebox("slider", "HSlider", sb(Color("3b3f42"), Color(0, 0, 0, 0), 2))
	t.set_stylebox("grabber_area", "HSlider", sb(YELLOW.darkened(0.25), Color(0, 0, 0, 0), 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(YELLOW, Color(0, 0, 0, 0), 2))
	return t

static func label(text: String, size := 20, col := INK, w := "Medium", wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_override("font", font(w))
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_NONE
	if primary:
		b.add_theme_stylebox_override("normal", sb(YELLOW, YELLOW, 9))
		b.add_theme_stylebox_override("hover", sb(YELLOW.lightened(0.2), YELLOW, 9))
		b.add_theme_color_override("font_color", Color("1a1a18"))
		b.add_theme_color_override("font_hover_color", Color("1a1a18"))
		b.add_theme_font_override("font", font("Bold"))
	return b

## Botón que pide un segundo clic antes de hacer algo que no se deshace.
static func confirm(text: String, ask: String, cb: Callable) -> Button:
	var b := button(text, func(): pass)
	b.pressed.connect(func():
		if b.has_meta("sure"): cb.call()
		else:
			b.set_meta("sure", true)
			b.text = ask)
	return b

static func panel(parent: Control, preset: int, rect: Rect2) -> VBoxContainer:
	## rect: posición relativa al ancla y tamaño (0 = estirar)
	var p := PanelContainer.new()
	parent.add_child(p)
	p.set_anchors_preset(preset)
	p.position = rect.position
	p.offset_left = rect.position.x
	p.offset_top = rect.position.y
	p.offset_right = rect.end.x
	p.offset_bottom = rect.end.y
	var v := VBoxContainer.new()
	p.add_child(v)
	return v

static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

static func row(parent: Control, a: String, b: String, col := INK) -> void:
	var h := HBoxContainer.new()
	var l := label(a, 19, DIM, "Medium", true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(label(b, 20, col, "SemiBold"))
	parent.add_child(h)

## Renglón con casilla: tildada en verde si ya está hecho.
static func tick(parent: Control, text: String, done: bool) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 9)
	var box := Panel.new()
	box.custom_minimum_size = Vector2(22, 22)
	box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var s := sb(Color(GREEN, 0.22) if done else Color(0, 0, 0, 0.25), GREEN if done else DIM, 0)
	s.set_border_width_all(2)
	box.add_theme_stylebox_override("panel", s)
	if done:
		var v := Line2D.new()
		v.points = PackedVector2Array([Vector2(5, 11), Vector2(9.5, 16), Vector2(17, 6)])
		v.width = 3.0
		v.default_color = GREEN
		v.antialiased = true
		box.add_child(v)
	h.add_child(box)
	var l := label(text, 20, GREEN if done else INK, "Medium", true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	parent.add_child(h)

static func money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + "$ " + s + out

static func num(v: float, d := 2) -> String:
	return (("%." + str(d) + "f") % v).replace(".", ",")
