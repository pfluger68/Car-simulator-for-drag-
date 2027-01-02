extends Node3D
## Raíz: cambia entre el menú, el taller y la pista.

var career: Career
var screen: Node
var sound: Sound
var net: Net
var update: Update
var loading: Loading
var welcome := false  # al entrar al taller por primera vez se abre la ayuda
var _fps: Label

func _ready() -> void:
	if OS.has_feature("template"): Gfx.window() # el juego exportado, no las pruebas ni el editor
	update = Update.new()
	update.main = self
	add_child(update)
	var old := Update.target(OS.get_cmdline_user_args(), Update.exe)
	if old != "": # recién bajada: se instala en lugar de la anterior y no abre el juego
		set_process(false)
		set_process_unhandled_key_input(false)
		update.install(old)
		return
	get_tree().auto_accept_quit = false
	Report.started()
	sound = Sound.new()
	add_child(sound)
	net = Net.new()
	net.name = "Net"
	net.main = self
	add_child(net)
	Gfx.apply(get_viewport())
	var top := CanvasLayer.new()
	top.layer = 20
	add_child(top)
	_fps = UI.label("", 20, UI.GREEN, "SemiBold")
	_fps.position = Vector2(8, 2)
	_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_fps.add_theme_constant_override("outline_size", 5)
	top.add_child(_fps)
	loading = Loading.new()
	add_child(loading)
	show_menu()
	if OS.has_feature("template"): # el juego exportado, no las pruebas ni el editor
		update.tidy()
		update.check()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if career: career.save()
		get_tree().quit()
	elif what == NOTIFICATION_EXIT_TREE and net: Report.closed()

var _fps_t := 0.0
func _process(dt: float) -> void:
	_fps.visible = Gfx.fps
	_fps_t -= dt
	if not Gfx.fps or _fps_t > 0.0: return
	_fps_t = 0.4
	_fps.text = "%d cuadros por segundo" % Engine.get_frames_per_second()

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	if e.physical_keycode == KEY_F8: Report.open(self)
	if e.physical_keycode == KEY_F1 and screen and screen.get("ui") is Control and not (screen is RaceScreen and screen.race.phase != DragRace.STAGING):
		Help.open(screen.ui, career, 4 if screen is WorldScreen else 5 if screen is RaceScreen else 0)

## Antes de armar el lugar nuevo hay que llamar a loading.open().
func _swap(n: Node) -> void:
	sound.stop_engine()
	if screen: screen.queue_free()
	screen = n
	add_child(n)
	loading.close()

func show_menu() -> void:
	net.leave()
	loading.open("Cargando el menú")
	var m := MainMenu.new()
	m.main = self
	_swap(m)
	update.corner(m.ui)
	update.offer()

func show_cup(id: String, n: int) -> void:
	loading.open("Cargando la pista")
	var r := RaceScreen.new()
	r.main = self
	r.cup = Cups.foe(id, n)
	r.rival = n
	_swap(r)

func show_garage(tab := "Motor", club := "") -> void:
	loading.open("Cargando el taller")
	var g := Garage.new()
	g.main = self
	g.start_tab = tab
	g.start_club = club
	_swap(g)

func show_net_race(info: Dictionary) -> void:
	loading.open("Cargando la pista")
	var r := RaceScreen.new()
	r.main = self
	r.online = info
	_swap(r)

func show_world() -> void:
	loading.open("Cargando la ciudad")
	var w := WorldScreen.new()
	w.main = self
	_swap(w)

func show_race(rival := -1) -> void:
	loading.open("Cargando la pista")
	var r := RaceScreen.new()
	r.main = self
	r.rival = rival
	_swap(r)
