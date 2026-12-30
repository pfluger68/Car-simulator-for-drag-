class_name Season
## Temporada mensual. Se suma puntos con todo lo que se hace en el juego. El
## primer día de cada mes la tabla vuelve a cero: los cinco primeros suben de
## división y nadie baja nunca.
## La tabla es contra pilotos de la computadora, iguales para todos según el mes;
## los amigos con los que se jugó en una sala aparecen en su propia tabla.

const DIVISIONS := ["Barrial", "Zonal", "Provincial", "Nacional", "Internacional", "Leyenda"]
const TOP := [220, 420, 700, 1050, 1500, 2100] # puntos del mejor rival a fin de mes
const FOES := 19
const UP := 5
const NAMES := ["Pocho", "Nilda", "Cacho", "Tita", "Beto", "Marga", "Quique", "Lali", "Rubén", "Chela", "Nacho", "Dora", "Fito", "Mecha", "Pipo", "Olga", "Turco", "Zule", "Coco", "Inés", "Lito", "Berta", "Chicho", "Elsa"]
const NICKS := ["Cuarta Marcha", "del Bajo", "Doble Eje", "Pie Pesado", "la Curva", "Sin Freno", "del Puerto", "Bujía", "Tres Tuercas", "Punto Muerto", "del Molino", "Carburador", "Ruta Vieja", "Gomaquemada", "Contramano", "la Loma", "Medio Litro", "Llave Trece", "Polvareda", "Medianoche"]

static var clock := {} # para probar otra fecha

static func today() -> Dictionary: return clock if not clock.is_empty() else Time.get_datetime_dict_from_system(true)
static func month() -> int: return int(today()["year"]) * 12 + int(today()["month"]) - 1
static func label(id: int) -> String: return "%s de %d" % [["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"][id % 12], id / 12]
static func _days(id: int) -> int: return [31, 29 if (id / 12) % 4 == 0 else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][id % 12]
static func days_left() -> int: return _days(month()) - int(today()["day"]) + 1

## Datos de la temporada en curso, creados si faltan.
static func state(career: Career) -> Dictionary:
	var s: Dictionary = career.stats["season"]
	if s.is_empty(): s.merge({"id": month(), "div": 0, "pts": 0})
	for k in ["id", "div", "pts"]: s[k] = int(s[k])
	return s

static func add(career: Career, pts: int) -> void:
	if career.demo: return
	state(career)["pts"] += pts

## Los rivales de una división, de mayor a menor. part: cuánto pasó del mes, 0 a 1.
static func foes(id: int, div: int, part: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([id, div, "tabla"])
	var out := []
	var used := {}
	var countries := Flag.NAMES.keys().filter(func(c): return c != "")
	for i in FOES:
		var nm := ""
		while nm == "" or used.has(nm): nm = "%s %s" % [NAMES[rng.randi() % NAMES.size()], NICKS[rng.randi() % NICKS.size()]]
		used[nm] = true
		var final: float = TOP[div] * lerpf(1.0, 0.06, pow(i / float(FOES - 1), 0.8)) * rng.randf_range(0.94, 1.0)
		out.append({"name": nm, "country": countries[rng.randi() % countries.size()], "pts": int(final * pow(clampf(part, 0.0, 1.0), rng.randf_range(0.8, 1.3)))})
	out.sort_custom(func(a, b): return a["pts"] > b["pts"])
	return out

static func part() -> float: return (int(today()["day"]) - 1 + int(today().get("hour", 0)) / 24.0) / _days(month())

## Tabla con el jugador adentro. A igual puntaje, va primero el jugador.
static func table(career: Career, id := -1, p := -1.0) -> Array:
	var s := state(career)
	var out := foes(id if id >= 0 else s["id"], s["div"], p if p >= 0.0 else part())
	var at := out.size()
	for i in out.size():
		if s["pts"] >= out[i]["pts"]:
			at = i
			break
	if s["pts"] == 0: at = out.size()
	out.insert(at, {"name": career.profile_name(), "country": Profile.country, "pts": s["pts"], "me": true})
	return out

static func place(t: Array) -> int:
	for i in t.size(): if t[i].has("me"): return i + 1
	return t.size()

static func prize(pos: int, div: int) -> int: return (3000 if pos == 1 else 2000 if pos == 2 else 1200 if pos == 3 else 600 if pos <= UP else 0) * (div + 1)

## Cierra el mes si cambió. Devuelve el resumen {"id", "div", "pos", "pts", "prize", "up"} o {}.
static func close(career: Career) -> Dictionary:
	if career.demo: return {}
	var s := state(career)
	if s["id"] >= month(): return {}
	var out := {}
	if s["pts"] > 0:
		var pos := place(table(career, s["id"], 1.0))
		out = {"id": s["id"], "div": s["div"], "pos": pos, "pts": s["pts"], "prize": prize(pos, s["div"]), "up": pos <= UP and s["div"] < DIVISIONS.size() - 1}
		career.money += out["prize"]
		career.stats["season_log"].push_front(out)
		career.stats["season_log"] = career.stats["season_log"].slice(0, 24)
		if out["up"]: s["div"] += 1
	s["pts"] = 0
	s["id"] = month()
	return out

## --- Amigos ---

static func met(career: Career, p: Dictionary) -> void:
	if career.demo or p.get("season", 0) == 0: return
	career.stats["friends"]["%s|%s" % [p["name"], p["country"]]] = {"name": p["name"], "country": p["country"], "pts": p["pts"], "div": p["div"], "season": p["season"], "album": p["album"]}

## Amigos de este mes ordenados por división y puntos, con el jugador incluido.
static func friends(career: Career) -> Array:
	var s := state(career)
	var out := [{"name": career.profile_name(), "country": Profile.country, "pts": s["pts"], "div": s["div"], "album": Goals.album_size(career), "me": true}]
	for f in career.stats["friends"].values(): if int(f["season"]) == s["id"]: out.append(f)
	out.sort_custom(func(a, b): return a["pts"] > b["pts"] if int(a["div"]) == int(b["div"]) else a["div"] > b["div"])
	return out
