class_name CarShop
extends RefCounted
## Pestañas Mecánica y Chapa: trabajar sobre el auto en el elevador.

const FLUIDS := {"oil": "Aceite y filtro", "brake": "Líquido de frenos", "coolant": "Refrigerante", "align": "Alineación"}
const GROUPS := [["Service", ["oil", "air_filter", "fuel_filter", "brake", "coolant", "battery", "belt", "muffler", "align"]], ["Delantera izquierda", "fl"], ["Delantera derecha", "fr"], ["Trasera izquierda", "rl"], ["Trasera derecha", "rr"]]
const CHECK := 25
const ALIGN := 40

var g: Garage
var lift: Lift
var sel := ""
var last := {} # pieza -> lo último que se sacó de ahí

func _init(p_g: Garage) -> void: g = p_g
func cb() -> CarBuild: return g.career.state()
func view() -> CarView: return g.car_view
func side() -> VBoxContainer: return g.side
func body_tab() -> bool: return g.tab == "Chapa"

func pay(n: int) -> bool:
	if g.career.money < n:
		g.say("No te alcanza la plata.", true)
		return false
	g.career.money -= n
	return true

func changed(fx := "ratchet") -> void:
	g.career.sync()
	view().refresh_slots()
	if sel != "": view().highlight(sel if sel != "oil" else "drain")
	if fx != "": g.main.sound.fx(fx)
	g.refresh()

func panel_changed(p := "") -> void:
	g.career.sync()
	for q in (view().panels if p == "" else [p]): view().refresh_panel(q)
	g.main.sound.fx("ratchet")
	g.refresh()

func select(id: String) -> void:
	sel = id
	if id != "" and g.career.assist: _go_for(id)
	_aim()
	view().highlight(id if id != "oil" else "drain")
	g.refresh()

## Altura del elevador que pide cada trabajo: 0 en el piso, 1 a media altura, 2 arriba.
func _level_for(id: String) -> int:
	if body_tab() or id == "": return 0
	if id == "oil" and oil_step() != "": return 0 if oil_step() in ["cargar", "listo"] else 2
	if id == "oil": return 2 if cb().oil["plug"] <= CarBuild.DRAIN_NM * 0.8 or cb().oil["life"] < 0.6 else 0
	if id == "muffler": return 2
	return 1 if CarBuild.corner_of(id) != "" else 0

## Qué toca hacer ahora en el cambio de aceite. Vacío si al motor le falta el filtro.
func oil_step() -> String:
	var o := cb().oil
	if not g.b().has_slot("oil_filter"): return ""
	var old: bool = g.b().items["oil_filter"]["wear"] >= 0.1
	if o["plug"] < 0.0: return "filtro" if old else "tapon"
	if o["plug"] < 25.0: return "apretar"
	if o["level"] < 0.01: return "vaciar" if old else "cargar"
	if o["life"] < 0.6: return "vaciar"
	return "cargar" if o["level"] < 0.95 else "listo"

const OIL_GUIDE := {"vaciar": "Paso 1: sacá el tapón para vaciar el aceite viejo.", "filtro": "Paso 2: elegí el filtro nuevo a la derecha.",
	"tapon": "Paso 3: tocá la marca amarilla del cárter para poner el tapón.", "apretar": "Paso 3: tocá el tapón otra vez para apretarlo a 30 Nm.",
	"cargar": "Paso 4: falta cargar el aceite. Tocá Cargar aceite a la derecha.", "listo": "Listo: tiene aceite y el tapón está apretado."}

## Lo elegido está a medio hacer: un clic en el aire o repetido en la lista no lo suelta.
func _pending() -> bool:
	if body_tab() or sel == "": return false
	return cb().oil["plug"] < 25.0 or cb().oil["level"] < 0.5 if sel == "oil" else not sel in FLUIDS and not cb().parts.has(sel)

func _go_for(id: String) -> void: raise([0.0, Lift.MID, Lift.TOP][_level_for(id)])
func up() -> int: return 2 if goal > 1.3 else 1 if goal > 0.3 else 0

var goal := 0.0
func raise(h: float) -> void:
	if absf(goal - h) < 0.01: return
	goal = h
	lift.go(h)
	g.main.sound.fx("ratchet")
	_aim()

func _aim() -> void:
	var at := Workshop.BAY + Vector3(0, goal, 0)
	if up() < 2 or sel == "": g.orbit.y = maxf(g.orbit.y, 0.2) # venía mirando desde abajo
	if sel == "" or view() == null:
		g.focus_goal = at + Vector3(0, 0.6, 0)
		g.dist_goal = 5.6
		return
	var id := "drain" if sel == "oil" else sel if not sel in FLUIDS else "battery"
	var c := view().center_of(id)
	g.focus_goal = at + c
	var s := 1.0 if c.x >= 0.0 else -1.0
	if CarBuild.corner_of(sel) != "" and not body_tab():
		g.orbit = Vector2(s * (1.15 if c.z > 0.0 else 2.0), 0.12)
		g.dist_goal = 1.7
	elif sel in ["muffler", "oil"] and up() == 2:
		g.orbit = Vector2(0.3, -0.42) if sel == "oil" else Vector2(-0.5, -0.45) # desde abajo
		g.dist_goal = 1.7 if sel == "oil" else 2.4
	elif body_tab():
		g.orbit = Vector2(s * (0.75 if c.z > 0.6 else 1.5 if c.z > -0.7 else 2.4) if absf(c.x) > 0.2 else (-0.45 if c.z > -0.4 else -2.7), 0.28)
		g.dist_goal = 3.4
	else:
		g.orbit = Vector2(-0.55, 0.75)
		g.dist_goal = 1.9

## --- Lista de la izquierda ---

func fill_list(box: Control) -> void:
	if body_tab():
		for p in CarBuild.panel_names(g.career.model()):
			var q: float = cb().quality(p)
			_item(box, p, "%s  %d %%" % [CarBuild.PANEL_LABEL[p], int(round(q * 100))], UI.GREEN if q > 0.94 else UI.YELLOW if q > 0.6 else UI.RED)
		return
	for grp in GROUPS:
		box.add_child(UI.label(grp[0], 19, UI.YELLOW, "SemiBold"))
		var ids: Array = grp[1] if grp[1] is Array else CarBuild.BY_CORNER.map(func(t): return "%s_%s" % [t, grp[1]])
		if grp[1] is String: ids.reverse()
		for id in ids:
			var name: String = FLUIDS.get(id, "")
			if name == "": name = cb().label(id).replace(" " + _tail(id), "") if CarBuild.corner_of(id) != "" else cb().label(id)
			var st := status(id)
			_item(box, id, "%s  %s" % [st[0], name], st[1])

func _tail(id: String) -> String:
	var l := cb().label(id)
	for w in [" delanter", " traser"]: if l.contains(w): return l.substr(l.find(w) + 1)
	return "-"

func _item(box: Control, id: String, text: String, col: Color) -> void:
	var bt := Button.new()
	bt.flat = true
	bt.focus_mode = Control.FOCUS_NONE
	bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bt.text = text
	bt.clip_text = true
	bt.add_theme_font_size_override("font_size", 18)
	bt.add_theme_color_override("font_color", UI.YELLOW if id == sel else col)
	bt.add_theme_stylebox_override("normal", UI.sb(Color("34383b") if id == sel else Color(0, 0, 0, 0), Color(0, 0, 0, 0), 1))
	bt.add_theme_stylebox_override("hover", UI.sb(Color("3a3f43"), Color(0, 0, 0, 0), 1))
	bt.pressed.connect(func(): select(id if id != sel or _pending() else ""))
	box.add_child(bt)

## [marca, color] de una pieza o fluido.
func status(id: String) -> Array:
	if id in FLUIDS:
		if not cb().seen.has(id): return ["?", UI.DIM]
		var v: float = minf(cb().oil["life"], cb().oil["level"]) if id == "oil" else 1.0 - absf(cb().align) / 2.0 if id == "align" else cb().fluids[id]
		if id == "oil" and (cb().oil["plug"] < CarBuild.DRAIN_NM * 0.8): return ["!", UI.RED]
		return ["✓", UI.GREEN] if v > 0.8 else ["!", UI.YELLOW] if v > 0.4 else ["✕", UI.RED]
	if not cb().parts.has(id): return ["+", UI.INK]
	if not cb().is_tight(id): return ["!", UI.YELLOW]
	if not cb().seen.has(id): return ["?", UI.DIM]
	var w := cb().wear(id)
	return ["✓", UI.GREEN] if w < 0.35 else ["!", UI.YELLOW] if w < 0.7 else ["✕", UI.RED]

func _state_row(name: String, wear: float) -> void:
	UI.row(side(), name, "%d %%" % int(round((1.0 - wear) * 100)), UI.GREEN if wear < 0.35 else UI.YELLOW if wear < 0.7 else UI.RED)

func _btn(text: String, cb_: Callable, primary := false, off := false) -> Button:
	var b := UI.button(text, cb_, primary)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.disabled = off
	side().add_child(b)
	return b

func _note(text: String, col := UI.DIM) -> void: side().add_child(UI.label(text, 18, col, "Medium", true))

## --- Mecánica ---

func guide() -> String:
	if sel == "": return "Elegí una pieza de la lista o tocala en el auto. Botón derecho la saca."
	if sel == "oil" and oil_step() != "": return OIL_GUIDE[oil_step()]
	if sel in FLUIDS: return "Seguí los pasos del panel de la derecha."
	if not cb().parts.has(sel):
		var m := cb().missing(sel)
		return "Falta: %s. Elegí el repuesto a la derecha." % cb().label(sel).to_lower() if m.is_empty() else "Antes hay que poner: %s." % cb().label(m[0]).to_lower()
	var n := cb().next_bolt(sel)
	if n >= 0: return "Apretá los tornillos marcados a %d Nm%s." % [CarBuild.spec(sel)[1], ", en estrella" if CarBuild.spec(sel)[0] == 5 else ""]
	var h := cb().holding(sel)
	return "Para sacarla, antes va afuera: %s." % cb().label(h[0]).to_lower() if not h.is_empty() else "Está puesta y apretada."

func jobs_box() -> void:
	var j := Jobs.of_car(g.career.car_id, g.career)
	if j.is_empty(): return
	g._head(("Pedido de %s" % j["client"]).replace(" de el ", " del "))
	g.job_steps(j)

## Lo que está afuera del auto o del motor. Tocar un renglón lleva a esa pieza.
func missing_box() -> void:
	var off := CarBuild.slot_names().filter(func(s): return not cb().parts.has(s) and s != sel)
	var eng := g.career.missing_parts()
	var dry: bool = cb().oil["level"] < 0.5 and sel != "oil"
	var plug: bool = cb().oil["plug"] < 0.0 and sel != "oil"
	if off.is_empty() and not plug and not dry and (eng.is_empty() or sel == "oil"): return
	side().add_child(UI.label("Te falta poner", 24, Garage.MISSING, "Bold"))
	for s in off.slice(0, 5): _btn(cb().label(s), func(): select(s)).alignment = HORIZONTAL_ALIGNMENT_LEFT
	if off.size() > 5: _note("y %d más" % (off.size() - 5))
	if plug: _btn("Tapón del cárter", func(): select("oil")).alignment = HORIZONTAL_ALIGNMENT_LEFT
	if dry and not plug: _btn("Aceite del motor", func(): select("oil")).alignment = HORIZONTAL_ALIGNMENT_LEFT
	if eng.size() == 1 and eng[0]["type"] == "oil_filter":
		if sel != "oil": _btn("Filtro de aceite del motor", func(): select("oil")).alignment = HORIZONTAL_ALIGNMENT_LEFT
	elif not eng.is_empty(): _btn("Motor: %s%s" % [Catalog.type_label(eng[0]["type"]).to_lower(), " y %d más" % (eng.size() - 1) if eng.size() > 1 else ""], func(): g.set_tab("Motor")).alignment = HORIZONTAL_ALIGNMENT_LEFT

func panel_mech() -> void:
	missing_box()
	if sel == "":
		g._title(g.career.car_name(), "Auto de un cliente" if g.career.is_client() else "En el elevador")
		jobs_box()
		g._head("Para salir a la calle")
		var pr := cb().problems()
		if pr.is_empty(): side().add_child(UI.label("✓  Todo puesto y apretado.", 20, UI.GREEN))
		for t in pr.slice(0, 8): side().add_child(UI.label("✕  " + t, 19, UI.RED, "Medium", true))
		g._head("Revisión")
		var left := CarBuild.slot_names().filter(func(s): return not cb().seen.has(s)).size() + FLUIDS.keys().filter(func(s): return not cb().seen.has(s)).size()
		if left > 0:
			_note("Quedan %d puntos sin revisar. Tocá cada pieza para mirarla, o hacé la revisión de una vez." % left)
			_btn("Revisión completa  %s" % UI.money(CHECK), func():
				if not pay(CHECK): return
				for s in CarBuild.slot_names() + FLUIDS.keys(): cb().seen[s] = true
				g.step_done("revision")
				changed())
		else:
			var bad := CarBuild.slot_names().filter(func(s): return cb().parts.has(s) and cb().wear(s) >= 0.7)
			if bad.is_empty(): side().add_child(UI.label("✓  Nada para cambiar ya.", 20, UI.GREEN))
			for s in bad: _btn("%s: %d %%" % [cb().label(s), int((1.0 - cb().wear(s)) * 100)], func(): select(s))
		var e := cb().effects()
		g._head("Cómo anda")
		UI.row(side(), "Freno delantero", "%d %%" % int(e["brake_f"] * 100))
		UI.row(side(), "Freno trasero", "%d %%" % int(e["brake_r"] * 100))
		UI.row(side(), "Agarre", "%d %%" % int(e["grip"] * 100))
		UI.row(side(), "Potencia por filtros y escape", "%d %%" % int(e["power"] * 100))
		return
	if sel in FLUIDS:
		_fluid()
		return
	g._title(cb().label(sel))
	if cb().parts.has(sel): _mounted()
	else: _empty()

func item_name(it: Dictionary) -> String:
	var n: String = Catalog.part(it["id"])["name"]
	if it.get("rim", "") != "": n += " con %s" % Catalog.part(it["rim"])["name"].to_lower()
	return "%s (%d %%)" % [n, int(round((1.0 - it["wear"]) * 100))]

func _mounted() -> void:
	var it: Dictionary = cb().parts[sel]
	if not cb().seen.has(sel):
		cb().seen[sel] = true
		g.redo_list()
	_note(item_name(it).get_slice(" (", 0), UI.INK)
	_state_row("Estado", it["wear"])
	var p := Catalog.part(it["id"])
	for k in [["stop", "Poder de frenado"], ["grip", "Agarre"], ["transfer", "Transferencia de peso"], ["power", "Potencia"], ["mu", "Agarre de la goma"]]: if p.has(k[0]): UI.row(side(), k[1], UI.num(p[k[0]]) + "×")
	var s := CarBuild.spec(sel)
	if s[0] > 0:
		UI.row(side(), "Tornillos", "%d a %d Nm" % s, UI.GREEN if cb().is_tight(sel) else UI.YELLOW)
		if not cb().is_tight(sel): _btn("Apretar el que sigue", func(): tighten(sel, cb().next_bolt(sel)), true)
	_btn("Sacar", func(): take(sel), it["wear"] > 0.6)
	var type := CarBuild.part_type(sel)
	g._head("Que lo cambie el ayudante")
	_note("Saca lo que estorba, pone la pieza nueva y aprieta todo.")
	for q in Catalog.parts()[type]:
		var n := int(q["price"]) + Career.HELPER_COST
		_btn("%s  %s" % [q["name"], UI.money(n)], func(): helper(sel, q["id"], n), false, g.career.money < n)
	if type == "tires":
		for q in Catalog.parts()["rims"]:
			if q["id"] == it.get("rim", ""): continue
			var n := int(q["price"]) + Career.HELPER_COST
			_btn("%s  %s" % [q["name"], UI.money(n)], func(): helper_rim(sel, q["id"], n), false, g.career.money < n)
		if _same_cost() > 0: _btn("Dejar las otras tres iguales a esta  %s" % UI.money(_same_cost()), same_wheels, false, g.career.money < _same_cost())

func _reach(id: String) -> bool:
	var need := _level_for(id) if id != "oil" else 2
	if g.career.assist and (need == 0 and up() == 2 or need > up()): # con la guía el elevador va solo
		raise([0.0, Lift.MID, Lift.TOP][need])
		return true
	if need == 0 and up() == 2:
		g.say("Bajá el auto para llegar.", true)
		return false
	if need == 1 and up() == 0 or need == 2 and up() < 2:
		g.say("Primero hay que subir el auto con el elevador.", true)
		return false
	return true

func take(id: String) -> void:
	if not cb().parts.has(id) or not _reach(id): return
	var r := cb().remove(id)
	if r["error"] != "":
		g.say(r["error"], true)
		return
	g.career.inventory.append(r["item"])
	last[id] = r["item"]
	sel = id
	changed()
	g.say("Sacaste: %s. %s" % [cb().label(id).to_lower(), "Está gastada: elegí la nueva a la derecha." if r["item"]["wear"] > 0.5 else "Quedó en el estante. A la derecha la volvés a usar o comprás otra."])

func put(id: String, it: Dictionary) -> void:
	if not _reach(id): return
	var bare: bool = CarBuild.type_of(id) == "wheel" and it.get("rim", "") == ""
	if bare:
		if not pay(Catalog.price("ri_chapa", "")): return
		it["rim"] = "ri_chapa"
	var e := cb().install(id, it)
	if e != "":
		g.say(e, true)
		return
	g.career.inventory.erase(it)
	sel = id
	if CarBuild.spec(id)[0] > 0: g._set_nm(CarBuild.spec(id)[1])
	if it["wear"] < 0.05: g.step_done("pieza")
	changed("place")

func _empty() -> void:
	var m := cb().missing(sel)
	if not m.is_empty():
		_note("Antes hay que poner:")
		for q in m: _btn(cb().label(q), func(): select(q))
		return
	var type := CarBuild.part_type(sel)
	var have := g.career.inventory.filter(func(i): return i["type"] == type)
	if not have.is_empty(): g._head("En el estante")
	for it in have: _btn("Colocar: " + item_name(it) + ("  y llanta de fábrica %s" % UI.money(Catalog.price("ri_chapa", "")) if type == "tires" and it.get("rim", "") == "" else ""), func(): put(sel, it), it["wear"] < 0.3)
	var fresh := not have.any(func(i): return i["wear"] < 0.3)
	if type == "tires":
		var old: Dictionary = last.get(sel, {})
		if not old.is_empty() and old in g.career.inventory:
			g._head("Goma nueva en la misma llanta")
			for p in Catalog.parts()["tires"]: _btn("%s  %s" % [p["name"], UI.money(int(p["price"]))], func():
				if not pay(int(p["price"])): return
				old["id"] = p["id"]
				old["wear"] = 0.0
				put(sel, old), false, g.career.money < p["price"])
			g._head("Otra llanta con la misma goma")
			for r in g.career.inventory.filter(func(i): return i["type"] == "rims"): _btn("Del estante: %s" % Catalog.part(r["id"])["name"], func():
				g.career.inventory.erase(r)
				g.career.inventory.append(CarBuild.item(old.get("rim", "ri_chapa")))
				old["rim"] = r["id"]
				put(sel, old))
			for p in Catalog.parts()["rims"]: if p["id"] != old.get("rim", ""): _btn("%s  %s" % [p["name"], UI.money(int(p["price"]))], func():
				if not pay(int(p["price"])): return
				g.career.inventory.append(CarBuild.item(old.get("rim", "ri_chapa")))
				old["rim"] = p["id"]
				put(sel, old), false, g.career.money < p["price"])
			return
	g._head("Comprar y poner")
	for p in Catalog.parts()[type]:
		var n: int = int(p["price"]) + (int(Catalog.part("ri_chapa")["price"]) if type == "tires" else 0)
		_btn("%s%s  %s" % [p["name"], " con llanta de fábrica" if type == "tires" else "", UI.money(n)], func():
			if not _reach(sel) or not pay(n): return
			put(sel, CarBuild.item(p["id"], 0.0, "ri_chapa" if type == "tires" else "")), fresh and p == Catalog.parts()[type][0], g.career.money < n)

func tighten(id: String, i: int) -> void:
	if i < 0: return
	var nm := g.wrench_nm * randf_range(0.985, 1.015)
	if g.tool == "impact": nm = CarBuild.spec(id)[1] * randf_range(0.75, 1.4)
	var msg := cb().tighten(id, i, nm)
	g.main.sound.fx("click" if g.tool == "wrench" else "ratchet")
	if msg != "": g.say(msg, true)
	view().refresh_bolts(id, cb().next_bolt(id) if g.career.assist else -1)
	g.career.sync()
	g.refresh()

## Cambia una pieza de una vez, sacando y volviendo a poner lo que la tapa.
func helper(id: String, pid: String, cost: int) -> void:
	if not pay(cost): return
	var it := CarBuild.item(pid)
	if cb().parts.has(id) and cb().parts[id].get("rim", "") != "":
		it["rim"] = cb().parts[id]["rim"]
		cb().parts[id].erase("rim")
	var old := swap(cb(), id, it)
	if not old.is_empty(): g.career.inventory.append(old)
	g.step_done("pieza")
	changed()

func helper_rim(id: String, rim: String, cost: int) -> void:
	if not pay(cost): return
	g.career.inventory.append(CarBuild.item(cb().rim(CarBuild.corner_of(id))))
	cb().parts[id]["rim"] = rim
	changed()

func _same_cost() -> int:
	var it: Dictionary = cb().parts[sel]
	var n := 0
	for c in CarBuild.CORNERS:
		var o: Dictionary = cb().parts.get("wheel_" + c, {})
		if o.is_empty() or "wheel_" + c == sel: continue
		if o["id"] != it["id"] or o["wear"] > it["wear"] + 0.1: n += Catalog.price(it["id"], "") + Career.HELPER_COST
		if o.get("rim", "") != it.get("rim", ""): n += Catalog.price(it.get("rim", "ri_chapa"), "")
	return n

func same_wheels() -> void:
	var it: Dictionary = cb().parts[sel]
	if not pay(_same_cost()): return
	for c in CarBuild.CORNERS:
		var o: Dictionary = cb().parts.get("wheel_" + c, {})
		if o.is_empty() or "wheel_" + c == sel: continue
		if o.get("rim", "") != it.get("rim", ""):
			g.career.inventory.append(CarBuild.item(o.get("rim", "ri_chapa")))
			o["rim"] = it.get("rim", "ri_chapa")
		if o["id"] != it["id"] or o["wear"] > it["wear"] + 0.1:
			g.career.inventory.append(CarBuild.item(o["id"], o["wear"]))
			o["id"] = it["id"]
			o["wear"] = it["wear"]
	changed()

static func swap(b: CarBuild, id: String, it: Dictionary) -> Dictionary:
	var off := []
	var out := {}
	var clear := func(rec: Callable, s: String) -> void:
		for h in b.holding(s): rec.call(rec, h)
		if b.parts.has(s): off.append([s, b.remove(s)["item"]])
	clear.call(clear, id)
	if not off.is_empty() and off[-1][0] == id: out = off.pop_back()[1]
	var brake: float = b.fluids["brake"]
	off.append([id, it])
	off.reverse()
	for q in off:
		b.install(q[0], q[1])
		var sp := CarBuild.spec(q[0])
		b.parts[q[0]]["bolts"].fill(float(sp[1]))
	b.fluids["brake"] = brake # el ayudante purga
	return out

func _fluid() -> void:
	cb().seen[sel] = true
	var oil := cb().oil
	g._title(FLUIDS[sel])
	match sel:
		"oil":
			var e := g.b()
			UI.row(side(), "Varilla", "%s L de %s" % [UI.num(oil["level"] * CarBuild.LITERS, 1), UI.num(CarBuild.LITERS, 1)], UI.GREEN if oil["level"] > 0.85 and oil["level"] < 1.12 else UI.RED)
			_state_row("Aceite", 1.0 - oil["life"])
			UI.row(side(), "Tapón del cárter", "afuera" if oil["plug"] < 0.0 else "%d Nm" % int(oil["plug"]), UI.GREEN if absf(oil["plug"] - CarBuild.DRAIN_NM) < 5.0 else UI.RED)
			if not e.has_slot("oil_filter"):
				_no_filter()
				return
			UI.row(side(), "Filtro", "nuevo" if e.items["oil_filter"]["wear"] < 0.1 else "usado", UI.GREEN if e.items["oil_filter"]["wear"] < 0.1 else UI.YELLOW)
			g._head("1. Vaciar")
			_btn("Sacar el tapón y vaciar", func():
				if not _reach("oil"): return
				oil["plug"] = -1.0
				oil["level"] = 0.0
				changed(), oil_step() == "vaciar", oil["plug"] < 0.0)
			g._head("2. Filtro")
			if e.items["oil_filter"]["wear"] < 0.1: _note("✓  Ya tiene filtro nuevo.", UI.GREEN)
			elif oil["plug"] >= 0.0: _note("Primero sacá el tapón y vaciá el aceite. Después se cambia el filtro.")
			else: _note("Tocá uno: se compra y queda puesto. El viejo se tira.")
			for p in Catalog.parts()["oil_filter"]:
				var n := Catalog.price(p["id"], e.engine_id)
				_btn("%s  %s" % [p["name"], UI.money(n)], func():
					if not _reach("oil") or not pay(n): return
					e.items["oil_filter"] = EngineBuild.new_item(p["id"], e.engine_id)
					e.refresh_health()
					g.step_done("pieza")
					changed("place"), oil["plug"] < 0.0 and e.items["oil_filter"]["wear"] >= 0.1, oil["plug"] >= 0.0 or g.career.money < n)
			g._head("3. Tapón, a %d Nm" % int(CarBuild.DRAIN_NM))
			_btn("Poner el tapón" if oil["plug"] < 0.0 else "Apretar el tapón", drain_plug, oil_step() in ["tapon", "apretar"])
			g._head("4. Cargar, con el auto abajo")
			if oil["plug"] < 0.0: _note("Falta poner el tapón.")
			elif oil["plug"] < 25.0: _note("Falta apretar el tapón.")
			var liters: float = (1.0 - oil["level"]) * CarBuild.LITERS
			if liters > 0.05:
				var full := int(ceil(liters * 2.0 - 0.01)) * 4
				_note("Le faltan %s litros." % UI.num(liters, 1))
				_btn("Cargar aceite hasta %s L  %s" % [UI.num(CarBuild.LITERS, 1), UI.money(full)], func(): fill_oil(full), oil_step() == "cargar", oil["plug"] < 25.0 or g.career.money < full)
				if g.career.money < full: _note("No te alcanza para llenarlo. Podés ir de a medio litro.", UI.YELLOW)
			else: _note("✓  Está lleno.", UI.GREEN)
			if up() == 2 and oil["plug"] > 20.0: _btn("Bajar el auto", func():
				raise(0.0)
				g.refresh())
			_btn("Agregar medio litro  %s" % UI.money(4), func():
				if up() == 2:
					g.say("Bajá el auto para cargar por la tapa de válvulas.", true)
					return
				if oil["plug"] < 0.0:
					g.say("Está sin tapón: se te va todo al piso.", true)
					return
				if not pay(4): return
				var add := 0.5 / CarBuild.LITERS
				oil["life"] = (oil["life"] * oil["level"] + add) / (oil["level"] + add) if oil["level"] > 0.01 else 1.0
				oil["level"] += add
				if oil["level"] > 1.15: g.say("Te pasaste de nivel. Sacá un poco por el tapón.", true)
				changed("click"))
		"brake", "coolant":
			var is_b := sel == "brake"
			_state_row("Estado", 1.0 - cb().fluids[sel])
			_note("Con el tiempo junta agua y el pedal queda esponjoso. Cada vez que se abre un cáliper entra aire." if is_b else "Limpio protege de la corrosión y de que hierva.")
			var n := 18 if is_b else 16
			var ready: bool = not is_b or CarBuild.CORNERS.all(func(c): return cb().parts.has("caliper_" + c))
			_btn("%s  %s" % ["Cambiar el líquido y purgar las cuatro ruedas" if is_b else "Vaciar y cargar refrigerante nuevo", UI.money(n)], func():
				if not pay(n): return
				cb().fluids[sel] = 1.0
				changed(), true, not ready)
			if not ready: _note("Primero poné todos los cálipers y cilindros.", UI.YELLOW)
		"align":
			UI.row(side(), "Desvío", "%s°" % UI.num(absf(cb().align), 1), UI.GREEN if absf(cb().align) < 0.15 else UI.YELLOW if absf(cb().align) < 0.8 else UI.RED)
			_note("Desalineado tira para un costado y se come las gomas. Se corre al cambiar brazos o amortiguadores, y con los golpes.")
			var ok: bool = CarBuild.CORNERS.all(func(c): return ["arm", "shock", "wheel"].all(func(t): return cb().is_tight("%s_%s" % [t, c])))
			_btn("Alinear las cuatro ruedas  %s" % UI.money(ALIGN), func():
				if not pay(ALIGN): return
				cb().align = 0.0
				changed(), true, not ok or absf(cb().align) < 0.05)
			if not ok: _note("Primero tiene que estar todo el tren puesto y apretado.", UI.YELLOW)

## Pone el tapón si está afuera, y si ya está puesto lo aprieta. Con la guía, el torquímetro va solo a la medida.
func drain_plug() -> void:
	if not _reach("oil"): return
	var oil := cb().oil
	if g.career.assist: g._set_nm(CarBuild.DRAIN_NM)
	if oil["plug"] < 0.0: oil["plug"] = 0.0
	else:
		var nm := g.wrench_nm * randf_range(0.985, 1.015)
		if nm > CarBuild.DRAIN_NM * 1.6: g.say("Te pasaste: casi barrés la rosca del cárter.", true)
		oil["plug"] = nm
	changed("click")

## Baja el auto si hace falta y completa el nivel de una vez.
func fill_oil(cost: int) -> void:
	var oil := cb().oil
	if oil["plug"] < 25.0 or oil["level"] >= 1.0 or not pay(cost): return
	raise(0.0)
	oil["life"] = 1.0 if oil["level"] < 0.01 else oil["life"] * oil["level"] + 1.0 - oil["level"]
	oil["level"] = 1.0
	changed("click")
	g.say("Cargaste el aceite: quedó en %s litros." % UI.num(CarBuild.LITERS, 1))

## Clic en la silueta de algo que falta: pone una buena del estante, o muestra cuáles comprar.
func place_ghost(id: String) -> void:
	if sel != id: select(id)
	var good := g.career.inventory.filter(func(i): return i["type"] == CarBuild.part_type(id) and i["wear"] < 0.3)
	if good.is_empty(): g.say("No tenés uno bueno en el estante. Tocá uno a la derecha: se compra y queda puesto.")
	else: put(id, good[0])

## El motor quedó sin filtro (o sin algo antes): decir qué falta y resolverlo acá mismo.
func _no_filter() -> void:
	var e := g.b()
	if not e.can_place("oil_filter"):
		_note("Al motor le faltan piezas. Hay que terminarlo antes de cargarle aceite.", UI.YELLOW)
		_btn("Ir al motor", func(): g.set_tab("Motor"), true)
		return
	_note("Al motor le falta el filtro de aceite. Tocá uno: se compra y queda puesto.", Garage.MISSING)
	var fit := func(it: Dictionary) -> void:
		var err := g.career.place("oil_filter", it)
		if err != "":
			g.say(err, true)
			return
		e.installed["oil_filter"]["bolts"].fill(e.slot("oil_filter")["spec"])
		g.view.add_slot("oil_filter", false)
		view().mount_engine(e)
		if it["wear"] < 0.1: g.step_done("pieza")
		changed("place")
	for p in Catalog.parts()["oil_filter"]:
		var n := Catalog.price(p["id"], e.engine_id)
		_btn("%s  %s" % [p["name"], UI.money(n)], func():
			var it := g.career.buy(p["id"], e.engine_id)
			if not it.is_empty(): fit.call(it), p == Catalog.parts()["oil_filter"][0], g.career.money < n)
	for it in g.career.available("oil_filter", e.engine_id): _btn("Volver a poner: %s, %d %% de vida" % [Catalog.part(it["id"])["name"].to_lower(), int((1.0 - it["wear"]) * 100)], func(): fit.call(it))

## --- Chapa ---

const VINYL := ["#e9e4d6", "#101113", "#b3201a", "#e0a81a", "#1d4f91", "#2f7d4a", "#e2661a", "#7fb6d6", "#8d929a", "#c49a3c"]

## Cambia una parte del vinilo y repinta. No cuesta nada: es para probar tranquilo.
func vinyl(key: String, v: Variant) -> void:
	var b := cb()
	b.design = b.look().duplicate()
	b.design[key] = v
	for p in g.car_view.panels: g.car_view.refresh_panel(p)
	g.refresh()

func panel_body() -> void:
	var b := cb()
	if sel == "" or not b.panels.has(sel):
		g._title("Chapa y pintura", "%s, %d %%" % [g.career.car_name(), int(round(b.body() * 100))])
		jobs_box()
		g._head("Todo el auto")
		_btn("Lavar y pulir  %s" % UI.money(25), func():
			if not pay(25): return
			b.polish()
			panel_changed(), b.dirt > 0.3)
		var all := g.career.restore_cost()
		if b.body() < 0.995: _btn("Que el ayudante la deje como nueva  %s" % UI.money(all), func():
			if g.career.restore_body(): panel_changed(), false, g.career.money < all)
		var ready := b.panels.keys().filter(func(p): return p not in CarBuild.ITEMS and b.next_work(p) == "paint")
		if not ready.is_empty(): _btn("Pintar lo que está con fondo: %d  %s" % [ready.size(), UI.money(CarBuild.WORK["paint"] * ready.size())], func():
			if not pay(CarBuild.WORK["paint"] * ready.size()): return
			for p in ready: b.work(p, "paint")
			panel_changed(), true)
		g._head("Color")
		_note("Elegí el color del auto. Después hay que pintar cada pieza, o todas juntas.")
		var hf := HFlowContainer.new()
		for col in Finds.COLORS:
			var cbt := UI.button("  ", func():
				b.color = col
				g.career.sync()
				g.refresh())
			cbt.tooltip_text = Jobs.COLOR_NAME[col]
			cbt.add_theme_stylebox_override("normal", UI.sb(Color(col), UI.YELLOW if b.color == col else UI.LINE, 9))
			cbt.add_theme_stylebox_override("hover", UI.sb(Color(col).lightened(0.2), UI.INK, 9))
			hf.add_child(cbt)
		side().add_child(hf)
		var other := b.panels.keys().filter(func(p): return p not in CarBuild.ITEMS and b.panels[p]["color"] != b.color and b.next_work(p) == "")
		if not other.is_empty():
			var n: int = CarBuild.WORK["paint"] * other.size()
			_btn("Pintar las %d piezas sanas de %s  %s" % [other.size(), Jobs.COLOR_NAME.get(b.color, "ese color"), UI.money(n)], func():
				if not pay(n): return
				for p in other: b.work(p, "paint")
				panel_changed(), true)
		g._head("Vinilo")
		_note("Se pone sobre la pintura y se puede cambiar cuando quieras.")
		var look := b.look()
		var kinds := HFlowContainer.new()
		for i in CarBuild.DESIGNS.size():
			var kb := UI.button(CarBuild.DESIGNS[i], func(): vinyl("kind", i), i == look["kind"])
			kb.add_theme_font_size_override("font_size", 17)
			kinds.add_child(kb)
		side().add_child(kinds)
		_note("Color del vinilo")
		var vf := HFlowContainer.new()
		for col in VINYL:
			var vb := UI.button("  ", func(): vinyl("col", col))
			vb.add_theme_stylebox_override("normal", UI.sb(Color(col), UI.YELLOW if look["col"] == col else UI.LINE, 9))
			vb.add_theme_stylebox_override("hover", UI.sb(Color(col).lightened(0.2), UI.INK, 9))
			vf.add_child(vb)
		side().add_child(vf)
		var nh := HBoxContainer.new()
		var nl := UI.label("Número: %s" % (str(look["num"]) if look["num"] >= 0 else "sin número"), 20)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nh.add_child(nl)
		for q in [["−10", -10], ["−1", -1], ["+1", 1], ["+10", 10]]: nh.add_child(UI.button(q[0], func(): vinyl("num", clampi(look["num"] + q[1], -1, 99))))
		side().add_child(nh)
		_btn("Sacarle una foto para el Muro", func(): Photo.open(g), true)
		return
	var d: Dictionary = b.panels[sel]
	g._title(CarBuild.PANEL_LABEL[sel])
	UI.row(side(), "Estado", "%d %%" % int(round(b.quality(sel) * 100)), UI.GREEN if b.quality(sel) > 0.94 else UI.YELLOW)
	var price := b.panel_price(sel)
	if d.has("wear"):
		_btn("Cambiar por nuevo  %s" % UI.money(price), func():
			if not pay(price): return
			b.renew(sel)
			panel_changed(sel), true, d["wear"] < 0.02)
		return
	UI.row(side(), "Bollos", "%d %%" % int(d["dent"] * 100), UI.GREEN if d["dent"] < 0.05 else UI.RED)
	UI.row(side(), "Óxido", "%d %%%s" % [int(d["rust"] * 100), ", picada" if d["rust"] > CarBuild.HOLED else ""], UI.GREEN if d["rust"] < 0.03 else UI.RED)
	UI.row(side(), "Pintura", CarBuild.STAGES[d["stage"]] if d["stage"] > 0 else "de otro color" if d["color"] != b.color else "opaca" if d["fade"] > 0.35 else "buena", UI.GREEN if d["stage"] == 0 and d["fade"] < 0.1 and d["color"] == b.color else UI.YELLOW)
	g._head("Trabajo que sigue")
	var w := b.next_work(sel)
	if w == "" and d["color"] != b.color: w = "paint"
	if w == "":
		side().add_child(UI.label("✓  Terminada." if d["fade"] < 0.1 else "Con lavar y pulir queda.", 20, UI.GREEN))
	else:
		var c: int = CarBuild.WORK[w]
		_btn("%s  %s" % [CarBuild.WORK_LABEL[w], UI.money(c)], func():
			if not pay(c): return
			var e := b.work(sel, w)
			if e != "": g.say(e, true)
			panel_changed(sel), true)
		var total := int(b.work_cost(sel) * 1.6)
		_btn("Que la termine el ayudante  %s" % UI.money(total), func():
			if not pay(total): return
			b.finish(sel)
			panel_changed(sel), false, g.career.money < total)
	if d["dent"] + d["rust"] > 0.0: _btn("Cambiar por una nueva, sin pintar  %s" % UI.money(price), func():
		if not pay(price): return
		b.renew(sel)
		panel_changed(sel), false, g.career.money < price)

## --- Clics ---

func click(h: Dictionary, right: bool) -> void:
	var id: String = h.get("panel", "") if body_tab() else h.get("slot", "")
	if id == "":
		if _pending(): g.say("Terminá a la derecha lo que empezaste. Para soltarlo, tocá Escape.")
		else:
			if sel != "": select("")
			if h.get("motor", false): g.say("%s: se pone y se saca en la pestaña Motor." % h["name"])
		return
	if id == "drain":
		if sel != "oil": select("oil")
		if not right and cb().oil["plug"] < 25.0: drain_plug()
		return
	if right and not body_tab():
		if cb().parts.has(id): take(id)
	elif not body_tab() and id in view().ghosts: place_ghost(id)
	elif h.get("bolt", -1) >= 0: tighten(id, h["bolt"])
	else: select(id)

func hover(h: Dictionary) -> String:
	var id: String = h.get("panel", "") if body_tab() else h.get("slot", "")
	if id == "": return h.get("name", "")
	if body_tab(): return "%s  %d %%" % [CarBuild.PANEL_LABEL[id], int(round(cb().quality(id) * 100))]
	if id == "drain":
		var nm: float = cb().oil["plug"]
		return "Falta el tapón del cárter. Clic para ponerlo" if nm < 0.0 else "Tapón del cárter: %d de %d Nm%s" % [int(nm), int(CarBuild.DRAIN_NM), ". Clic para apretarlo" if nm < 25.0 else ""]
	if id in view().ghosts: return "Falta: %s. Clic para colocar" % cb().label(id).to_lower()
	if h.get("bolt", -1) >= 0: return "Tornillo: %d de %d Nm" % [int(cb().parts[id]["bolts"][h["bolt"]]), CarBuild.spec(id)[1]]
	return cb().label(id)
