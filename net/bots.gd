class_name Bots
extends Node
## Pilotos de la computadora: los tres de la sala de práctica, que charlan y
## desafían, y los que completan un torneo. BotRacer los maneja en la pista.

const CAST := [
	{"name": "Rulo", "country": "ar", "car": "nandu", "rpm": 4900, "power": 0.85, "tire": 0.95, "skill": 0.45, "color": "#3f6f86", "rims": "ri_plato"},
	{"name": "Vale", "country": "uy", "car": "cardenal", "rpm": 6300, "power": 1.0, "tire": 1.0, "skill": 0.62, "color": "#a3271f", "rims": "ri_multi"},
	{"name": "Tano", "country": "it", "car": "aguilucho", "rpm": 5600, "power": 1.2, "tire": 1.08, "skill": 0.78, "color": "#2e3338", "rims": "ri_estrella"}]
## Sólo aparecen en los torneos
const EXTRA := [
	{"name": "Gringa", "country": "br", "car": "tero", "rpm": 5800, "power": 0.94, "tire": 0.98, "skill": 0.55, "color": "#c9a23a", "rims": "ri_rayos"},
	{"name": "Flaco", "country": "cl", "car": "carancho", "rpm": 5400, "power": 1.1, "tire": 1.04, "skill": 0.7, "color": "#4c6b45", "rims": "ri_doble"}]
const FIRST := 101

var net: Net
var racer := 0        # el que corre una picada contra el jugador
var cars := {}      # id -> vehículo del tránsito que maneja en el mapa
var _rng := RandomNumberGenerator.new()
var _todo: Array = []  # [cuándo, qué hacer]
var _next := 25.0      # segundos hasta el próximo desafío propio
var _roam := 0.0
var _waiting := 0      # piloto que espera respuesta del jugador

static func is_bot(id: int) -> bool: return id >= FIRST and id < FIRST + CAST.size() + EXTRA.size()

## Potencia parecida a la del jugador, según el peso de cada auto.
func fill(me: Dictionary) -> void:
	_rng.randomize()
	var q := level(me)
	for i in CAST.size(): add(net, FIRST + i, q[0], q[1])

## Potencia por kilo y agarre de un jugador.
static func level(p: Dictionary) -> Array:
	var hp: float = clampf(p["hp"], 60.0, 900.0) if p["ok"] else 110.0
	return [hp / Catalog.car(p["model"])["mass"], Catalog.part(p["tires"]).get("mu", 1.0)]

## Mete un piloto en la sala.
static func add(net: Net, id: int, ratio: float, mu: float) -> void:
	var b: Dictionary = (CAST + EXTRA)[id - FIRST]
	var r := {"car": b["car"], "rpm": b["rpm"], "tire": mu * b["tire"], "skill": b["skill"], "hp": ratio * Catalog.car(b["car"])["mass"] * b["power"]}
	net.bot_specs[id] = r
	var money: int = net.players[id]["money"] if net.players.has(id) else 1000
	net.players[id] = Net.clean_profile({"name": b["name"], "country": b["country"], "model": b["car"], "color": b["color"], "tires": "ti_semi" if r["tire"] > 1.1 else "ti_street", "rims": b["rims"], "body": 1.0, "hp": r["hp"], "money": money, "ok": true, "where": "mapa", "ride": b["car"]})

func later(secs: float, what: Callable) -> void: _todo.append([secs, what])

func talk(id: int, t: String) -> void: later(_rng.randf_range(1.0, 2.6), func(): net._relay_chat(id, t))

func pick(a: Array) -> Variant: return a[_rng.randi() % a.size()]

func heard(t: String) -> void:
	var s := t.to_lower()
	var id := FIRST + _rng.randi() % CAST.size()
	if s.contains("hola") or s.contains("buenas"): talk(id, pick(["Buenas. ¿Sale una picada?", "Hola. Desafiame desde la lista.", "Hola, ando dando vueltas por el centro."]))
	elif s.contains("?"): talk(id, pick(["Ni idea, yo sólo acelero.", "Mirá la Ayuda con F1, ahí está todo.", "Después lo vemos en la pista."]))
	else: talk(id, pick(["Dale.", "Jaja, bueno.", "Hablá menos y calentá las cubiertas."]))

## El jugador lo desafió.
func asked(id: int, from: int, stake: int) -> void:
	later(_rng.randf_range(0.9, 2.0), func():
		var yes: bool = stake <= 200
		if not yes: net._relay_chat(id, "Es mucha plata para mí. Vamos por menos.")
		net._handle_answer(id, from, yes))

func opened(info: Dictionary) -> void:
	_waiting = 0
	var foes: Array = info["ids"].filter(func(i): return is_bot(i))
	racer = foes[0] if foes.size() == 1 and not info.has("tour") else 0

func finished(v: Dictionary, stake: int) -> void:
	_next = _rng.randf_range(60.0, 100.0)
	if racer == 0: return
	var won: bool = v["winner"] == racer
	if v["winner"] != 0:
		net.players[racer]["money"] = maxi(0, net.players[racer]["money"] + (stake if won else -stake))
		talk(racer, pick(["Buena carrera. ¿Revancha?", "Ganó el auto, yo sólo acompañé.", "Te esperé en la meta."]) if won else pick(["Bien corrido.", "Me ganaste en la largada.", "Mañana le cambio las bujías y vuelvo."]))
	racer = 0

func _process(dt: float) -> void:
	for q in _todo.duplicate():
		q[0] -= dt
		if q[0] <= 0.0:
			_todo.erase(q)
			q[1].call()
			if not is_inside_tree(): return
	_drive(dt)
	_challenge(dt)

## Cada tanto alguno desafía, sólo si el jugador está mirando la sala o en la calle.
func _challenge(dt: float) -> void:
	var s: Node = net.main.screen
	var free: bool = net.race.is_empty() and not net.tour.on() and net._prompt == null and net.players[1]["ok"] and (s is WorldScreen and not s.busy() or s is Garage and s.tab == "En línea")
	if not free: return
	_next -= dt
	if _next > 0.0: return
	_next = _rng.randf_range(100.0, 170.0)
	var id := FIRST + _rng.randi() % CAST.size()
	var stake: int = 200 if _rng.randf() < 0.3 and net.players[1]["money"] >= 200 and net.players[id]["money"] >= 200 else 0
	_waiting = id
	net._handle_challenge(id, 1, stake)
	later(20.0, func():
		if _waiting != id: return
		_waiting = 0
		if net._offers.erase("%d>1" % id):
			net._close_prompt()
			net.notice.emit("%s se cansó de esperar." % net.name_of(id)))

## --- En el mapa ---

## Se suman al tránsito, cerca del jugador, así respetan a los demás autos.
func join_traffic(t: Traffic, at: Vector2) -> void:
	cars = {}
	for i in CAST.size():
		var id := FIRST + i
		var best := INF
		var loop: Traffic.Loop
		var k := 0
		for l: Traffic.Loop in t.loops:
			if cars.values().any(func(c): return c["loop"] == l): continue
			for n in l.pts.size():
				var d := l.pts[n].distance_squared_to(at)
				if d < best:
					best = d
					loop = l
					k = n
		var c := {"loop": loop, "phase": loop.t[k] - net.now() - 5.0 - i * 7.0, "lag": 0.0, "k": 1.0, "pos": Vector2.INF, "yaw": 0.0, "v": 0.0, "near": false, "stuck": 0.0, "gap": 99.0,
			"model": CAST[i]["car"], "color": CAST[i]["color"], "half": Vector2(0.9, 2.3), "rank": 0.0, "bot": id}
		t.cars.append(c)
		cars[id] = c

func _drive(dt: float) -> void:
	if not net.main.screen is WorldScreen: return
	_roam += dt
	if _roam < 0.05: return
	_roam = 0.0
	for id in cars:
		var c: Dictionary = cars[id]
		if c["pos"] == Vector2.INF: continue
		var ms := int(net.now() * 1000.0)
		net.roam_state.emit(id, PackedFloat32Array([ms / 65536, ms % 65536, c["pos"].x, c["pos"].y, c["yaw"], c["v"], 0.0, 1100.0 + fmod(absf(c["v"]) * 190.0, 2400.0), 0.0, 0.3]))
