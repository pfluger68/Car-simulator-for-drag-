class_name Wall
## El Muro: fotos de autos con comentarios y me gusta. Se guarda en esta PC, al
## lado de la partida, y se comparte con los amigos cuando están en la misma sala.
## Todo lo que llega de otra PC pasa por clean() y photo_ok() antes de usarse.

const TITLE := 40
const TEXT := 180
const COMMENT := 140
const W := 960
const H := 540
const PHOTO_MAX := 220000
const KEEP := 80      # publicaciones guardadas
const COMMENTS := 60  # por publicación
const SHARE := 6      # las propias más nuevas que se mandan al entrar a una sala
const COMPU := ["Mirta Bulones", "El Ruso Pampero", "La Turca", "Chelo Ruta 9", "Susana Slick"]

static var posts := []  # de la más nueva a la más vieja
static var gone := {}   # las que el jugador quitó: no vuelven a entrar
static var _from := ""
static var _tex := {}

static func dir() -> String: return Career.path.trim_suffix(".json") + "_muro/"

static func load_all() -> void:
	if _from == dir(): return
	_from = dir()
	posts = []
	gone = {}
	_tex = {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir() + "muro.json")) if FileAccess.file_exists(dir() + "muro.json") else null
	if d is Dictionary:
		if d.get("gone") is Array: for g in d["gone"]: gone[str(g)] = true
		if d.get("posts") is Array:
			for q in d["posts"]:
				var p := clean(q)
				if p.is_empty(): continue
				p["mine"] = q.get("mine") == true
				posts.append(p)
	var list: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/muro.json")) if FileAccess.file_exists("res://data/muro.json") else null
	if list is Array:
		for q in list:
			if gone.has(q["id"]) or posts.any(func(p): return p["id"] == q["id"]): continue
			q["compu"] = true
			for k in ["likes", "comments"]: if not q.has(k): q[k] = []
			posts.append(q)

static func save() -> void:
	DirAccess.make_dir_recursive_absolute(dir())
	var f := FileAccess.open(dir() + "muro.json.tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify({"posts": posts.filter(func(p): return not p.get("compu", false) or not p["likes"].is_empty() or not p["comments"].is_empty()), "gone": gone.keys()}))
	f.close()
	DirAccess.rename_absolute(dir() + "muro.json.tmp", dir() + "muro.json")

## --- Revisión ---

static func id_ok(id: Variant) -> bool:
	if not id is String: return false
	if id.begins_with("compu-") and id.length() < 10: return id.trim_prefix("compu-").is_valid_int()
	var q: PackedStringArray = id.split("-")
	if q.size() != 2 or q[0].length() != 12 or q[1].length() < 9 or q[1].length() > 11: return false
	for c in q[0]: if not c in "0123456789abcdef": return false
	for c in q[1]: if not c in "0123456789": return false
	return true

static func clean(v: Variant) -> Dictionary:
	if not v is Dictionary or not id_ok(v.get("id")): return {}
	if not (v.get("model") is String and Catalog.cars().has(v["model"])): return {}
	var out := {"id": v["id"], "author": Net.clean_text(v.get("author"), Net.NAME_LEN), "country": v["country"] if v.get("country") is String and Flag.NAMES.has(v["country"]) else "",
		"title": Net.clean_text(v.get("title"), TITLE), "text": Net.clean_text(v.get("text"), TEXT), "model": v["model"],
		"hp": int(Net.clean_num(v.get("hp"), 0, 2000)), "et": Net.clean_num(v.get("et"), 0, 99), "date": int(Net.clean_num(v.get("date"), 0, 4e9)), "likes": [], "comments": []}
	if v.get("compu") == true: out["compu"] = true
	if out["author"] == "": out["author"] = "Piloto"
	if v.get("likes") is Array: for l in v["likes"].slice(0, 200): _like(out, Net.clean_text(l, Net.NAME_LEN))
	if v.get("comments") is Array: for c in v["comments"].slice(0, COMMENTS): _comment(out, c)
	return out

static func _like(p: Dictionary, who: String) -> bool:
	if who == "" or who in p["likes"]: return false
	p["likes"].append(who)
	return true

static func _comment(p: Dictionary, c: Variant) -> bool:
	if not c is Dictionary: return false
	var q := {"who": Net.clean_text(c.get("who"), Net.NAME_LEN), "text": Net.clean_text(c.get("text"), COMMENT), "date": int(Net.clean_num(c.get("date"), 0, 4e9))}
	if c.get("compu") == true: q["compu"] = true
	if q["who"] == "" or q["text"] == "" or p["comments"].size() >= COMMENTS: return false
	for o in p["comments"]: if o["who"] == q["who"] and o["text"] == q["text"] and o["date"] == q["date"]: return false
	p["comments"].append(q)
	return true

## Mira el encabezado antes de abrir la imagen: así una foto preparada para ocupar
## toda la memoria no llega a descomprimirse.
static func photo_ok(b: PackedByteArray) -> bool:
	if b.size() < 200 or b.size() > PHOTO_MAX or b[0] != 0xFF or b[1] != 0xD8: return false
	var i := 2
	while i + 9 < b.size():
		if b[i] != 0xFF: return false
		var k := b[i + 1]
		if k in [0xC0, 0xC1, 0xC2]: return b[i + 5] * 256 + b[i + 6] == H and b[i + 7] * 256 + b[i + 8] == W
		if k == 0xDA: return false
		i += 2 + b[i + 2] * 256 + b[i + 3]
	return false

## --- Fotos ---

static func photo_file(id: String) -> String: return "res://assets/muro/%s.webp" % id if id.begins_with("compu-") else dir() + id + ".jpg"

static func photo(id: String) -> Texture2D:
	if _tex.has(id): return _tex[id]
	var t: Texture2D = null
	if id.begins_with("compu-"):
		if ResourceLoader.exists(photo_file(id)): t = load(photo_file(id))
	else:
		var b := FileAccess.get_file_as_bytes(photo_file(id))
		var im := Image.new()
		if photo_ok(b) and im.load_jpg_from_buffer(b) == OK: t = ImageTexture.create_from_image(im)
	_tex[id] = t
	return t

## Recorta al centro en 16:9 y achica. Baja la calidad hasta entrar en el tamaño permitido.
static func pack_photo(im: Image) -> PackedByteArray:
	im = im.duplicate()
	im.convert(Image.FORMAT_RGB8)
	var w := mini(im.get_width(), im.get_height() * 16 / 9)
	var h := w * 9 / 16
	im = im.get_region(Rect2i((im.get_width() - w) / 2, (im.get_height() - h) / 2, w, h))
	im.resize(W, H, Image.INTERPOLATE_LANCZOS)
	var q := 0.9
	var b := im.save_jpg_to_buffer(q)
	while b.size() > PHOTO_MAX and q > 0.2:
		q -= 0.12
		b = im.save_jpg_to_buffer(q)
	return b

## --- Uso ---

static func find(id: String) -> Dictionary:
	load_all()
	for p in posts: if p["id"] == id: return p
	return {}

static func now() -> int: return int(Time.get_unix_time_from_system())

static func publish(career: Career, title: String, text: String, jpg: PackedByteArray) -> Dictionary:
	load_all()
	var t := now()
	while not find("%s-%d" % [Profile.uid(), t]).is_empty(): t += 1
	var p := clean({"id": "%s-%d" % [Profile.uid(), t], "author": career.profile_name(), "country": Profile.country, "title": title if title.strip_edges() != "" else career.car_name(), "text": text,
		"model": career.model(), "hp": career.profile()["hp"], "et": career.best_et, "date": t})
	p["mine"] = true
	for c in replies(career): _comment(p, c)
	_put(p, jpg)
	career.stats["posts"] += 1
	Season.add(career, 10)
	save()
	return p

static func _put(p: Dictionary, jpg: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(dir())
	var f := FileAccess.open(photo_file(p["id"]), FileAccess.WRITE)
	if f:
		f.store_buffer(jpg)
		f.close()
	_tex.erase(p["id"])
	posts.push_front(p)
	posts.sort_custom(func(a, b): return a["date"] > b["date"])
	var others := posts.filter(func(q): return not q.get("mine", false) and not q.get("compu", false))
	if others.size() > KEEP: _delete(others[-1]["id"])

static func _delete(id: String) -> void:
	posts = posts.filter(func(p): return p["id"] != id)
	_tex.erase(id)
	if not id.begins_with("compu-") and FileAccess.file_exists(photo_file(id)): DirAccess.remove_absolute(photo_file(id))

## Quita una publicación de este muro. No vuelve aunque el autor la comparta otra vez.
static func remove(id: String) -> void:
	_delete(id)
	gone[id] = true
	save()

static func like(id: String, who: String, on := true) -> bool:
	var p := find(id)
	if p.is_empty(): return false
	var ok: bool = _like(p, who) if on else who in p["likes"]
	if not on: p["likes"].erase(who)
	if ok: save()
	return ok

static func comment(id: String, who: String, text: String, date := 0) -> Dictionary:
	var p := find(id)
	if p.is_empty() or not _comment(p, {"who": who, "text": text, "date": date if date > 0 else now()}): return {}
	save()
	return p["comments"][-1]

## Llega una publicación de otra PC. Devuelve true si cambió algo.
static func receive(v: Variant, jpg: Variant, author: Dictionary) -> bool:
	load_all()
	var p := clean(v)
	if p.is_empty() or p.has("compu") or p["id"].begins_with("compu-") or gone.has(p["id"]): return false
	for c in p["comments"]: c.erase("compu")
	var old := find(p["id"])
	if not old.is_empty(): # ya estaba: sólo se suman me gusta y comentarios
		if not old.get("mine", false) and old["author"] != author["name"]: return false
		var changed := false
		for l in p["likes"]: changed = _like(old, l) or changed
		for c in p["comments"]: changed = _comment(old, c) or changed
		if changed: save()
		return changed
	if p["id"].begins_with(Profile.uid()) or not jpg is PackedByteArray or not photo_ok(jpg): return false
	var im := Image.new()
	if im.load_jpg_from_buffer(jpg) != OK: return false
	p["author"] = author["name"] # el nombre lo pone la sala, no quien manda
	p["country"] = author["country"]
	p["date"] = mini(p["date"], now())
	_put(p, jpg)
	save()
	return true

static func mine() -> Array:
	load_all()
	return posts.filter(func(p): return p.get("mine", false))

## Comentarios de los pilotos de la computadora, según cómo está el auto.
static func replies(career: Career) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var b := career.state()
	var c := Catalog.car(career.model())
	var hp: float = career.profile()["hp"]
	var say := []
	if b.body() > 0.95: say += ["Quedó de exposición. Ese brillo no sale en un día.", "Impecable la chapa. ¿Quién te hizo la pintura?"]
	elif b.body() < 0.6: say += ["Le falta chapa, pero la base está.", "Yo lo dejaba así, con la historia a la vista."]
	else: say += ["Va queriendo. Una lavada más y es otro.", "Lindo proyecto."]
	if not b.design.is_empty() and b.design["kind"] > 0: say += ["Ese vinilo le queda pintado.", "Con ese diseño se reconoce de lejos."]
	if not b.design.is_empty() and b.design["num"] >= 0: say.append("El %d. Lo anoto para no cruzármelo en la pista." % b.design["num"])
	if hp > 350: say.append("%d caballos. Ojo con las cubiertas." % int(hp))
	elif hp > 0: say.append("¿Y en la picada cuánto hace?")
	if c["class"] == "coleccion": say.append("Un %s de verdad. No se ven todos los días." % c["name"])
	if c["class"] == "alta": say.append("Yo ni lo sacaría a la calle.")
	var out := []
	var who := COMPU.duplicate()
	for i in rng.randi_range(2, 3):
		var a: String = who.pop_at(rng.randi() % who.size())
		out.append({"who": a, "text": say.pop_at(rng.randi() % say.size()), "date": now(), "compu": true})
	return out

static func ago(date: int) -> String:
	var s := maxi(0, now() - date)
	if s < 3600: return "recién" if s < 120 else "hace %d minutos" % (s / 60)
	if s < 86400: return "hace %d hora%s" % [s / 3600, "" if s < 7200 else "s"]
	return "hace %d día%s" % [s / 86400, "" if s < 172800 else "s"]
