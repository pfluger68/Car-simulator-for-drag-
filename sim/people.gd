class_name People
## Gente: vueltas a la manzana con horario fijo, igual que el tránsito, y
## encargados parados en cada lugar.

const WALK := 38.3 # media manzana hasta el centro de la vereda
const SHIRTS := ["#a83a2c", "#e4dcc8", "#2f5f8c", "#d8a13a", "#3c4347", "#4c7a55", "#8a5a7a", "#b8b2a4", "#6b88a0", "#7a4a2c"]
const KEEPER := {"desarmadero": Vector2(-27, 27.5), "corralon": Vector2(-24, 26.5), "granja": Vector2(-24, -14.5), "casa": Vector2(-3, -5.5), "cochera": Vector2(-1, -4.8), "estancia": Vector2(4, -24.5), "clasicos": Vector2(0, -10.5), "pista": Vector2(-20, -13)}

static var _cache := {}

static func _block(town: int, bx: int, bz: int) -> Array:
	var key := Vector3i(town, bx, bz)
	if _cache.has(key): return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var t: Dictionary = WorldMap.TOWNS[town]
	var c: Vector2 = t["pos"] + (Vector2(bx, bz) + Vector2(0.5, 0.5) - Vector2(t["nx"], t["nz"]) / 2.0) * WorldMap.BLOCK
	var plaza: bool = bx == int(t["nx"]) / 2 and bz == int(t["nz"]) / 2
	var out := []
	for i in (12 if plaza else 3 + int(town == 1) * 3):
		var idle := rng.randf() < (0.6 if plaza else 0.2)
		var p := _look(rng)
		p.merge({"c": c, "s0": rng.randf() * WALK * 8.0, "v": 0.0 if idle else rng.randf_range(1.0, 1.5) * (1.0 if rng.randf() < 0.5 else -1.0), "rank": rng.randf(), "turn": rng.randf() * TAU, "side": rng.randf_range(-0.5, 0.35)})
		if idle and plaza: p["at"] = c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(5, 17)
		out.append(p)
	_cache[key] = out
	return out

static func _look(rng: RandomNumberGenerator) -> Dictionary:
	return {"shirt": Color(SHIRTS[rng.randi() % SHIRTS.size()]), "pants": rng.randf(), "skin": rng.randf(), "tall": rng.randf_range(0.93, 1.07), "hair": rng.randf()}

static func keeper(q: Dictionary) -> Dictionary:
	if not KEEPER.has(q["kind"]): return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(q["id"]) + 3
	var p := _look(rng)
	p.merge({"pos": WorldMap.to_world(q, KEEPER[q["kind"]]), "yaw": q["rot"] + rng.randf_range(-0.4, 0.4), "v": 0.0, "step": 0.0})
	return p

## [{"pos", "yaw", "v", "step", apariencia...}] alrededor de un punto.
static func near(map: WorldMap, focus: Vector2, t: float, radius: float, density: float) -> Array:
	var out := []
	for i in WorldMap.TOWNS.size():
		if map.in_town(focus, radius) != i: continue
		var town: Dictionary = WorldMap.TOWNS[i]
		var o: Vector2 = town["pos"] - Vector2(town["nx"], town["nz"]) * WorldMap.BLOCK / 2.0
		var lo := ((focus - o - Vector2(radius, radius)) / WorldMap.BLOCK).floor()
		var hi := ((focus - o + Vector2(radius, radius)) / WorldMap.BLOCK).floor()
		for bx in range(maxi(0, int(lo.x)), mini(int(town["nx"]) - 1, int(hi.x)) + 1):
			for bz in range(maxi(0, int(lo.y)), mini(int(town["nz"]) - 1, int(hi.y)) + 1):
				for p in _block(i, bx, bz):
					if p["rank"] > density: continue
					var pos: Vector2
					var yaw: float = p["turn"]
					var s: float = p["s0"] + p["v"] * fposmod(t, 86400.0)
					if p.has("at"): pos = p["at"]
					else:
						var side := WALK + float(p["side"])
						var q := fposmod(s, side * 8.0)
						var k := int(q / (side * 2.0)) % 4
						var u := fmod(q, side * 2.0) - side
						pos = p["c"] + Vector2(u, side).rotated(-k * PI / 2)
						if p["v"] != 0.0:
							var d := Vector2(signf(p["v"]), 0).rotated(-k * PI / 2)
							yaw = atan2(d.x, d.y)
					if pos.distance_to(focus) > radius: continue
					var e: Dictionary = p.duplicate()
					e.merge({"pos": pos, "yaw": yaw, "step": s}, true)
					out.append(e)
	for q in map.pois:
		if focus.distance_to(q["pos"]) > radius + 60.0: continue
		var k := keeper(q)
		if not k.is_empty() and (density > 0.35 or q["kind"] in ["corralon", "pista"]): out.append(k)
	return out
