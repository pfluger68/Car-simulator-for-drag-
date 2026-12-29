class_name Finds
## Qué autos aparecen en cada lugar. Cambian cada tres días de juego.

const ROTATION := 3.0
const ODDS := {
	"granja": {"comun": 0.74, "clasico": 0.21, "coleccion": 0.05}, "casa": {"comun": 0.6, "clasico": 0.3, "coleccion": 0.1},
	"desarmadero": {"comun": 0.76, "clasico": 0.23, "coleccion": 0.01}, "corralon": {"comun": 0.62, "clasico": 0.3, "coleccion": 0.06, "alta": 0.02},
	"estancia": {"clasico": 0.25, "coleccion": 0.5, "alta": 0.25}, "clasicos": {"clasico": 0.25, "coleccion": 0.5, "alta": 0.25}}
const BODY := {"granja": [0.2, 0.65], "casa": [0.12, 0.5], "desarmadero": [0.05, 0.35], "corralon": [0.3, 0.75], "estancia": [0.4, 0.85], "clasicos": [0.88, 1.0]}
const PRICE := {"granja": [0.65, 0.95], "casa": [0.55, 0.9], "desarmadero": [0.8, 1.05], "corralon": [0.75, 1.0], "estancia": [0.8, 1.05], "clasicos": [1.15, 1.35]}
const CLASS_LABEL := {"comun": "Común", "clasico": "Clásico", "coleccion": "De colección", "alta": "Alta gama"}
const COLORS := ["#8c2f25", "#3f5f7a", "#d8d2c0", "#4d6a4b", "#c29a3d", "#2b2f36", "#8a8f93", "#b5622d", "#6f4a5e", "#e6e3da"]
const STORIES := {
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
	for i in spots.size():
		var id := "%s:%d:%d" % [q["id"], turn, i]
		if id in career.world["bought"]: continue
		var f := make(kind, id)
		if f.is_empty(): continue
		f["pos"] = spots[i][0]
		f["rot"] = spots[i][1]
		if id in career.world["haggled"]: f["price"] = int(f["price"] * f["haggle"])
		out.append(f)
	return out

static func make(kind: String, id: String) -> Dictionary:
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
	var model: String = models[rng.randi() % models.size()]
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
