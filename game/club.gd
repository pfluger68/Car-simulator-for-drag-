class_name Club
extends Control
## Copas, colección, logros, temporada y Muro, en una ventana sobre el taller.

const PAGES := ["Copas", "Colección", "Logros", "Temporada", "Muro"]
const CLASS := {"comun": "Comunes", "clasico": "Clásicos", "coleccion": "De colección", "alta": "Alta gama"}

var g: Garage
var career: Career
var page := ""
var post := ""    # publicación abierta en el Muro
var draft := ""   # comentario a medio escribir
var _tabs := {}
var _body: VBoxContainer
var _scroll: ScrollContainer

static func open(parent: Control, garage: Garage, at := "Copas") -> Club:
	for o in parent.get_children(): if o is Club: o.queue_free()
	var c := Club.new()
	c.g = garage
	c.career = garage.career
	c.page = at
	parent.add_child(c)
	return c

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var v := UI.panel(self, Control.PRESET_CENTER, Rect2(-720, -420, 1440, 840))
	var top := HBoxContainer.new()
	var grp := ButtonGroup.new()
	for p in PAGES:
		var b := UI.button(p, func(): show_page(p))
		b.toggle_mode = true
		b.button_group = grp
		b.add_theme_font_size_override("font_size", 24)
		top.add_child(b)
		_tabs[p] = b
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	top.add_child(UI.button("Cerrar (Esc)", close, true))
	v.add_child(top)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 12)
	_scroll.add_child(_body)
	show_page(page)

func close() -> void: queue_free()

func _input(e: InputEvent) -> void:
	if g.main.has_node("Reporte"): return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		if page == "Muro" and post != "":
			post = ""
			refresh()
		else: close()
		get_viewport().set_input_as_handled()

func show_page(p: String) -> void:
	page = p
	post = ""
	_tabs[p].button_pressed = true
	refresh()
	_scroll.scroll_vertical = 0

func refresh() -> void:
	if not is_inside_tree(): return
	UI.clear(_body)
	if career.demo and page != "Muro": _p("Estás en la prueba libre. Acá se ve todo, pero el progreso se anota sólo en tu partida.", UI.YELLOW)
	match page:
		"Copas": _cups()
		"Colección": _album()
		"Logros": _goals()
		"Temporada": _season()
		"Muro": _wall() if post == "" else _wall_post()

func _p(t: String, col := UI.DIM, size := 21) -> Label:
	var l := UI.label(t, size, col, "Medium", true)
	_body.add_child(l)
	return l

func _h(t: String, to: Control = null) -> void: (to if to else _body).add_child(UI.label(t, 27, UI.YELLOW, "Bold"))

func _grid(cols: int) -> GridContainer:
	var q := GridContainer.new()
	q.columns = cols
	q.add_theme_constant_override("h_separation", 12)
	q.add_theme_constant_override("v_separation", 12)
	_body.add_child(q)
	return q

func _card(to: Control, w: float, border := UI.LINE) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.sb(Color("2a2e31"), border, 10))
	p.custom_minimum_size.x = w
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	to.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	return v

static func bar(k: float, col := UI.YELLOW) -> Control:
	var b := ProgressBar.new()
	b.max_value = 1.0
	b.step = 0.001
	b.value = k
	b.show_percentage = false
	b.custom_minimum_size.y = 8
	b.add_theme_stylebox_override("background", UI.sb(Color("16181a"), Color(0, 0, 0, 0), 0))
	b.add_theme_stylebox_override("fill", UI.sb(col, Color(0, 0, 0, 0), 0))
	return b

## --- Copas ---

func _cups() -> void:
	_p("Cada copa tiene tres categorías de cuatro fechas. Podés repetir una fecha las veces que quieras. Copas ganadas: %d de %d. Estás con el %s." % [Cups.trophies(career), Cups.LIST.size() * 3, career.car_name()], UI.INK)
	var q := _grid(3)
	for c in Cups.LIST:
		var won := Cups.won(career, c["id"])
		var open := Cups.open(career, c)
		var why := Cups.block(career, c)
		var v := _card(q, 440, UI.YELLOW if open and why == "" and won < Cups.RACES else UI.LINE)
		var head := HBoxContainer.new()
		var t := UI.label(c["name"], 25, UI.INK if open else UI.DIM, "Bold")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(t)
		for i in 3: head.add_child(UI.label("●", 24, [Color("c07a3e"), Color("c5cbd0"), UI.YELLOW][i] if won >= (i + 1) * Cups.DATES else Color("44494c")))
		v.add_child(head)
		v.add_child(UI.label(c["text"], 19, UI.DIM, "Medium", true))
		if not open:
			v.add_child(UI.label(why, 19, UI.DIM, "Medium", true))
			continue
		v.add_child(bar(won / float(Cups.RACES)))
		if won >= Cups.RACES:
			v.add_child(UI.label("✓  Completa", 21, UI.GREEN, "SemiBold"))
			if why == "": v.add_child(UI.button("Repetir la final  %s" % UI.money(Cups.prize(c["id"], Cups.RACES - 1, true)), func(): _run(c["id"], Cups.RACES - 1)))
			continue
		var f := Cups.foe(c["id"], won)
		v.add_child(UI.label("%s, fecha %d de %d: %s, %s, hace %s s" % [Cups.TIERS[won / Cups.DATES], won % Cups.DATES + 1, Cups.DATES, f["name"], Catalog.car(f["car"])["name"], UI.num(f["et"], 1)], 20, UI.INK, "Medium", true))
		if why == "": v.add_child(UI.button("Correr por %s" % UI.money(Cups.prize(c["id"], won)), func(): _run(c["id"], won), true))
		else:
			v.add_child(UI.label(why, 19, UI.YELLOW, "Medium", true))
			for k in career.own_cars():
				if k != career.car_id and Cups.fits(c, career.model(k)) and career.out_block(k) == "" and not career.demo:
					v.add_child(UI.button("Usar el %s" % career.car_name(k), func():
						g._use_car(k)
						refresh()))
					break

func _run(id: String, n: int) -> void:
	if career.out_block(career.car_id) != "": # se desarmó algo con esta lista abierta
		refresh()
		return
	career.save()
	g.main.show_cup(id, n)

## --- Colección ---

static func thumb(model: String) -> Texture2D:
	var f := "res://assets/album/%s.webp" % model
	return load(f) if ResourceLoader.exists(f) else null

func _album() -> void:
	_p("Un auto entra al álbum cuando lo tenés con la chapa al %d %% o más y listo para salir. Queda para siempre, aunque después lo vendas. Llevás %d de %d." % [int(Goals.BODY * 100), Goals.album_size(career), Goals.models().size()], UI.INK)
	for cls in ["coleccion", "alta", "clasico", "comun"]:
		_h("%s, %d de %d" % [CLASS[cls], Goals.album_size(career, cls), Goals.models(cls).size()])
		var q := _grid(6)
		for m in Goals.models(cls):
			var got := Goals.has(career, m)
			var v := _card(q, 218, UI.GREEN if got else UI.LINE)
			var t := TextureRect.new()
			t.texture = thumb(m)
			t.custom_minimum_size = Vector2(196, 110)
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			t.modulate = Color.WHITE if got else Color(0.16, 0.17, 0.18)
			v.add_child(t)
			v.add_child(UI.label(Catalog.car(m)["name"], 19, UI.INK if got else UI.DIM, "SemiBold", true))
			var key := ""
			for k in career.own_cars(): if career.model(k) == m: key = k
			v.add_child(UI.label("✓  Día %d" % int(career.stats["album"][m]) if got else Goals.lacks(career, key) if key != "" else "Sin encontrar", 17, UI.GREEN if got else UI.YELLOW if key != "" else UI.DIM, "Medium", true))
			if key != "" and not career.demo:
				if key == career.car_id: v.add_child(UI.label("En el elevador", 17, UI.DIM))
				else: v.add_child(UI.button("Traer al elevador", func():
					g._use_car(key)
					refresh()))

## --- Logros ---

func _goals() -> void:
	_p("%d de %d logros. Los premios se cobran solos." % [career.stats["goals"].size(), Goals.LIST.size()], UI.INK)
	var q := _grid(3)
	for o in Goals.LIST:
		var ok := Goals.done(career, o[0])
		var n := Goals.target(o[0], o[3])
		var k := mini(Goals.progress(career, o[0]), n)
		var v := _card(q, 440, UI.GREEN if ok else UI.LINE)
		var h := HBoxContainer.new()
		var t := UI.label(("✓  " if ok else "") + o[1], 23, UI.GREEN if ok else UI.INK, "Bold")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		h.add_child(UI.label(UI.money(o[4]), 21, UI.DIM if ok else UI.YELLOW, "SemiBold"))
		v.add_child(h)
		v.add_child(UI.label(o[2] + ("" if ok or n == 1 else ": %d de %d" % [k, n]), 19, UI.DIM, "Medium", true))
		if not ok and n > 1: v.add_child(bar(k / float(n)))

## --- Temporada ---

func _season() -> void:
	var s := Season.state(career)
	var t := Season.table(career)
	var pos := Season.place(t)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	_body.add_child(top)
	for q in [["División", Season.DIVISIONS[s["div"]]], ["Puesto", "%d de %d" % [pos, t.size()]], ["Puntos", str(s["pts"])], ["Cierra en", "%d día%s" % [Season.days_left(), "" if Season.days_left() == 1 else "s"]]]:
		var v := _card(top, 200)
		v.add_child(UI.label(q[0], 19, UI.DIM))
		v.add_child(UI.label(q[1], 32, UI.INK, "Bold"))
	_p("Temporada de %s. El primer día de cada mes todos vuelven a cero. Los %d primeros suben de división y cobran premio. Nadie baja." % [Season.label(s["id"]), Season.UP], UI.INK)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	_body.add_child(h)
	var a := VBoxContainer.new()
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.add_theme_constant_override("separation", 2)
	h.add_child(a)
	_h("Tabla de la división", a)
	a.add_child(UI.label("Los demás son pilotos de la computadora.", 18, UI.DIM))
	for i in t.size(): _place(a, i + 1, t[i], str(t[i]["pts"]), i < Season.UP)
	var b := VBoxContainer.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_constant_override("separation", 6)
	var mb := MarginContainer.new() # aire para la barra de desplazamiento
	mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mb.add_theme_constant_override("margin_right", 16)
	h.add_child(mb)
	mb.add_child(b)
	_h("Entre amigos", b)
	var fr := Season.friends(career)
	if fr.size() == 1: b.add_child(UI.label("Cuando juegues en una sala con amigos, aparecen acá con sus puntos del mes.", 20, UI.DIM, "Medium", true))
	else: for i in fr.size(): _place(b, i + 1, fr[i], "%s, %d" % [Season.DIVISIONS[int(fr[i]["div"])], int(fr[i]["pts"])], false)
	_h("Cómo se suman puntos", b)
	for q in [["Fecha de copa ganada", "20"], ["Final de categoría", "60"], ["Auto nuevo al álbum", "40"], ["Rival nuevo vencido", "25"], ["Picada en línea ganada", "15"], ["Encargo entregado", "12"], ["Publicar en el Muro", "10"], ["Correr en línea o repetir una carrera ganada", "5"]]: UI.row(b, q[0], q[1])
	_h("Premio a fin de mes", b)
	for q in [["Primero", 1], ["Segundo", 2], ["Tercero", 3], ["Cuarto y quinto", 4]]: UI.row(b, q[0], UI.money(Season.prize(q[1], s["div"])))
	if not career.stats["season_log"].is_empty():
		_h("Meses anteriores", b)
		for o in career.stats["season_log"].slice(0, 6): UI.row(b, Season.label(int(o["id"])), "%s, puesto %d" % [Season.DIVISIONS[int(o["div"])], int(o["pos"])])

func _place(to: Control, n: int, r: Dictionary, right: String, up: bool) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.sb(Color("4a431f") if r.has("me") else Color("2a2e31") if n % 2 else Color("24282a"), Color(0, 0, 0, 0), 4))
	var h := HBoxContainer.new()
	p.add_child(h)
	var l := UI.label(str(n), 20, UI.GREEN if up else UI.DIM, "Bold")
	l.custom_minimum_size.x = 30
	h.add_child(l)
	var f := Flag.make(r["country"], 18)
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(f)
	var nm := UI.label(r["name"], 20, UI.YELLOW if r.has("me") else UI.INK, "SemiBold")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nm)
	h.add_child(UI.label(right, 20, UI.INK, "SemiBold"))
	to.add_child(p)

static func month_end(parent: Control, s: Dictionary) -> void:
	var over := ColorRect.new()
	over.name = "FinDeMes"
	over.color = Color(0, 0, 0, 0.6)
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(over)
	var v := UI.panel(over, Control.PRESET_CENTER, Rect2(-280, -190, 560, 10))
	v.add_child(UI.label("Terminó " + Season.label(s["id"]), 36, UI.INK, "Bold"))
	UI.row(v, "División", Season.DIVISIONS[s["div"]])
	UI.row(v, "Puesto", "%d de %d" % [s["pos"], Season.FOES + 1])
	UI.row(v, "Puntos", str(s["pts"]))
	if s["prize"] > 0: UI.row(v, "Premio", UI.money(s["prize"]), UI.YELLOW)
	v.add_child(UI.label("Subís a la división %s." % Season.DIVISIONS[s["div"] + 1] if s["up"] else "Seguís en la misma división y todos arrancan de cero.", 23, UI.GREEN if s["up"] else UI.INK, "SemiBold", true))
	v.add_child(UI.button("Empezar el mes", func(): over.queue_free(), true))

## --- Muro ---

func _likes(p: Dictionary) -> String: return "%d me gusta, %d comentario%s" % [p["likes"].size(), p["comments"].size(), "" if p["comments"].size() == 1 else "s"]

func _author(to: Control, p: Dictionary) -> void:
	var h := HBoxContainer.new()
	var f := Flag.make(p["country"], 16)
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(f)
	h.add_child(UI.label(p["author"] + (" (computadora)" if p.has("compu") else ", vos" if p.get("mine", false) else ""), 18, UI.YELLOW if p.get("mine", false) else UI.DIM, "SemiBold"))
	to.add_child(h)

func _picture(id: String, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Wall.photo(id)
	t.custom_minimum_size = size
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return t

func _wall() -> void:
	Wall.load_all()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	_body.add_child(h)
	var tx := UI.label("Mostrá tu auto y comentá los de tus amigos. Lo que publicás les llega cuando están en la misma sala, y queda guardado en la PC de cada uno.", 21, UI.INK, "Medium", true)
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tx)
	h.add_child(UI.button("Publicar el %s" % career.car_name(), func():
		close()
		Photo.open(g), true))
	var q := _grid(4)
	for p in Wall.posts:
		var v := _card(q, 332, UI.YELLOW if p.get("mine", false) else UI.LINE)
		var pic := _picture(p["id"], Vector2(310, 174))
		pic.mouse_filter = Control.MOUSE_FILTER_STOP
		pic.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pic.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: open_post(p["id"]))
		v.add_child(pic)
		v.add_child(UI.label(p["title"], 22, UI.INK, "Bold", true))
		_author(v, p)
		var foot := HBoxContainer.new()
		var l := UI.label(_likes(p), 18, UI.DIM)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(l)
		foot.add_child(UI.button("Ver", func(): open_post(p["id"])))
		v.add_child(foot)

func open_post(id: String) -> void:
	post = id
	draft = ""
	refresh()
	_scroll.scroll_vertical = 0

func _wall_post() -> void:
	var p := Wall.find(post)
	if p.is_empty():
		post = ""
		_wall()
		return
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	_body.add_child(h)
	var a := VBoxContainer.new()
	h.add_child(a)
	a.add_child(_picture(post, Vector2(880, 495)))
	a.add_child(UI.label(p["title"], 34, UI.INK, "Bold", true))
	_author(a, p)
	if p["text"] != "": a.add_child(UI.label(p["text"], 22, UI.INK, "Medium", true))
	a.add_child(UI.label("%s%s%s" % [Catalog.car(p["model"])["name"], ", %d cv" % int(p["hp"]) if p["hp"] > 0 else "", ", mejor tiempo %s s" % UI.num(p["et"]) if p["et"] > 0 else ""], 20, UI.DIM))
	var b := VBoxContainer.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b)
	var me := career.profile_name()
	var row := HBoxContainer.new()
	b.add_child(row)
	row.add_child(UI.button("Volver al Muro", func():
		post = ""
		refresh()))
	if not p.get("mine", false):
		var on: bool = me in p["likes"]
		row.add_child(UI.button("Te gusta" if on else "Me gusta", func():
			Wall.like(post, me, not on)
			g.main.net.react(post, "unlike" if on else "like")
			refresh(), on))
	row.add_child(UI.confirm("Borrar" if p.get("mine", false) else "Quitar", "¿Seguro?", func():
		Wall.remove(post)
		post = ""
		refresh()))
	b.add_child(UI.label(_likes(p) + (": " + ", ".join(p["likes"].slice(0, 6)) if not p["likes"].is_empty() else ""), 19, UI.DIM, "Medium", true))
	for c in p["comments"]:
		var v := _card(b, 380)
		v.add_child(UI.label("%s%s, %s" % [c["who"], " (computadora)" if c.has("compu") else "", Wall.ago(c["date"])], 17, UI.DIM, "SemiBold"))
		v.add_child(UI.label(c["text"], 20, UI.INK, "Medium", true))
	var line := LineEdit.new()
	line.name = "Comentario"
	line.placeholder_text = "Escribí un comentario"
	line.max_length = Wall.COMMENT
	line.text = draft
	line.text_changed.connect(func(t): draft = t)
	b.add_child(line)
	var send := func(_t := ""):
		var c := Wall.comment(post, me, line.text)
		if c.is_empty(): return
		draft = ""
		g.main.net.react(post, "comment", c["text"], c["date"])
		refresh()
	line.text_submitted.connect(send)
	b.add_child(UI.button("Comentar", func(): send.call(), true))
