class_name Cups
## Copas: doce torneos según el tipo de auto, cada uno con tres categorías de
## cuatro fechas. Los rivales salen de data/copas.json (tools/copas.gd los
## calcula para que cada fecha sea un poco más rápida que la anterior).

const DATES := 4
const TIERS := ["Bronce", "Plata", "Oro"]
const RACES := 12
## regla: clase, peso máximo, origen, motores o modelos admitidos. need: copas ganadas para abrirla.
const LIST := [
	{"id": "barrial", "name": "Copa Barrial", "text": "Autos comunes de todos los días.", "class": ["comun"], "pay": 180, "need": 0},
	{"id": "livianos", "name": "Copa Livianos", "text": "Hasta 900 kg.", "mass": 900, "pay": 200, "need": 0},
	{"id": "trabajo", "name": "Copa de Trabajo", "text": "Pickups, furgones, rurales y todoterrenos.", "models": ["churrinche", "hornero", "benteveo", "tatu", "coipo", "tobiano", "avutarda", "paloma", "bandurria", "remolinera", "vencejo", "overo", "zaino", "moro", "rosillo", "lobuno", "batara", "macuco", "peludo", "paca", "guazuncho", "vizcacha", "sabalo", "tobita", "caraya", "guanaco"], "pay": 240, "need": 0},
	{"id": "sudamericana", "name": "Copa Sudamericana", "text": "Autos de Sudamérica.", "origin": "Sudamérica", "pay": 280, "need": 1},
	{"id": "oriental", "name": "Copa Oriental", "text": "Autos de Asia, menos los de colección y alta gama.", "origin": "Asia", "class": ["comun", "clasico"], "pay": 380, "need": 1},
	{"id": "clasicos", "name": "Copa Clásicos", "text": "Autos clásicos.", "class": ["clasico"], "pay": 520, "need": 2},
	{"id": "seis", "name": "Copa Seis Cilindros", "text": "Motores de seis cilindros, sin turbo.", "engine": ["pampero_l6", "yacare_v6"], "pay": 560, "need": 3},
	{"id": "turbo", "name": "Copa Turbo", "text": "Motores con turbo.", "engine": ["carpincho_l4t", "nandubay_l6t"], "pay": 700, "need": 4},
	{"id": "ocho", "name": "Copa Ocho Cilindros", "text": "Motores V8.", "engine": ["quebracho_v8", "toro_v8"], "pay": 850, "need": 5},
	{"id": "coleccion", "name": "Copa de Colección", "text": "Autos de colección.", "class": ["coleccion"], "pay": 1300, "need": 6},
	{"id": "europea", "name": "Gran Premio de Europa", "text": "Autos de Europa.", "origin": "Europa", "pay": 1600, "need": 8},
	{"id": "alta", "name": "Gran Premio Alta Gama", "text": "Autos de alta gama.", "class": ["alta"], "pay": 2600, "need": 10}]

static var _foes := {}

static func cup(id: String) -> Dictionary:
	for c in LIST: if c["id"] == id: return c
	return {}

static func fits(c: Dictionary, model: String) -> bool:
	var m := Catalog.car(model)
	return (not c.has("class") or m["class"] in c["class"]) and (not c.has("mass") or m["mass"] <= c["mass"]) and (not c.has("origin") or m["origin"] == c["origin"]) \
		and (not c.has("engine") or m["engine"] in c["engine"]) and (not c.has("models") or model in c["models"])

static func won(career: Career, id: String) -> int: return clampi(int(career.stats["cups"].get(id, 0)), 0, RACES)

## Categorías ganadas en total: cada copa da hasta tres.
static func trophies(career: Career) -> int:
	var n := 0
	for c in LIST: n += won(career, c["id"]) / DATES
	return n

static func open(career: Career, c: Dictionary) -> bool: return trophies(career) >= c["need"]

## Motivo por el que no se puede correr con el auto en uso, o "".
static func block(career: Career, c: Dictionary) -> String:
	if career.demo: return "Las copas se corren en tu partida, no en la prueba libre."
	if not open(career, c): return "Se abre con %d copas ganadas. Tenés %d." % [c["need"], trophies(career)]
	if not fits(c, career.model()): return "El %s no entra en esta copa." % career.car_name()
	return career.out_block()

## Rival de la fecha n (0 a 11), listo para la pista.
static func foe(id: String, n: int) -> Dictionary:
	if _foes.is_empty(): _foes = JSON.parse_string(FileAccess.get_file_as_string("res://data/copas.json"))
	var f: Dictionary = _foes[id][n].duplicate()
	f["cup"] = id
	f["n"] = n
	return f

static func prize(id: String, n: int, again := false) -> int:
	var p: float = cup(id)["pay"] * [1.0, 1.9, 3.4][n / DATES] * (3.0 if n % DATES == DATES - 1 else 1.0)
	return int(p * (0.25 if again else 1.0) / 10.0) * 10

## Anota una fecha ganada. Devuelve {"gain", "trophy": categoría ganada o ""}.
static func win(career: Career, id: String, n: int) -> Dictionary:
	var had := won(career, id)
	var gain := prize(id, n, n < had)
	career.money += gain
	if n < had:
		Season.add(career, 5)
		return {"gain": gain, "trophy": ""}
	career.stats["cups"][id] = n + 1
	var last := n % DATES == DATES - 1
	Season.add(career, 60 if last else 20)
	return {"gain": gain, "trophy": TIERS[n / DATES] if last else ""}
