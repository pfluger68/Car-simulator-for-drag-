class_name Lift
extends Node3D
## Elevador de dos columnas. El auto cuelga de "deck".

const TOP := 1.72
const MID := 0.85
var deck: Node3D
var height := 0.0
var _arms: Array = []
var _tw: Tween

func _ready() -> void:
	var red := CarMat.paint(Color("a51512"), {"fade": 0.25, "dirt": 0.25, "rust": 0.03, "seed": 3.0})
	var dark := CarMat.worn("chassis", 0.2)
	var rub := CarMat.worn("rubber")
	deck = Node3D.new()
	add_child(deck)
	for s in [-1.0, 1.0]:
		var x: float = s * 1.42
		add_child(Geo.inst(Geo.box(0.42, 0.025, 0.55, 0.004), red, Geo.at(x + s * 0.06, 0.012, 0)))
		for q in [[0.03, 0.26, 0.15, 0.0], [0.24, 0.03, 0.03, -0.13], [0.24, 0.03, 0.03, 0.13]]: # perfil en U
			add_child(Geo.inst(Geo.box(q[0], 2.95, q[1] if q[0] < 0.1 else q[1], 0.004), red, Geo.at(x + s * q[2], 1.48, q[3])))
		add_child(Geo.inst(Geo.cyl(0.03, 2.7), CarMat.worn("steel", 0.1), Geo.at(x + s * 0.09, 1.4, 0)))
		for k in 4: add_child(Geo.inst(Geo.cyl(0.013, 0.03, -1.0, 6), CarMat.worn("steel", 0.2), Geo.at(x + s * (0.2 if k < 2 else -0.08), 0.035, -0.22 if k % 2 else 0.22)))
		var car := Node3D.new()
		deck.add_child(car)
		car.add_child(Geo.inst(Geo.box(0.17, 0.62, 0.2, 0.01), dark, Geo.at(x + s * 0.03, 0.42, 0)))
		car.add_child(Geo.inst(Geo.box(0.12, 0.1, 0.42, 0.01), red, Geo.at(x - s * 0.06, 0.12, 0)))
		for z in [-1.0, 1.0]:
			var a := Vector3(x - s * 0.06, 0.11, z * 0.17)
			var b := Vector3(s * 0.62, 0.11, z * 0.92)
			var m := (a + b) / 2
			var bs := Basis.looking_at((b - a).normalized())
			var l := a.distance_to(b)
			car.add_child(Geo.inst(Geo.box(0.1, 0.07, l * 0.62, 0.008), red, Transform3D(bs, a.lerp(b, 0.31))))
			car.add_child(Geo.inst(Geo.box(0.075, 0.05, l * 0.6, 0.006), dark, Transform3D(bs, a.lerp(b, 0.7))))
			car.add_child(Geo.inst(Geo.cyl(0.03, 0.06), CarMat.worn("steel"), Geo.at(b.x, 0.14, b.z)))
			car.add_child(Geo.inst(Geo.cyl(0.055, 0.025), rub, Geo.at(b.x, 0.178, b.z)))
	add_child(Geo.inst(Geo.box(3.1, 0.12, 0.14, 0.006), red, Geo.at(0, 2.98, 0)))
	add_child(Geo.inst(Geo.box(0.16, 0.34, 0.2, 0.01), dark, Geo.at(1.72, 1.35, 0)))
	add_child(Geo.inst(Geo.cyl(0.075, 0.28), CarMat.worn("alucast", 0.1), Geo.at(1.72, 1.66, 0)))
	for i in 2: add_child(Geo.inst(Geo.cyl(0.018, 0.02), Geo.mat("plastic", [Color("2f9c4a"), Color("c0301f")][i]), Geo.at(1.72, 1.42 - i * 0.07, 0.11, Vector3(90, 0, 0))))

## En chapa el elevador se corre: queda el auto solo en el piso.
func show_frame(on: bool) -> void:
	for n in get_children() + deck.get_children(): if not n is CarView and n != deck: n.visible = on

func go(h: float, now := false) -> void:
	if _tw: _tw.kill()
	if now: _set_h(h)
	else:
		_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tw.tween_method(_set_h, height, h, 0.4 + absf(h - height) * 1.1)

func _set_h(h: float) -> void:
	height = h
	deck.position.y = h
