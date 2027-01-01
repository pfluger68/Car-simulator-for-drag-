class_name BotRacer
extends Node
## Un piloto de la computadora en una picada. Corre en la PC que hace de servidor
## y usa los mismos caminos que un jugador: larga, manda su estado y su planilla.

var net: Net
var id := 0
var sim: VehicleSim
var race: DragRace
var ai: DriverAI
var _arm := 0.0
var _send := 0.0
var _sent := false

func setup(n: Net, who: int, r: Dictionary, rng: RandomNumberGenerator) -> void:
	net = n
	id = who
	sim = VehicleSim.new(Career.rival_spec(r))
	sim.tire_temp = 0.55
	ai = DriverAI.new(sim, r["skill"], r["rpm"] * 1.04, rng)
	_arm = rng.randf_range(1.5, 3.0)

func lights(t0: float) -> void:
	race = DragRace.new([sim])
	race.phase = DragRace.TREE
	race.tree_t = net.now() - t0

func _physics_process(dt: float) -> void:
	if _arm > 0.0:
		_arm -= dt
		if _arm <= 0.0: net._handle_arm(id)
	if race:
		race.update(dt)
		if race.lanes[0]["done"]:
			sim.throttle = 0.0
			sim.brake = 0.4
		else: ai.update(dt, race.since_green())
	else:
		sim.clutch = 1.0
		sim.brake = 1.0
		sim.throttle = 0.12
	sim.advance(dt)
	if race == null or race.since_green() < ai.reaction: sim.x = 0.0
	_send += dt
	if _send >= 0.04:
		_send = 0.0
		net.bot_state(id, Ghost.pack(sim, net.now()))
	if race and not _sent and (race.lanes[0]["done"] or race.lanes[0]["out"] or race.since_green() > 45.0):
		_sent = true
		net._handle_report(id, race.report(0))
