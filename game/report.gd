class_name Report
extends Control
## Reportar un error: junta los datos que hacen falta para arreglarlo, los guarda
## en una carpeta y, si el jugador quiere, abre la página de reportes ya escrita.
## Nada se manda solo: siempre lo envía el jugador.

const URL := "https://github.com/pfluger68/Car-simulator-for-drag-/issues/new"
const OPEN := "user://abierto.txt" # existe mientras el juego está abierto
const TEXT := 1200

static var crashed := false # la vez anterior no se cerró bien

var main: Node
var where := ""
var shot: Image
var _text: TextEdit
var _box: VBoxContainer

## Se llama al arrancar: si quedó la marca, la última vez se cerró de golpe.
static func started() -> void:
	crashed = FileAccess.file_exists(OPEN)
	var f := FileAccess.open(OPEN, FileAccess.WRITE)
	if f: f.store_string(str(Time.get_unix_time_from_system()))

static func closed() -> void: if FileAccess.file_exists(OPEN): DirAccess.remove_absolute(OPEN)

static func open(m: Node) -> void:
	if m.get_node_or_null("Reporte"): return
	var im: Image = null
	if DisplayServer.get_name() != "headless": im = m.get_viewport().get_texture().get_image()
	var l := CanvasLayer.new()
	l.name = "Reporte"
	l.layer = 30
	m.add_child(l)
	var r := Report.new()
	r.main = m
	r.shot = im
	r.where = place(m)
	l.add_child(r)

static func place(m: Node) -> String:
	var s: Node = m.screen
	if s is Garage: return "Taller, " + s.tab + (", Club: " + s.club().page if s.club() else "")
	if s is RaceScreen: return "Picada" + (" en línea" if not s.online.is_empty() else ", copa " + s.cup["cup"] if not s.cup.is_empty() else "")
	if s is WorldScreen: return "Mapa, x %d z %d" % [int(s.car.pos.x), int(s.car.pos.y)]
	return "Menú"

## Datos técnicos, sin nombres de carpetas del usuario.
static func details(m: Node, at: String) -> String:
	var out := ["Versión: %s" % ProjectSettings.get_setting("application/config/version"), "Dónde: " + at,
		"Sistema: %s %s" % [OS.get_name(), OS.get_version()], "Placa de video: %s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()],
		"Procesador: %s, %d núcleos" % [OS.get_processor_name(), OS.get_processor_count()], "Memoria: %d MB" % (OS.get_memory_info()["physical"] / 1048576),
		"Pantalla: %s, calidad %s, %d cuadros por segundo" % [str(m.get_viewport().get_visible_rect().size), Gfx.NAMES[Gfx.level], Engine.get_frames_per_second()]]
	if m.career:
		var c: Career = m.career
		out.append("Partida: día %d, %d autos, auto en uso %s, %s%s" % [int(c.world["day"]) + 1, c.cars.size(), c.model(), UI.money(c.money), ", prueba libre" if c.demo else ""])
		out.append("En línea: %s" % ("sí, %d en la sala" % m.net.players.size() if m.net.active() else "no"))
	return "\n".join(out)

## Las últimas líneas del registro. Con "before", el de la vez anterior.
static func log_tail(before: bool, lines := 60) -> String:
	var dir := "user://logs"
	if not DirAccess.dir_exists_absolute(dir): return ""
	var old := Array(DirAccess.get_files_at(dir)).filter(func(n): return n.ends_with(".log") and n != "godot.log")
	old.sort()
	var n: String = old[-1] if before and not old.is_empty() else "godot.log"
	return hide_paths("\n".join(FileAccess.get_file_as_string(dir + "/" + n).split("\n").slice(-lines)))

## Saca el nombre de usuario de Windows que aparece en las rutas.
static func hide_paths(t: String) -> String:
	t = t.replace(OS.get_user_data_dir(), "(carpeta del juego)")
	for v in ["USERPROFILE", "HOME"]:
		var h := OS.get_environment(v)
		if h.length() > 3: t = t.replace(h, "(usuario)").replace(h.replace("\\", "/"), "(usuario)")
	return t

## Guarda el reporte y devuelve la carpeta.
static func write(m: Node, text: String, at: String, im: Image, before := false) -> String:
	var dir := "user://reportes/" + Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/reporte.txt", FileAccess.WRITE)
	if f:
		f.store_string("%s\n\n%s\n\n--- Registro ---\n%s\n" % [text, details(m, at), log_tail(before, 400)])
		f.close()
	if im: im.save_jpg(dir + "/pantalla.jpg", 0.85)
	if m.career and not m.career.demo: m.career.save()
	if FileAccess.file_exists(Career.path): DirAccess.copy_absolute(Career.path, dir + "/partida.json")
	return dir

## Página de reportes con el texto puesto. Las direcciones muy largas fallan, así que se recorta.
static func link(text: String, info: String, log: String) -> String:
	var title := text.strip_edges().split("\n")[0].left(70)
	var body := "%s\n\n```\n%s\n```\n" % [text, info]
	var out := ""
	while true:
		out = "%s?title=%s&body=%s" % [URL, title.uri_encode(), (body + ("\nRegistro:\n```\n%s\n```\n" % log if log != "" else "")).uri_encode()]
		if out.length() < 6500 or log == "": return out
		log = log.right(int(log.length() * 0.7)) if log.length() > 200 else ""
	return out

func _ready() -> void:
	theme = UI.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_box = UI.panel(self, Control.PRESET_CENTER, Rect2(-390, -260, 780, 10))
	_box.add_child(UI.label("Reportar un error", 36, UI.INK, "Bold"))
	_box.add_child(UI.label("Contá qué estabas haciendo, qué pasó y qué esperabas que pasara.", 21, UI.DIM, "Medium", true))
	_text = TextEdit.new()
	_text.name = "Reporte"
	_text.custom_minimum_size.y = 170
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.placeholder_text = "Por ejemplo: saqué la rueda y no la pude volver a poner."
	_box.add_child(_text)
	_box.add_child(UI.label("Se agregan solos la versión, tu placa de video, en qué parte del juego estabas, una captura de pantalla y una copia de la partida. Nada se envía hasta que vos lo mandes.", 19, UI.DIM, "Medium", true))
	var h := HBoxContainer.new()
	_box.add_child(h)
	h.add_child(UI.button("Preparar el reporte", _prepare, true))
	h.add_child(UI.button("Cancelar", close))
	_text.grab_focus()

func close() -> void: get_parent().queue_free()

func _prepare() -> void:
	var t := _text.text.strip_edges().left(TEXT)
	if t == "":
		_text.placeholder_text = "Escribí aunque sea una frase, así sabemos qué buscar."
		return
	var dir := write(main, t, where, shot, crashed)
	var info := details(main, where)
	var url := link(t, info, log_tail(crashed, 25))
	crashed = false
	UI.clear(_box)
	_box.add_child(UI.label("Reporte listo", 36, UI.GREEN, "Bold"))
	_box.add_child(UI.label("Quedó guardado en una carpeta. Ahora elegí cómo mandarlo:", 21, UI.INK, "Medium", true))
	_box.add_child(UI.button("Publicarlo en la página del juego", func(): OS.shell_open(url), true))
	_box.add_child(UI.label("Se abre el navegador con el texto escrito. Hace falta una cuenta gratis de GitHub y el reporte lo ve cualquiera. Podés arrastrar la captura desde la carpeta.", 18, UI.DIM, "Medium", true))
	_box.add_child(UI.button("Abrir la carpeta para mandarlo por mensaje", func(): OS.shell_open(ProjectSettings.globalize_path(dir))))
	var c := UI.button("Copiar el texto", func(): pass)
	c.pressed.connect(func():
		DisplayServer.clipboard_set(t + "\n\n" + info)
		c.text = "Texto copiado")
	_box.add_child(c)
	_box.add_child(UI.button("Seguir jugando", close))

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func _unhandled_key_input(_e: InputEvent) -> void: get_viewport().set_input_as_handled()
