class_name Goals
## Colección y logros. Un auto entra al álbum la primera vez que lo tenés
## restaurado: chapa al 95 % o más y listo para salir. Queda anotado aunque después lo vendas.

const CLASSES := ["comun", "clasico", "coleccion", "alta"]
const BODY := 0.95
## [id, nombre, qué hay que hacer, meta, premio]
const LIST := [
	["primero", "Primera restauración", "Restaurá un auto del álbum", 1, 300],
	["comunes", "Todo terreno conocido", "Restaurá los autos comunes", 0, 5000],
	["clasicos", "Cromados al día", "Restaurá los clásicos", 0, 8000],
	["coleccion", "Coleccionista", "Restaurá todos los autos de colección", 0, 25000],
	["alta", "Alta gama", "Restaurá todos los autos de alta gama", 0, 40000],
	["album", "Garaje soñado", "Completá el álbum entero", 0, 100000],
	["rivales", "Rey de la picada", "Ganales a todos los rivales de la pista", 0, 5000],
	["copa1", "Primera copa", "Ganá una categoría de una copa", 1, 500],
	["bronce", "Todo bronce", "Ganá las 12 copas en Bronce", 12, 8000],
	["plata", "Todo plata", "Ganá las 12 copas en Plata", 12, 20000],
	["oro", "Todo oro", "Ganá las 12 copas en Oro", 12, 50000],
	["carreras", "Quemador de gomas", "Corré 100 picadas", 100, 3000],
	["t13", "Bajar de 13", "Hacé los 400 metros en menos de 13 segundos", 1, 800],
	["t11", "Bajar de 11", "Hacé los 400 metros en menos de 11 segundos", 1, 3000],
	["v200", "Doscientos", "Pasá la meta a 200 km/h", 1, 1500],
	["cliente1", "Primer cliente", "Entregá un encargo", 1, 100],
	["cliente25", "Taller de confianza", "Dejá contentos a 25 clientes", 25, 2500],
	["cliente100", "El mejor del pueblo", "Dejá contentos a 100 clientes", 100, 12000],
	["km100", "Cien kilómetros", "Manejá 100 km", 100, 1000],
	["mapa", "Baqueano", "Conocé todos los lugares del mapa", 0, 6000],
	["muro", "Mostralo", "Publicá un auto en el Muro", 1, 200],
	["subir", "Ascenso", "Subí de división en la temporada", 1, 1500],
	["leyenda", "Leyenda", "Llegá a la división Leyenda", 5, 30000],
	["podio", "Podio del mes", "Terminá un mes entre los tres primeros", 1, 3000]]

static func models(cls := "") -> Array: return Catalog.cars().keys().filter(func(m): return cls == "" or Catalog.car(m)["class"] == cls)
static func has(career: Career, model: String) -> bool: return career.stats["album"].has(model)
static func album_size(career: Career, cls := "") -> int: return models(cls).filter(func(m): return has(career, m)).size()

## Qué le falta a un auto propio para entrar al álbum, o "".
static func lacks(career: Career, key: String) -> String:
	if career.is_client(key): return "Es de un cliente."
	var body: float = career.state(key).body()
	if body < BODY: return "Chapa al %d %%, hace falta %d %%." % [int(body * 100), int(BODY * 100)]
	return career.out_block(key)

static func target(id: String, base: int) -> int:
	match id:
		"comunes": return models("comun").size()
		"clasicos": return models("clasico").size()
		"coleccion", "alta": return models(id).size()
		"album": return models().size()
		"rivales": return Catalog.rivals().size()
		"mapa": return WorldMap.get_map().pois.size()
	return base

static func progress(career: Career, id: String) -> int:
	var s: Dictionary = career.stats
	match id:
		"primero", "album": return album_size(career)
		"comunes": return album_size(career, "comun")
		"clasicos": return album_size(career, "clasico")
		"coleccion", "alta": return album_size(career, id)
		"rivales": return career.beaten
		"copa1": return Cups.trophies(career)
		"bronce", "plata", "oro": return Cups.LIST.filter(func(c): return Cups.won(career, c["id"]) >= Cups.DATES * (["bronce", "plata", "oro"].find(id) + 1)).size()
		"carreras": return int(s["races"]) + int(s["net_races"])
		"t13": return int(career.best_et > 0.0 and career.best_et < 13.0)
		"t11": return int(career.best_et > 0.0 and career.best_et < 11.0)
		"v200": return int(s["top"] >= 200.0)
		"cliente1", "cliente25", "cliente100": return int(s["jobs"])
		"km100": return int(s["km"])
		"mapa": return career.world["known"].size()
		"muro": return int(s["posts"])
		"subir", "leyenda": return Season.state(career)["div"]
		"podio": return s["season_log"].filter(func(q): return int(q["pos"]) <= 3).size()
	return 0

## Anota lo nuevo y paga. Devuelve los avisos, uno por logro o auto que entró al álbum.
static func check(career: Career) -> Array:
	if career.demo: return []
	var out := []
	for key in career.own_cars():
		var m := career.model(key)
		if has(career, m) or lacks(career, key) != "": continue
		career.stats["album"][m] = int(career.world["day"]) + 1
		Season.add(career, 40)
		out.append("Al álbum: %s. Llevás %d de %d." % [Catalog.car(m)["name"], album_size(career), models().size()])
	for g in LIST:
		if g[0] in career.stats["goals"] or progress(career, g[0]) < target(g[0], g[3]): continue
		career.stats["goals"].append(g[0])
		career.money += g[4]
		out.append("Logro: %s. Ganaste %s." % [g[1], UI.money(g[4])])
	return out

static func done(career: Career, id: String) -> bool: return id in career.stats["goals"]
