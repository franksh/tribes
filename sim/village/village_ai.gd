## Dumb scripted player. Uses only the public command API of the game, so it plays by the same rules.
## Fixed opening, then a repeating cycle. Pacing comes from waiting for tokens.
extends RefCounted

const Data = preload("res://sim/village/village_data.gd")

const OPENING: Array[String] = ["berry_hut", "lumber_camp", "house", "outpost", "watchtower", "major", "war_camp"]
const CYCLE: Array[String] = ["lumber_camp", "house", "farm", "lumber_camp", "war_camp", "house", "outpost", "lumber_camp", "upgrade", "farm", "war_camp", "house", "watchtower", "lumber_camp"]
const THINK_PERIOD := 2.0
const SAMPLES := 14
const MIN_VILLAGERS_TO_EXPAND := 10

var game
var owner := 1
var enemy := 0
var rng := RandomNumberGenerator.new()
var step_index := 0
var war_camps_built := 0
var _timer := 3.0
var _fails := 0


func _init(g, owner_id: int, seed_value: int) -> void:
	game = g
	owner = owner_id
	enemy = 1 - owner_id
	rng.seed = seed_value


func step(dt: float) -> void:
	_timer -= dt
	if _timer > 0.0:
		return
	_timer = THINK_PERIOD
	for b in game.buildings_of(owner, "berry_hut"):
		if b.exhausted:
			game.demolish(owner, b.id)
	var goal := _goal()
	if _try(goal):
		if goal == _scheduled():
			step_index += 1
		_fails = 0
	elif not _short(goal):
		_fails += 1
		if _fails > 40:  # nothing possible for a long while (no spot, no site): skip it
			step_index += 1
			_fails = 0


## True when the only thing missing is tokens (keep waiting, do not skip the step).
func _short(goal: String) -> bool:
	if goal in ["outpost", "war_camp", "watchtower"] and game.villager_count(owner) < MIN_VILLAGERS_TO_EXPAND:
		return true  # soldiers come out of the villagers: grow the village first
	var cost := 2.0 if goal == "major" else (1.0 if goal == "upgrade" else float(Data.BUILDINGS[goal]["cost"]))
	return float(game.tokens[owner]) < cost


func _scheduled() -> String:
	if step_index < OPENING.size():
		return OPENING[step_index]
	return CYCLE[(step_index - OPENING.size()) % CYCLE.size()]


func _goal() -> String:
	if step_index >= 3 and float(game.food_net(owner)) < 0.15 and game.buildings_of(owner, "farm").size() < 6:
		return "farm"
	if step_index >= 3 and game.population(owner) >= game.housing(owner) - 1:
		return "house"
	return _scheduled()


func _try(goal: String) -> bool:
	match goal:
		"major":
			return _try_major()
		"upgrade":
			return _try_upgrade()
	var enemy_tc = game.town_centre(enemy)
	if enemy_tc == null or _short(goal) and goal != "farm":
		return false
	var pos := _best_spot(goal)
	if pos == Vector2.INF:
		return false
	if game.place(owner, goal, pos) != -1:
		if goal == "war_camp":
			war_camps_built += 1
		return true
	return false


func _wood_ok(extra_upkeep: float) -> bool:
	return float(game.wood_net(owner)) - extra_upkeep >= 0.5


func _try_major() -> bool:
	if not _wood_ok(1.0):
		return _try_econ_for_wood()
	for type: String in ["iron", "grassland", "holy", "hunting"]:
		for s: Dictionary in game.map.sites_of(type):
			var p: Vector2 = s["pos"]
			if game.can_place(owner, Data.SITE_BUILDING[type], p) == "":
				return game.place(owner, Data.SITE_BUILDING[type], p) != -1
	return false


func _try_upgrade() -> bool:
	if not _wood_ok(1.0):
		return _try_econ_for_wood()
	for b in game.buildings_of(owner):
		if game.can_upgrade(owner, b.id) == "":
			return bool(game.upgrade(owner, b.id))
	for pair: Array in [["mine", "forge"], ["stables", "paddock"], ["shrine", "temple"]]:
		for m in game.buildings_of(owner, pair[0]):
			if m.level >= 2 and _wood_ok(1.0):
				var pos := _spot_near(pair[1], m.pos)
				if pos != Vector2.INF and game.place(owner, pair[1], pos) != -1:
					return true
	return false


func _try_econ_for_wood() -> bool:
	var pos := _best_spot("lumber_camp")
	return pos != Vector2.INF and game.place(owner, "lumber_camp", pos) != -1


func _spot_near(type: String, anchor: Vector2) -> Vector2:
	for i in 30:
		var p: Vector2 = anchor + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(70.0, 160.0)
		if game.can_place(owner, type, p) in ["", "not enough tokens"]:
			return p
	return Vector2.INF


## Sample positions around own buildings; keep the best by a score per building type.
func _best_spot(type: String) -> Vector2:
	var enemy_tc = game.town_centre(enemy)
	var tc = game.town_centre(owner)
	if tc == null:
		return Vector2.INF
	var anchors: Array[Vector2] = []
	var radii: Array[float] = []
	for b in game.buildings_of(owner):
		var r: float = Data.BUILDINGS[b.type]["radius"]
		if r > 0.0:
			anchors.append(b.pos)
			radii.append(r)
	var best := Vector2.INF
	var best_score := -INF
	var forward: Vector2 = tc.pos
	for b in game.buildings_of(owner, "outpost"):
		if b.pos.distance_to(enemy_tc.pos) < forward.distance_to(enemy_tc.pos):
			forward = b.pos
	for i in anchors.size() * SAMPLES:
		var k := i % anchors.size()
		var p: Vector2 = anchors[k] + Vector2.from_angle(rng.randf() * TAU) * radii[k] * sqrt(rng.randf()) * 0.95
		var reason: String = game.can_place(owner, type, p)
		if reason != "" and reason != "not enough tokens":
			continue
		var score := 0.0
		match type:
			"berry_hut":
				score = float(game.map.berries_near(p, Data.WORK_RADIUS)) - p.distance_to(tc.pos) * 0.05
			"lumber_camp":
				score = float(game.map.count_trees(p, Data.WORK_RADIUS)) - p.distance_to(tc.pos) * 0.02
			"outpost", "war_camp":
				score = -p.distance_to(enemy_tc.pos)
			"watchtower":
				score = -p.distance_to(forward)
			_:
				score = -p.distance_to(tc.pos)
		if score > best_score:
			best_score = score
			best = p
	return best
