extends SceneTree
## Calcula data/copas.json: para cada copa, doce rivales cada vez más rápidos.
## sh tools/copas.sh
## La primera fecha está al alcance de un auto de serie en buen estado; la última
## pide un motor de competición y buenas cubiertas.

const NAMES := ["Pancho", "Mabel", "Tito", "Chiqui", "Raúl", "Norma", "Pepe", "Susi", "Omar", "Delia", "Hugo", "Yoli", "Memo", "Tere", "Cholo", "Nelly"]
const NICKS := ["Embrague", "Tornillo", "Relámpago", "la Zurda", "Aceite", "Cuatro Cambios", "Martillo", "Pistón", "del Sur", "Ventolina", "Humareda", "Semáforo", "Acelerador", "Biela", "la Recta", "Manija"]

func _init() -> void:
	var a := OS.get_cmdline_user_args() # paso, carpeta de trabajo, cuál
	match a[0]:
		"auto": _save(a[1] + "/auto_%s.json" % a[2], _range(a[2]))
		"copa": _cup(a[1], a[2])
		"juntar":
			var out := {}
			for c in Cups.LIST: out[c["id"]] = JSON.parse_string(FileAccess.get_file_as_string(a[1] + "/copa_%s.json" % c["id"]))
			_save("res://data/copas.json", out)
	quit()

## Potencia mínima con la que ese auto hace ese tiempo, o 0.
func _power(m: String, rpm: float, tire: float, skill: float, goal: float) -> float:
	var hp: float = Catalog.car(m)["mass"] * 2.2 * pow(5.825 / goal, 3.0) * 0.7 # cerca de lo que pide el peso
	var top := hp * 4.0
	while hp < top:
		if _et(Career.rival_spec({"car": m, "hp": hp, "rpm": rpm, "tire": tire, "skill": skill}), rpm * 1.04, skill, goal) <= goal:
			var lo := hp / 1.15
			for i in 4:
				var mid := (lo + hp) / 2.0
				if _et(Career.rival_spec({"car": m, "hp": mid, "rpm": rpm, "tire": tire, "skill": skill}), rpm * 1.04, skill, goal) > goal: lo = mid
				else: hp = mid
			return hp
		hp *= 1.15
	return 0.0

func _save(path: String, d: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, " "))
	f.close()

func _cup(dir: String, id: String) -> void:
	var c := Cups.cup(id)
	var best := {}
	var ms := Catalog.cars().keys().filter(func(m): return Cups.fits(c, m))
	for m in ms: best[m] = JSON.parse_string(FileAccess.get_file_as_string(dir + "/auto_%s.json" % m))
	ms.sort_custom(func(x, y): return best[x][0] > best[y][0])
	var easy: float = best[ms[ms.size() / 2]][0] + 0.35 # el del medio de la copa, de serie
	var fast := ms.map(func(x): return best[x][1])
	fast.sort()
	var hard: float = fast[ms.size() / 3] + 0.3 # la ganan bien preparados un tercio de los autos o más
	print("%-14s %d autos, de %.2f a %.2f s" % [id, ms.size(), easy, hard])
	var out := []
	var k := Cups.LIST.find(c) * Cups.RACES
	for n in Cups.RACES:
		var part := n / 11.0
		var goal := lerpf(easy, hard, pow(part, 0.9))
		var m: String = ms[clampi(int(part * (ms.size() - 1) + (n % 3 - 1)), 0, ms.size() - 1)]
		var skill := lerpf(0.55, 0.93, part)
		var tire := lerpf(1.05, 1.6, part)
		var rpm: float = Catalog.engine(Catalog.car(m)["engine"])["redline_ref"] * lerpf(1.0, 1.2, part)
		var hp := 0.0
		for i in 7: # si no le alcanza el agarre, mejores cubiertas y mejor piloto
			hp = _power(m, rpm, tire, skill, goal)
			if hp > 0.0: break
			tire += 0.08
			skill = minf(skill + 0.06, 0.96)
		if hp <= 0.0: printerr("%s %d no llega a %.2f" % [id, n, goal])
		out.append({"name": "%s %s" % [NAMES[k * 7 % 16], NICKS[(k * 5 + k / 16 * 3) % 16]], "car": m, "hp": roundf(hp), "rpm": roundf(rpm), "tire": snappedf(tire, 0.01), "skill": snappedf(skill, 0.01), "et": snappedf(goal, 0.01)})
		k += 1
	_save(dir + "/copa_%s.json" % id, out)

## [tiempo de serie, tiempo preparado]
func _range(m: String) -> Array:
	var T := load("res://tests/run_tests.gd")
	var out := []
	for race in [false, true]:
		var c := Career.new()
		c.money = 9999999
		c.car_id = m
		c.add_car(m, true)
		if race: c.inventory = c.inventory.filter(func(i): return not T.RACE.has(i["type"]))
		for j in ["bore", "crank", "head"]: c.machine(j)
		var n := 0
		while c.build().next_step()["kind"] != "done" and n < 900 and c.do_step(T.RACE if race else T.STOCK) == "": n += 1
		if race: for q in ["rl", "rr"]: c.state().parts["wheel_" + q]["id"] = "ti_slick"
		out.append(_et(c.vehicle_spec(), c.shift_rpm(), 0.9))
	return out

func _et(spec: Dictionary, shift: float, skill: float, stop := 45.0) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var car := VehicleSim.new(spec)
	car.tire_temp = 0.6
	var ai := DriverAI.new(car, skill, shift, rng)
	var race := DragRace.new([car])
	race.start_tree(rng)
	while race.phase != DragRace.FINISHED and race.since_green() < stop + 1.0:
		ai.update(1.0 / 120, race.since_green())
		car.advance(1.0 / 120)
		race.update(1.0 / 120)
	return race.lanes[0]["times"][-1] if race.lanes[0]["done"] else 60.0
