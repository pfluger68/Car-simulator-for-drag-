class_name Garage
extends Node3D
## Taller: armado interactivo del motor, rectificadora, puesta a punto,
## banco de pruebas, auto y picadas.

const TABS := ["Motor", "Rectificadora", "Puesta a punto", "Banco", "Auto", "Picadas", "Encargos", "En línea"]
const STAND := Vector3(0, 1.12, 0)
const FREE := ["rod_caps"]

var main: Node
var start_tab := "Motor"
var tab := ""
var career: Career
var stand: Node3D
var view: EngineView
var car_view: CarView
var cam: Camera3D
var orbit := Vector2(0.65, 0.42)
var dist := 1.75
var focus := STAND + Vector3(0, 0.12, 0)
var focus_goal := focus
var dist_goal := 1.75
var ui: Control
var side: VBoxContainer
var checklist: VBoxContainer
var left_panel: Control
var side_scroll: ScrollContainer
var tools: HBoxContainer
var bottom: Control
var guide: Label
var toast: Label
var money: Label
var hover: Label
var tab_btns := {}
var selected := ""
var tool := "wrench"
var wrench_nm := 50.0
var nm_label: Label
var flipped := false
var dragged := 0.0
var drag := false
var dyno := {}
var chart: DynoChart
var busy := false
var last_curve := PackedFloat32Array()

func _ready() -> void:
	career = main.career
	Workshop.build(self)
	_build_stand()
	cam = Camera3D.new()
	cam.fov = 38
	cam.near = 0.03
	add_child(cam)
	_build_ui()
	set_tab(start_tab)
	main.net.changed.connect(_net_changed)
	main.net.notice.connect(func(t): say(t))
	main.net.set_where("taller", career.profile())

func b() -> EngineBuild: return career.build()

func _build_stand() -> void:
	var red := Geo.mat("paint_cast", Color("7d2a20"))
	var frame := Node3D.new()
	add_child(frame)
	frame.name = "Soporte"
	for s in [-1.0, 1.0]:
		frame.add_child(Geo.inst(Geo.box(0.07, 0.07, 1.0, 0.008), red, Geo.at(s * 0.32, 0.1, -0.3)))
		for z in [-0.78, 0.18]: frame.add_child(Geo.inst(Geo.cyl(0.05, 0.035), Geo.mat("rubber"), Geo.at(s * 0.32, 0.05, z, Vector3(0, 0, 90))))
	frame.add_child(Geo.inst(Geo.box(0.72, 0.07, 0.07, 0.008), red, Geo.at(0, 0.1, -0.72)))
	frame.add_child(Geo.inst(Geo.box(0.08, 1.06, 0.08, 0.008), red, Geo.at(0, 0.62, -0.72)))
	frame.add_child(Geo.inst(Geo.cyl(0.045, 0.2), Geo.mat("steel"), Geo.at(0, STAND.y, -0.68, Vector3(90, 0, 0))))
	stand = Node3D.new()
	stand.position = STAND
	add_child(stand)
	view = EngineView.new()
	stand.add_child(view)
	view.setup(b())
	for k in 4: # brazos: toman el block por la campana
		var a := PI / 4 + PI / 2 * k
		if sin(a) < 0: continue
		stand.add_child(Geo.inst(Geo.tube([Vector3(0, 0, -0.6), Vector3(cos(a) * 0.1, sin(a) * 0.1, -0.5), Vector3(cos(a) * 0.155, sin(a) * 0.12 + 0.03, -view.length / 2 - 0.02)], 0.014), red))

## --- Interfaz ---

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.theme = UI.theme()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_stylebox_override("panel", UI.sb(UI.BG, Color(0, 0, 0, 0), 10, 0))
	ui.add_child(top)
	var h := HBoxContainer.new()
	top.add_child(h)
	var grp := ButtonGroup.new()
	for t in TABS:
		var bt := UI.button(t, func(): set_tab(t))
		bt.toggle_mode = true
		bt.button_group = grp
		h.add_child(bt)
		tab_btns[t] = bt
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(gap)
	money = UI.label("", 28, UI.YELLOW, "Bold")
	h.add_child(money)
	h.add_child(UI.button("Salir a la ruta", func():
		if busy: return
		career.save()
		main.show_world(), true))
	h.add_child(UI.button("Guardar y salir", func():
		if busy: return
		career.save()
		main.show_menu()))
	var lv := UI.panel(ui, Control.PRESET_LEFT_WIDE, Rect2(14, 76, 270, -212))
	left_panel = lv.get_parent()
	lv.add_child(UI.label("Armado", 26, UI.INK, "Bold"))
	var ls := ScrollContainer.new()
	ls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(ls)
	checklist = VBoxContainer.new()
	checklist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	checklist.add_theme_constant_override("separation", 1)
	ls.add_child(checklist)
	var rv := UI.panel(ui, Control.PRESET_RIGHT_WIDE, Rect2(-404, 76, 390, -90))
	side_scroll = ScrollContainer.new()
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(side_scroll)
	side = VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_scroll.add_child(side)
	var bv := UI.panel(ui, Control.PRESET_BOTTOM_WIDE, Rect2(14, -124, -432, 110))
	bottom = bv.get_parent()
	guide = UI.label("", 25, UI.YELLOW, "SemiBold", true)
	bv.add_child(guide)
	tools = HBoxContainer.new()
	bv.add_child(tools)
	_build_tools()
	toast = UI.label("", 24, UI.INK, "SemiBold")
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.position = Vector2(-300, 84)
	toast.custom_minimum_size.x = 560
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_stylebox_override("normal", UI.sb(UI.BG, UI.LINE, 10))
	toast.visible = false
	ui.add_child(toast)
	hover = UI.label("", 19, UI.INK)
	hover.add_theme_stylebox_override("normal", UI.sb(UI.BG, UI.LINE, 5))
	hover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover.visible = false
	ui.add_child(hover)

func _build_tools() -> void:
	var g := ButtonGroup.new()
	for t in [["wrench", "Torquímetro"], ["impact", "Llave neumática"]]:
		var bt := UI.button(t[1], func(): tool = t[0])
		bt.toggle_mode = true
		bt.button_group = g
		bt.button_pressed = t[0] == tool
		tools.add_child(bt)
	tools.add_child(UI.button("−", func(): _set_nm(wrench_nm - 5)))
	nm_label = UI.label("", 23, UI.INK, "SemiBold")
	nm_label.custom_minimum_size.x = 76
	nm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tools.add_child(nm_label)
	tools.add_child(UI.button("+", func(): _set_nm(wrench_nm + 5)))
	tools.add_child(UI.button("Girar motor (R)", func(): flip(not flipped)))
	tools.add_child(UI.button("Que lo haga el ayudante (%s)" % UI.money(Career.HELPER_COST), _helper))
	var a := UI.button("Guía", func(): pass)
	a.toggle_mode = true
	a.button_pressed = career.assist
	a.toggled.connect(func(on):
		career.assist = on
		refresh())
	tools.add_child(a)
	_set_nm(wrench_nm)

func _set_nm(v: float) -> void:
	wrench_nm = clampf(v, 5, 160)
	nm_label.text = "%d Nm" % int(wrench_nm)

func say(text: String, bad := false) -> void:
	toast.text = text
	toast.add_theme_color_override("font_color", UI.RED if bad else UI.INK)
	toast.visible = true
	toast.modulate.a = 1.0
	if toast.has_meta("tw") and toast.get_meta("tw"): toast.get_meta("tw").kill()
	var tw := create_tween()
	toast.set_meta("tw", tw)
	tw.tween_interval(3.2)
	tw.tween_property(toast, "modulate:a", 0.0, 0.5)

func set_tab(t: String) -> void:
	if busy: 
		tab_btns[tab].button_pressed = true
		return
	tab = t
	tab_btns[t].button_pressed = true
	selected = ""
	var on_car := t in ["Auto", "Picadas", "Encargos", "En línea"]
	stand.visible = not on_car
	get_node("Soporte").visible = not on_car
	if on_car: _show_car()
	elif car_view:
		car_view.queue_free()
		car_view = null
	if on_car:
		focus_goal = Vector3(0, 0.6, 0)
		dist_goal = 6.4
		orbit = Vector2(0.75, 0.24)
	else:
		focus_goal = STAND + Vector3(0, 0.12, 0)
		dist_goal = 1.75 + (b().cylinders() - 4) * 0.06
	left_panel.visible = t in ["Motor", "Rectificadora"]
	bottom.visible = t == "Motor"
	if t != "Motor": flip(false)
	refresh()

func _show_car() -> void:
	if car_view: car_view.queue_free()
	car_view = CarView.new()
	add_child(car_view)
	car_view.setup(career.model(), career.car()["parts"], career.color(), career.car()["body"])
	car_view.mount_engine(b())
	car_view.open_hood(tab == "Auto", false)

func refresh() -> void:
	money.text = UI.money(career.money)
	UI.clear(side)
	view.hide_ghost()
	match tab:
		"Motor": _panel_engine()
		"Rectificadora": _panel_machine()
		"Puesta a punto": _panel_tune()
		"Banco": _panel_dyno()
		"Auto": _panel_car()
		"Picadas": _panel_races()
		"Encargos": _panel_jobs()
		"En línea": _panel_online()
	if left_panel.visible: _fill_checklist()

func _title(t: String, sub := "") -> void:
	side.add_child(UI.label(t, 30, UI.INK, "Bold", true))
	if sub != "": side.add_child(UI.label(sub, 19, UI.DIM, "Medium", true))

func _head(t: String) -> void:
	var l := UI.label(t, 22, UI.YELLOW, "SemiBold")
	side.add_child(l)

func _fill_checklist() -> void:
	UI.clear(checklist)
	var step := b().next_step()
	for s in b().slots():
		var id: String = s["id"]
		var on := b().has_slot(id)
		var open := b().can_place(id)
		var mark := "·"
		var col := Color("6d706f")
		if on:
			var tight: bool = b().next_bolt(id).is_empty()
			mark = "✓" if tight else "!"
			col = UI.GREEN if tight else UI.YELLOW
		elif open:
			mark = "+"
			col = UI.INK
		var bt := Button.new()
		bt.flat = true
		bt.focus_mode = Control.FOCUS_NONE
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bt.text = "%s  %s" % [mark, s["label"]]
		bt.add_theme_font_size_override("font_size", 18)
		var active: bool = id == selected or (career.assist and selected == "" and step.get("slot", "") == id)
		bt.add_theme_color_override("font_color", UI.YELLOW if active else col)
		bt.add_theme_stylebox_override("normal", UI.sb(Color("34383b") if active else Color(0, 0, 0, 0), Color(0, 0, 0, 0), 2))
		bt.add_theme_stylebox_override("hover", UI.sb(Color("3a3f43"), Color(0, 0, 0, 0), 2))
		bt.pressed.connect(func(): select(id))
		checklist.add_child(bt)
		if active: _scroll_to.call_deferred(bt)

func _scroll_to(c: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(c) and c.is_inside_tree():
		(checklist.get_parent() as ScrollContainer).ensure_control_visible(c)

func select(id: String) -> void:
	if tab != "Motor": return
	selected = id
	refresh()

func active_slot() -> String:
	if selected != "": return selected
	var s := b().next_step()
	return s.get("slot", "") if career.assist else ""

func flip(on: bool) -> void:
	if flipped == on: return
	flipped = on
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(stand, "rotation:z", PI if on else 0.0, 0.8)

## --- Pestaña Motor ---

func _panel_engine() -> void:
	var step := b().next_step()
	guide.text = step["text"] + "." if career.assist else "Guía apagada. Elegí una pieza de la lista o hacé clic en el motor."
	for id in view.bolts: view.refresh_bolts(id)
	var id := active_slot()
	if id == "":
		_title(b().def()["name"], "Elegí un componente de la lista.")
		_measures()
		return
	var s := b().slot(id)
	var type := b().set_type(id)
	if step.get("slot", "") == id or selected != "":
		flip(s["flip"])
		focus_goal = STAND + (Basis(Vector3.BACK, PI) if s["flip"] else Basis.IDENTITY) * (view.center_of(id) * 0.55) + Vector3(0, 0.07, 0)
	if career.assist and step["kind"] == "bolt" and step["slot"] == id:
		view.highlight_bolt(id, step["bolt"])
		_set_nm(step["nm"])
	_title(s["label"])
	if b().has_slot(id):
		var p := b().item_part(type)
		side.add_child(UI.label(_item_name(b().items[type]), 20, UI.DIM, "Medium", true))
		if s["bolts"] > 0:
			UI.row(side, "Torque final", "%d Nm (±10 %%)" % int(s["spec"]))
			if b().needs_retorque(id): side.add_child(UI.label("El motor ya trabajó y la junta se asentó. Reapretá en frío, en el mismo orden.", 19, UI.YELLOW, "Medium", true))
			if s["type"] == "head": side.add_child(UI.label("En dos etapas, del centro hacia afuera.", 18, UI.DIM, "Medium", true))
			var q := b().clamp_quality(id)
			UI.row(side, "Calidad del apriete", "%d %%" % int(q * 100), UI.GREEN if q > 0.9 else UI.YELLOW)
		_describe(p)
		side.add_child(UI.button("Sacar la pieza", func(): _take_off(id)))
		if type == "rings" and not b().has_slot("piston_0"):
			_slider("ring_gap")
			UI.row(side, "Medida recomendada", "%s a %s mm" % [UI.num(b().ring_gap_spec()[0]), UI.num(b().ring_gap_spec()[1])])
		_tip(s["type"])
	else:
		_tip(s["type"])
		var miss := b().missing_needs(id)
		if not miss.is_empty():
			side.add_child(UI.label("Antes hay que poner:", 20, UI.DIM))
			for m in miss.slice(0, 6): side.add_child(UI.label("·  " + b().slot(m)["label"], 20))
		else:
			view.show_ghost(id)
			_offer(id, type)
	_measures()

func _item_name(it: Dictionary) -> String:
	var n: String = Catalog.part(it["id"])["name"]
	if it["type"] in ["pistons", "rings"] and it["size"] > 0: n += " +%s" % UI.num(it["size"])
	if it["type"] in ["main_bearings", "rod_bearings", "crank"] and it["size"] > 0: n += " submedida %s" % UI.num(it["size"])
	if it["used"]: n += " (usada, no sirve)"
	elif it["wear"] > 0.3 and it["type"] not in ["crank", "block"]: n += " (gastado %d %%)" % int(it["wear"] * 100)
	return n

## Por qué se hace cada cosa. Sigue el orden de armado habitual de taller.
const TIPS := {
	"main_bearings": "Limpios y secos por detrás, sin tapar los orificios de aceite.",
	"crank": "Se apoya sobre una película de aceite y tiene que girar libre con la mano.",
	"main_caps": "Se aprietan de a poco. Después de cada tapa, el cigüeñal tiene que seguir girando.",
	"rings": "Las puntas van desfasadas 120° para que no se escape la compresión por una misma línea.",
	"pistons": "Entran con una faja para aros y con aceite en el cilindro.",
	"timing_set": "Las marcas de los dos engranajes van enfrentadas. Si no coinciden, las válvulas abren a destiempo.",
	"head_gasket": "Se usa una sola vez: cuando se aplasta ya no vuelve a sellar.",
	"head": "Antes de ponerla, controlá la planitud con regla y láminas: 0,05 mm como máximo.",
	"valvetrain": "Después de colocarlo hay que dar luz a las válvulas en Puesta a punto.",
	"oil_pan": "Es lo último de abajo: revisá antes que todas las bielas tengan torque.",
}

func _tip(type: String) -> void:
	if career.assist and TIPS.has(type): side.add_child(UI.label(TIPS[type], 19, UI.DIM, "Medium", true))

func _describe(p: Dictionary) -> void:
	for k in [["duration", "Duración a 0,050\"", "°", 0], ["lift", "Alzada de válvula", " mm", 1], ["max_lift", "Alzada máxima admitida", " mm", 1], ["flow", "Caudal", "×", 2], ["strength", "Resistencia", "×", 2], ["thickness", "Espesor", " mm", 1], ["max_rpm", "Régimen máximo", " rpm", 0], ["grip", "Capacidad", "×", 2], ["seal", "Sellado", "×", 2], ["load", "Carga admitida", "×", 1], ["ratio", "Relación final", "", 2], ["mu", "Agarre", "", 2], ["shift", "Tiempo de cambio", " s", 2], ["transfer", "Transferencia de peso", "×", 2]]:
		if p.has(k[0]): UI.row(side, k[1], UI.num(p[k[0]], k[3]) + k[2])

func _offer(id: String, type: String) -> void:
	if b().items.has(type) or type in FREE:
		side.add_child(UI.button("Colocar", func(): _place(id, {}), true))
		return
	var have := career.available(type, b().engine_id)
	if not have.is_empty():
		_head("En el estante")
		for it in have:
			var ok := career.fits(it)
			side.add_child(UI.button("Colocar: " + _item_name(it), func(): _place(id, it), ok))
			if not (career.fits(it)): side.add_child(UI.label("Ojo: la medida no corresponde a este motor o la pieza ya fue usada.", 17, UI.RED, "Medium", true))
			side.get_child(-1 if ok else -2).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_head("Comprar")
	for p in Catalog.parts()[type]:
		var sizes: Array = p.get("sizes", [0])
		side.add_child(UI.label(p["name"], 20, UI.INK, "SemiBold", true))
		var h := HFlowContainer.new()
		for sz in sizes:
			var txt := UI.money(Catalog.price(p["id"], b().engine_id))
			if sizes.size() > 1: txt = ("Estándar" if sz == 0 else ("+" if type in ["pistons", "rings"] else "−") + UI.num(sz)) + "  " + txt
			var right: bool = sizes.size() == 1 or absf(sz - career.right_size(type)) < 0.01
			var bt := UI.button(txt, func(): _buy(p["id"], sz), career.assist and right and have.is_empty())
			bt.disabled = career.money < Catalog.price(p["id"], b().engine_id)
			h.add_child(bt)
		side.add_child(h)

func _buy(pid: String, size: float) -> void:
	if career.buy(pid, b().engine_id, size).is_empty(): say("No te alcanza la plata.", true)
	else: main.sound.fx("click")
	refresh()

func _measures() -> void:
	_head("Mediciones")
	var blk: Dictionary = b().items["block"]
	UI.row(side, "Desgaste de cilindros", UI.num(blk["wear"]) + " mm", UI.RED if blk["wear"] > 0.08 else UI.GREEN)
	UI.row(side, "Medida de cilindros", "estándar" if blk["size"] == 0 else "+" + UI.num(blk["size"]))
	var cr: Dictionary = b().items.get("crank", career.find_loose("crank"))
	if not cr.is_empty():
		UI.row(side, "Desgaste del cigüeñal", UI.num(cr["wear"]) + " mm", UI.RED if cr["wear"] > 0.04 else UI.GREEN)
	var hd: Dictionary = b().items.get("head", career.find_loose("head"))
	if not hd.is_empty():
		var warp: float = hd.get("warp", 0.0)
		UI.row(side, "Alabeo de la tapa", UI.num(warp) + " mm", UI.RED if warp > EngineBuild.MAX_WARP else UI.GREEN)
		if warp > EngineBuild.MAX_WARP and not b().items.has("head"): side.add_child(UI.label("La tapa necesita cepillado en la rectificadora.", 19, UI.YELLOW, "Medium", true))
	for m in [["Luz de bancada", b().main_clearance(), 0.025, 0.07], ["Luz de biela", b().rod_clearance(), 0.025, 0.07], ["Luz de pistón", b().piston_clearance(), 0.03, 0.10], ["Luz de aros", b().ring_gap(), b().ring_gap_spec()[0] - 0.02, b().ring_gap_spec()[1] + 0.1]]:
		if m[1] > -0.9 and not (m[1] == -1.0): UI.row(side, m[0], UI.num(m[1], 3) + " mm", UI.GREEN if m[1] >= m[2] and m[1] <= m[3] else UI.RED)
	if b().compression() > 0: UI.row(side, "Relación de compresión", UI.num(b().compression(), 1) + " : 1")
	if (blk["wear"] > 0.08 or cr.get("wear", 0.0) > 0.04) and not b().has_slot("main_bearings"):
		side.add_child(UI.label("Conviene pasar por la rectificadora antes de armar.", 19, UI.YELLOW, "Medium", true))

func _place(id: String, item: Dictionary) -> void:
	var err := career.place(id, item)
	if err != "":
		say(err, true)
		return
	view.add_slot(id)
	if id.begins_with("piston_"): _redraw_rings()
	main.sound.fx("place")
	selected = ""
	if not career.assist and b().slot(id)["bolts"] > 0: selected = id
	refresh()

func _redraw_rings() -> void:
	if view.nodes.has("rings"):
		view.nodes["rings"].queue_free()
		view.nodes.erase("rings")
	if b().has_slot("rings"): view._show("rings")

func _take_off(id: String) -> void:
	var err := career.take_off(id)
	if err != "":
		say(err, true)
		return
	view.remove_slot(id)
	if id == "piston_0": _redraw_rings()
	main.sound.fx("ratchet")
	selected = id
	refresh()

func _tighten(id: String, i: int) -> void:
	var s := b().slot(id)
	var nm := wrench_nm * randf_range(0.985, 1.015)
	if tool == "impact": nm = s["spec"] * randf_range(0.78, 1.38)
	main.sound.fx("click" if tool == "wrench" else "ratchet")
	var msg := b().tighten(id, i, nm)
	if msg != "": say(msg, true)
	if selected != "" and b().next_bolt(id).is_empty(): selected = ""
	refresh()

func _helper() -> void:
	if career.money < Career.HELPER_COST:
		say("No te alcanza para pagarle al ayudante.", true)
		return
	var step := b().next_step()
	if step["kind"] == "done":
		say("No queda nada por hacer.")
		return
	var slot_id: String = step["slot"]
	var type: String = b().slot(slot_id)["type"]
	var did := 0
	while b().next_step().get("slot", "") != "" and b().slot(b().next_step()["slot"])["type"] == type:
		var st := b().next_step()
		var err := career.do_step()
		if err != "":
			if st["kind"] != "bolt":
				say(err, true)
				break
		elif st["kind"] == "place": view.add_slot(st["slot"])
		did += 1
	if did == 0: return
	career.money -= Career.HELPER_COST
	_redraw_rings()
	main.sound.fx("ratchet")
	selected = ""
	refresh()

## --- Rectificadora ---

func _panel_machine() -> void:
	_title("Rectificadora", "Trabajos sobre piezas sueltas. El block tiene que estar vacío.")
	for j in [["bore", "Rectificar cilindros a la próxima sobremedida", "Lleva los cilindros a +0,50 o +1,00 y borra el desgaste. Después van pistones y aros de esa medida."], ["crank", "Rectificar cigüeñal", "Baja los muñones 0,25 mm. Después van cojinetes de la misma submedida."], ["head", "Cepillar tapa de cilindros 0,5 mm", "Endereza el plano y sube la compresión."]]:
		_head(j[1])
		side.add_child(UI.label(j[2], 19, UI.DIM, "Medium", true))
		side.add_child(UI.button("Hacer el trabajo por %s" % UI.money(career.machine_cost(j[0])), func():
			var e := career.machine(j[0])
			say(e if e != "" else "Trabajo terminado.", e != "")
			if e == "": main.sound.fx("ratchet")
			refresh()))
	_measures()

## --- Puesta a punto ---

func _slider(a: String) -> void:
	var d: Dictionary = EngineBuild.ADJUSTS[a]
	var dec := 2 if d["step"] < 1.0 else 0
	var h := HBoxContainer.new()
	var l := UI.label(d["label"], 20, UI.INK, "Medium", true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var val := UI.label("", 22, UI.YELLOW, "SemiBold")
	h.add_child(val)
	side.add_child(h)
	var s := HSlider.new()
	s.min_value = d["min"]
	s.max_value = d["max"]
	s.step = d["step"]
	s.value = b().adjust[a]
	s.focus_mode = Control.FOCUS_NONE
	var show := func(): val.text = "%s %s" % [UI.num(b().adjust[a], dec), d["unit"]]
	show.call()
	s.value_changed.connect(func(v):
		b().adjust[a] = v
		show.call())
	s.drag_ended.connect(func(_c): refresh.call_deferred())
	side.add_child(s)

func _panel_tune() -> void:
	_title("Puesta a punto", "Cambiá un ajuste por vez y medilo en el banco.")
	var any := false
	for a in ["cam_phase", "lash", "advance", "jet", "plug_gap"]:
		if not b().has_slot(EngineBuild.ADJUSTS[a]["slot"]): continue
		any = true
		_slider(a)
		if career.assist and a != "cam_phase" and b().complete():
			side.add_child(UI.label("Referencia: %s %s" % [UI.num(b().suggested(a), 2 if EngineBuild.ADJUSTS[a]["step"] < 1.0 else 0), EngineBuild.ADJUSTS[a]["unit"]], 18, UI.GREEN if b().adjust_ok(a) else UI.DIM))
	if not any: side.add_child(UI.label("Todavía no hay nada para regular. Primero armá el motor.", 20, UI.DIM, "Medium", true))
	_diagnosis()

func _diagnosis() -> void:
	_head("Diagnóstico")
	var d := b().diagnose()
	if d.is_empty(): side.add_child(UI.label("✓  Todo en orden.", 20, UI.GREEN))
	for i in d: side.add_child(UI.label(("✕  " if i["sev"] == 2 else "!  ") + i["text"], 20, UI.RED if i["sev"] == 2 else UI.YELLOW, "Medium", true))

## --- Banco ---

func _panel_dyno() -> void:
	_title("Banco de pruebas")
	chart = DynoChart.new()
	chart.custom_minimum_size = Vector2(350, 430)
	side.add_child(chart)
	if dyno.has("curve"):
		chart.curve = dyno["curve"]
		chart.best = last_curve
		chart.max_rpm = dyno["max"]
		chart.limit = dyno["max"]
		if last_curve.size() > 0: side.add_child(UI.label("En gris: la medición anterior.", 17, UI.DIM))
	var bt := UI.button("Medir", _run_dyno, true)
	bt.disabled = not b().can_start()
	side.add_child(bt)
	if b().can_start():
		UI.row(side, "Régimen seguro", "%d rpm" % int(EngineModel.safe_rpm(b())))
		UI.row(side, "Cilindrada", "%d cm³" % int(b().displacement() * 1000))
		UI.row(side, "Compresión", UI.num(b().compression(), 1) + " : 1")
	_diagnosis()

func _run_dyno() -> void:
	if busy or not b().can_start(): return
	busy = true
	if dyno.has("curve"): last_curve = dyno["curve"]
	var top := ceilf(EngineModel.safe_rpm(b()) / 500.0) * 500.0
	dyno = {"curve": EngineModel.curve(b()), "max": top}
	refresh()
	chart.limit = 0.0
	main.sound.start_engine(b().cylinders())
	var rpm := 900.0
	var broke := false
	while rpm < top and not broke:
		await get_tree().process_frame
		if not is_inside_tree(): return
		var dt := minf(get_process_delta_time(), 0.05)
		rpm += dt * (top - 900.0) / 6.0
		EngineModel.apply_damage(b(), EngineModel.damage_rates(b(), rpm, 1.0), dt)
		broke = b().health.values().any(func(v): return v <= 0.0)
		chart.limit = rpm
		chart.queue_redraw()
		view.set_crank(view.theta + minf(rpm / 60.0 * TAU * dt, 0.9))
		view.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.0006
		main.sound.update(rpm, 1.0, dt)
	main.sound.stop_engine()
	b().heat_cycle()
	view.position = Vector3.ZERO
	busy = false
	if broke:
		main.sound.fx("break")
		say("El motor se rompió en el banco. Fijate el diagnóstico.", true)
	career.save()
	refresh()

## --- Auto ---

func _panel_car() -> void:
	var c := Catalog.car(career.model())
	_title(c["name"], "%d kg, motor %s" % [int(c["mass"]), Catalog.engine(c["engine"])["name"]])
	var parts: Dictionary = career.car()["parts"]
	for type in Catalog.CAR_TYPES:
		_head(Catalog.type_label(type))
		for p in Catalog.parts()[type]:
			if parts[type] == p["id"]:
				side.add_child(UI.label("✓  " + p["name"], 20, UI.GREEN, "SemiBold", true))
				continue
			var own := career.inventory.any(func(i): return i["id"] == p["id"])
			var bt := UI.button("%s  %s" % [p["name"], "Poner" if own else UI.money(p["price"])], func(): _swap_part(type, p["id"], own))
			bt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bt.disabled = not own and career.money < p["price"]
			side.add_child(bt)
	var state: float = career.car()["body"]
	_head("Chapa y pintura")
	UI.row(side, "Estado", "%d %%" % int(round(state * 100)), UI.GREEN if state > 0.9 else UI.YELLOW if state > 0.5 else UI.RED)
	if state < 0.995:
		var rb := UI.button("Restaurar la carrocería  %s" % UI.money(career.restore_cost()), func():
			if career.restore_body():
				main.sound.fx("ratchet")
				_show_car()
				refresh())
		rb.disabled = career.money < career.restore_cost()
		side.add_child(rb)
	else:
		var hf := HFlowContainer.new()
		for col in Finds.COLORS:
			var cb := UI.button("  ", func():
				career.money -= 120
				career.car()["color"] = col
				_show_car()
				refresh())
			cb.add_theme_stylebox_override("normal", UI.sb(Color(col), UI.LINE, 9))
			cb.add_theme_stylebox_override("hover", UI.sb(Color(col).lightened(0.2), UI.INK, 9))
			cb.disabled = career.money < 120
			hf.add_child(cb)
		side.add_child(UI.label("Pintar de otro color cuesta %s" % UI.money(120), 18, UI.DIM))
		side.add_child(hf)
	if career.cars.size() > 1:
		side.add_child(UI.confirm("Vender este auto  %s" % UI.money(career.sell_price(career.car_id)), "¿Seguro? Tocá otra vez para venderlo", func():
			career.sell_car(career.car_id)
			_use_car(career.car_id)))
	_head("Otros autos")
	for id in career.cars:
		if id != career.car_id: side.add_child(UI.button("Trabajar en el " + career.car_name(id), func(): _use_car(id)))
	for id in Catalog.cars().keys().filter(func(k): return Catalog.car(k).get("shop", false)):
		var o := Catalog.car(id)
		if not career.cars.values().any(func(k): return k["model"] == id):
			var bt := UI.button("Comprar %s  %s" % [o["name"], UI.money(int(o["price"]))], func():
				career.money -= int(o["price"])
				_use_car(career.add_car(id, true))
				say("Vino con el motor desarmado y usado."))
			bt.disabled = career.money < o["price"]
			side.add_child(bt)
	_head("Vender repuestos sueltos")
	for it in career.inventory:
		var from: String = "" if it["engine"] == "" or it["engine"] == b().engine_id else " (%s)" % Catalog.engine(it["engine"])["name"]
		var bt := UI.button("%s%s  %s" % [_item_name(it), from, UI.money(career.resale(it))], func():
			career.sell(it)
			refresh())
		bt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bt.add_theme_font_size_override("font_size", 17)
		side.add_child(bt)

func _swap_part(type: String, id: String, own: bool) -> void:
	var parts: Dictionary = career.car()["parts"]
	if own:
		for i in career.inventory:
			if i["id"] == id:
				career.inventory.erase(i)
				break
	else: career.money -= int(Catalog.part(id)["price"])
	career.inventory.append(EngineBuild.new_item(parts[type]))
	parts[type] = id
	main.sound.fx("ratchet")
	_show_car()
	refresh()

func _use_car(id: String) -> void:
	career.car_id = id
	dyno = {}
	last_curve = PackedFloat32Array()
	view.setup(b())
	career.save()
	_show_car()
	refresh()

## --- Picadas ---

func _panel_races() -> void:
	_title("Picadas", "400 metros, luz verde y a fondo.")
	var ready := b().can_start()
	if not ready: side.add_child(UI.label("El motor no arranca todavía. Mirá el diagnóstico en Banco.", 20, UI.RED, "Medium", true))
	if career.best_et > 0.0: UI.row(side, "Tu mejor tiempo", UI.num(career.best_et) + " s", UI.YELLOW)
	var solo := UI.button("Pasada de prueba (%s por presentarte)" % UI.money(60), func(): _go(-1))
	solo.disabled = not ready
	side.add_child(solo)
	_head("Rivales")
	var rs := Catalog.rivals()
	for i in rs.size():
		var r: Dictionary = rs[i]
		var open: bool = i <= career.beaten
		var bt := UI.button("%s%s\n%s de %d cv, premio %s" % ["✓  " if i < career.beaten else "", r["name"], Catalog.car(r["car"])["name"], int(r["hp"]), UI.money(prize(i))] if open else "Ganale antes a " + rs[i - 1]["name"], func(): _go(i), open and i == career.beaten and ready)
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bt.disabled = not (open and ready)
		side.add_child(bt)
	_head("Changas")
	side.add_child(UI.label("Si te quedaste sin plata, siempre hay un vecino con un problema.", 18, UI.DIM, "Medium", true))
	side.add_child(UI.button("Cambiarle el aceite a un vecino (+%s)" % UI.money(80), func():
		career.money += 80
		main.sound.fx("ratchet")
		refresh()))

func prize(i: int) -> int:
	var p: int = Catalog.rivals()[i]["prize"]
	return p if i >= career.beaten else int(p * 0.35)

func _go(i: int) -> void:
	career.save()
	main.show_race(i)

## --- Encargos ---

func _panel_jobs() -> void:
	var late := Jobs.expire(career)
	_title("Encargos", "Trabajos para la gente de la zona. Hasta %d a la vez." % Jobs.LIMIT)
	if late > 0: side.add_child(UI.label("Se venció un encargo." if late == 1 else "Se vencieron %d encargos." % late, 20, UI.RED))
	var today := int(career.world["day"])
	_head("En curso")
	if career.world["jobs"].is_empty(): side.add_child(UI.label("Ninguno.", 20, UI.DIM))
	for j in career.world["jobs"]:
		_job_text(j, today)
		if j["kind"] == "flete": side.add_child(UI.label("Ya está cargado. Falta entregarlo." if j["loaded"] else "Salí a la ruta y pasá a cargarlo.", 18, UI.YELLOW, "Medium", true))
		else:
			var ready := not Jobs.match_part(j, career).is_empty() if j["kind"] == "repuesto" else Jobs.match_car(j, career) != ""
			var what := "Entregar el repuesto" if j["kind"] == "repuesto" else "Entregar el auto"
			var done := func():
				if not Jobs.deliver(j, career): return
				say("Cobraste %s." % UI.money(int(j["pay"])))
				main.sound.fx("place")
				if j["kind"] == "auto": _use_car(career.car_id)
				career.save()
				refresh()
			var bt := UI.confirm(what, "¿Seguro? El auto no vuelve", done) if j["kind"] == "auto" else UI.button(what, done, true)
			bt.disabled = not ready
			side.add_child(bt)
			if not ready: side.add_child(UI.label("Todavía no tenés lo que pide.", 18, UI.DIM))
		side.add_child(UI.button("Abandonar el encargo", func():
			career.world["jobs"].erase(j)
			refresh()))
	_head("Ofertas de hoy")
	var list := Jobs.offers(career)
	if list.is_empty(): side.add_child(UI.label("No quedan. Mañana hay más.", 20, UI.DIM))
	for j in list:
		_job_text(j, today)
		var tk := UI.button("Aceptar el encargo", func():
			Jobs.take(j, career)
			career.save()
			refresh())
		tk.disabled = career.world["jobs"].size() >= Jobs.LIMIT
		side.add_child(tk)
	_head("Descanso")
	side.add_child(UI.label("Día %d, %02d:%02d" % [today + 1, int(career.hour()), int(fmod(career.hour(), 1.0) * 60)], 20))
	side.add_child(UI.button("Dormir hasta mañana", func():
		career.sleep()
		career.save()
		say("Empieza otro día.")
		refresh()))

func _job_text(j: Dictionary, today: int) -> void:
	var left := int(j["until"]) - today
	UI.row(side, j["client"].left(1).to_upper() + j["client"].substr(1), UI.money(int(j["pay"])), UI.GREEN)
	side.add_child(UI.label(Jobs.text(j), 20, UI.INK, "Medium", true))
	side.add_child(UI.label("Vence hoy" if left <= 0 else "Vence mañana" if left == 1 else "Quedan %d días" % left, 18, UI.RED if left <= 0 else UI.DIM))

## --- En línea ---

var _addr := ""
var _chat := ""

func _panel_online() -> void:
	var net: Net = main.net
	_title("En línea", "Salas de 2 a %d jugadores para picadas entre amigos." % Net.MAX_PLAYERS)
	if not net.active():
		_head("Tu nombre")
		var nm := _line(career.player_name, "Nombre", Net.NAME_LEN, func(t): career.player_name = t)
		nm.name = "Nombre"
		_head("Crear una sala")
		side.add_child(UI.label("Tu PC hace de servidor. Pasales el código a tus amigos.", 19, UI.DIM, "Medium", true))
		side.add_child(UI.button("Crear sala", func():
			var e := net.host(career.profile())
			if e != "": say(e, true)
			refresh(), true))
		_head("Entrar a una sala")
		var ad := _line(_addr, "Código o dirección IP", 60, func(t): _addr = t)
		ad.name = "Codigo"
		side.add_child(UI.button("Entrar", func():
			var e := net.join(_addr, career.profile())
			say(e if e != "" else "Conectando...", e != "")
			refresh()))
		return
	if net.is_host():
		_head("Código de la sala")
		for q in net.codes():
			var h := HBoxContainer.new()
			var l := UI.label(q[1], 26, UI.INK, "Bold")
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			h.add_child(UI.button("Copiar", func():
				DisplayServer.clipboard_set(q[1])
				say("Código copiado.")))
			side.add_child(UI.label(q[0], 18, UI.DIM))
			side.add_child(h)
		side.add_child(UI.label(net.port_status, 18, UI.DIM, "Medium", true))
	elif not net.ready_in_room:
		side.add_child(UI.label("Conectando...", 22, UI.YELLOW))
	_head("Jugadores")
	for id in net.players:
		var p: Dictionary = net.players[id]
		var me: bool = id == net.me()
		side.add_child(UI.label(p["name"] + (" (vos)" if me else ""), 23, UI.INK, "SemiBold"))
		side.add_child(UI.label("%s, %s. %s" % [Catalog.car(p["model"])["name"], "%d cv" % int(p["hp"]) if p["ok"] else "motor sin terminar", {"taller": "En el taller", "carrera": "Corriendo", "mapa": "En la ruta"}.get(p["where"], "")], 18, UI.DIM, "Medium", true))
		if me: continue
		var can: bool = p["ok"] and p["where"] != "carrera" and b().can_start() and net.race.is_empty()
		var hh := HFlowContainer.new()
		for stake in [0, 200, 1000]:
			var bt := UI.button("Desafiar" if stake == 0 else "Por " + UI.money(stake), func():
				net.challenge(id, stake)
				say("Desafío enviado a %s." % p["name"]))
			bt.disabled = not can or career.money < stake
			hh.add_child(bt)
		side.add_child(hh)
	_head("Charla")
	for m in net.chat_log.slice(-7): side.add_child(UI.label(m, 18, UI.INK, "Medium", true))
	var ln := _line(_chat, "Escribí y apretá Enter", Net.CHAT_LEN, func(t): _chat = t)
	ln.text_submitted.connect(func(t):
		_chat = ""
		net.say(t))
	side.add_child(UI.button("Salir de la sala", func():
		net.leave()
		refresh()))

func _line(text: String, hint: String, maxlen: int, cb: Callable) -> LineEdit:
	var l := LineEdit.new()
	l.text = text
	l.placeholder_text = hint
	l.max_length = maxlen
	l.text_changed.connect(cb)
	side.add_child(l)
	return l

func _net_changed() -> void:
	if tab != "En línea": return
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	refresh()
	if typing and main.net.active():
		for l: LineEdit in side.find_children("*", "LineEdit", true, false):
			l.grab_focus()
			l.caret_column = l.text.length()

## --- Cámara y clics ---

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: dist_goal = maxf(dist_goal * 0.9, 0.55 if stand.visible else 3.4)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: dist_goal = minf(dist_goal * 1.1, 3.2 if stand.visible else 6.6)
		elif e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if e.pressed:
				drag = true
				dragged = 0.0
			else:
				drag = false
				if dragged < 6.0 and tab == "Motor": _click(e.position, e.button_index == MOUSE_BUTTON_RIGHT)
	elif e is InputEventMouseMotion:
		if drag:
			dragged += e.relative.length()
			if dragged >= 6.0:
				orbit.x -= e.relative.x * 0.006
				orbit.y = clampf(orbit.y + e.relative.y * 0.005, 0.02, 1.4)
		elif tab == "Motor": _hover_at(e.position)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_R: if tab == "Motor": flip(not flipped)
			KEY_ESCAPE:
				selected = ""
				refresh()

func _pick(pos: Vector2) -> Dictionary:
	var from := cam.project_ray_origin(pos)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(pos) * 8.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): return {}
	return {"slot": hit["collider"].get_meta("slot", ""), "bolt": hit["collider"].get_meta("bolt", -1)}

func _click(pos: Vector2, right: bool) -> void:
	var h := _pick(pos)
	if h.is_empty() or h["slot"] == "":
		if selected != "":
			selected = ""
			refresh()
		return
	var id: String = h["slot"]
	if right:
		if b().has_slot(id): _take_off(id)
		return
	if h["bolt"] >= 0: _tighten(id, h["bolt"])
	elif id == view.ghost_slot:
		var type := b().set_type(id)
		var item := {}
		if not b().items.has(type):
			var have := career.available(type, b().engine_id).filter(func(i): return career.fits(i))
			if have.is_empty():
				selected = id
				refresh()
				say("No tenés esa pieza a medida. Comprala en el panel de la derecha.")
				return
			item = have[0]
		_place(id, item)
	else: select(id)

func _hover_at(pos: Vector2) -> void:
	var h := _pick(pos)
	hover.visible = not h.is_empty() and h["slot"] != ""
	if not hover.visible: return
	var s := b().slot(h["slot"])
	hover.text = s["label"]
	if h["bolt"] >= 0 and b().has_slot(h["slot"]): hover.text = "Tornillo: %d de %d Nm" % [int(b().installed[h["slot"]]["bolts"][h["bolt"]]), int(s["spec"])]
	elif h["slot"] == view.ghost_slot: hover.text = "Clic para colocar: " + s["label"].to_lower()
	hover.reset_size()
	hover.position = pos + Vector2(18, 14)

func _process(dt: float) -> void:
	var k := 1.0 - exp(-dt * 6.0)
	focus = focus.lerp(focus_goal, k)
	dist = lerpf(dist, dist_goal, k)
	cam.position = focus + Vector3(sin(orbit.x) * cos(orbit.y), sin(orbit.y), cos(orbit.x) * cos(orbit.y)) * dist
	cam.position = cam.position.clamp(Vector3(-7.7, 0.15, -6.1), Vector3(7.7, 3.8, 6.3))
	cam.look_at(focus)
	cam.h_offset = dist * (0.07 if left_panel.visible else 0.14)
	cam.v_offset = -dist * (0.06 if bottom.visible else 0.0)
	if tab != "Motor": hover.visible = false
