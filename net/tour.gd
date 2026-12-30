class_name Tour
extends Node
## Torneo de la sala: 8 o 10 carreras con 4, 5 o 6 autos a la vez y puntos por
## puesto. El servidor lleva la cuenta y reparte "s" entero cada vez que cambia.
## Los lugares que falten los ocupan pilotos de la computadora.

const PTS := [5, 3, 1] # del cuarto en adelante no suman
const SEATS := [4, 5, 6]
const TOTALS := [8, 10]
const BREAK := 45.0    # descanso máximo entre carreras
const GRID := 40.0     # espera máxima en la línea de largada

var net: Net
## {seats, total, by, n: corridas, on, done, ids, names, pts, wins, best, ready, next: hora de la próxima}
var s := {}

func on() -> bool: return s.get("on", false)
func signing() -> bool: return not s.is_empty() and not s["on"] and not s["done"]
func has(id: int) -> bool: return not s.is_empty() and id in s["ids"]
func humans() -> Array: return s["ids"].filter(func(i): return not Bots.is_bot(i)) if not s.is_empty() else []
func name_of(id: int) -> String: return s["names"].get(id, "Piloto") if not s.is_empty() else net.name_of(id)
## Segundos que faltan para la próxima carrera.
func left() -> float: return maxf(0.0, s["next"] - net.now()) if on() else 0.0

## Posiciones: puntos; si empatan, carreras ganadas y después mejor tiempo.
func table() -> Array: return Tour.sorted(s) if not s.is_empty() else []

static func sorted(t: Dictionary) -> Array:
	var out: Array = t["ids"].duplicate()
	out.sort_custom(func(a, b):
		for k in ["pts", "wins"]: if t[k][a] != t[k][b]: return t[k][a] > t[k][b]
		return t["best"][a] < t["best"][b])
	return out

## Puntos de una carrera. Sin llegar a la meta, o con falta, no se suma.
static func points(place: int, r: Dictionary) -> int:
	return PTS[place] if place < PTS.size() and DragRace.clean(r) else 0

## --- Pedidos de los jugadores ---

## what: nuevo [lugares, carreras], anotarse, largar, listo o salir.
func ask(what: String, arg := []) -> void:
	if net.is_host(): _handle(1, what, arg)
	elif net.active(): _ask.rpc_id(1, what, arg)

@rpc("any_peer", "call_remote", "reliable")
func _ask(what: Variant, arg: Variant) -> void:
	if net.is_host() and what is String and arg is Array: _handle(multiplayer.get_remote_sender_id(), what, arg)

func _handle(id: int, what: String, arg: Array) -> void:
	if not net.players.has(id): return
	match what:
		"nuevo":
			if on() or signing(): return
			if arg.size() != 2 or not arg[0] is int or not arg[1] is int or not arg[0] in SEATS or not arg[1] in TOTALS: return
			if not _can_run(id): return
			s = {"seats": arg[0], "total": arg[1], "by": id, "n": 0, "on": false, "done": false, "ids": [id], "names": {}, "pts": {}, "wins": {}, "best": {}, "ready": [], "next": 0.0}
			if not net.bots: net._system.rpc("%s armó un torneo de %d carreras para %d pilotos." % [net.name_of(id), arg[1], arg[0]])
			if net.bots: _launch()
			else: _push()
		"anotarse":
			if not signing() or has(id) or not _can_run(id): return
			s["ids"].append(id)
			if s["ids"].size() == s["seats"]: _launch()
			else: _push()
		"largar": if signing() and id == s["by"]: _launch()
		"listo":
			if not on() or not has(id) or not net.race.is_empty() or id in s["ready"]: return
			s["ready"].append(id)
			_check_ready()
			_push()
		"salir": leave(id)

func _can_run(id: int) -> bool:
	if not net.players[id]["ok"]: net._tell(id, "Para correr el torneo, el motor de tu auto tiene que arrancar.")
	return net.players[id]["ok"]

func _check_ready() -> void:
	if on() and humans().all(func(i): return i in s["ready"]): s["next"] = minf(s["next"], net.now() + 1.0)

## --- Sólo servidor ---

func _launch() -> void:
	while s["ids"].size() < s["seats"]: s["ids"].append(_new_bot())
	for id in s["ids"]: _enroll(id)
	s["on"] = true
	s["next"] = net.now() + 3.0
	net._offers.clear()
	_push()

func _enroll(id: int) -> void:
	s["names"][id] = net.name_of(id)
	s["pts"][id] = 0
	s["wins"][id] = 0
	s["best"][id] = 99.0

## Suma un piloto de la computadora, con potencia parecida a la del resto.
func _new_bot() -> int:
	var id := Bots.FIRST
	while id in s["ids"] or not net.race.is_empty() and id in net.race["ids"]: id += 1
	if not net.players.has(id):
		var h := humans().filter(func(i): return net.players.has(i))
		var ratio := 0.0
		var mu := 0.0
		for i in h:
			var q := Bots.level(net.players[i])
			ratio += q[0] / h.size()
			mu += q[1] / h.size()
		Bots.add(net, id, ratio, mu)
		net._roster.rpc(net.players)
	return id

## El que se va deja su lugar a un piloto de la computadora, que arranca de cero.
func leave(id: int) -> void:
	if not has(id) or s["done"]: return
	if not on():
		s["ids"].erase(id)
		if s["ids"].is_empty(): s = {}
		elif s["by"] == id: s["by"] = s["ids"][0]
		_push()
		return
	if not net.race.is_empty(): net._handle_forfeit(id)
	if not on(): return # era la última carrera
	var at: int = s["ids"].find(id)
	if humans().size() == 1:
		s = {}
		net.cancel_race("Torneo suspendido")
		net._system.rpc("Se terminó el torneo: no quedaron pilotos.")
	else:
		net._system.rpc("%s dejó el torneo. Sigue un piloto de la computadora en su lugar." % name_of(id))
		s["ids"][at] = _new_bot()
		_enroll(s["ids"][at])
		s["ready"].erase(id)
		_check_ready()
	_push()

func _process(_dt: float) -> void:
	if not net.is_host() or not net.race.is_empty(): return
	if not on():
		# Los pilotos prestados se van de la sala cuando termina el torneo
		var extra := net.players.keys().filter(func(i): return Bots.is_bot(i) and (net.bots == null or i >= Bots.FIRST + Bots.CAST.size()))
		if not extra.is_empty():
			for i in extra: net.players.erase(i)
			net._roster.rpc(net.players)
		return
	if net.now() < s["next"]: return
	# El que rompió el motor mira esta carrera y puede volver si lo arregla
	var run: Array = s["ids"].filter(func(i): return net.players.has(i) and net.players[i]["ok"])
	if run.is_empty():
		s = {}
		net._system.rpc("Se suspendió el torneo: ningún auto arranca.")
		_push()
		return
	for i in s["ids"]: if not i in run: net._tell(i, "Tu motor no arranca: esta carrera la mirás. Arreglalo en el taller para volver.")
	s["ready"] = []
	_push()
	net.start_race(run, 0, {"seats": s["ids"].duplicate(), "n": s["n"] + 1, "total": s["total"]})

## Anota el resultado. order: pilotos en orden de llegada. Devuelve los puntos.
func score(order: Array, reports: Dictionary) -> Dictionary:
	var out := {}
	for k in order.size():
		var id: int = order[k]
		var r: Dictionary = reports[id]
		out[id] = Tour.points(k, r)
		if s.is_empty() or not s["pts"].has(id): continue
		s["pts"][id] += out[id]
		if k == 0 and out[id] > 0: s["wins"][id] += 1
		if DragRace.clean(r): s["best"][id] = minf(s["best"][id], r["times"][-1])
	if s.is_empty(): return out
	s["n"] += 1
	s["ready"] = []
	s["next"] = net.now() + BREAK
	if out.get(order[0], 0) > 0: net._system.rpc("Carrera %d de %d: ganó %s." % [s["n"], s["total"], name_of(order[0])])
	if s["n"] >= s["total"]:
		s["on"] = false
		s["done"] = true
		var top: int = table()[0]
		net._system.rpc("%s ganó el torneo con %d puntos." % [name_of(top), s["pts"][top]])
	_push()
	return out

func _push() -> void: _sync.rpc(s)

@rpc("authority", "call_local", "reliable")
func _sync(v: Dictionary) -> void:
	s = v
	net.changed.emit()

func clear() -> void: s = {}
