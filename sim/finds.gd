class_name Finds
## Qué autos aparecen en cada lugar. Cambian cada tres días de juego.

const ROTATION := 3.0
const ODDS := {
	"cochera": {"comun": 0.52, "clasico": 0.34, "coleccion": 0.12, "alta": 0.02},
	"granja": {"comun": 0.74, "clasico": 0.21, "coleccion": 0.05}, "casa": {"comun": 0.6, "clasico": 0.3, "coleccion": 0.1},
	"desarmadero": {"comun": 0.76, "clasico": 0.23, "coleccion": 0.01}, "corralon": {"comun": 0.62, "clasico": 0.3, "coleccion": 0.06, "alta": 0.02},
	"estancia": {"clasico": 0.25, "coleccion": 0.5, "alta": 0.25}, "clasicos": {"clasico": 0.25, "coleccion": 0.5, "alta": 0.25}}
## Cuántas veces no hay nada en un puesto. Buscar autos lleva tiempo: no todos los lugares tienen.
const EMPTY := {"granja": 0.62, "casa": 0.58, "desarmadero": 0.66, "corralon": 0.66, "estancia": 0.55, "cochera": 0.45, "clasicos": 0.0}
const EMPTY_YARD := 0.25 # el desarmadero marcado en el mapa casi siempre tiene algo
const BODY := {"cochera": [0.3, 0.8], "granja": [0.2, 0.65], "casa": [0.12, 0.5], "desarmadero": [0.05, 0.35], "corralon": [0.3, 0.75], "estancia": [0.4, 0.85], "clasicos": [0.88, 1.0]}
const PRICE := {"cochera": [0.7, 1.0], "granja": [0.65, 0.95], "casa": [0.55, 0.9], "desarmadero": [0.8, 1.05], "corralon": [0.75, 1.0], "estancia": [0.8, 1.05], "clasicos": [1.15, 1.35]}
const CLASS_LABEL := {"comun": "Común", "clasico": "Clásico", "coleccion": "De colección", "alta": "Alta gama"}
const COLORS := ["#8c2f25", "#3f5f7a", "#d8d2c0", "#4d6a4b", "#c29a3d", "#2b2f36", "#8a8f93", "#b5622d", "#6f4a5e", "#e6e3da"]
const STORIES := {
	"cochera": ["Lo guardo acá porque en casa no entra.", "Medio pueblo aprendió a manejar en este.", "Era el remís del pueblo. Lo jubilamos."],
	"granja": ["Era del abuelo. Quedó en el galpón desde la última cosecha.", "Lo usábamos para llevar leche al pueblo.", "Dejó de arrancar un invierno y ahí quedó."],
	"casa": ["El dueño se mudó y dejó las llaves con un vecino.", "Hace años que nadie abre este galpón.", "La familia lo quiere vender sin vueltas."],
	"desarmadero": ["Entró para repuestos, pero todavía se salva.", "Si no se lo lleva alguien, el lunes lo prenso.", "Le falta poco. Bueno, no tan poco."],
	"corralon": ["Lo levantó la grúa y nunca lo reclamaron.", "Quedó de garantía por el acarreo.", "Venció el plazo: se vende por la deuda."],
	"estancia": ["Está en la familia desde que era cero kilómetro.", "Lo trajo mi padre en barco y casi no salió.", "No está en venta. Salvo que la oferta sea seria."],
	"clasicos": ["Restaurado por nosotros, con papeles al día.", "Pieza de exposición. Se entrega andando."]}

static func at(q: Dictionary, career: Career) -> Array:
	var kind: String = q["kind"]
	if not ODDS.has(kind): return []
	var spots: Array = WorldMap.get_map().car_spots(q)
	var turn := int(float(career.world["day"]) / ROTATION)
	var out := []
	var want := wanted(career, turn)
	var empty: float = EMPTY_YARD if q["id"] == WorldMap.get_map().first_yard() else EMPTY[kind]
	for i in spots.size():
		var id := "%s:%d:%d" % [q["id"], turn, i]
		if id in career.world["bought"] or vacant(id, empty): continue
		var f := make(kind, id, want)
		if f.is_empty(): continue
		f["pos"] = spots[i][0]
		f["rot"] = spots[i][1]
		if id in career.world["haggled"]: f["price"] = int(f["price"] * f["haggle"])
		out.append(f)
	return out

## Aparte del sorteo del auto, así los que aparecen son los mismos que antes.
static func vacant(id: String, chance: float) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("vacío " + id)
	return rng.randf() < chance

## Los modelos que faltan en el álbum. Se fijan al empezar cada tanda, así un auto
## que ya se vio no cambia por otro cuando el jugador completa algo.
static func wanted(career: Career, turn: int) -> Array:
	var w: Dictionary = career.world.get("wanted", {})
	if int(w.get("turn", -1)) != turn:
		var own := career.own_cars().map(func(k): return career.model(k))
		w = {"turn": turn, "models": Goals.models().filter(func(m): return not Goals.has(career, m) and not m in own)}
		career.world["wanted"] = w
	return w["models"]

## want: modelos que al jugador le faltan. La mitad de las veces aparece uno de esos,
## para que terminar la colección dependa de buscar y no sólo de la suerte.
static func make(kind: String, id: String, want := []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for i in 3: rng.randf()
	if kind in ["granja", "casa"] and rng.randf() < 0.15: return {} # a veces no hay nada
	var roll := rng.randf()
	var cls := "comun"
	for c in ODDS[kind]:
		cls = c
		roll -= ODDS[kind][c]
		if roll <= 0.0: break
	var models := Catalog.cars().keys().filter(func(m): return Catalog.car(m)["class"] == cls)
	var pick := rng.randi()
	var helped := rng.randf() < 0.5
	var missing := want.filter(func(m): return m in models)
	if helped and not missing.is_empty(): models = missing
	var model: String = models[pick % models.size()]
	var body := rng.randf_range(BODY[kind][0], BODY[kind][1])
	var shown := kind == "clasicos"
	var tuned := rng.randf() < (0.35 if cls in ["coleccion", "alta"] else 0.08)
	var r := rng.randf()
	var engine := "andando" if shown or r < 0.3 else "parado" if r < 0.7 else "desarmado"
	var wear := rng.randf_range(0.02, 0.1) if shown else rng.randf_range(0.2, 0.6) if engine == "andando" else 1.0 if engine == "parado" else rng.randf_range(0.5, 0.9)
	var value := Career.value_of(model, body, wear, engine == "andando", tuned)
	return {"id": id, "seed": hash(id), "model": model, "class": cls, "body": body, "engine": engine, "wear": wear, "tuned": tuned,
		"color": COLORS[rng.randi() % COLORS.size()], "price": int(value * rng.randf_range(PRICE[kind][0], PRICE[kind][1]) / 10.0) * 10,
		"haggle": rng.randf_range(0.78, 1.0), "story": STORIES[kind][rng.randi() % STORIES[kind].size()]}

## La grúa cobra por distancia hasta el taller.
static func freight(p: Vector2) -> int:
	return 60 + int(p.distance_to(WorldMap.get_map().poi("taller")["pos"]) / 1000.0 * 25.0)

static func buy(f: Dictionary, career: Career) -> String:
	var cost: int = f["price"] + freight(f["pos"])
	if career.money < cost: return "No te alcanza: con la grúa son %s." % "$ %d" % cost
	if f["id"] in career.world["bought"]: return "Ese auto ya se vendió."
	career.money -= cost
	career.world["bought"].append(f["id"])
	career.add_found(f)
	return ""

## --- Repuestos sueltos ---

const LOOSE := ["crank", "main_caps", "cam", "pistons", "timing_set", "oil_pump", "oil_pan", "head", "valvetrain", "valve_cover", "intake", "carb", "header", "distributor", "flywheel", "clutch", "water_pump", "alternator", "starter", "damper", "gearbox", "diff", "tires", "rims", "disc", "caliper", "shock", "spring", "arm", "muffler", "battery"]
const COMMON := {"chingolo_l4": 0.24, "picaflor_l4": 0.16, "pampero_l6": 0.22, "quebracho_v8": 0.17, "yacare_v6": 0.12, "toro_v8": 0.06, "andino_v12": 0.03}
const WHERE := {"pila": 0.55, "granero": 0.5, "tapera": 0.4}

static func random_part(rng: RandomNumberGenerator) -> Dictionary:
	var type: String = LOOSE[rng.randi() % LOOSE.size()]
	var opts: Array = Catalog.parts()[type]
	var k := 0
	if opts.size() > 1 and rng.randf() < 0.38: k = 1 + int(pow(rng.randf(), 1.8) * (opts.size() - 1))
	var engine := ""
	if not type in Catalog.CAR_TYPES:
		var r := rng.randf()
		for e in COMMON:
			engine = e
			r -= COMMON[e]
			if r <= 0.0: break
	return EngineBuild.new_item(opts[mini(k, opts.size() - 1)]["id"], engine)

static func search_id(solid: int, career: Career) -> String: return "r:%d:%d" % [int(float(career.world["day"]) / ROTATION), solid]

## Revolver una pila o un galpón, una vez por rotación. Vacío si no hay nada.
static func rummage(id: String, kind: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for i in 3: rng.randf()
	if rng.randf() > WHERE[kind]: return {}
	var it := random_part(rng)
	var wear := rng.randf_range(0.0, 0.55)
	if it["type"] == "crank": it["wear"] = 0.05 * wear
	elif it["type"] == "head": it["warp"] = 0.2 * wear
	elif it["type"] in ["pistons", "valvetrain"] or it["type"] in Catalog.CAR_TYPES and it["type"] not in ["gearbox", "diff"]: it["wear"] = wear
	it["age"] = rng.randf_range(0.45, 0.95)
	var price := Catalog.price(it["id"], it["engine"])
	var ask := price * rng.randf_range(0.38, 0.66) * (1.0 - wear * 0.6)
	ask = maxf(ask, price * 0.48 * (1.0 - it["wear"]) + 5.0) # revender lo mismo no deja plata
	return {"id": id, "item": it, "price": maxi(5, int(ceilf(ask / 5.0)) * 5), "new": price}

static func mark_searched(id: String, career: Career) -> void:
	var turn := id.split(":")[1]
	career.world["searched"] = career.world["searched"].filter(func(s): return s.split(":")[1] == turn)
	career.world["searched"].append(id)
