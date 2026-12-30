class_name Catalog
## Acceso de solo lectura a los datos de data/*.json.

static var _cache := {}

static func _load(name: String) -> Variant:
	if not _cache.has(name):
		var txt := FileAccess.get_file_as_string("res://data/%s.json" % name)
		_cache[name] = JSON.parse_string(txt)
		assert(_cache[name] != null, "JSON inválido: " + name)
	return _cache[name]

static func engines() -> Dictionary: return _load("engines")
static func parts() -> Dictionary: return _load("parts")
static func cars() -> Dictionary: return _load("cars")
static func rivals() -> Array: return _load("rivals")
static func engine(id: String) -> Dictionary: return engines()[id]
static func car(id: String) -> Dictionary: return cars()[id]

const CAR_TYPES := ["gearbox", "diff", "tires", "suspension", "rims", "disc", "pads", "caliper", "shock", "spring", "arm", "muffler", "air_filter", "fuel_filter", "battery", "belt"]

static func part(id: String) -> Dictionary:
	if not _cache.has("_index"):
		var idx := {}
		for type in parts():
			for p in parts()[type]:
				p["type"] = type
				idx[p["id"]] = p
		_cache["_index"] = idx
	return _cache["_index"].get(id, {})

static func price(id: String, engine_id: String) -> int:
	var p := part(id)
	var m := 1.0
	if engine_id != "" and not p["type"] in CAR_TYPES:
		m = engine(engine_id)["price_mult"]
	return int(round(p["price"] * m))

static func type_label(type: String) -> String:
	return {
		"block": "Block", "main_bearings": "Cojinetes de bancada", "crank": "Cigüeñal",
		"main_caps": "Tapas de bancada", "cam": "Árbol de levas", "rod_bearings": "Cojinetes de biela",
		"rings": "Aros", "pistons": "Pistones y bielas", "rod_caps": "Tapas de biela",
		"timing_set": "Distribución", "timing_cover": "Tapa de distribución", "oil_pump": "Bomba de aceite",
		"oil_pan": "Cárter", "oil_filter": "Filtro y aceite", "head_gasket": "Junta de tapa",
		"head": "Tapa de cilindros", "valvetrain": "Tren de válvulas", "valve_cover": "Tapa de válvulas",
		"intake": "Múltiple de admisión", "carb": "Carburador", "header": "Escape",
		"spark_plugs": "Bujías", "distributor": "Encendido", "water_pump": "Bomba de agua",
		"damper": "Polea y correa", "alternator": "Alternador", "turbo": "Turbo", "starter": "Motor de arranque", "cam_caps": "Puentes de levas", "flywheel": "Volante motor", "clutch": "Embrague",
		"gearbox": "Caja de cambios", "diff": "Diferencial", "tires": "Cubiertas", "suspension": "Suspensión",
		"rims": "Llantas", "disc": "Disco de freno", "pads": "Pastillas", "caliper": "Cáliper", "shock": "Amortiguador", "spring": "Espiral", "arm": "Brazo de suspensión",
		"muffler": "Silenciador", "air_filter": "Filtro de aire", "fuel_filter": "Filtro de nafta", "battery": "Batería", "belt": "Correa",
	}.get(type, type)
