class_name Update
extends Node
## Actualizaciones: al abrir el juego pregunta en la página de GitHub si hay una
## versión más nueva y ofrece instalarla. Sin internet no dice nada.
## Para publicar una versión: subir config/version en project.godot, exportar y
## crear una release con la etiqueta "v" + versión y un .zip con el .exe adentro.
##
## Windows no deja pisar un programa abierto. Por eso la versión nueva se guarda al
## lado, se abre con --reemplazar, ocupa el lugar de la vieja y la vuelve a abrir.

const PAGE := "https://github.com/pfluger68/Car-simulator-for-drag-/releases/latest"
const ZIP := "user://actualizacion.zip"
const ARG := "--reemplazar"
const NEW := ".nueva.exe" # la versión recién bajada
const OLD := ".vieja"     # la anterior, hasta que la nueva arranca

## Sólo las pruebas cambian estas direcciones.
static var api := "https://api.github.com/repos/pfluger68/Car-simulator-for-drag-/releases/latest"
static var files := "https://github.com/pfluger68/Car-simulator-for-drag-/releases/download/"
static var exe := OS.get_executable_path()

signal checked

var main: Node
var found := {}    # {version, notes, url, size, sha} si hay una más nueva
var busy := false
var _asked := false # ya se ofreció en esta sesión
var _over: Control
var _bar: ProgressBar
var _msg: Label
var _req: HTTPRequest
var _thread: Thread

static func current() -> String: return str(ProjectSettings.get_setting("application/config/version"))

## "v0.10.1" -> [0, 10, 1]; vacío si no es un número de versión.
static func parts(v: String) -> Array:
	var out := []
	for p in v.strip_edges().trim_prefix("v").split("."):
		if not p.is_valid_int() or p.length() > 6 or int(p) < 0: return []
		out.append(int(p))
	while out.size() < 4: out.append(0)
	return out

static func newer(a: String, b: String) -> bool:
	var x := parts(a)
	var y := parts(b)
	return not x.is_empty() and not y.is_empty() and x > y

## Lo que sirve de la respuesta de GitHub, o vacío si no hay nada más nuevo para instalar.
static func read(d: Variant, mine: String) -> Dictionary:
	if not d is Dictionary or not d.get("tag_name") is String or not newer(d["tag_name"], mine): return {}
	if d.get("draft") == true or d.get("prerelease") == true or not d.get("assets") is Array: return {}
	for a in d["assets"]:
		if not a is Dictionary or not str(a.get("name")).to_lower().ends_with(".zip"): continue
		var sha := str(a.get("digest"))
		var size: Variant = a.get("size")
		if not str(a.get("browser_download_url")).begins_with(files) or not sha.begins_with("sha256:") or sha.length() != 71: continue
		if not (size is float or size is int) or size <= 0: continue
		var notes: String = d["body"] if d.get("body") is String else ""
		return {"version": d["tag_name"].strip_edges().trim_prefix("v"), "notes": notes.strip_edges().left(500),
			"url": a["browser_download_url"], "size": int(size), "sha": sha.trim_prefix("sha256:").to_lower()}
	return {}

static func can_install() -> bool: return OS.has_feature("template") and OS.get_name() == "Windows"

## --- Buscar ---

func check() -> void:
	var r := HTTPRequest.new()
	r.timeout = 10.0
	r.body_size_limit = 1 << 20
	add_child(r)
	r.request_completed.connect(func(res: int, code: int, _h, body: PackedByteArray):
		r.queue_free()
		if res == HTTPRequest.RESULT_SUCCESS and code == 200:
			found = read(JSON.parse_string(body.get_string_from_utf8()), current())
		checked.emit()
		offer())
	if r.request(api, ["Accept: application/vnd.github+json", "User-Agent: TallerYPicada"]) != OK:
		r.queue_free()
		checked.emit()

## Abajo a la derecha del menú: la versión y, si hay otra, el botón para pasarse.
func corner(ui: Control) -> void:
	var old := ui.get_node_or_null("Version")
	if old:
		ui.remove_child(old)
		old.queue_free()
	var v := VBoxContainer.new()
	v.name = "Version"
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	v.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if not found.is_empty(): v.add_child(UI.button("Actualizar a la versión " + found["version"], open, true))
	var l := UI.label("Versión " + current(), 18, UI.DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(l)
	ui.add_child(v)

## Se ofrece una sola vez y nunca en medio de una carrera: si ya salió del menú, al volver.
func offer() -> void:
	if found.is_empty() or not main.screen is MainMenu: return
	corner(main.screen.ui)
	if _asked: return
	open()

## --- Ventana ---

func open() -> void:
	if is_instance_valid(_over) or found.is_empty() or not main.screen is MainMenu: return
	_asked = true
	var v := _window("Hay una versión nueva")
	v.add_child(UI.label("Tenés la %s y ya salió la %s. Tu partida no se toca." % [current(), found["version"]], 22, UI.INK, "Medium", true))
	v.add_child(UI.label("Para jugar en línea, todos necesitan la misma versión.", 20, UI.DIM, "Medium", true))
	if found["notes"] != "": v.add_child(UI.label(found["notes"], 20, UI.DIM, "Medium", true))
	if can_install(): v.add_child(UI.button("Actualizar ahora (%d MB)" % ceili(found["size"] / 1e6), start, true))
	else: v.add_child(UI.button("Abrir la página de descarga", func(): OS.shell_open(PAGE), true))
	v.add_child(UI.button("Ahora no", close))

func _window(title: String) -> VBoxContainer:
	close()
	_over = ColorRect.new()
	_over.name = "Actualizar"
	_over.color = Color(0, 0, 0, 0.6)
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	main.screen.ui.add_child(_over)
	var v := UI.panel(_over, Control.PRESET_CENTER, Rect2(-270, -200, 540, 10))
	v.add_child(UI.label(title, 36, UI.INK, "Bold"))
	return v

func close() -> void:
	if is_instance_valid(_over): _over.queue_free()
	_over = null

func _fail(why: String) -> void:
	busy = false
	_clean()
	var v := _window("No se pudo actualizar")
	v.add_child(UI.label(why, 22, UI.INK, "Medium", true))
	v.add_child(UI.label("El juego quedó como estaba. También podés bajar la versión nueva desde la página.", 20, UI.DIM, "Medium", true))
	v.add_child(UI.button("Probar de nuevo", start, true))
	v.add_child(UI.button("Abrir la página de descarga", func(): OS.shell_open(PAGE)))
	v.add_child(UI.button("Seguir jugando", close))

## --- Bajar ---

func start() -> void:
	if busy: return
	busy = true
	var v := _window("Actualizando a la versión " + found["version"])
	_msg = UI.label("Bajando...", 22, UI.INK, "Medium", true)
	v.add_child(_msg)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 18
	_bar.max_value = found["size"]
	_bar.add_theme_stylebox_override("background", UI.sb(Color("2e3235")))
	_bar.add_theme_stylebox_override("fill", UI.sb(UI.YELLOW))
	v.add_child(_bar)
	var stop := UI.button("Cancelar", _cancel)
	stop.name = "Cancelar"
	v.add_child(stop)
	# Si la carpeta no se puede escribir, mejor saberlo antes de bajar todo
	var f := FileAccess.open(exe.get_basename() + NEW, FileAccess.WRITE)
	if not f: return _fail("No hay permiso para escribir en la carpeta del juego. Movelo a otra carpeta, como Documentos, y probá de nuevo.")
	f.close()
	_req = HTTPRequest.new()
	_req.use_threads = true
	_req.download_chunk_size = 1 << 18
	_req.download_file = ZIP
	add_child(_req)
	_req.request_completed.connect(_downloaded)
	if _req.request(found["url"], ["User-Agent: TallerYPicada"]) != OK:
		_drop()
		_fail("No se pudo empezar la descarga.")

func _drop() -> void:
	if is_instance_valid(_req):
		_req.cancel_request()
		_req.queue_free()
	_req = null

func _cancel() -> void:
	_drop()
	busy = false
	_clean()
	close()

func _process(_dt: float) -> void:
	if not is_instance_valid(_req) or not is_instance_valid(_bar): return
	var got := _req.get_downloaded_bytes()
	_bar.value = got
	_msg.text = "Bajando: %d de %d MB" % [int(got / 1e6), ceili(found["size"] / 1e6)]

func _downloaded(res: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	_drop()
	if res != HTTPRequest.RESULT_SUCCESS or code != 200:
		return _fail("Se cortó la descarga. Fijate si tenés internet y lugar en el disco.")
	_bar.value = _bar.max_value
	_bar.get_parent().get_node("Cancelar").queue_free()
	_msg.text = "Preparando la versión nueva. Puede tardar un minuto."
	_thread = Thread.new()
	_thread.start(func(): _unpacked.call_deferred(unpack(ZIP, found["sha"], exe.get_basename() + NEW)))

## Revisa que el archivo haya llegado entero y saca el programa. Devuelve el error, o "".
static func unpack(zip: String, sha: String, to: String) -> String:
	if FileAccess.get_sha256(zip) != sha: return "El archivo llegó dañado."
	var z := ZIPReader.new()
	if z.open(zip) != OK: return "El archivo llegó dañado."
	var inside := Array(z.get_files()).filter(func(n): return n.to_lower().ends_with(".exe") and not n.to_lower().ends_with(".console.exe"))
	if inside.size() != 1: return "El archivo publicado no trae el juego."
	var data := z.read_file(inside[0])
	z.close()
	if data.size() < 2 or data[0] != 0x4D or data[1] != 0x5A: return "El archivo publicado no trae el juego."
	var f := FileAccess.open(to, FileAccess.WRITE)
	if not f or not f.store_buffer(data): return "No hay lugar en el disco."
	f.close()
	return ""

func _unpacked(err: String) -> void:
	_thread.wait_to_finish()
	_thread = null
	if err != "": return _fail(err)
	DirAccess.remove_absolute(ZIP)
	if OS.create_process(exe.get_basename() + NEW, ["--", ARG, exe]) <= 0:
		return _fail("Windows no dejó abrir la versión nueva.")
	get_tree().quit()

func _exit_tree() -> void:
	if _thread: _thread.wait_to_finish()

## --- Reemplazar: esto corre en la versión nueva ---

## El programa a reemplazar, o "" si se abrió normalmente.
static func target(args: PackedStringArray, me: String) -> String:
	if args.size() != 2 or args[0] != ARG: return ""
	return args[1] if args[1].get_basename() + NEW == me else ""

## Se pone en el lugar de la vieja. Si algo falla, la vieja vuelve a su lugar.
static func replace(me: String, old: String, wait := 60.0) -> String:
	var bak := old + OLD
	var t := 0.0
	if FileAccess.file_exists(bak): DirAccess.remove_absolute(bak)
	while DirAccess.rename_absolute(old, bak) != OK: # todavía se está cerrando
		if t >= wait: return "La versión anterior sigue abierta."
		OS.delay_msec(300)
		t += 0.3
	if DirAccess.copy_absolute(me, old) == OK and FileAccess.get_sha256(me) == FileAccess.get_sha256(old): return ""
	if FileAccess.file_exists(old): DirAccess.remove_absolute(old)
	DirAccess.rename_absolute(bak, old)
	return "No hay lugar en el disco."

## Desde main, antes de armar el juego.
func install(old: String) -> void:
	var l := CanvasLayer.new()
	add_child(l)
	var say := UI.label("Instalando la versión nueva. El juego se abre solo.", 34)
	say.set_anchors_preset(Control.PRESET_FULL_RECT)
	say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	say.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_child(say)
	_thread = Thread.new()
	_thread.start(replace.bind(exe, old))
	while _thread.is_alive(): await get_tree().process_frame
	var err: String = _thread.wait_to_finish()
	_thread = null
	if err != "":
		say.text = "No se pudo actualizar. %s\nAbrí de nuevo el juego de siempre y volvé a probar." % err
		await get_tree().create_timer(12.0).timeout
	else: OS.create_process(old, [])
	get_tree().quit()

## Borra lo que quedó de una actualización. La copia nueva puede tardar en cerrarse.
func _clean() -> void:
	for p in [ZIP, exe.get_basename() + NEW, exe + OLD]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)

func tidy() -> void:
	for i in 5:
		if busy: return
		_clean()
		if not FileAccess.file_exists(exe.get_basename() + NEW) and not FileAccess.file_exists(exe + OLD): return
		await get_tree().create_timer(3.0).timeout
