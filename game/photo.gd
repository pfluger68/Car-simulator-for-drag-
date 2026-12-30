class_name Photo
extends Control
## Modo foto: esconde el taller, deja girar la cámara, saca la foto y la publica en el Muro.

var g: Garage
var layer: CanvasLayer
var shot: Image
var _box: Control
var _hint: Control
var _frame: Control

static func open(garage: Garage) -> Photo:
	if garage.busy: return null
	var p := Photo.new()
	p.g = garage
	var l := CanvasLayer.new()
	l.layer = 5
	garage.add_child(l)
	p.layer = l
	garage.set_tab("Autos")
	garage.ui.visible = false
	garage.car_view.open_hood(false)
	garage.dist_goal = 5.9
	garage.lift.go(0.0, true)
	garage.lift.show_frame(false) # sin columnas delante del auto
	l.add_child(p)
	return p

func _ready() -> void:
	theme = UI.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = Control.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(func():
		var s := _frame.size
		var w := minf(s.x, s.y * 16.0 / 9.0)
		var r := Rect2((s.x - w) / 2 + 6, (s.y - w * 9.0 / 16.0) / 2 + 6, w - 12, w * 9.0 / 16.0 - 12)
		_frame.draw_rect(r, Color(1, 1, 1, 0.5), false, 2.0))
	add_child(_frame)
	_bar()

func _bar() -> void:
	var v := UI.panel(self, Control.PRESET_CENTER_BOTTOM, Rect2(-420, -112, 840, 10))
	_hint = v.get_parent()
	v.add_child(UI.label("Arrastrá para girar. La rueda acerca y aleja.", 20, UI.DIM))
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(UI.button("Sacar la foto", take, true))
	var hood := UI.button("Abrir el capot", func(): pass)
	hood.toggle_mode = true
	hood.toggled.connect(func(on): g.car_view.open_hood(on))
	h.add_child(hood)
	var fov := UI.button("Ver de cerca", func(): pass)
	fov.toggle_mode = true
	fov.toggled.connect(func(on): g.cam.fov = 26 if on else 38)
	h.add_child(fov)
	h.add_child(UI.button("Volver", close))

func take() -> void:
	_hint.visible = false
	_frame.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	set_shot(get_viewport().get_texture().get_image())

func set_shot(im: Image) -> void:
	g.main.sound.fx("click")
	var jpg := Wall.pack_photo(im)
	shot = Image.new()
	shot.load_jpg_from_buffer(jpg)
	_box = ColorRect.new()
	_box.color = Color(0, 0, 0, 0.7)
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	var v := UI.panel(_box, Control.PRESET_CENTER, Rect2(-420, -400, 840, 10))
	v.add_child(UI.label("Publicar en el Muro", 34, UI.INK, "Bold"))
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(shot)
	t.custom_minimum_size = Vector2(800, 450)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(t)
	var title := LineEdit.new()
	title.name = "Titulo"
	title.max_length = Wall.TITLE
	title.placeholder_text = "Título, por ejemplo: %s de la abuela" % g.career.car_name()
	v.add_child(title)
	var text := LineEdit.new()
	text.name = "Texto"
	text.max_length = Wall.TEXT
	text.placeholder_text = "Contá qué le hiciste"
	v.add_child(text)
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(UI.button("Publicar", func(): publish(title.text, text.text, jpg), true))
	h.add_child(UI.button("Otra foto", func():
		_box.queue_free()
		_hint.visible = true
		_frame.visible = true))
	h.add_child(UI.button("Cancelar", close))
	title.grab_focus()

func publish(title: String, text: String, jpg: PackedByteArray) -> void:
	var p := Wall.publish(g.career, title, text, jpg)
	g.main.net.share_post(p)
	g.club_news()
	g.career.save()
	close()
	Club.open(g.ui, g, "Muro").open_post(p["id"])

func close() -> void:
	g.cam.fov = 38
	g.ui.visible = true
	g.set_tab("Autos")
	layer.queue_free()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
