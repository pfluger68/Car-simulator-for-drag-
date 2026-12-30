extends SceneTree
## Un jugador que toca cualquier cosa: botones, listas, teclas y arrastres al azar.
## Busca errores de programa, pantallas sin salida y cuentas de plata rotas.
## godot --headless --fixed-fps 60 --path . -s tests/loco.gd -- semilla [segundos]
# los que cierran el juego o tocan algo de afuera
const NO := ["Salir", "Crear sala", "Publicarlo en la página del juego", "Abrir la carpeta para mandarlo por mensaje", "Pantalla completa"]
var rng := RandomNumberGenerator.new()
var main: Node
var last := []
var seen := {}
var acts := 0
var screens := {}

func _init() -> void: _run.call_deferred()

func note(s: String) -> void:
	acts += 1
	last.append(s)
	if last.size() > 8: last.pop_front()

func buttons() -> Array:
	return root.find_children("*", "BaseButton", true, false).filter(func(x):
		if not x.is_visible_in_tree() or x.disabled: return false
		var t := text(x)
		return not t in NO)

func text(x: Node) -> String:
	if x is Button and x.text != "": return x.text
	for l in x.find_children("*", "Label", true, false): return l.text
	return x.tooltip_text if x is Control else str(x.name)

func key(k: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)

func mouse() -> void:
	var p := Vector2(rng.randf() * root.size.x, rng.randf() * root.size.y)
	var bt: MouseButton = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN][rng.randi() % 5]
	for d in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = bt
		e.pressed = d
		root.push_input(e)
		await process_frame

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	rng.seed = int(a[0]) if a.size() > 0 else 1
	seed(rng.seed)
	var secs := float(a[1]) if a.size() > 1 else 45.0
	Career.path = "user://prueba_loco_%d.json" % rng.seed
	DirAccess.remove_absolute(Career.path)
	root.size = Vector2i(1920, 1080)
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var t0 := Time.get_ticks_msec()
	var stuck := 0
	var bad := 0
	var held: Array[Key] = []
	while Time.get_ticks_msec() - t0 < secs * 1000:
		var r := rng.randf()
		var b := buttons()
		if b.is_empty(): stuck += 1
		else: stuck = 0
		if r < 0.62 and not b.is_empty():
			# lo menos tocado primero, para llegar a todos lados
			b.sort_custom(func(x, y): return seen.get(text(x), 0) < seen.get(text(y), 0))
			var x: BaseButton = b[int(pow(rng.randf(), 2.0) * b.size())]
			var n := text(x)
			seen[n] = seen.get(n, 0) + 1
			note("botón " + n)
			if x.toggle_mode: x.button_pressed = not x.button_pressed
			x.pressed.emit()
		elif r < 0.70:
			var le := root.find_children("*", "LineEdit", true, false).filter(func(q): return q.is_visible_in_tree() and q.editable)
			if not le.is_empty():
				var q: LineEdit = le[rng.randi() % le.size()]
				q.text = ["", "Ñandú \"raro\" %s", "a".repeat(200), "[b]x[/b]", "-5", "123"][rng.randi() % 6]
				q.text_changed.emit(q.text)
				q.text_submitted.emit(q.text)
				note("texto")
		elif r < 0.82:
			note("mouse")
			await mouse()
		elif r < 0.97:
			var ks: Array[Key] = [KEY_W, KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE, KEY_E, KEY_Q, KEY_F, KEY_G, KEY_M, KEY_C, KEY_L, KEY_T, KEY_B, KEY_R, KEY_ENTER, KEY_F1, KEY_F8]
			var k := ks[rng.randi() % ks.size()]
			note("tecla " + OS.get_keycode_string(k))
			key(k)
			held.append(k)
		else:
			note("Esc")
			key(KEY_ESCAPE)
			key(KEY_ESCAPE, false)
		if held.size() > 3: key(held.pop_front(), false)
		for i in rng.randi_range(1, 14): await process_frame
		if stuck > 0 and stuck % 60 == 0: key(KEY_ESCAPE); key(KEY_ESCAPE, false)
		if stuck > 900:
			print("FALLA sin salida: ", last, " en ", main.screen)
			bad += 1
			break
		var c: Career = main.career
		var sc: String = main.screen.get_script().get_global_name() if main.screen else ""
		screens[sc] = screens.get(sc, 0) + 1
		if c and (is_nan(float(c.money)) or c.money < 0):
			print("FALLA plata ", c.money, " ", last)
			bad += 1
			break
	print("semilla %d: %d acciones, %d botones distintos, %d fallas, %s" % [rng.seed, acts, seen.size(), bad, screens])
	quit(1 if bad else 0)
