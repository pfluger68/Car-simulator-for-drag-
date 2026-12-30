extends Node3D
## Raíz: cambia entre el menú, el taller y la pista.

var career: Career
var screen: Node
var sound: Sound
var net: Net

func _ready() -> void:
	get_tree().auto_accept_quit = false
	sound = Sound.new()
	add_child(sound)
	net = Net.new()
	net.name = "Net"
	net.main = self
	add_child(net)
	Gfx.apply(get_viewport())
	show_menu()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if career: career.save()
		get_tree().quit()

func _swap(n: Node) -> void:
	sound.stop_engine()
	if screen: screen.queue_free()
	screen = n
	add_child(n)

func show_menu() -> void:
	net.leave()
	var m := MainMenu.new()
	m.main = self
	_swap(m)

func show_garage(tab := "Motor") -> void:
	var g := Garage.new()
	g.main = self
	g.start_tab = tab
	_swap(g)

func show_net_race(info: Dictionary) -> void:
	var r := RaceScreen.new()
	r.main = self
	r.online = info
	_swap(r)

func show_world() -> void:
	var w := WorldScreen.new()
	w.main = self
	_swap(w)

func show_race(rival := -1) -> void:
	var r := RaceScreen.new()
	r.main = self
	r.rival = rival
	_swap(r)
