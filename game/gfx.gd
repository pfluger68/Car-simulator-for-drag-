class_name Gfx
## Calidad gráfica elegida por el jugador. Se guarda aparte de la partida.

const FILE := "user://grafica.cfg"
const NAMES := ["Baja", "Media", "Alta", "Ultra"]
static var level := 2
static var fullscreen := true
static var vsync := true
static var fps := false
static var volume := 1.0
static var _loaded := false
static var _envs: Array = []

static func load_file() -> void:
	if _loaded: return
	_loaded = true
	var f := ConfigFile.new()
	if f.load(FILE) != OK: return
	level = clampi(int(f.get_value("grafica", "nivel", 2)), 0, 3)
	# "pantalla" era la clave vieja: se guardaba en "no" aunque nadie lo hubiera elegido.
	fullscreen = bool(f.get_value("grafica", "pantalla_completa", true))
	vsync = bool(f.get_value("grafica", "vsync", true))
	fps = bool(f.get_value("grafica", "cuadros", false))
	volume = clampf(float(f.get_value("grafica", "volumen", 1.0)), 0.0, 1.0)

static func save_file() -> void:
	var f := ConfigFile.new()
	f.set_value("grafica", "nivel", level)
	f.set_value("grafica", "pantalla_completa", fullscreen)
	f.set_value("grafica", "vsync", vsync)
	f.set_value("grafica", "cuadros", fps)
	f.set_value("grafica", "volumen", volume)
	f.save(FILE)

static func tune(e: Environment) -> void:
	load_file()
	_envs = _envs.filter(func(w): return w.get_ref() != null)
	_envs.append(weakref(e))
	_apply_env(e)

static func _apply_env(e: Environment) -> void:
	e.ssao_enabled = level >= 1
	e.ssao_radius = 0.6
	e.ssao_intensity = 2.2
	e.ssil_enabled = level >= 3
	e.ssr_enabled = level >= 2
	e.ssr_max_steps = 64 if level == 2 else 128
	e.ssr_fade_in = 0.1
	e.ssr_fade_out = 2.0
	e.glow_enabled = level >= 1

static func apply(v: Viewport) -> void:
	load_file()
	loud()
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][level]
	# Sin TAA: promedia cuadros y deja todo borroso al andar. SMAA corrige bordes sin lavar las texturas.
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level < 2 else Viewport.SCREEN_SPACE_AA_SMAA
	v.use_taa = false
	v.texture_mipmap_bias = [0.0, -0.2, -0.4, -0.5][level]
	v.scaling_3d_scale = 0.77 if level == 0 else 1.0
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if level == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	v.mesh_lod_threshold = [4.0, 2.0, 1.0, 0.5][level]
	v.positional_shadow_atlas_size = [2048, 4096, 8192, 8192][level]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][level], true)
	for w in _envs: if w.get_ref(): _apply_env(w.get_ref())
	if DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

## Pantalla completa exclusiva, que tapa la barra de tareas, o una ventana que entra entera en el monitor.
static func window() -> void:
	load_file()
	if DisplayServer.get_name() == "headless": return
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var r := window_rect(DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()))
	DisplayServer.window_set_size(r.size)
	DisplayServer.window_set_position(r.position)

## Ventana de 16:9 centrada en el lugar libre, con aire para el título y los bordes.
static func window_rect(free: Rect2i) -> Rect2i:
	var title := 48 * DisplayServer.screen_get_dpi() / 96
	var room := Vector2(free.size) - Vector2(title, title)
	var size := Vector2i(Vector2(1600, 900) * minf(1.0, minf(room.x / 1600.0, room.y / 900.0)))
	return Rect2i(free.position + (free.size - size + Vector2i(0, title)) / 2, size)

static func loud() -> void: AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))

static func panel(box: Control, view: Viewport, redo: Callable) -> void:
	box.add_child(UI.label("Calidad gráfica", 20, UI.DIM))
	var h := HBoxContainer.new()
	for i in NAMES.size():
		h.add_child(UI.button(NAMES[i], func():
			level = i
			save_file()
			apply(view)
			redo.call(), i == level))
	box.add_child(h)
	for o in [["Pantalla completa", "fullscreen"], ["Sincronía vertical", "vsync"], ["Mostrar cuadros por segundo", "fps"]]:
		var on: bool = {"fullscreen": fullscreen, "vsync": vsync, "fps": fps}[o[1]]
		box.add_child(UI.button("%s: %s" % [o[0], "sí" if on else "no"], func():
			if o[1] == "fullscreen":
				fullscreen = not fullscreen
				window()
			elif o[1] == "fps": fps = not fps
			else: vsync = not vsync
			save_file()
			apply(view)
			redo.call()))
	box.add_child(UI.label("Volumen", 20, UI.DIM))
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = volume
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(func(q):
		volume = q
		loud())
	s.drag_ended.connect(func(_c): save_file())
	box.add_child(s)
