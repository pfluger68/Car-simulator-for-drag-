class_name Flag
extends Control
## Banderas simplificadas, dibujadas con figuras. No usan imágenes de terceros.

const NAMES := {
	"ar": "Argentina", "bo": "Bolivia", "br": "Brasil", "cl": "Chile", "co": "Colombia", "cr": "Costa Rica", "cu": "Cuba", "do": "República Dominicana",
	"ec": "Ecuador", "es": "España", "us": "Estados Unidos", "gt": "Guatemala", "hn": "Honduras", "mx": "México", "ni": "Nicaragua", "pa": "Panamá",
	"py": "Paraguay", "pe": "Perú", "pr": "Puerto Rico", "sv": "El Salvador", "uy": "Uruguay", "ve": "Venezuela",
	"de": "Alemania", "fr": "Francia", "it": "Italia", "pt": "Portugal", "jp": "Japón", "": "Otro país"}

## Cada figura: ["h", colores, pesos] franjas acostadas, ["v", ...] paradas, ["r", x, y, ancho, alto, color],
## ["c", x, y, radio, color] círculo, ["o", x, y, radio, grosor, color] aro, ["s", x, y, radio, color] estrella,
## ["t", color] triángulo del asta, ["d", color] rombo. Las medidas van de 0 a 1 sobre 3 x 2.
const DRAW := {
	"ar": [["h", ["74acdf", "ffffff", "74acdf"]], ["c", 0.5, 0.5, 0.10, "f6b40e"]],
	"bo": [["h", ["d52b1e", "f9e300", "007934"]]],
	"br": [["h", ["009739"]], ["d", "fedd00"], ["c", 0.5, 0.5, 0.22, "012169"]],
	"cl": [["h", ["ffffff", "d52b1e"]], ["r", 0, 0, 0.333, 0.5, "0039a6"], ["s", 0.166, 0.25, 0.14, "ffffff"]],
	"co": [["h", ["fcd116", "003893", "ce1126"], [2, 1, 1]]],
	"cr": [["h", ["002b7f", "ffffff", "ce1126", "ffffff", "002b7f"], [1, 1, 2, 1, 1]]],
	"cu": [["h", ["002a8f", "ffffff", "002a8f", "ffffff", "002a8f"]], ["t", "cf142b"], ["s", 0.17, 0.5, 0.14, "ffffff"]],
	"do": [["h", ["002d62", "ce1126"]], ["r", 0.5, 0, 0.5, 0.5, "ce1126"], ["r", 0.5, 0.5, 0.5, 0.5, "002d62"], ["r", 0.43, 0, 0.14, 1, "ffffff"], ["r", 0, 0.4, 1, 0.2, "ffffff"]],
	"ec": [["h", ["ffdd00", "034ea2", "ed1c24"], [2, 1, 1]], ["c", 0.5, 0.5, 0.14, "8a6a2f"]],
	"es": [["h", ["aa151b", "f1bf00", "aa151b"], [1, 2, 1]], ["r", 0.24, 0.38, 0.11, 0.24, "ad1519"]],
	"us": [["h", ["b22234", "ffffff", "b22234", "ffffff", "b22234", "ffffff", "b22234"]], ["r", 0, 0, 0.42, 0.57, "3c3b6e"], ["s", 0.10, 0.15, 0.07, "ffffff"], ["s", 0.31, 0.15, 0.07, "ffffff"], ["s", 0.205, 0.285, 0.07, "ffffff"], ["s", 0.10, 0.42, 0.07, "ffffff"], ["s", 0.31, 0.42, 0.07, "ffffff"]],
	"gt": [["v", ["4997d0", "ffffff", "4997d0"]], ["c", 0.5, 0.5, 0.12, "5f8f4e"]],
	"hn": [["h", ["18b0dc", "ffffff", "18b0dc"]], ["s", 0.5, 0.5, 0.07, "18b0dc"], ["s", 0.36, 0.42, 0.07, "18b0dc"], ["s", 0.64, 0.42, 0.07, "18b0dc"], ["s", 0.36, 0.59, 0.07, "18b0dc"], ["s", 0.64, 0.59, 0.07, "18b0dc"]],
	"mx": [["v", ["006847", "ffffff", "ce1126"]], ["c", 0.5, 0.5, 0.12, "8c6a35"]],
	"ni": [["h", ["0067c6", "ffffff", "0067c6"]], ["o", 0.5, 0.5, 0.10, 0.04, "c8a600"]],
	"pa": [["h", ["ffffff", "ffffff"]], ["r", 0.5, 0, 0.5, 0.5, "d21034"], ["r", 0, 0.5, 0.5, 0.5, "005293"], ["s", 0.25, 0.25, 0.13, "005293"], ["s", 0.75, 0.75, 0.13, "d21034"]],
	"py": [["h", ["d52b1e", "ffffff", "0038a8"]], ["o", 0.5, 0.5, 0.10, 0.04, "4c7a3a"]],
	"pe": [["v", ["d91023", "ffffff", "d91023"]]],
	"pr": [["h", ["ed0000", "ffffff", "ed0000", "ffffff", "ed0000"]], ["t", "0050f0"], ["s", 0.17, 0.5, 0.14, "ffffff"]],
	"sv": [["h", ["0f47af", "ffffff", "0f47af"]], ["o", 0.5, 0.5, 0.10, 0.04, "d8b13c"]],
	"uy": [["h", ["ffffff", "0038a8", "ffffff", "0038a8", "ffffff", "0038a8", "ffffff", "0038a8", "ffffff"]], ["r", 0, 0, 0.37, 0.555, "ffffff"], ["c", 0.185, 0.277, 0.17, "fcd116"]],
	"ve": [["h", ["ffcc00", "00247d", "cf142b"]], ["s", 0.38, 0.52, 0.06, "ffffff"], ["s", 0.46, 0.46, 0.06, "ffffff"], ["s", 0.54, 0.46, 0.06, "ffffff"], ["s", 0.62, 0.52, 0.06, "ffffff"]],
	"de": [["h", ["1a1a1a", "dd0000", "ffce00"]]], "fr": [["v", ["0055a4", "ffffff", "ef4135"]]], "it": [["v", ["009246", "ffffff", "ce2b37"]]],
	"pt": [["v", ["006600", "ff0000"], [2, 3]], ["c", 0.4, 0.5, 0.18, "ffe000"], ["c", 0.4, 0.5, 0.10, "d32011"]],
	"jp": [["h", ["ffffff"]], ["c", 0.5, 0.5, 0.30, "bc002d"]],
	"": [["h", ["4a5055"]], ["o", 0.5, 0.5, 0.26, 0.05, "a5a59c"], ["r", 0.33, 0.48, 0.34, 0.04, "a5a59c"], ["r", 0.485, 0.25, 0.03, 0.5, "a5a59c"]]}

var code := ""

static func make(c: String, h := 20.0) -> Flag:
	var f := Flag.new()
	f.code = c if DRAW.has(c) else ""
	f.custom_minimum_size = Vector2(h * 1.5, h)
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	f.tooltip_text = NAMES[f.code]
	return f

func _draw() -> void:
	var s := size
	for q in DRAW[code]:
		match q[0]:
			"h", "v":
				var w: Array = q[2] if q.size() > 2 else q[1].map(func(_c): return 1)
				var tot := 0.0
				for k in w: tot += k
				var at := 0.0
				for i in q[1].size():
					var a := at / tot
					at += w[i]
					var r := Rect2(0, s.y * a, s.x, s.y * w[i] / tot) if q[0] == "h" else Rect2(s.x * a, 0, s.x * w[i] / tot, s.y)
					draw_rect(r, Color(q[1][i]))
			"r": draw_rect(Rect2(Vector2(q[1], q[2]) * s, Vector2(q[3], q[4]) * s), Color(q[5]))
			"c": draw_circle(Vector2(q[1], q[2]) * s, q[3] * s.y, Color(q[4]), true, -1.0, true)
			"o": draw_arc(Vector2(q[1], q[2]) * s, q[3] * s.y, 0, TAU, 28, Color(q[5]), q[4] * s.y, true)
			"t": draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x * 0.46, s.y / 2), Vector2(0, s.y)]), Color(q[1]))
			"d": draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.08, s.y / 2), Vector2(s.x / 2, s.y * 0.1), Vector2(s.x * 0.92, s.y / 2), Vector2(s.x / 2, s.y * 0.9)]), Color(q[1]))
			"s":
				var p := PackedVector2Array()
				for i in 10: p.append(Vector2(q[1], q[2]) * s + Vector2.from_angle(-PI / 2 + i * PI / 5) * q[3] * s.y * (1.0 if i % 2 == 0 else 0.4))
				draw_colored_polygon(p, Color(q[4]))
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.35), false, 1.0)
