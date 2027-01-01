extends SceneTree
## Dibuja en alta definición la hoja de carteles (3 columnas x 15 filas) y la de patentes (4 x 8).
## Todos los nombres son inventados. Necesita placa de video: godot --path . -s tools/hojas.gd
const SHOPS := [["Panadería La Espiga", "8a4b22", "f7e6c0"], ["Almacén Don Cosme", "1f4d3a", "f2e9d0"], ["Ferretería El Tornillo", "b5401f", "fff3d6"],
	["Farmacia del Muelle", "e9efe8", "1d7a4c"], ["Kiosco Luna", "25356b", "ffd95a"], ["Gomería La Rueda", "26282b", "f2b632"],
	["Repuestos El Cigüeñal", "a3241f", "ffffff"], ["Bar La Ochava", "3a2218", "e9c27a"], ["Pizzería Nonna Pía", "f0e3c4", "b02a1c"],
	["Librería El Tintero", "2f4a73", "f5efe0"], ["Zapatería Paso Firme", "4a2e3f", "f0d9c0"], ["Peluquería Nilda", "d98aa0", "3b1e2c"],
	["Carnicería El Novillo", "f1ece2", "a01d1d"], ["Verdulería La Huerta", "3f7a35", "fff6cf"], ["Heladería Escarcha", "bfe3ea", "2b4a7a"],
	["Óptica Buen Ojo", "10333f", "9fe0e6"], ["Bazar Mil Cosas", "e0a42a", "3a2410"], ["Lavadero Burbuja", "3d8fb8", "ffffff"],
	["Hotel Costanera", "5a1f2a", "ecd08c"], ["Inmobiliaria Techo", "ecebe6", "24405f"], ["Veterinaria Patitas", "68a35b", "ffffff"],
	["Relojería Tic Tac", "1f1f24", "d9b45a"], ["Cerrajería La Llave", "d8c23c", "20201c"], ["Electricidad Chispa", "23489a", "ffe04d"],
	["Mueblería El Roble", "6a452a", "f1dfbd"], ["Rotisería El Pollito", "e3651d", "fff5dc"], ["Fiambrería La Picadita", "7a1f1f", "f6dfae"],
	["Mercería Botón", "8c6aa8", "fbf3ff"], ["Bicicletería Dos Ruedas", "1f6b6b", "fdf2d2"], ["Vinería La Barrica", "4b1130", "e8c9a0"]]
const STREETS := ["Los Talas", "Ombú", "El Ceibo", "Lapacho", "Algarrobo", "Jacarandá", "Timbó", "Los Aromos", "Quebracho", "Ñandubay", "Sauce", "Paraíso", "Molle", "Chañar", "Espinillo"]

var bold: Font = load("res://assets/fonts/BarlowCondensed-Bold.ttf") # acá, para que no se suelten antes de dibujar
var semi: Font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")

func _init() -> void: run.call_deferred()

func run() -> void:
	await _sheet(Vector2i(4096, 3072), _shops, "carteles")
	await _sheet(Vector2i(2048, 1328), _plates, "patentes")
	quit()

func _sheet(size: Vector2i, draw: Callable, name: String) -> void:
	var v := SubViewport.new()
	v.size = size
	v.msaa_2d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var c := Control.new()
	c.size = size
	c.draw.connect(draw.bind(c))
	v.add_child(c)
	root.add_child(v)
	for i in 3: await process_frame
	var img := v.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_webp("res://assets/texturas/%s.webp" % name, true, 0.94)
	v.queue_free()

func _word(c: Control, f: Font, text: String, mid: Vector2, wide: float, size: int, col: Color, outline := 0) -> float:
	while f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > wide: size -= 2
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := mid + Vector2(-w / 2.0, (f.get_ascent(size) - f.get_descent(size)) / 2.0)
	if outline > 0: c.draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, col)
	else: c.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return w

func _shops(c: Control) -> void:
	var cell := Vector2(4096.0 / 3.0, 3072.0 / 15.0)
	for i in 45:
		var r := Rect2(Vector2(i % 3, i / 3) * cell, cell)
		if i >= 30: # chapa esmaltada con el nombre de la calle
			c.draw_rect(r, Color("143f72"))
			c.draw_rect(r.grow(-14), Color("f4f6f8"), false, 7.0, true)
			_word(c, bold, STREETS[i - 30].to_upper(), r.get_center(), cell.x * 0.82, 158, Color("f4f6f8"))
			continue
		var back := Color(SHOPS[i][1])
		var ink := Color(SHOPS[i][2])
		for k in 32: # luz pareja de arriba hacia abajo
			c.draw_rect(Rect2(r.position + Vector2(0, cell.y * k / 32.0), Vector2(cell.x, cell.y / 32.0 + 1.0)), back.lightened(0.09).lerp(back.darkened(0.14), k / 31.0))
		var words: PackedStringArray = SHOPS[i][0].split(" ", true, 1)
		var mid := r.get_center()
		var left := 0.0
		if i % 3 != 1: # escudo con la inicial del nombre
			var o := r.position + Vector2(112, cell.y / 2.0)
			c.draw_circle(o, 76, ink, true, -1.0, true)
			c.draw_circle(o, 67, back.darkened(0.12), true, -1.0, true)
			_word(c, bold, words[1].trim_prefix("La ").trim_prefix("El ").trim_prefix("del ").trim_prefix("Don ").left(1).to_upper(), o, 110, 116, ink)
			left = 176.0
		mid.x += left / 2.0
		var wide := cell.x - left - 110.0
		if i % 2 == 0: # rubro chico arriba, nombre grande abajo
			_word(c, semi, words[0].to_upper(), mid - Vector2(0, 56), wide, 50, ink.lerp(back, 0.12))
			_word(c, bold, words[1].to_upper(), mid + Vector2(3, 28), wide, 126, back.darkened(0.55))
			_word(c, bold, words[1].to_upper(), mid + Vector2(0, 24), wide, 126, ink)
		else:
			_word(c, bold, SHOPS[i][0].to_upper(), mid + Vector2(3, 4), wide, 126, back.darkened(0.55))
			_word(c, bold, SHOPS[i][0].to_upper(), mid, wide, 126, ink)
		c.draw_rect(r.grow(-5), back.darkened(0.45), false, 10.0)
		c.draw_rect(r.grow(-17), ink, false, 4.0, true)

func _plates(c: Control) -> void:
	var cell := Vector2(512, 166)
	var rng := RandomNumberGenerator.new()
	rng.seed = 400
	var abc := "ABCDEFGHJKLMNPRSTUVXYZ"
	for i in 32:
		var r := Rect2(Vector2(i % 4, i / 4) * cell, cell)
		c.draw_rect(r, Color("17191c"))
		c.draw_rect(r.grow(-5), Color("eceae2"))
		c.draw_rect(Rect2(r.position + Vector2(5, 5), Vector2(502, 30)), Color("1f4f86"))
		_word(c, bold, "TALLER Y PICADA", r.position + Vector2(256, 20), 400, 27, Color("f4f6f8"))
		var t := ""
		for k in 3: t += abc[rng.randi() % abc.length()]
		_word(c, bold, "%s  %03d" % [t, rng.randi() % 1000], r.position + Vector2(256, 99), 440, 138, Color("15171a"))
