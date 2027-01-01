class_name MainMenu
extends Node3D

var main: Node
var ui: Control
var _car: CarView
var _cam: Camera3D
var _t := 0.0
var _box: VBoxContainer
var _saved: Career
var _pick := "carancho"
var _spec: VBoxContainer

func _ready() -> void:
	Loading.step("Abriendo el taller", 0.1)
	Workshop.build(self)
	Loading.step("Entrando el auto", 0.6)
	_show_car("carancho", {"tires": "ti_semi", "rims": "ri_multi"})
	_cam = Camera3D.new()
	_cam.fov = 42
	add_child(_cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.theme = UI.theme()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	var shade := TextureRect.new() # para que el texto se lea contra la pared
	var gt := GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.set_color(0, Color(0.05, 0.06, 0.07, 0.86))
	gt.gradient.set_color(1, Color(0.05, 0.06, 0.07, 0.0))
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 860
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)
	_box = VBoxContainer.new()
	ui.add_child(_box)
	_box.position = Vector2(96, 190)
	_saved = Career.load_saved()
	home()

func _show_car(id: String, parts: Dictionary) -> void:
	if _car: _car.queue_free()
	_car = CarView.new()
	_car.position = Workshop.BAY
	add_child(_car)
	_car.setup(id, parts)

func _column(w := 330.0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.custom_minimum_size.x = w
	_box.add_child(v)
	return v

func home() -> void:
	UI.clear(_box)
	_box.position.y = 190
	_box.add_child(UI.label("Taller y Picada", 92, UI.INK, "Bold"))
	_box.add_child(UI.label("Arreglá, armá y pintá. Después, ganá en 400 metros.", 26, UI.DIM))
	var sp := Control.new()
	sp.custom_minimum_size.y = 18
	_box.add_child(sp)
	var v := _column()
	if _saved: v.add_child(UI.button("Continuar (%s)" % UI.money(_saved.money), func():
		main.career = _saved
		_enter(), true))
	if _saved: v.add_child(UI.confirm("Partida nueva", "Se borra la partida guardada. ¿Empezar?", _new_game))
	else: v.add_child(UI.button("Partida nueva", _new_game, true))
	v.add_child(UI.button("Prueba libre: ciudad, picada y más", trial))
	v.add_child(UI.button("Mi perfil", func(): Profile.popup(ui, _saved, func(): pass)))
	v.add_child(UI.button("Cómo se juega", func(): Help.open(ui)))
	v.add_child(UI.button("Opciones", _options))
	v.add_child(UI.button("Reportar un error (F8)", func(): Report.open(main)))
	if Report.crashed: v.add_child(UI.label("La última vez el juego se cerró de golpe. Si lo reportás, lo arreglamos.", 19, UI.YELLOW, "Medium", true))
	v.add_child(UI.button("Salir", func(): get_tree().quit()))

func _enter(tab := "Motor") -> void:
	main.welcome = true
	main.show_garage(tab)

func _new_game() -> void:
	var go := func():
		main.career = Career.from_scratch()
		main.career.save()
		_enter("Encargos")
	if Profile.exists(): go.call()
	else: Profile.popup(ui, null, go, true, "Empezar")

func _options() -> void:
	UI.clear(_box)
	_box.add_child(UI.label("Opciones", 56, UI.INK, "Bold"))
	var v := _column()
	Gfx.panel(v, get_viewport(), _options)
	v.add_child(UI.button("Volver", home))

## --- Prueba libre: elegir un auto y salir a probar ---

func trial() -> void:
	UI.clear(_box)
	_box.position.y = 60
	_box.add_child(UI.label("Prueba libre", 56, UI.INK, "Bold"))
	_box.add_child(UI.label("Elegí un auto prestado y salí, con plata de sobra para probar. Acá nada se guarda ni toca tu partida.", 23, UI.DIM))
	var top := HBoxContainer.new()
	top.custom_minimum_size.x = 430
	top.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_box.add_child(top)
	var find := LineEdit.new()
	find.placeholder_text = "Buscar por nombre"
	find.max_length = 24
	find.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(find)
	var kinds := OptionButton.new()
	for q in KINDS: kinds.add_item(q[0])
	top.add_child(kinds)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(430, 290)
	sc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(sc)
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(g)
	_fill(g, kinds, find)
	find.text_changed.connect(func(_t): _fill(g, kinds, find))
	kinds.item_selected.connect(func(_i): _fill(g, kinds, find))
	_spec = _column(430)
	var v := _column(430)
	v.add_child(UI.button("Recorrer la ciudad", func(): _try(func():
		var t: Dictionary = WorldMap.TOWNS[1]
		main.career.world.merge({"day": 0.3, "x": t["pos"].x - 46.0, "z": t["pos"].y + WorldMap.BLOCK * 0.5 + 2.6, "yaw": PI / 2}, true)
		main.show_world()), true))
	v.add_child(UI.button("Probar una picada", func(): _try(func(): main.show_race(clampi(_rival(), 0, 7))), true))
	v.add_child(UI.button("Practicar en línea con pilotos de la computadora", func(): _try(func():
		main.net.practice(main.career.profile())
		main.show_garage("En línea"))))
	v.add_child(UI.button("Entrar al taller con este auto", func(): _try(func(): main.show_garage())))
	v.add_child(UI.button("Volver", home))
	_choose(_pick)

const KINDS := [["Todos", ""], ["Comunes", "comun"], ["Clásicos", "clasico"], ["De colección", "coleccion"], ["Alta gama", "alta"]]

static func _plain(t: String) -> String:
	t = t.to_lower()
	for i in 7: t = t.replace("áéíóúüñ"[i], "aeiouun"[i])
	return t

func _fill(g: GridContainer, kinds: OptionButton, find: LineEdit) -> void:
	UI.clear(g)
	var kind: String = KINDS[maxi(kinds.selected, 0)][1]
	var want := _plain(find.text.strip_edges())
	var ids := Catalog.cars().keys().filter(func(k):
		var c := Catalog.car(k)
		return (kind == "" or c["class"] == kind) and (want == "" or want in _plain(c["name"])))
	ids.sort_custom(func(x, y): return Catalog.car(x)["name"].naturalnocasecmp_to(Catalog.car(y)["name"]) < 0)
	if ids.is_empty(): g.add_child(UI.label("No hay autos con ese nombre.", 20, UI.DIM))
	var grp := ButtonGroup.new()
	for id in ids:
		var b := UI.button(Catalog.car(id)["name"], func(): _choose(id))
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = id == _pick
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(b)

func _try(go: Callable) -> void:
	main.career = Career.trial(_pick)
	go.call()

func _hp(id: String) -> float: return EngineModel.summary(Career.trial(id).build())["hp"]

## Un rival con potencia por kilo parecida a la del auto elegido.
func _rival() -> int:
	var mine: float = _hp(_pick) / Catalog.car(_pick)["mass"]
	var best := 0
	for i in Catalog.rivals().size():
		var r: Dictionary = Catalog.rivals()[i]
		if absf(r["hp"] / Catalog.car(r["car"])["mass"] - mine) < absf(Catalog.rivals()[best]["hp"] / Catalog.car(Catalog.rivals()[best]["car"])["mass"] - mine): best = i
	return best

func _choose(id: String) -> void:
	_pick = id
	_show_car(id, {"tires": "ti_street", "rims": "ri_estrella"})
	UI.clear(_spec)
	var c := Catalog.car(id)
	UI.row(_spec, "Motor", Catalog.engine(c["engine"])["name"])
	UI.row(_spec, "Potencia y peso", "%d cv, %d kg" % [int(_hp(id)), int(c["mass"])])

func _process(dt: float) -> void:
	_t += dt
	var a := -0.62 + sin(_t * 0.09) * 0.3
	_cam.position = Workshop.BAY + Vector3(sin(a) * 7.0, 1.35, cos(a) * 5.7)
	_cam.look_at(Workshop.BAY + Vector3(0, 0.62, 0))
	_cam.h_offset = -1.35
