class_name Help
extends Control
## Tutorial corto por temas, primeros pasos y recomendaciones. Se abre con F1.

const PAGES := [
	["Qué se puede hacer", [
		["h", "Este es tu taller"],
		["p", "Armás motores, arreglás autos propios y de clientes, los pintás, los mejorás y salís a correr. Todo se hace a mano o pagándole al ayudante."],
		["b", "Encargos", "arreglás autos de clientes y cobrás. Al principio casi no tenés plata: se empieza por acá y después se compran autos."],
		["b", "Salir a la ruta", "recorrés pueblos, granjas y desarmaderos para encontrar autos y comprarlos. Si el tuyo no anda, te prestan una camioneta."],
		["b", "Picadas", "400 metros contra rivales cada vez más rápidos."],
		["b", "Club", "copas, álbum de autos, logros, temporada del mes y el Muro para mostrar tus autos."],
		["b", "En línea", "salas con amigos, o una sala de práctica con pilotos de la computadora."],
		["b", "Prueba libre", "está en el menú principal: cualquier auto, plata de sobra y nada se guarda. Sirve para probar todo."],
		["k", "W y S", "en el taller, acercarte y alejarte"], ["k", "A y D", "dar la vuelta alrededor del auto o del motor. Con el mouse también se puede"]]],
	["Cambiar una pieza", [
		["h", "Sacar, comprar y poner"],
		["n", "Tocá la pieza en el auto, en el motor o en la lista de la izquierda."],
		["n", "Apretá Sacar a la derecha. También sirve el clic derecho sobre la pieza."],
		["n", "Donde estaba queda la silueta amarilla y a la derecha aparecen los repuestos. Tocá Comprar y poner."],
		["n", "Apretá los tornillos marcados. El torquímetro ya queda en la medida justa."],
		["p", "Si te perdés, mirá el recuadro Te falta poner, arriba a la derecha: dice qué falta y te lleva hasta esa pieza. Lo que falta también aparece en naranja en la lista."],
		["p", "Si algo no sale, es porque otra pieza lo tapa. El juego te dice cuál va afuera primero."]]],
	["Cambiar aceite y filtro", [
		["h", "Pestaña Mecánica, Aceite y filtro"],
		["n", "El auto sube solo en el elevador. Sacá el tapón y dejá que se vacíe."],
		["n", "Comprá el filtro nuevo en el mismo panel."],
		["n", "Poné el tapón y apretalo a 30 Nm, con los botones o tocando la marca amarilla debajo del motor."],
		["n", "Tocá Cargar aceite: el auto baja solo y queda en 4,5 litros. También podés cargar de a medio litro."]]],
	["Armar un motor", [
		["h", "De block vacío a primer arranque"],
		["n", "Rectificadora: cilindros, cigüeñal y tapa vienen gastados. Hacelo antes de comprar pistones y cojinetes."],
		["n", "Motor: seguí la guía amarilla de abajo. Comprar todo lo que falta trae de una vez las piezas a medida."],
		["n", "Puesta a punto: dejá cada ajuste en su referencia."],
		["n", "Banco: medí la potencia. Si algo está mal, el diagnóstico te lo dice."],
		["p", "Que lo haga el ayudante cuesta poco y arma el paso que sigue. Sirve para avanzar o para aprender mirando."]]],
	["Manejar en la calle", [
		["k", "W y S", "acelerar, frenar y marcha atrás"], ["k", "A y D", "doblar"], ["k", "Espacio", "freno de mano"],
		["k", "F", "entrar, ver un auto en venta, revolver"], ["k", "G", "bajar del auto y caminar"], ["k", "M", "mapa. Tocá un lugar para marcar el destino, y acercá con la rueda"],
		["k", "C", "cambiar la cámara"], ["k", "Clic derecho", "arrastrar para mirar alrededor"], ["k", "L", "luces"], ["k", "Esc", "pausa, volver al taller o al camino"],
		["p", "El mapa marca un desarmadero cerca de tu taller. Lo demás hay que encontrarlo: pueblos, granjas, casas abandonadas y corralones aparecen en el mapa cuando llegás. No todos tienen autos, y cambian cada tres días. Regateá siempre: es gratis."]]],
	["Correr una picada", [
		["n", "Calentá las cubiertas: mantené B y W unos segundos, hasta que diga A punto."],
		["n", "Apretá Enter para que arranque el semáforo."],
		["n", "Con la luz verde, acelerá con W. Si salís antes, perdés."],
		["n", "Pasá el cambio con E cuando la aguja entra en la zona verde. Un cambio perfecto entra más rápido; uno temprano o tarde te hace perder tiempo."],
		["n", "Corregí con A y D para no salirte del carril."],
		["p", "De entrada los cambios los pasás vos y el embrague va solo. Con T elegís caja automática, que es más lenta, o manual completa, con el embrague en Espacio. Los rivales también se equivocan al cambiar, los primeros más que los últimos."]]],
	["El Club", [
		["h", "Metas para rato"],
		["b", "Copas", "doce copas con tres categorías y cuatro fechas cada una. Cada copa pide un tipo de auto, así que conviene tener varios."],
		["b", "Colección", "un modelo entra al álbum cuando lo tenés con la chapa al 95 % y listo para andar. Después lo podés vender: queda en el álbum."],
		["b", "Dónde buscar", "los autos cambian cada tres días de juego y los que te faltan salen más seguido. Los de colección y alta gama están sobre todo en las estancias."],
		["b", "Temporada", "sumás puntos corriendo, trabajando y encontrando autos. Todo vuelve a cero el primer día del mes, pero la división no se pierde."],
		["b", "Muro", "elegí un vinilo en Chapa, sacá la foto y publicala. Tus amigos la ven y la comentan cuando están en la misma sala."]]],
	["Jugar en línea", [
		["n", "Uno crea la sala en la pestaña En línea y copia el código."],
		["n", "Los demás pegan el código y entran. Pueden ser hasta 8."],
		["n", "Se desafían desde la lista de jugadores, con apuesta o sin apuesta. En la ruta se ven entre ustedes."],
		["b", "Torneo", "8 o 10 carreras con 4, 5 o 6 autos a la vez. El primero suma 5 puntos, el segundo 3 y el tercero 1. Con falta o sin llegar no se suma. Los lugares libres los ocupan pilotos de la computadora."],
		["p", "Si no hay nadie conectado, Sala de práctica trae tres pilotos de la computadora que aceptan desafíos, te desafían y andan por el mapa. Sirve para conocer el modo antes de invitar gente."],
		["p", "Todos necesitan la misma versión del juego."]]],
	["Recomendaciones", [
		["b", "Primero un encargo", "elegí uno de frenos, de service o de chapa. Cada oferta dice cuánto vas a gastar."],
		["b", "Si no llegás a los repuestos", "en los trabajos chicos el cliente te adelanta la plata, una vez por día, y la descuenta al pagar."],
		["b", "Revisión completa", "cuesta poco y muestra qué está gastado de verdad. No cambies lo que está sano."],
		["b", "No gastes todo en el motor", "frenos y cubiertas buenas hacen más diferencia en la calle."],
		["b", "Cubiertas antes que caballos", "en la picada, si patina no sirve tener más potencia."],
		["b", "Mejorá de a una cosa", "medí en el Banco antes y después, así sabés qué sirvió."],
		["b", "Cuidado con el turbo", "más presión pide menos avance. Si detona, rompe pistones."],
		["b", "Si va lento", "Menú, Opciones, bajá la calidad. Ahí también se ven los cuadros por segundo."],
		["b", "Si algo falla", "apretá F8 en cualquier momento. El reporte junta solo los datos técnicos y vos contás qué pasó."]]]]

## Primeros pasos: [clave, texto]. Se marcan solos y dejan un poco de plata.
const STEPS := [["encargo", "Entregá un encargo"], ["revision", "Hacé una revisión completa del auto en Mecánica"], ["pieza", "Cambiá una pieza gastada"], ["ruta", "Salí a la ruta y manejá 1 km"], ["lugar", "Encontrá un lugar nuevo en el mapa"], ["picada", "Terminá una pasada en Picadas"]]
const REWARD := 60

var career: Career
var page := 0
var _index: VBoxContainer
var _body: VBoxContainer
var _scroll: ScrollContainer

static func is_open(parent: Control) -> bool: return parent != null and parent.get_children().any(func(o): return o is Help and not o.is_queued_for_deletion())

static func open(parent: Control, c: Career = null, at := 0) -> Help:
	for o in parent.get_children(): if o is Help: o.queue_free()
	var h := Help.new()
	h.career = c
	h.page = at
	parent.add_child(h)
	return h

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var v := UI.panel(self, Control.PRESET_CENTER, Rect2(-560, -350, 1120, 700))
	var top := HBoxContainer.new()
	var t := UI.label("Ayuda", 38, UI.INK, "Bold")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	if is_inside_tree() and get_tree().root.has_node("Main"): top.add_child(UI.button("Reportar un error (F8)", func(): Report.open(get_tree().root.get_node("Main"))))
	top.add_child(UI.button("Cerrar (Esc)", close, true))
	v.add_child(top)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	_index = VBoxContainer.new()
	_index.custom_minimum_size.x = 270
	h.add_child(_index)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 11)
	_scroll.add_child(_body)
	show_page(page)

func close() -> void: queue_free()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if get_tree().root.get_node_or_null("Main/Reporte"): return
		if e.physical_keycode in [KEY_ESCAPE, KEY_F1]: close()
		get_viewport().set_input_as_handled()

func show_page(i: int) -> void:
	page = i
	UI.clear(_index)
	for k in PAGES.size():
		var b := UI.button(PAGES[k][0], func(): show_page(k), k == i)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_index.add_child(b)
	UI.clear(_body)
	_scroll.scroll_vertical = 0
	_body.add_child(UI.label(PAGES[i][0], 32, UI.YELLOW, "Bold"))
	var n := 0
	for q in PAGES[i][1]:
		match q[0]:
			"h": _body.add_child(UI.label(q[1], 25, UI.INK, "SemiBold", true))
			"p": _body.add_child(UI.label(q[1], 22, UI.INK, "Medium", true))
			"n":
				n += 1
				_line(str(n), q[1], 34, "Bold")
			"b": _line("·", "%s: %s" % [q[1], q[2]], 20, "Bold")
			"k": _line(q[1], q[2], 130, "SemiBold")
	if i == 0 and career: steps_list(_body, career)

func _line(a: String, b: String, w: float, weight: String) -> void:
	var h := HBoxContainer.new()
	var l := UI.label(a, 22, UI.YELLOW, weight)
	l.custom_minimum_size.x = w
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.size_flags_vertical = Control.SIZE_FILL
	h.add_child(l)
	var t := UI.label(b, 22, UI.INK, "Medium", true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	_body.add_child(h)

static func steps_list(box: Control, c: Career) -> void:
	box.add_child(UI.label("Primeros pasos", 24, UI.YELLOW, "SemiBold"))
	for s in STEPS:
		var ok := c.did(s[0])
		box.add_child(UI.label(("✓  " if ok else "·  ") + s[1], 20, UI.GREEN if ok else UI.INK, "Medium", true))
