class_name Net
extends Node
## Salas entre amigos. Uno crea la sala y hace de servidor; hasta 8 jugadores.
## Cada PC simula su propio auto y manda su estado. El semáforo se enciende a una
## hora común y la reacción se mide en la PC de cada piloto, así la demora de
## internet no le da ventaja a nadie.

signal changed
signal notice(text: String)
signal tree_go(t0: float)
signal race_over(verdict: Dictionary)
signal wall_changed
signal roam_state(id: int, p: PackedFloat32Array)

const PROTO := 10
const PORT := 47710
const MAX_PLAYERS := 8
const NAME_LEN := 18
const NO_NAME := "Piloto" # quien todavía no eligió nombre
const CHAT_LEN := 140
const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var main: Node
var bots: Bots         # pilotos de la sala de práctica, o null
var players := {}      # id -> perfil
var chat_log: Array = []
var tour: Tour
var drivers := {}      # sólo servidor: id -> BotRacer de la carrera en curso
var bot_specs := {}    # sólo servidor: id -> auto de cada piloto de la computadora
var race := {}         # carrera en curso {id, ids, stake}; si es de torneo, tour = {seats, n, total}
var ghosts := {}       # id -> Ghost
var ready_in_room := false
var port_status := ""
var _profile := {}
var _external := ""
var _upnp: UPNP
var _thread: Thread
var _off := 0.0        # hora del servidor menos la local
var _best_rtt := 9.0
var _ping_t := 0.0
var _armed := {}
var _reports := {}
var _race_n := 0
var _race_t := 0.0
var _offers := {}      # sólo servidor: "de>para" -> apuesta
var _prompt: Control
var _wall := {}        # sólo servidor: publicaciones de esta sala, id -> [datos, foto, autor]
var _wall_quota := {}  # sólo servidor: cuánto mandó cada uno al Muro
var _connect_t := 0.0

func _ready() -> void:
	tour = Tour.new()
	tour.name = "Tour"
	tour.net = self
	add_child(tour)
	multiplayer.peer_connected.connect(_peer_in)
	multiplayer.peer_disconnected.connect(_peer_out)
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, PROTO, _profile))
	multiplayer.connection_failed.connect(func(): _drop("No se pudo entrar. Revisá el código y que el puerto UDP %d esté abierto en la PC que creó la sala." % PORT))
	multiplayer.server_disconnected.connect(func(): _drop("Se cerró la sala."))

func active() -> bool: return bots != null or multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer
func is_host() -> bool: return active() and multiplayer.is_server()
func me() -> int: return multiplayer.get_unique_id() if active() and ready_in_room else 0
func local() -> float: return Time.get_ticks_usec() / 1e6
func now() -> float: return local() + _off
func name_of(id: int) -> String: return players[id]["name"] if players.has(id) else "El otro piloto"

## --- Entrar y salir ---

func host(profile: Dictionary, port := PORT) -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, MAX_PLAYERS - 1) != OK: return "No se pudo crear la sala: el puerto %d está ocupado." % port
	multiplayer.multiplayer_peer = peer
	ready_in_room = true
	_off = 0.0
	players = {1: clean_profile(profile)}
	_open_port(port)
	changed.emit()
	return ""

func join(address: String, profile: Dictionary) -> String:
	leave()
	var a := parse_address(address)
	if a.is_empty(): return "Ese código no es válido."
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(a["ip"], a["port"]) != OK: return "No se pudo iniciar la conexión."
	_profile = profile
	multiplayer.multiplayer_peer = peer
	_connect_t = local()
	return ""

## Sala de práctica: no abre ningún puerto ni usa la red.
func practice(profile: Dictionary) -> void:
	leave()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	ready_in_room = true
	_off = 0.0
	players = {1: clean_profile(profile)}
	bots = Bots.new()
	bots.net = self
	bots.fill(players[1])
	add_child(bots)
	_system("Sala de práctica. Los tres pilotos son de la computadora.")
	bots.talk(Bots.FIRST, "Llegó gente nueva. ¿Quién se anima a una picada?")

func leave() -> void:
	if bots:
		remove_child(bots)
		bots.queue_free()
		bots = null
	elif active(): multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	ready_in_room = false
	players = {}
	ghosts = {}
	race = {}
	_clear_drivers()
	if tour: tour.clear()
	chat_log = []
	_armed = {}
	_reports = {}
	_offers = {}
	_wall = {}
	_wall_quota = {}
	_best_rtt = 9.0
	_connect_t = 0.0
	_close_prompt()
	if _upnp:
		var u := _upnp
		_upnp = null
		WorkerThreadPool.add_task(func(): u.delete_port_mapping(PORT, "UDP"))

func _exit_tree() -> void:
	if _thread and _thread.is_started(): _thread.wait_to_finish()

func _drop(why: String) -> void:
	var racing := not race.is_empty()
	leave()
	notice.emit(why)
	changed.emit()
	if racing and main.screen is RaceScreen and not main.screen.online.is_empty() and not main.screen.over:
		if not main.screen.watching: main.career.save()
		main.show_garage("En línea")
		main.screen.say(why, true)

func _open_port(port: int) -> void:
	if DisplayServer.get_name() == "headless": return
	port_status = "Buscando cómo abrir el puerto en tu router..."
	if _thread and _thread.is_started(): _thread.wait_to_finish()
	_thread = Thread.new()
	_thread.start(func():
		var u := UPNP.new()
		var ip := ""
		if u.discover(2000, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
			if u.add_port_mapping(port, port, "Taller y Picada", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS: ip = u.query_external_address()
		_port_done.call_deferred(u, ip))

func _port_done(u: UPNP, ip: String) -> void:
	if not is_host(): return
	if ip != "" and not is_private(ip):
		_upnp = u
		_external = ip
		port_status = "Listo para jugar por internet."
	else:
		_external = ""
		port_status = "Tu router no abrió el puerto solo. En la misma red ya funciona. Por internet, abrí el puerto UDP %d en el router." % PORT
	changed.emit()

func codes() -> Array: ## [[para quién, código]]
	var out := []
	if _external != "": out.append(["Para jugar por internet", encode(_external, PORT)])
	for ip in IP.get_local_addresses():
		if is_private(ip): out.append(["Para la misma red", encode(ip, PORT)])
	if out.is_empty(): out.append(["En esta PC", encode("127.0.0.1", PORT)])
	return out.slice(0, 3)

static func is_private(ip: String) -> bool:
	if ip.count(".") != 3: return false
	var p := ip.split(".")
	return p[0] == "10" or (p[0] == "192" and p[1] == "168") or (p[0] == "172" and int(p[1]) >= 16 and int(p[1]) <= 31) or (p[0] == "100" and int(p[1]) >= 64 and int(p[1]) <= 127)

## Diez letras: 4 bytes de IP y 2 de puerto en base 32, sin caracteres confusos.
static func encode(ip: String, port: int) -> String:
	var n := 0
	for q in ip.split("."): n = n * 256 + int(q)
	n = n * 65536 + port
	var s := ""
	for i in 10:
		s = ALPHABET[n % 32] + s
		n /= 32
	return s.left(5) + "-" + s.right(5)

static func parse_address(text: String) -> Dictionary:
	var t := text.strip_edges()
	if t.count(".") == 3:
		var q := t.split(":")
		if not q[0].is_valid_ip_address(): return {}
		var port := int(q[1]) if q.size() == 2 else PORT
		return {"ip": q[0], "port": port} if port > 0 and port < 65536 else {}
	t = t.to_upper().replace("-", "").replace(" ", "")
	if t.length() != 10: return {}
	var n := 0
	for c in t:
		var k := ALPHABET.find(c)
		if k < 0: return {}
		n = n * 32 + k
	var port := n % 65536
	n /= 65536
	if n > 0xFFFFFFFF or port == 0: return {}
	return {"ip": "%d.%d.%d.%d" % [n >> 24 & 255, n >> 16 & 255, n >> 8 & 255, n & 255], "port": port}

## --- Datos que llegan de otras PC: nunca se usan sin revisar ---

static func clean_text(v: Variant, maxlen: int) -> String:
	if not v is String: return ""
	var out := ""
	for c in v.left(maxlen * 2): if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127: out += c
	return out.strip_edges().left(maxlen)

static func clean_num(v: Variant, lo: float, hi: float) -> float:
	if not (v is float or v is int) or not is_finite(float(v)): return lo
	return clampf(float(v), lo, hi)

static func clean_profile(p: Variant) -> Dictionary:
	if not p is Dictionary: p = {}
	var nm := clean_text(p.get("name"), NAME_LEN)
	var mo: Variant = p.get("model")
	var ti: Variant = p.get("tires")
	var co: Variant = p.get("color")
	var ri: Variant = p.get("rims")
	return {"name": nm if nm != "" else NO_NAME, "country": p["country"] if p.get("country") is String and Flag.NAMES.has(p["country"]) else "",
		"model": mo if mo is String and Catalog.cars().has(mo) else "tero",
		"tires": ti if ti is String and Catalog.part(ti).get("type", "") == "tires" else "ti_street",
		"rims": ri if ri is String and Catalog.part(ri).get("type", "") == "rims" else "ri_chapa", "design": CarBuild.clean_design(p.get("design")),
		"pts": int(clean_num(p.get("pts"), 0, 99999)), "div": int(clean_num(p.get("div"), 0, Season.DIVISIONS.size() - 1)), "season": int(clean_num(p.get("season"), 0, 99999)), "album": int(clean_num(p.get("album"), 0, Goals.models().size())), "body": clean_num(p.get("body", 1.0), 0.05, 1.0),
		"color": co if co is String and Color.html_is_valid(co) else "#999999",
		"hp": clean_num(p.get("hp"), 0, 2000), "money": int(clean_num(p.get("money"), 0, 1e9)),
		"ok": p.get("ok") is bool and p["ok"], "where": p["where"] if p.get("where") in ["taller", "carrera", "mapa"] else "taller",
		"ride": p["ride"] if p.get("ride") is String and Catalog.cars().has(p["ride"]) else ""}

static func clean_report(r: Variant) -> Dictionary:
	if not r is Dictionary: return {}
	var times := []
	if r.get("times") is Array:
		for t in r["times"].slice(0, DragRace.MARKS.size()): times.append(clean_num(t, 0.0, 99.0))
	for i in range(1, times.size()): if times[i] <= times[i - 1]: return {}
	var done: bool = r.get("done") is bool and r["done"] and times.size() == DragRace.MARKS.size()
	if done and times[-1] < 5.0: return {} # ningún auto del juego puede bajar de ahí
	return {"reaction": clean_num(r.get("reaction"), -5.0, 60.0), "times": times, "speed": clean_num(r.get("speed"), 0, 600),
		"foul": r.get("foul") == true, "out": r.get("out") == true, "started": r.get("started") == true, "done": done}

## --- Sala ---

## Nombre para mostrar en la sala: si otro ya lo usa, se le agrega un número.
func _free_name(id: int, want: String) -> String:
	var used := {}
	for k in players: if k != id: used[players[k]["name"].to_lower()] = true
	var out := want
	var n := 2
	while used.has(out.to_lower()):
		out = "%s %d" % [want.left(NAME_LEN - 3).strip_edges(), n]
		n += 1
	return out

static func _unnamed(n: String) -> bool:
	var rest := n.trim_prefix(NO_NAME).strip_edges()
	return n.begins_with(NO_NAME) and (rest == "" or rest.is_valid_int())

func _peer_in(_id: int) -> void: pass

func _peer_out(id: int) -> void:
	if not is_host(): return
	var had := players.has(id)
	var nm := name_of(id)
	players.erase(id)
	ghosts.erase(id)
	for k in _offers.keys(): if str(id) in k.split(">"): _offers.erase(k)
	if had:
		_roster.rpc(players)
		_system.rpc(nm + " salió de la sala.")
	if not race.is_empty() and id in race["ids"]:
		if race.has("tour"): _handle_forfeit(id)
		else: _decide(_other(id), "El otro piloto se desconectó")
	tour.leave(id)

@rpc("any_peer", "call_remote", "reliable")
func _hello(proto: Variant, profile: Variant) -> void:
	if not is_host(): return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id): return
	if not proto is int or proto != PROTO:
		_refuse.rpc_id(id, "Tienen versiones distintas del juego.")
		return
	var p := clean_profile(profile)
	var wanted: String = p["name"]
	p["name"] = _free_name(id, wanted)
	players[id] = p
	_roster.rpc(players)
	_welcome.rpc_id(id, race)
	if p["name"] != wanted and not _unnamed(wanted): _tell(id, "Ya hay alguien que se llama %s. En esta sala te ven como %s." % [wanted, p["name"]])
	if not tour.s.is_empty(): tour._sync.rpc_id(id, tour.s)
	_ask_wall.rpc_id(id)
	share_wall(id)
	for k in _wall: _wall_in.rpc_id(id, _wall[k][0], _wall[k][1], _wall[k][2])
	_system.rpc(players[id]["name"] + " entró a la sala.")

@rpc("authority", "call_remote", "reliable")
func _refuse(why: String) -> void: _drop(clean_text(why, 100))

@rpc("authority", "call_remote", "reliable")
func _welcome(current: Dictionary) -> void:
	ready_in_room = true
	race = current
	changed.emit()

@rpc("authority", "call_local", "reliable")
func _roster(list: Dictionary) -> void:
	if not is_host():
		players = {}
		for id in list: if id is int: players[id] = clean_profile(list[id])
	if main.career and bots == null: for id in players: if id != multiplayer.get_unique_id() and not Bots.is_bot(id): Season.met(main.career, players[id])
	changed.emit()

@rpc("authority", "call_local", "reliable")
func _system(t: String) -> void:
	chat_log.append(clean_text(t, 200))
	if chat_log.size() > 40: chat_log.pop_front()
	changed.emit()

func set_where(w: String, profile: Dictionary) -> void:
	if not active(): return
	_profile = profile
	profile["where"] = w
	if is_host(): _apply_where(1, profile)
	elif ready_in_room: _where.rpc_id(1, profile)

@rpc("any_peer", "call_remote", "reliable")
func _where(p: Variant) -> void:
	if is_host(): _apply_where(multiplayer.get_remote_sender_id(), p)

func _apply_where(id: int, p: Variant) -> void:
	if not players.has(id): return
	var q := clean_profile(p)
	var old: String = players[id]["name"]
	# Adentro de la sala nadie cambia de nombre; sólo lo elige quien no tenía.
	q["name"] = _free_name(id, q["name"]) if _unnamed(old) and not _unnamed(q["name"]) else old
	players[id] = q
	if bots and id == 1 and race.is_empty(): bots.fill(players[1])
	_roster.rpc(players)

func say(t: String) -> void:
	if is_host(): _relay_chat(1, t)
	elif active(): _chat.rpc_id(1, t)

@rpc("any_peer", "call_remote", "reliable")
func _chat(t: Variant) -> void:
	if is_host(): _relay_chat(multiplayer.get_remote_sender_id(), t)

func _relay_chat(id: int, t: Variant) -> void:
	var c := clean_text(t, CHAT_LEN)
	if c == "" or not players.has(id): return
	_system.rpc("%s: %s" % [players[id]["name"], c])
	if bots and id == 1: bots.heard(c)

## --- Muro ---
## Cada uno manda sus últimas publicaciones al entrar; el servidor las reparte.

func share_wall(to := 0) -> void:
	if not active() or bots: return
	for p in Wall.mine().slice(0, Wall.SHARE): share_post(p, to)
	for p in Wall.posts: # lo que dejé en publicaciones ajenas
		if p.get("mine", false) or p.get("compu", false): continue
		var me_name: String = main.career.profile_name() if main.career else ""
		if me_name in p["likes"]: react(p["id"], "like", "", 0, to)
		for c in p["comments"]: if c["who"] == me_name: react(p["id"], "comment", c["text"], c["date"], to)

func share_post(p: Dictionary, to := 0) -> void:
	if not active() or bots or not ready_in_room: return
	var d := p.duplicate(true)
	d.erase("mine")
	d["comments"] = d["comments"].filter(func(c): return not c.get("compu", false))
	var jpg := FileAccess.get_file_as_bytes(Wall.photo_file(p["id"]))
	if not Wall.photo_ok(jpg): return
	if is_host():
		if to != 0: _wall_in.rpc_id(to, d, jpg, players[1])
		else: _wall_in.rpc(d, jpg, players[1])
	else: _wall_up.rpc_id(1, d, jpg)

func react(id: String, what: String, text := "", date := 0, to := 0) -> void:
	if not active() or bots or not ready_in_room: return
	if is_host():
		if to != 0: _react_in.rpc_id(to, id, what, players[1]["name"], text, date)
		else: _react_in.rpc(id, what, players[1]["name"], text, date)
	else: _react_up.rpc_id(1, id, what, text, date)

func _quota(id: int, n: int) -> bool:
	_wall_quota[id] = _wall_quota.get(id, 0) + n
	return _wall_quota[id] <= 40 * Wall.PHOTO_MAX

@rpc("authority", "call_remote", "reliable", 2)
func _ask_wall() -> void: share_wall()

@rpc("any_peer", "call_remote", "reliable", 2)
func _wall_up(d: Variant, jpg: Variant) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_host() or not players.has(id) or not jpg is PackedByteArray or not _quota(id, jpg.size() + 2000): return
	var p := Wall.clean(d)
	if p.is_empty() or p.has("compu") or p["id"].begins_with("compu-") or not Wall.photo_ok(jpg): return
	if _wall.has(p["id"]) and _wall[p["id"]][2]["name"] != players[id]["name"]: return
	_wall[p["id"]] = [p, jpg, {"name": players[id]["name"], "country": players[id]["country"]}]
	if _wall.size() > 60: _wall.erase(_wall.keys()[0])
	for k in players: if k != 1 and k != id: _wall_in.rpc_id(k, p, jpg, _wall[p["id"]][2])
	_wall_in(p, jpg, _wall[p["id"]][2])

@rpc("authority", "call_remote", "reliable", 2)
func _wall_in(d: Variant, jpg: Variant, author: Variant) -> void:
	if not author is Dictionary: return
	var new_one := Wall.find(str(d.get("id", ""))).is_empty() if d is Dictionary else false
	if not Wall.receive(d, jpg, clean_profile(author)): return
	if new_one: notice.emit("%s subió un auto al Muro." % clean_profile(author)["name"])
	wall_changed.emit()

@rpc("any_peer", "call_remote", "reliable", 2)
func _react_up(id: Variant, what: Variant, text: Variant, date: Variant) -> void:
	var from := multiplayer.get_remote_sender_id()
	if not is_host() or not players.has(from) or not Wall.id_ok(id) or not _quota(from, 2000): return
	var who: String = players[from]["name"]
	for k in players: if k != 1 and k != from: _react_in.rpc_id(k, id, str(what).left(8), who, clean_text(text, Wall.COMMENT), int(clean_num(date, 0, 4e9)))
	_react_in(id, what, who, text, date)

@rpc("authority", "call_remote", "reliable", 2)
func _react_in(id: Variant, what: Variant, who: Variant, text: Variant, date: Variant) -> void:
	if not Wall.id_ok(id) or id.begins_with("compu-"): return
	var nm := clean_text(who, NAME_LEN)
	if nm == "": return
	var ok := false
	match what:
		"like": ok = Wall.like(id, nm)
		"unlike": ok = Wall.like(id, nm, false)
		"comment": ok = not Wall.comment(id, nm, clean_text(text, Wall.COMMENT), mini(int(clean_num(date, 0, 4e9)), Wall.now())).is_empty()
	if not ok: return
	if what != "unlike" and Wall.find(id).get("mine", false): notice.emit("%s %s." % [nm, "comentó tu auto en el Muro" if what == "comment" else "le dio me gusta a tu auto"])
	wall_changed.emit()

## --- Desafíos ---

func challenge(to: int, stake: int) -> void:
	if is_host(): _handle_challenge(1, to, stake)
	else: _challenge.rpc_id(1, to, stake)

@rpc("any_peer", "call_remote", "reliable")
func _challenge(to: Variant, stake: Variant) -> void:
	if is_host() and to is int and stake is int: _handle_challenge(multiplayer.get_remote_sender_id(), to, stake)

func _handle_challenge(from: int, to: int, stake: int) -> void:
	if from == to or not players.has(from) or not players.has(to) or not race.is_empty() or not stake in [0, 200, 1000]: return
	if tour.on():
		_tell(from, "Hay un torneo en curso. Esperá a que termine.")
		return
	if players[from]["money"] < stake or players[to]["money"] < stake:
		_tell(from, "Alguno de los dos no llega a cubrir la apuesta.")
		return
	if not players[from]["ok"] or not players[to]["ok"]:
		_tell(from, "Los dos motores tienen que arrancar.")
		return
	_offers["%d>%d" % [from, to]] = stake
	if bots and Bots.is_bot(to): bots.asked(to, from, stake)
	elif to == 1: _offer(from, stake)
	else: _offer.rpc_id(to, from, stake)

func _tell(id: int, t: String) -> void:
	if Bots.is_bot(id): return
	if id == 1: notice.emit(t)
	else: _note.rpc_id(id, t)

@rpc("authority", "call_remote", "reliable")
func _note(t: String) -> void: notice.emit(clean_text(t, 200))

@rpc("authority", "call_remote", "reliable")
func _offer(from: int, stake: int) -> void:
	_close_prompt()
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_prompt = Control.new()
	_prompt.theme = UI.theme()
	_prompt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_prompt)
	var v := UI.panel(_prompt, Control.PRESET_CENTER_TOP, Rect2(-230, 130, 460, 10))
	v.add_child(UI.label("%s te desafía%s" % [name_of(from), " por " + UI.money(stake) if stake > 0 else ""], 28, UI.INK, "Bold", true))
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(UI.button("Aceptar", func(): answer(from, true), true))
	h.add_child(UI.button("Rechazar", func(): answer(from, false)))

func _close_prompt() -> void:
	if _prompt and is_instance_valid(_prompt): _prompt.get_parent().queue_free()
	_prompt = null

func answer(from: int, yes: bool) -> void:
	_close_prompt()
	if is_host(): _handle_answer(1, from, yes)
	else: _answer.rpc_id(1, from, yes)

@rpc("any_peer", "call_remote", "reliable")
func _answer(from: Variant, yes: Variant) -> void:
	if is_host() and from is int and yes is bool: _handle_answer(multiplayer.get_remote_sender_id(), from, yes)

func _handle_answer(who: int, from: int, yes: bool) -> void:
	var key := "%d>%d" % [from, who]
	if not _offers.has(key): return
	var stake: int = _offers[key]
	_offers.erase(key)
	if not players.has(from) or not players.has(who): return
	if not yes:
		_tell(from, players[who]["name"] + " no aceptó.")
		return
	if not race.is_empty() or tour.on() or not players[from]["ok"] or not players[who]["ok"] or players[from]["where"] == "carrera" or players[who]["where"] == "carrera":
		_tell(from, "Ahora no se puede correr.")
		_tell(who, "Ahora no se puede correr.")
		return
	start_race([from, who], stake)

## tour: {seats, n, total} cuando es una carrera de torneo.
func start_race(ids: Array, stake: int, in_tour := {}) -> void:
	_offers.clear()
	_race_n += 1
	_armed = {}
	_reports = {}
	_race_t = local()
	var info := {"id": _race_n, "ids": ids, "stake": stake}
	if not in_tour.is_empty(): info["tour"] = in_tour
	_open_race.rpc(info)

## Corta la carrera sin resultado.
func cancel_race(why: String) -> void:
	if not race.is_empty(): _verdict.rpc({"id": race["id"], "winner": 0, "why": why, "reports": {}})

func _other(id: int) -> int: return race["ids"][1] if id == race["ids"][0] else race["ids"][0]

func _clear_drivers() -> void:
	for d in drivers.values(): d.queue_free()
	drivers = {}

## --- Carrera ---

@rpc("authority", "call_local", "reliable")
func _open_race(info: Dictionary) -> void:
	race = info
	ghosts = {}
	_close_prompt()
	if bots: bots.opened(info)
	if is_host():
		_clear_drivers()
		for id in info["ids"]: if Bots.is_bot(id) and players.has(id):
			players[id]["where"] = "carrera"
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			drivers[id] = BotRacer.new()
			drivers[id].setup(self, id, bot_specs[id], rng)
			add_child(drivers[id])
	# Van a la pista los que corren y todo el torneo; los que están en la pestaña
	# de la sala, o venían mirando el torneo, miran
	var mine: bool = me() in info["ids"] or info.has("tour") and me() in info["tour"]["seats"]
	if info.has("tour") and main.screen is RaceScreen and main.screen.watching: mine = true
	if mine and main.career: main.career.save()
	if mine or (main.screen is Garage and main.screen.tab == "En línea"): main.show_net_race(info)
	changed.emit()

func arm() -> void:
	if is_host(): _handle_arm(1)
	else: _arm.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func _arm() -> void:
	if is_host(): _handle_arm(multiplayer.get_remote_sender_id())

func _handle_arm(id: int) -> void:
	if race.is_empty() or not id in race["ids"]: return
	_armed[id] = true
	if _armed.size() == race["ids"].size(): _light()

func _light() -> void:
	if race.has("t0"): return
	# Con segundo y medio de margen, el aviso llega antes a todos
	race["t0"] = now() + 1.5 + randf_range(0.8, 1.8)
	_race_t = local()
	_tree.rpc(race["t0"])

@rpc("authority", "call_local", "reliable")
func _tree(t0: float) -> void:
	for d in drivers.values(): d.lights(t0)
	tree_go.emit(t0)

func send_state(p: PackedFloat32Array) -> void:
	if active(): _state.rpc(p)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _state(p: Variant) -> void:
	var id := multiplayer.get_remote_sender_id()
	if ghosts.has(id) and p is PackedFloat32Array and Ghost.valid(p): ghosts[id].push(p)

func bot_state(id: int, p: PackedFloat32Array) -> void:
	if ghosts.has(id): ghosts[id].push(p)
	if bots == null: _bot_state.rpc(id, p)

@rpc("authority", "call_remote", "unreliable", 1)
func _bot_state(id: Variant, p: Variant) -> void:
	if id is int and ghosts.has(id) and p is PackedFloat32Array and Ghost.valid(p): ghosts[id].push(p)

func send_roam(p: PackedFloat32Array) -> void:
	if active() and ready_in_room: _roam.rpc(p)

@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _roam(p: Variant) -> void:
	if p is PackedFloat32Array and Roam.valid(p): roam_state.emit(multiplayer.get_remote_sender_id(), p)

func send_report(r: Dictionary) -> void:
	if is_host(): _handle_report(1, r)
	else: _report.rpc_id(1, r)

@rpc("any_peer", "call_remote", "reliable")
func _report(r: Variant) -> void:
	if is_host(): _handle_report(multiplayer.get_remote_sender_id(), r)

func _handle_report(id: int, r: Variant) -> void:
	if race.is_empty() or not race.has("t0") or not id in race["ids"] or _reports.has(id): return
	var c := clean_report(r)
	# Nadie pudo terminar en menos tiempo del que pasó de verdad
	if not c.is_empty() and c["done"] and c["reaction"] + c["times"][-1] + 1.5 > now() - race["t0"] + 1.0: c = {}
	_reports[id] = c if not c.is_empty() else _blank()
	if _reports.size() == race["ids"].size(): _decide()

static func _blank() -> Dictionary: return {"reaction": 0.0, "times": [], "speed": 0.0, "foul": false, "out": true, "started": false, "done": false}

func forfeit() -> void:
	if is_host(): _handle_forfeit(1)
	elif active(): _forfeit.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func _forfeit() -> void:
	if is_host(): _handle_forfeit(multiplayer.get_remote_sender_id())

func _handle_forfeit(id: int) -> void:
	if race.is_empty() or not id in race["ids"]: return
	if race.has("tour"): # los demás siguen: el que abandona queda último
		if not _reports.has(id): _reports[id] = _blank()
		if _reports.size() == race["ids"].size(): _decide()
		else: _handle_arm(id)
		return
	# Antes del semáforo se puede desistir sin pagar
	if race.has("t0"): _decide(_other(id), "Abandono")
	else: _decide(0, "Se suspendió la picada")

func _decide(forced := -1, why := "") -> void:
	var ids: Array = race["ids"]
	if race.has("tour"):
		var all := {}
		for id in ids: all[id] = _reports.get(id, _blank())
		var order: Array = DragRace.rank(ids.map(func(id): return all[id])).map(func(i): return ids[i])
		var pts := tour.score(order, all)
		_verdict.rpc({"id": race["id"], "winner": order[0] if DragRace.clean(all[order[0]]) else 0, "why": "", "reports": all, "order": order, "pts": pts})
		return
	var ra: Dictionary = _reports.get(ids[0], {})
	var rb: Dictionary = _reports.get(ids[1], {})
	var win := forced
	if forced < 0:
		var w := DragRace.decide(ra if not ra.is_empty() else _blank(), rb if not rb.is_empty() else _blank())
		win = 0 if w < 0 else ids[w]
	if win != 0: _system.rpc("%s le ganó a %s." % [name_of(win), name_of(_other(win))])
	_verdict.rpc({"id": race["id"], "winner": win, "why": why, "reports": {ids[0]: ra, ids[1]: rb}})

@rpc("authority", "call_local", "reliable")
func _verdict(v: Dictionary) -> void:
	if race.is_empty(): return
	var mine: bool = me() in race["ids"]
	var stake: int = race["stake"]
	race = {}
	for id in drivers: if players.has(id): players[id]["where"] = "mapa"
	_clear_drivers()
	if bots: bots.finished(v, stake)
	# Si el que tenía que pagar o cobrar ya salió de la pista, se liquida igual
	if mine and not (main.screen is RaceScreen and not main.screen.online.is_empty()) and v["winner"] != 0:
		main.career.money = maxi(0, main.career.money + (stake if v["winner"] == me() else -stake))
		main.career.save()
	race_over.emit(v)
	changed.emit()

## --- Reloj común ---

func _process(dt: float) -> void:
	if not active(): return
	if not is_host():
		if not ready_in_room:
			if _connect_t > 0.0 and local() - _connect_t > 12.0: _drop("No hubo respuesta. Revisá el código y que el puerto UDP %d esté abierto en la PC que creó la sala." % PORT)
			return
		_ping_t -= dt
		if _ping_t <= 0.0:
			_ping_t = 0.25 if _best_rtt > 1.0 else 1.0
			_best_rtt += 0.0005 # deja lugar a corregir la deriva
			_ping.rpc_id(1, local())
	elif not race.is_empty():
		if race.has("tour") and not race.has("t0"): # nadie frena a los demás
			if local() - _race_t > Tour.GRID: _light()
			return
		var limit := 75.0 if race.has("t0") else 180.0
		if local() - _race_t > limit: _decide(-1 if race.has("t0") else 0, "" if race.has("t0") else "Se suspendió la picada por demora")

@rpc("any_peer", "call_remote", "unreliable", 3)
func _ping(t: Variant) -> void:
	if is_host() and t is float: _pong.rpc_id(multiplayer.get_remote_sender_id(), t, local())

@rpc("authority", "call_remote", "unreliable", 3)
func _pong(t: float, server: float) -> void:
	var rtt := local() - t
	if rtt < _best_rtt:
		_best_rtt = rtt
		_off = server + rtt / 2.0 - local()
