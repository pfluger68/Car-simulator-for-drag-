class_name Profile
## Perfil del jugador: nombre y país. Va aparte de la partida, así no se pierde al empezar otra.

static var player := ""
static var country := ""
static var _from := ""

static func file() -> String: return Career.path.replace(".json", "_perfil.cfg")

static func load_file() -> void:
	if _from == file(): return
	_from = file()
	player = ""
	country = ""
	var f := ConfigFile.new()
	if f.load(file()) != OK: return
	player = Net.clean_text(f.get_value("perfil", "nombre", ""), Net.NAME_LEN)
	var c: Variant = f.get_value("perfil", "pais", "")
	country = c if c is String and Flag.NAMES.has(c) else ""

static func save_file() -> void:
	var f := ConfigFile.new()
	f.set_value("perfil", "nombre", player)
	f.set_value("perfil", "pais", country)
	f.save(file())

static func exists() -> bool:
	load_file()
	return player != ""

## Nombre y país. "done" se llama al guardar.
static func edit(box: Control, save_text: String, done: Callable, suggested := "") -> void:
	load_file()
	var draft := {"name": player if player != "" else suggested, "country": country}
	box.add_child(UI.label("Cómo te llamás en el juego", 20, UI.DIM))
	var l := LineEdit.new()
	l.name = "Apodo"
	l.text = draft["name"]
	l.placeholder_text = "Tu nombre o apodo"
	l.max_length = Net.NAME_LEN
	box.add_child(l)
	box.add_child(UI.label("De dónde sos", 20, UI.DIM))
	var picked := UI.label("", 21, UI.INK, "SemiBold")
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	var cells := {}
	var mark := func() -> void:
		picked.text = Flag.NAMES[draft["country"]]
		for c in cells: cells[c].add_theme_stylebox_override("normal", UI.sb(UI.YELLOW if c == draft["country"] else Color("2e3235"), UI.LINE, 4))
	for c in Flag.NAMES:
		var b := UI.button("", func():
			draft["country"] = c
			mark.call())
		b.tooltip_text = Flag.NAMES[c]
		b.custom_minimum_size = Vector2(47, 36)
		var f := Flag.make(c, 24)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.position = Vector2(5.5, 6)
		f.size = Vector2(36, 24)
		b.add_child(f)
		cells[c] = b
		g.add_child(b)
	box.add_child(g)
	box.add_child(picked)
	mark.call()
	var ok := UI.button(save_text, func():
		var n := Net.clean_text(l.text, Net.NAME_LEN)
		player = n if n != "" else "Piloto"
		country = draft["country"]
		save_file()
		done.call(), true)
	box.add_child(ok)
	l.text_submitted.connect(func(_t): ok.pressed.emit())
	l.grab_focus.call_deferred()

## Ventana con los datos y la edición, sobre cualquier pantalla.
static func popup(parent: Control, c: Career, done: Callable, editing := false, save_text := "Guardar perfil") -> void:
	var over := ColorRect.new()
	over.name = "Perfil"
	over.color = Color(0, 0, 0, 0.55)
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(over)
	var v := UI.panel(over, Control.PRESET_CENTER, Rect2(-270, -330, 540, 10))
	var close := func():
		over.queue_free()
		done.call()
	if editing or not exists():
		v.add_child(UI.label("Tu perfil", 36, UI.INK, "Bold"))
		edit(v, save_text, close, c.player_name if c and c.player_name != "Piloto" else "")
		v.add_child(UI.button("Volver", func(): over.queue_free()))
		return
	card(v, c)
	v.add_child(UI.button("Cambiar nombre o país", func():
		over.queue_free()
		popup(parent, c, done, true)))
	v.add_child(UI.button("Cerrar", close, true))

## Encabezado con bandera y los números de la carrera.
static func card(box: Control, c: Career) -> void:
	load_file()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.add_child(Flag.make(country, 40))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(UI.label(player if player != "" else "Piloto", 32, UI.INK, "Bold"))
	v.add_child(UI.label(Flag.NAMES[country], 19, UI.DIM))
	h.add_child(v)
	box.add_child(h)
	if c == null: return
	var s: Dictionary = c.stats
	UI.row(box, "Nivel", rank(c), UI.YELLOW)
	UI.row(box, "Mejor tiempo en 400 m", UI.num(c.best_et) + " s" if c.best_et > 0.0 else "sin correr")
	UI.row(box, "Velocidad más alta en la pista", "%d km/h" % int(s["top"]) if s["top"] > 0 else "sin correr")
	UI.row(box, "Picadas corridas y ganadas", "%d y %d" % [s["races"], s["wins"]])
	UI.row(box, "En línea, corridas y ganadas", "%d y %d" % [s["net_races"], s["net_wins"]])
	UI.row(box, "Rivales vencidos", "%d de %d" % [c.beaten, Catalog.rivals().size()])
	UI.row(box, "Clientes contentos", str(int(c.world.get("rep", 0))))
	UI.row(box, "Kilómetros manejados", UI.num(s["km"], 1))
	UI.row(box, "Lugares conocidos", "%d de %d" % [c.world["known"].size(), WorldMap.get_map().pois.size()])
	UI.row(box, "Autos propios", str(c.own_cars().size()))
	UI.row(box, "Días de juego", str(int(c.world["day"]) + 1))

static func rank(c: Career) -> String:
	var n: int = c.beaten * 2 + int(c.world.get("rep", 0)) + int(c.stats["net_wins"])
	return "Aprendiz" if n < 3 else "Mecánico" if n < 8 else "Piloto de barrio" if n < 15 else "Preparador" if n < 24 else "Leyenda de la ruta"
