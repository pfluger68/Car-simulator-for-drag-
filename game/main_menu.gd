class_name MainMenu
extends Node3D

var main: Node
var _car: CarView
var _cam: Camera3D
var _t := 0.0

func _ready() -> void:
	Workshop.build(self)
	_car = CarView.new()
	_car.position = Workshop.BAY
	add_child(_car)
	_car.setup("carancho", {"tires": "ti_semi", "rims": "ri_multi"})
	var lift := Lift.new()
	lift.position = Workshop.BAY
	add_child(lift)
	_cam = Camera3D.new()
	_cam.fov = 34
	add_child(_cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.theme = UI.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var v := VBoxContainer.new()
	root.add_child(v)
	v.position = Vector2(96, 250)
	v.custom_minimum_size.x = 380
	v.add_child(UI.label("Taller y Picada", 92, UI.INK, "Bold"))
	v.add_child(UI.label("Armá el motor. Ajustalo bien. Ganá en 400 metros.", 26, UI.DIM))
	var sp := Control.new()
	sp.custom_minimum_size.y = 26
	v.add_child(sp)
	var saved := Career.load_saved()
	var opts := VBoxContainer.new()
	opts.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	opts.custom_minimum_size.x = 330
	v.add_child(opts)
	if saved:
		opts.add_child(UI.button("Continuar (%s)" % UI.money(saved.money), func():
			main.career = saved
			main.show_garage(), true))
	var start := func():
		main.career = Career.fresh()
		main.career.save()
		main.show_garage()
	if saved: opts.add_child(UI.confirm("Partida nueva", "Se borra la partida guardada. ¿Empezar?", start))
	else: opts.add_child(UI.button("Partida nueva", start, true))
	opts.add_child(UI.button("Gráficos", func():
		opts.visible = false
		_graphics(v, opts)))
	opts.add_child(UI.button("Salir", func(): get_tree().quit()))

func _graphics(v: Control, opts: Control) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(box)
	Gfx.panel(box, get_viewport(), func():
		box.queue_free()
		_graphics(v, opts))
	box.add_child(UI.button("Volver", func():
		box.queue_free()
		opts.visible = true))

func _process(dt: float) -> void:
	_t += dt
	var a := -0.62 + sin(_t * 0.09) * 0.3
	_cam.position = Workshop.BAY + Vector3(sin(a) * 6.0, 1.3, cos(a) * 5.6)
	_cam.look_at(Workshop.BAY + Vector3(0, 0.62, 0))
	_cam.h_offset = -1.35
