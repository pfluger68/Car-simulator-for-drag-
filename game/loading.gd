class_name Loading
extends CanvasLayer
## Pantalla de "Cargando" mientras se arma otro lugar del juego.
##
## Armar la ciudad o el taller ocupa el mismo hilo que dibuja, así que los nodos
## comunes no se actualizan hasta el final. Por eso se dibuja directo en el
## servidor gráfico y cada paso fuerza un cuadro: la rueda avanza, Windows no da
## el juego por colgado y show_world() y compañía terminan en la misma llamada.

const TIPS := [
	"En la ruta, M abre el mapa y G te baja del auto.",
	"Los encargos son la mejor forma de juntar plata al principio.",
	"Calentá las cubiertas antes de cada picada: mantené B y W.",
	"Antes de comprar un auto, probá regatear el precio.",
	"Si te perdés, F1 abre la ayuda en cualquier lado.",
	"A pie podés revolver las pilas y los galpones para buscar repuestos.",
	"Cambiá cuando la aguja entra en la zona verde.",
]
const EVERY := 33      # ms entre cuadros mientras se arma
const SMOOTH := 0.08   # un cuadro más corto que esto ya va fluido
const PATIENCE := 1.5  # s: en una PC lenta no se espera más que esto
const FADE := 0.25

static var _now: Loading # la que se está viendo, si hay

var off := false         # las pruebas que sacan fotos no la quieren
var _ci := RID()
var _title := ""
var _what := ""
var _tip := 0
var _goal := 0.0
var _shown := 0.0
var _building := false
var _last := 0
var _held := 0.0
var _calm := 0
var _frames := 0
var _fade := 0.0

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_tip = randi() % TIPS.size()

func _exit_tree() -> void:
	if _now == self: _now = null
	if _ci.is_valid(): RenderingServer.free_rid(_ci)
	_ci = RID()

static func on() -> bool: return _now != null

## Cuenta un paso del armado. part va de 0 a 1. Sin pantalla de carga no hace nada.
static func step(what: String, part: float) -> void:
	if _now and _now._building: _now._step(what, part)

## Para los bucles largos: mantiene la rueda en movimiento dentro del mismo paso.
static func beat() -> void:
	if _now and _now._building and Time.get_ticks_msec() - _now._last >= EVERY: _now._step(_now._what, _now._goal / 0.9 + 0.004)

func open(title: String) -> void:
	# Sin ventana, o con el dibujo apagado, no hay nada que mostrar
	if off or DisplayServer.get_name() == "headless" or not RenderingServer.render_loop_enabled: return
	_now = self
	_title = title
	_what = ""
	_tip = (_tip + 1) % TIPS.size()
	_goal = 0.0
	_shown = 0.0
	_building = true
	_fade = 0.0
	if not _ci.is_valid():
		_ci = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_ci, get_canvas())
	RenderingServer.canvas_item_set_modulate(_ci, Color.WHITE)
	RenderingServer.canvas_item_set_visible(_ci, true)
	set_process(false)
	get_viewport().gui_disable_input = true # un clic de más no llega a una pantalla a medio armar
	get_viewport().disable_3d = true
	_frame()

func _step(what: String, part: float) -> void:
	_what = what
	_goal = maxf(_goal, minf(part, 1.0) * 0.9)
	if Time.get_ticks_msec() - _last >= EVERY: _frame()

func _frame() -> void:
	var t := Time.get_ticks_msec()
	_shown = lerpf(_shown, _goal, 1.0 - exp(-minf(t - _last, 200.0) * 0.008))
	_last = t
	DisplayServer.process_events()
	_paint()
	RenderingServer.force_draw()

## El lugar ya está armado: falta que la placa de video prepare los primeros cuadros.
func close() -> void:
	if _now != self: return
	_building = false
	_goal = 1.0
	_what = "Últimos detalles"
	_held = 0.0
	_calm = 0
	_frames = 0
	get_viewport().disable_3d = false
	set_process(true)

func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec()
	var dt := (t - _last) / 1000.0 # el reloj de verdad: el motor recorta los cuadros largos
	_last = t
	if _now == self:
		_held += dt
		_calm = _calm + 1 if dt < SMOOTH else 0
		_shown = lerpf(_shown, _goal, 1.0 - exp(-dt * 12.0))
		_frames += 1
		if _calm >= 4 or _held > PATIENCE and _frames > 3:
			_now = null
			_shown = 1.0
			get_viewport().gui_disable_input = false
	else:
		_fade += minf(dt, 0.05) / FADE
		RenderingServer.canvas_item_set_modulate(_ci, Color(1, 1, 1, maxf(0.0, 1.0 - _fade)))
		if _fade >= 1.0:
			RenderingServer.canvas_item_set_visible(_ci, false)
			set_process(false)
	_paint()

func _paint() -> void:
	var rs := RenderingServer
	var s := get_viewport().get_visible_rect().size
	var wide := minf(s.x * 0.62, 1100.0)
	var x := (s.x - wide) / 2.0
	var y := s.y * 0.6
	rs.canvas_item_clear(_ci)
	rs.canvas_item_add_rect(_ci, Rect2(Vector2.ZERO, s), Color("121416"))
	_text(_title, Vector2(x, y - 150.0), 64, UI.INK, "Bold")
	_text(_what + "...", Vector2(x, y - 104.0), 26, UI.DIM, "Medium")
	# La calle: lo recorrido queda en amarillo y la rueda marca por dónde va
	var at := x + wide * _shown
	rs.canvas_item_add_rect(_ci, Rect2(x, y, wide, 26.0), Color("25292c"))
	rs.canvas_item_add_rect(_ci, Rect2(x, y, at - x, 4.0), UI.YELLOW)
	var dash := x + 14.0
	while dash < x + wide - 30.0:
		rs.canvas_item_add_rect(_ci, Rect2(dash, y + 13.0, 28.0, 3.0), UI.YELLOW if dash < at else Color("4a4f52"))
		dash += 56.0
	var r := 30.0
	var c := Vector2(at, y - r)
	rs.canvas_item_add_circle(_ci, c, r, Color("2c3033"), true)
	rs.canvas_item_add_circle(_ci, c, r * 0.66, Color("b9bdbd"), true)
	rs.canvas_item_add_circle(_ci, c, r * 0.56, Color("3a3f42"), true)
	var turn := at / r + _last * 0.004 # gira aunque la barra espere
	for i in 5:
		var d := Vector2.from_angle(turn + TAU * i / 5.0)
		rs.canvas_item_add_line(_ci, c, c + d * r * 0.6, Color("b9bdbd"), 5.0, true)
	rs.canvas_item_add_circle(_ci, c, r * 0.16, UI.YELLOW, true)
	_text(TIPS[_tip], Vector2(x, y + 86.0), 24, UI.INK, "Medium")

func _text(t: String, at: Vector2, size: int, col: Color, w: String) -> void:
	UI.font(w).draw_string(_ci, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
