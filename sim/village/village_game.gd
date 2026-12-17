## Village mini-game state and rules. No nodes, rendering or input. Full spec: docs/village-spec.md.
##
## PUBLIC API (for the view)
##   var game := VillageGame.new(seed, with_rival_ai := true)
##   game.step(dt)                         advance real time (call every frame)
##   game.drain_events() -> Array[Dictionary]   effects since last call (see EVENTS)
## Read access
##   map                VillageMap (size, tiles, berries, trees, sites, starts)
##   buildings          Dictionary[int, Building]   id -> building
##   units              Dictionary[int, Unit]       id -> unit
##   tokens[owner], build_meter(owner) 0..1, wood_prod/wood_upkeep/wood_net(owner),
##   food_prod/food_cons/food_net(owner), population(owner), housing(owner),
##   villager_count(owner), in_territory(owner, pos), winner (-1 running), time
## Commands (owner 0 = human, 1 = rival)
##   can_place(owner, type, pos) -> String ("" = ok, else the reason), place(...) -> id or -1
##   can_upgrade(owner, id) -> String, upgrade(owner, id) -> bool, demolish(owner, id) -> bool
## Test/scenario helpers (no cost, no checks): spawn_building, spawn_unit.
## EVENTS (dictionaries with "type"): shot {from,to,owner,ranged,kind}, heal {from,to},
##   unit_died {id,pos,owner,kind}, building_done {id,pos,owner,type},
##   building_destroyed {id,pos,owner,type}, token {owner}, game_over {winner}.
extends RefCounted

const Data = preload("res://sim/village/village_data.gd")
const VillageMap = preload("res://sim/village/village_map.gd")
const VillageAI = preload("res://sim/village/village_ai.gd")

const MAX_DT := 0.2
const MAX_EVENTS := 3000
const THINK := 0.4


class Building extends RefCounted:
	var id := 0
	var owner := 0
	var type := ""
	var pos := Vector2.ZERO
	var hp := 0.0
	var max_hp := 0.0
	var level := 1
	var constructing := true
	var progress := 0.0          ## construction 0..1
	var efficiency := 0.0        ## econ: staffing x resource x crowding; major: production/upkeep
	var line_eff := {}           ## econ: resource -> efficiency of that line
	var workers := 0             ## villagers at work here (arrived)
	var assigned := 0            ## villagers sent here (walking or working)
	var builders := 0
	var site_id := -1
	var garrison: Array[int] = []  ## slot -> unit id, -1 = empty
	var refill_timer := -1.0
	var filled_once := false
	var potential := 1.0         ## econ: best case efficiency with full staffing
	var exhausted := false       ## econ: its resource has run out (workers leave)
	var parent_id := -1          ## support buildings: the major building they belong to
	var priority := false        ## econ: workers fill this building first
	var stood_down := false      ## garrison buildings: fighters sent back to work, no recruiting

	func garrison_alive() -> int:
		var n := 0
		for g in garrison:
			if g != -1:
				n += 1
		return n


class Unit extends RefCounted:
	var id := 0
	var owner := 0
	var kind := "villager"       ## villager | bow | axe | mounted_archer | knight | healer
	var pos := Vector2.ZERO
	var target_pos := Vector2.ZERO  ## where it is heading (== pos when standing)
	var hp := 20.0
	var max_hp := 20.0
	var state := "idle"          ## idle | walk | work | build | flee | fight
	# makeup flags for drawing
	var bow := false
	var axe := false
	var horse := false
	var healer := false
	var armor_level := 0
	var bow_level := 0
	# derived stats
	var damage := 0.0
	var attack_range := 0.0
	var speed := 70.0
	var cooldown_max := 1.0
	var heal_amount := 0.0
	# garrison
	var home := -1               ## garrison building id, -1 = villager
	var slot := 0
	var roll_axe := 0.0
	var roll_horse := 0.0
	# villager job
	var job := -1                ## building id
	var arrived := false
	var phase := 0
	var timer := 0.0
	# internals
	var cooldown := 0.0
	var think := 0.0
	var target_id := -1
	var target_building := false
	var stuck := 0.0
	var flee_timer := 0.0
	var last_hit := -100.0


var map: VillageMap
var rng := RandomNumberGenerator.new()
var time := 0.0
var winner := -1
var buildings: Dictionary[int, Building] = {}
var units: Dictionary[int, Unit] = {}
var tokens: Array[float] = [0.0, 0.0]
var events: Array[Dictionary] = []
var ais: Array = []

var _next_id := 1
var _econ_acc := 0.0
var _assign_acc := 0.0
var _meter: Array[float] = [0.0, 0.0]
var _earned: Array[int] = [0, 0]
var _pop_progress: Array[float] = [0.0, 0.0]
var _eco: Array[Dictionary] = [{}, {}]
var _dead: Array[int] = []
var _prefer: Array[String] = ["wood", "wood"]  # resource idle villagers are sent to first


func _init(seed_value: int = 1, rival_ai: bool = true) -> void:
	map = VillageMap.new(seed_value)
	rng.seed = seed_value + 101
	for o in 2:
		spawn_building(o, "town_centre", map.starts[o], true)
		for i in Data.START_VILLAGERS:
			var u := spawn_unit(o, "villager", map.starts[o] + Vector2.from_angle(i * 1.3) * 50.0)
			u.state = "idle"
		tokens[o] = Data.START_TOKENS
		_eco[o] = {"wood_prod": 0.0, "wood_upkeep": 0.0, "food_prod": 0.0, "food_cons": 0.0}
	_econ_tick(Data.ECON_DT)
	if rival_ai:
		ais.append(VillageAI.new(self, 1, seed_value + 5))


# --- Read API ---

func build_meter(owner: int) -> float:
	return clampf(_meter[owner] / _threshold(owner), 0.0, 1.0)


func wood_prod(owner: int) -> float:
	return _eco[owner]["wood_prod"]


func wood_upkeep(owner: int) -> float:
	return _eco[owner]["wood_upkeep"]


func wood_net(owner: int) -> float:
	return maxf(wood_prod(owner) - wood_upkeep(owner), Data.BASE_WOOD_INCOME)


func food_prod(owner: int) -> float:
	return _eco[owner]["food_prod"]


func food_cons(owner: int) -> float:
	return _eco[owner]["food_cons"]


func food_net(owner: int) -> float:
	return food_prod(owner) - food_cons(owner)


func population(owner: int) -> int:
	var n := 0
	for u: Unit in units.values():
		if u.owner == owner:
			n += 1
	return n


func villager_count(owner: int) -> int:
	var n := 0
	for u: Unit in units.values():
		if u.owner == owner and u.kind == "villager":
			n += 1
	return n


## How the village is growing: {state: "growing" | "housing" | "food", progress: 0..1, eta: seconds}.
func _level_mult(b: Building) -> float:
	return 1.0 + Data.LEVEL_BONUS * float(b.level - 1)


## Refill state of a garrison: {progress: 0..1, blocked: bool}, or {} if not refilling.
func refill_state(b: Building) -> Dictionary:
	if b.refill_timer < 0.0 or b.stood_down:
		return {}
	var dur := Data.REFILL_TIME if b.filled_once else Data.FIRST_FILL_TIME
	return {"progress": clampf(1.0 - b.refill_timer / dur, 0.0, 1.0), "blocked": not _can_refill(b)}


func pop_status(owner: int) -> Dictionary:
	var fn := food_net(owner)
	var prog := clampf(_pop_progress[owner], 0.0, 1.0)
	if fn <= 0.0:
		return {"state": "food", "progress": 0.0, "eta": -1.0}
	if population(owner) >= housing(owner):
		return {"state": "housing", "progress": prog, "eta": -1.0}
	return {"state": "growing", "progress": prog, "eta": (1.0 - prog) * Data.POP_PERIOD / fn}


func housing(owner: int) -> int:
	var n := 0
	for b: Building in buildings.values():
		if b.owner == owner and not b.constructing:
			n += roundi(float(_def(b.type)["housing"]) * _level_mult(b))
	return n


func town_centre(owner: int) -> Building:
	for b: Building in buildings.values():
		if b.owner == owner and b.type == "town_centre":
			return b
	return null


func in_territory(owner: int, pos: Vector2) -> bool:
	for b: Building in buildings.values():
		if b.owner == owner and not b.constructing:
			var r: float = _def(b.type)["radius"]
			if r > 0.0 and b.pos.distance_to(pos) <= r:
				return true
	return false


func drain_events() -> Array[Dictionary]:
	var out := events
	events = []
	return out


func buildings_of(owner: int, type: String = "") -> Array[Building]:
	var out: Array[Building] = []
	for b: Building in buildings.values():
		if b.owner == owner and (type == "" or b.type == type):
			out.append(b)
	return out


func _def(type: String) -> Dictionary:
	return Data.BUILDINGS[type]


func _emit(e: Dictionary) -> void:
	events.append(e)
	if events.size() > MAX_EVENTS:
		events = events.slice(events.size() - MAX_EVENTS >> 1)


# --- Commands ---

func can_place(owner: int, type: String, pos: Vector2) -> String:
	if winner != -1:
		return "the game is over"
	if not Data.BUILDINGS.has(type) or type == "town_centre":
		return "unknown building"
	var d := _def(type)
	var cls: String = d["cls"]
	var p := pos
	if cls == "major":
		var site := _site_near(pos, d["site"])
		if site.is_empty():
			return "needs %s site" % Data.SITE_LABEL[d["site"]]
		if int(site["building"]) != -1:
			return "site already taken"
		p = site["pos"]
		if not in_territory(owner, p):
			return "outside territory"
	else:
		if not map.in_bounds(map.tile_of(p)):
			return "outside the map"
		if not in_territory(owner, p):
			return "outside territory"
		var terr: int = map.terrain_at(p)
		var ok: bool = terr == Data.Terrain.GRASS or (cls == "support" and terr == Data.Terrain.MOUNTAIN)
		if not ok:
			return "needs open ground"
		for s in map.sites:
			if Vector2(s["pos"]).distance_to(p) < Data.SITE_CLEARANCE:
				return "too close to a site"
	for b: Building in buildings.values():
		if b.pos.distance_to(p) < Data.BUILD_SPACING:
			return "too close to another building"
	if cls == "support":
		var parent := _find_parent(owner, d, p)
		if parent == null:
			return "needs a %s at level %d nearby" % [_def(d["parent"])["name"], d["parent_level"]]
		for b: Building in buildings.values():
			if b.parent_id == parent.id:
				return "already has a %s" % _def(b.type)["name"]
	if tokens[owner] < float(d["cost"]) - 0.0001:
		return "not enough wood"
	return ""


func place(owner: int, type: String, pos: Vector2) -> int:
	if can_place(owner, type, pos) != "":
		return -1
	var d := _def(type)
	tokens[owner] -= float(d["cost"])
	var p := pos
	if d["cls"] == "major":
		p = _site_near(pos, d["site"])["pos"]
	var b := spawn_building(owner, type, p, false)
	_assign_workers(owner)
	return b.id


func can_upgrade(owner: int, id: int) -> String:
	if not buildings.has(id) or buildings[id].owner != owner:
		return "no such building"
	var b := buildings[id]
	if _def(b.type)["cls"] != "major" and not Data.UPGRADABLE_ECON.has(b.type):
		return "cannot be upgraded"
	if b.constructing:
		return "still under construction"
	if b.level >= Data.MAX_LEVEL:
		return "already at the highest level"
	if not in_territory(owner, b.pos):
		return "outside territory"
	if tokens[owner] < Data.UPGRADE_COST[b.level + 1] - 0.0001:
		return "not enough wood"
	return ""


func upgrade(owner: int, id: int) -> bool:
	if can_upgrade(owner, id) != "":
		return false
	var b := buildings[id]
	tokens[owner] -= Data.UPGRADE_COST[b.level + 1]
	b.level += 1
	_update_efficiencies(owner)
	_refresh_all(owner)
	return true


## Econ buildings: workers fill prioritised buildings first.
func set_priority(owner: int, id: int, on: bool) -> bool:
	if not buildings.has(id) or buildings[id].owner != owner:
		return false
	buildings[id].priority = on
	_assign_workers(owner)
	return true


## Sends a garrison's fighters back to work and stops recruiting there (or resumes it).
func set_stand_down(owner: int, id: int, on: bool) -> bool:
	if not buildings.has(id) or buildings[id].owner != owner or buildings[id].garrison.is_empty():
		return false
	var b := buildings[id]
	b.stood_down = on
	if on:
		for i in b.garrison.size():
			var uid: int = b.garrison[i]
			if uid != -1 and units.has(uid):
				var pos: Vector2 = units[uid].pos
				units.erase(uid)
				spawn_unit(owner, "villager", pos)
			b.garrison[i] = -1
		b.refill_timer = -1.0
		_assign_workers(owner)
	return true


func demolish(owner: int, id: int) -> bool:
	if not buildings.has(id) or buildings[id].owner != owner or buildings[id].type == "town_centre":
		return false
	_remove_building(buildings[id], false)
	return true


## No cost or placement checks. Used by place(), the start, tests and scenarios.
func spawn_building(owner: int, type: String, pos: Vector2, complete: bool) -> Building:
	var d := _def(type)
	var b := Building.new()
	b.id = _next_id
	_next_id += 1
	b.owner = owner
	b.type = type
	b.pos = pos
	b.max_hp = d["hp"]
	b.hp = b.max_hp * (1.0 if complete else 0.3)
	b.constructing = not complete
	b.progress = 1.0 if complete else 0.0
	b.garrison.resize(int(d["garrison"]))
	b.garrison.fill(-1)
	if d["cls"] == "major":
		var s := _site_near(pos, d["site"])
		if not s.is_empty():
			b.site_id = s["id"]
			s["building"] = b.id
	if d["cls"] == "support":
		var par := _find_parent(owner, d, pos)
		if par != null:
			b.parent_id = par.id
	buildings[b.id] = b
	if complete:
		_on_complete(b, false)
	return b


func spawn_unit(owner: int, kind: String, pos: Vector2) -> Unit:
	var u := Unit.new()
	u.id = _next_id
	_next_id += 1
	u.owner = owner
	u.kind = kind
	u.pos = pos
	u.target_pos = pos
	u.roll_axe = rng.randf()
	u.roll_horse = rng.randf()
	u.bow = kind in ["bow", "mounted_archer"]
	u.axe = kind in ["axe", "knight"]
	u.horse = kind in ["mounted_archer", "knight"]
	u.healer = kind == "healer"
	_set_stats(u, 1.0)
	units[u.id] = u
	return u


func _site_near(pos: Vector2, type: String) -> Dictionary:
	var best := {}
	var best_d := Data.SITE_SNAP
	for s in map.sites:
		if s["type"] == type:
			var dist: float = Vector2(s["pos"]).distance_to(pos)
			if dist <= best_d:
				best_d = dist
				best = s
	return best


func _find_parent(owner: int, d: Dictionary, pos: Vector2) -> Building:
	for b: Building in buildings.values():
		if b.owner == owner and b.type == d["parent"] and not b.constructing \
				and b.level >= int(d["parent_level"]) and b.pos.distance_to(pos) <= Data.SUPPORT_RANGE:
			return b
	return null


func _on_complete(b: Building, announce: bool = true) -> void:
	b.constructing = false
	b.progress = 1.0
	if b.garrison.size() > 0:
		b.refill_timer = Data.FIRST_FILL_TIME
	if announce:
		_emit({"type": "building_done", "id": b.id, "pos": b.pos, "owner": b.owner, "btype": b.type})
	_update_efficiencies(b.owner)
	_refresh_all(b.owner)


func _remove_building(b: Building, destroyed: bool) -> void:
	for i in b.garrison.size():
		var uid: int = b.garrison[i]
		if uid != -1 and units.has(uid):
			var u := units[uid]
			u.home = -1
			u.kind = "villager"
			u.bow = false
			u.axe = false
			u.horse = false
			u.healer = false
			u.armor_level = 0
			_set_stats(u, u.hp / u.max_hp)
	for u: Unit in units.values():
		if u.job == b.id:
			u.job = -1
			u.arrived = false
	if b.site_id != -1:
		map.sites[b.site_id]["building"] = -1
	for o: Building in buildings.values():
		if o.parent_id == b.id:
			o.parent_id = -1
	buildings.erase(b.id)
	if destroyed:
		_emit({"type": "building_destroyed", "id": b.id, "pos": b.pos, "owner": b.owner, "btype": b.type})
	if b.type == "town_centre" and winner == -1:
		winner = 1 - b.owner
		_emit({"type": "game_over", "winner": winner})
	_update_efficiencies(b.owner)
	_refresh_all(b.owner)


# --- Time ---

func step(dt: float) -> void:
	var left := dt
	while left > 0.0 and winner == -1:
		var d := minf(left, MAX_DT)
		left -= d
		_tick(d)


func _tick(dt: float) -> void:
	time += dt
	_econ_acc += dt
	while _econ_acc >= Data.ECON_DT:
		_econ_acc -= Data.ECON_DT
		_econ_tick(Data.ECON_DT)
	_assign_acc += dt
	if _assign_acc >= 1.0:
		_assign_acc = 0.0
		_assign_workers(0)
		_assign_workers(1)
	for b: Building in buildings.values():
		b.builders = 0
	_dead.clear()
	for u: Unit in units.values():
		if u.hp <= 0.0:
			continue
		u.cooldown = maxf(0.0, u.cooldown - dt)
		if u.kind == "villager":
			_update_villager(u, dt)
		else:
			_update_fighter(u, dt)
	_finish_dead()
	_update_construction(dt)
	_update_garrisons(dt)
	for ai in ais:
		ai.step(dt)


# --- Economy ---

func _threshold(owner: int) -> float:
	return Data.TOKEN_SECONDS * (Data.FIRST_TOKEN_FRACTION if _earned[owner] == 0 else 1.0)


func _line_factor(b: Building, res: String) -> float:
	if res == "trees":
		return minf(1.0, float(map.count_trees(b.pos, Data.WORK_RADIUS)) / Data.FOREST_FULL)
	return minf(1.0, map.berries_near(b.pos, Data.WORK_RADIUS) / Data.BERRY_FULL)


func _crowd(b: Building, res: String) -> float:
	if _def(b.type)["cls"] == "home":
		return 1.0
	var others := 0
	for o: Building in buildings.values():
		if o != b and not o.constructing and _def(o.type)["cls"] != "home" and _def(o.type)["res"].values().has(res) \
				and o.pos.distance_to(b.pos) < Data.WORK_RADIUS * 0.9:
			others += 1
	return 1.0 / (1.0 + Data.CROWD_PENALTY * others)


func _update_efficiencies(owner: int) -> void:
	var prod := {"wood": 0.0, "food": 0.0}
	var upkeep := 0.0
	for b: Building in buildings.values():
		if b.owner != owner or b.constructing:
			continue
		var d := _def(b.type)
		if not (d["produces"] as Dictionary).is_empty():
			var staff: float = minf(1.0, float(b.workers) / Data.WORKERS_PER_BUILDING)
			var sum := 0.0
			var prod_factor := 0.0
			for r: String in d["produces"]:
				var f := 1.0
				if (d["res"] as Dictionary).has(r):
					var rs: String = d["res"][r]
					f = _line_factor(b, rs) * _crowd(b, rs)
				prod_factor = maxf(prod_factor, f)
				var e := staff * f
				b.line_eff[r] = e
				prod[r] += float(d["produces"][r]) * e * _level_mult(b)
				sum += e
			b.efficiency = sum / (d["produces"] as Dictionary).size()
			b.exhausted = prod_factor < 0.15
			b.potential = prod_factor
		elif d["cls"] == "major":
			upkeep += b.level
		elif d["cls"] == "support":
			upkeep += float(d["upkeep"])
	var ratio := 1.0 if upkeep <= 0.0 else minf(1.0, prod["wood"] / upkeep)
	for b: Building in buildings.values():
		if b.owner == owner and not b.constructing and _def(b.type)["cls"] in ["major", "support"]:
			b.efficiency = ratio
	var eco: Dictionary = _eco[owner]
	eco["wood_prod"] = prod["wood"]
	eco["wood_upkeep"] = upkeep
	eco["food_prod"] = prod["food"]
	eco["food_cons"] = float(population(owner)) / Data.POP_PER_FOOD


func _econ_tick(dt: float) -> void:
	for b: Building in buildings.values():
		b.workers = 0
		b.assigned = 0
	for u: Unit in units.values():
		if u.job != -1 and buildings.has(u.job):
			buildings[u.job].assigned += 1
			if u.arrived:
				buildings[u.job].workers += 1
	for o in 2:
		_update_efficiencies(o)
		for b: Building in buildings.values():
			if b.owner == o and not b.constructing and b.line_eff.has("food") and _def(b.type)["res"].has("food"):
				_eat_berries(b.pos, float(b.line_eff["food"]) * Data.BERRY_PER_SEC * dt)
		var net := wood_net(o)
		if net > 0.0:
			_meter[o] += net * dt
			var th := _threshold(o)
			while _meter[o] >= th:
				_meter[o] -= th
				tokens[o] += 1.0
				_earned[o] += 1
				th = _threshold(o)
				_emit({"type": "token", "owner": o})
		_pop_progress[o] += food_net(o) * dt / Data.POP_PERIOD
		if _pop_progress[o] >= 1.0:
			if population(o) < housing(o):
				_pop_progress[o] -= 1.0
				var tc := town_centre(o)
				if tc != null:
					spawn_unit(o, "villager", tc.pos)
			else:
				_pop_progress[o] = 1.0
		elif _pop_progress[o] <= -1.0:
			_pop_progress[o] += 1.0
			_lose_villager(o)


func _lose_villager(owner: int) -> void:
	if villager_count(owner) <= 1:
		return
	for u: Unit in units.values():
		if u.owner == owner and u.kind == "villager":
			u.hp = 0.0
			_dead.append(u.id)
			_finish_dead()
			return


func _eat_berries(pos: Vector2, amount: float) -> void:
	var left := amount
	var near: Array[Dictionary] = []
	for b in map.berries:
		if float(b["amount"]) > 0.0 and Vector2(b["pos"]).distance_to(pos) <= Data.WORK_RADIUS:
			near.append(b)
	near.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return Vector2(x["pos"]).distance_to(pos) < Vector2(y["pos"]).distance_to(pos))
	for b in near:
		var take := minf(left, float(b["amount"]))
		b["amount"] = float(b["amount"]) - take
		left -= take
		if left <= 0.0:
			break


# --- Villagers ---

func _econ_buildings(owner: int) -> Array[Building]:
	var out: Array[Building] = []
	for b: Building in buildings.values():
		if b.owner == owner and not b.constructing and not (_def(b.type)["produces"] as Dictionary).is_empty():
			out.append(b)
	return out


func _assign_workers(owner: int) -> void:
	var vs: Array[Unit] = []
	var counts := {}
	for u: Unit in units.values():
		if u.owner == owner and u.kind == "villager":
			if u.job != -1 and (not buildings.has(u.job) or (not buildings[u.job].constructing and (_def(buildings[u.job].type)["produces"] as Dictionary).is_empty())):
				u.job = -1
				u.arrived = false
			vs.append(u)
			if u.job != -1:
				counts[u.job] = int(counts.get(u.job, 0)) + 1
	var econ: Array[Building] = []
	for b in _econ_buildings(owner):
		if b.exhausted:
			for u in vs:
				if u.job == b.id:
					u.job = -1
					u.arrived = false
					counts[b.id] = int(counts.get(b.id, 0)) - 1
		else:
			econ.append(b)
	if econ.is_empty():
		return
	if food_net(owner) < 0.1:
		_prefer[owner] = "food"
	elif food_net(owner) > 0.5:
		_prefer[owner] = "wood"
	_staff_econ(owner, vs, econ, str(_prefer[owner]))


## Splits free villagers evenly between wood and food, filling one building completely before
## the next (so 5 workers means 100%). The Town Centre only gets workers nobody else can use.
## The slot list is stable as villagers are added, so existing workers keep their jobs.
func _staff_econ(_owner: int, vs: Array[Unit], econ: Array[Building], prefer: String) -> void:
	var groups := {"wood": [], "food": []}
	var tc: Building = null
	for b in econ:
		var prod: Dictionary = _def(b.type)["produces"]
		if _def(b.type)["cls"] == "home":
			tc = b
		elif prod.has("wood"):
			groups["wood"].append(b)
		else:
			groups["food"].append(b)
	for g: Array in groups.values():
		g.sort_custom(func(x: Building, y: Building) -> bool:
			if x.priority != y.priority:
				return x.priority
			return x.potential > y.potential + 0.01 or (absf(x.potential - y.potential) <= 0.01 and x.id < y.id))
	var free: Array[Unit] = []
	for u in vs:
		if u.job == -1 or (buildings.has(u.job) and not buildings[u.job].constructing):
			free.append(u)
	var order: Array[String] = [prefer, "wood" if prefer == "food" else "food"]
	var cap := {}
	var slots: Array[int] = []
	var guard := 0
	while slots.size() < free.size() and guard < 400:
		guard += 1
		var progressed := false
		for r in order:
			if slots.size() >= free.size():
				break
			var spot: Building = null
			for b: Building in groups[r]:
				if int(cap.get(b.id, 0)) < Data.WORKERS_PER_BUILDING:
					spot = b
					break
			if spot == null and tc != null and int(cap.get(tc.id, 0)) < Data.WORKERS_PER_BUILDING:
				spot = tc
			if spot != null:
				cap[spot.id] = int(cap.get(spot.id, 0)) + 1
				slots.append(spot.id)
				progressed = true
		if not progressed:
			break
	var left := {}
	for id in slots:
		left[id] = int(left.get(id, 0)) + 1
	var movers: Array[Unit] = []
	for u in free:
		if u.job != -1 and int(left.get(u.job, 0)) > 0:
			left[u.job] = int(left[u.job]) - 1
		else:
			movers.append(u)
	var counts := {}
	for u in free:
		if u.job != -1 and not movers.has(u):
			counts[u.job] = int(counts.get(u.job, 0)) + 1
	for u in movers:
		var pick := -1
		var best := INF
		for id: int in left:
			if int(left[id]) > 0:
				var dist := u.pos.distance_to(buildings[id].pos)
				if dist < best:
					best = dist
					pick = id
		if pick == -1:
			u.job = -1
			u.arrived = false
			continue
		left[pick] = int(left[pick]) - 1
		_set_job(u, pick, counts)


func _set_job(u: Unit, id: int, counts: Dictionary) -> void:
	if u.job != -1:
		counts[u.job] = int(counts.get(u.job, 0)) - 1
	u.job = id
	u.arrived = false
	u.phase = 0
	u.timer = 0.0
	counts[id] = int(counts.get(id, 0)) + 1


func _work_spot(b: Building, u: Unit) -> Vector2:
	var d := _def(b.type)
	var res := ""
	if (d["res"] as Dictionary).has("wood") and (not (d["res"] as Dictionary).has("food") or u.id % 2 == 0):
		res = "trees"
	elif (d["res"] as Dictionary).has("food"):
		res = "berries"
	if res == "trees":
		var c := map.tile_of(b.pos)
		var best := b.pos
		var best_d := INF
		for i in 12:
			var t := Vector2i(c.x + rng.randi_range(-4, 4), c.y + rng.randi_range(-4, 4))
			if map.terrain_at_tile(t) == Data.Terrain.FOREST:
				var dist := map.tile_center(t).distance_to(b.pos)
				if dist < best_d:
					best_d = dist
					best = map.tile_center(t)
		return best
	if res == "berries":
		var best := b.pos
		var best_d := INF
		for bush in map.berries:
			if float(bush["amount"]) > 0.0:
				var dist: float = Vector2(bush["pos"]).distance_to(b.pos)
				if dist <= Data.WORK_RADIUS and dist < best_d and rng.randf() < 0.6:
					best_d = dist
					best = bush["pos"]
		return best
	return b.pos + Vector2.from_angle(rng.randf() * TAU) * 56.0


func _update_villager(u: Unit, dt: float) -> void:
	u.think -= dt
	if u.flee_timer > 0.0:
		u.flee_timer -= dt
		u.state = "flee"
		_move(u, u.target_pos, dt, 4.0)
		return
	if u.think <= 0.0:
		u.think = THINK
		var threat := _nearest_enemy_unit(u, Data.FLEE_DIST, true)
		if threat != null:
			var away := (u.pos - threat.pos).normalized()
			u.target_pos = (u.pos + away * 160.0).clamp(Vector2(32, 32), map.world_size() - Vector2(32, 32))
			u.flee_timer = 1.5
			return
	var b: Building = buildings.get(u.job)
	if b == null:
		u.state = "idle"
		u.target_pos = u.pos
		return
	if b.constructing:
		if u.pos.distance_to(b.pos) > Data.BUILD_REACH:
			u.state = "walk"
			u.target_pos = b.pos
			_move(u, b.pos, dt, Data.BUILD_REACH * 0.8)
		else:
			u.state = "build"
			u.target_pos = u.pos
			b.builders += 1
		return
	# Work cycle: 0 walk to spot, 1 gather, 2 walk back, 3 drop off.
	match u.phase:
		0:
			if u.target_pos == u.pos or u.timer == 0.0:
				u.target_pos = _work_spot(b, u)
				u.timer = 1.0
			u.state = "walk"
			if _move(u, u.target_pos, dt, 6.0):
				u.phase = 1
				u.timer = 2.0
				u.arrived = true
		1:
			u.state = "work"
			u.timer -= dt
			if u.timer <= 0.0:
				u.phase = 2
				u.target_pos = b.pos
		2:
			u.state = "walk"
			if _move(u, b.pos, dt, 40.0):
				u.phase = 3
				u.timer = 0.4
		3:
			u.state = "work"
			u.timer -= dt
			if u.timer <= 0.0:
				u.phase = 0
				u.timer = 0.0
				u.target_pos = u.pos


## Move towards `to`; true when within `stop` px. Slides around water and mountains.
func _move(u: Unit, to: Vector2, dt: float, stop: float) -> bool:
	var delta := to - u.pos
	var dist := delta.length()
	if dist <= stop:
		u.stuck = 0.0
		return true
	var step_len := minf(u.speed * dt, dist - stop * 0.5)
	var dir := delta / dist
	var moved := false
	if u.stuck > 1.5:
		u.pos += dir * step_len
		u.stuck = maxf(0.0, u.stuck - dt * 2.0)
		return false
	for ang: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var np: Vector2 = u.pos + dir.rotated(ang) * step_len
		if map.walkable(np):
			u.pos = np
			moved = true
			break
	u.stuck = 0.0 if moved else u.stuck + dt
	if moved and absf(dir.angle_to((to - u.pos).normalized())) > 1.0:
		u.stuck += dt * 0.5
	return false


func _update_construction(dt: float) -> void:
	for b: Building in buildings.values().duplicate():
		if b.constructing:
			var dp := minf(dt / float(_def(b.type)["build_time"]), 1.0 - b.progress)
			b.progress += dp
			b.hp = minf(b.max_hp, b.hp + b.max_hp * 0.7 * dp)
			if b.progress >= 1.0:
				_on_complete(b)


# --- Combat ---

func _nearest_enemy_unit(u: Unit, radius: float, fighters_only: bool) -> Unit:
	var best: Unit = null
	var best_d := radius
	for e: Unit in units.values():
		if e.owner != u.owner and e.hp > 0.0 and (not fighters_only or e.damage > 0.0):
			var dist := e.pos.distance_to(u.pos)
			if dist < best_d:
				best_d = dist
				best = e
	return best


func _attackable(b: Building) -> bool:
	for uid in b.garrison:
		if uid != -1 and units.has(uid) and units[uid].damage > 0.0:
			return false
	return true


func _acquire(u: Unit, h: Building) -> void:
	var leash := Data.LEASH_AGGRESSIVE if _def(h.type)["stance"] == "aggressive" else Data.LEASH_DEFENSIVE
	var sight := minf(Data.SIGHT if leash == Data.LEASH_DEFENSIVE else Data.SIGHT * 1.5, leash + 100.0)
	u.target_id = -1
	var best := INF
	for e: Unit in units.values():
		if e.owner == u.owner or e.hp <= 0.0:
			continue
		var dist := e.pos.distance_to(u.pos)
		if dist > sight or e.pos.distance_to(h.pos) > leash:
			continue
		var score := dist + (0.0 if e.damage > 0.0 else 60.0)
		if score < best:
			best = score
			u.target_id = e.id
			u.target_building = false
	if u.target_id != -1:
		return
	for e: Building in buildings.values():
		if e.owner == u.owner or not _attackable(e):
			continue
		var dist := e.pos.distance_to(u.pos)
		if dist <= sight + 60.0 and e.pos.distance_to(h.pos) <= leash and dist < best:
			best = dist
			u.target_id = e.id
			u.target_building = true


func _slot_pos(h: Building, u: Unit) -> Vector2:
	var n := maxi(1, h.garrison.size())
	return h.pos + Vector2.from_angle(TAU * u.slot / n + 0.6) * Data.GARRISON_RING


func _update_fighter(u: Unit, dt: float) -> void:
	if u.hp < u.max_hp and time - u.last_hit > Data.REGEN_DELAY:
		u.hp = minf(u.max_hp, u.hp + u.max_hp * Data.REGEN_RATE * dt)
	var h: Building = buildings.get(u.home)
	if h == null:
		u.state = "idle"
		return
	u.think -= dt
	if u.think <= 0.0:
		u.think = THINK + rng.randf() * 0.1
		if not u.healer:
			_acquire(u, h)
	if u.healer:
		_update_healer(u, h, dt)
		return
	var tpos := Vector2.ZERO
	var valid := false
	if u.target_id != -1:
		if u.target_building and buildings.has(u.target_id):
			tpos = buildings[u.target_id].pos
			valid = true
		elif not u.target_building and units.has(u.target_id) and units[u.target_id].hp > 0.0:
			tpos = units[u.target_id].pos
			valid = true
	if not valid:
		u.target_id = -1
		u.state = "walk" if u.pos.distance_to(_slot_pos(h, u)) > 8.0 else "idle"
		u.target_pos = _slot_pos(h, u)
		_move(u, u.target_pos, dt, 4.0)
		return
	u.target_pos = tpos
	var reach := u.attack_range + (32.0 if u.target_building else 0.0)
	if u.pos.distance_to(tpos) <= reach:
		u.state = "fight"
		if u.cooldown <= 0.0:
			_attack(u, tpos)
	else:
		u.state = "walk"
		_move(u, tpos, dt, reach * 0.9)


func _attack(u: Unit, tpos: Vector2) -> void:
	u.cooldown = u.cooldown_max
	var ranged := u.attack_range > 100.0
	_emit({"type": "shot", "from": u.pos, "to": tpos, "owner": u.owner, "ranged": ranged, "kind": u.kind})
	if u.target_building:
		var b: Building = buildings.get(u.target_id)
		if b == null:
			return
		b.hp -= u.damage * (Data.BUILDING_DMG_RANGED if ranged else 1.0)
		if b.hp <= 0.0:
			_remove_building(b, true)
	else:
		var e: Unit = units.get(u.target_id)
		if e == null:
			return
		e.hp -= u.damage / (1.0 + Data.ARMOR_DR * e.armor_level)
		e.last_hit = time
		if e.hp <= 0.0:
			_dead.append(e.id)


func _update_healer(u: Unit, h: Building, dt: float) -> void:
	var slot := _slot_pos(h, u)
	if u.cooldown <= 0.0:
		var best: Unit = null
		var best_r := 0.999
		for f: Unit in units.values():
			if f.owner == u.owner and f != u and f.home != -1 and f.hp < f.max_hp and f.hp > 0.0 \
					and f.pos.distance_to(u.pos) <= Data.HEAL_RANGE and f.hp / f.max_hp < best_r:
				best_r = f.hp / f.max_hp
				best = f
		if best != null:
			best.hp = minf(best.max_hp, best.hp + u.heal_amount)
			u.cooldown = u.cooldown_max
			_emit({"type": "heal", "from": u.pos, "to": best.pos})
	var focus := slot
	for f: Unit in units.values():
		if f.owner == u.owner and f.home == u.home and f.state == "fight":
			focus = h.pos + (f.pos - h.pos) * 0.6
			break
	u.target_pos = focus
	u.state = "walk" if u.pos.distance_to(focus) > 8.0 else "idle"
	_move(u, focus, dt, 4.0)


func _finish_dead() -> void:
	for id in _dead:
		var u: Unit = units.get(id)
		if u == null:
			continue
		units.erase(id)
		_emit({"type": "unit_died", "id": id, "pos": u.pos, "owner": u.owner, "kind": u.kind})
		if u.home != -1 and buildings.has(u.home):
			var h := buildings[u.home]
			h.garrison[u.slot] = -1
	_dead.clear()


# --- Garrisons and makeup ---

func _can_refill(b: Building) -> bool:
	var need: int = Data.MIN_VILLAGERS_TC if b.type == "town_centre" else Data.MIN_VILLAGERS
	var pop := population(b.owner)
	var fighters := pop - villager_count(b.owner)
	return food_net(b.owner) > 0.0 and villager_count(b.owner) > need \
		and float(fighters) < Data.MAX_FIGHTER_SHARE * float(pop)


func _update_garrisons(dt: float) -> void:
	for b: Building in buildings.values():
		if b.constructing or b.garrison.is_empty() or b.stood_down:
			continue
		if b.garrison.find(-1) == -1:
			b.refill_timer = -1.0
			b.filled_once = true
			continue
		if b.refill_timer < 0.0:
			b.refill_timer = Data.REFILL_TIME if b.filled_once else Data.FIRST_FILL_TIME
		if not _can_refill(b):
			continue
		b.refill_timer -= dt
		if b.refill_timer <= 0.0:
			_fill_slot(b)
			b.refill_timer = -1.0


func _fill_slot(b: Building) -> void:
	var slot: int = b.garrison.find(-1)
	var pick: Unit = null
	var best := INF
	for v: Unit in units.values():
		if v.owner == b.owner and v.kind == "villager":
			var cost := v.pos.distance_to(b.pos) + (0.0 if v.job == -1 else 100.0)
			if cost < best:
				best = cost
				pick = v
	if pick == null:
		return
	units.erase(pick.id)
	var u := spawn_unit(b.owner, "bow", b.pos)
	u.home = b.id
	u.slot = slot
	b.garrison[slot] = u.id
	_pop_progress[b.owner] = maxf(_pop_progress[b.owner] - 0.5, -0.99)
	_emit({"type": "recruit", "owner": b.owner, "pos": b.pos, "building": b.type})
	_refresh_garrison(b)


func _refresh_all(owner: int) -> void:
	for b: Building in buildings.values():
		if b.owner == owner and not b.garrison.is_empty():
			_refresh_garrison(b)


## Effective level of a path: sum of levels of completed buildings of that type, scaled by efficiency.
func path_level(owner: int, type: String) -> float:
	var v := 0.0
	for b: Building in buildings.values():
		if b.owner == owner and b.type == type and not b.constructing:
			v += (b.level if _def(type)["cls"] == "major" else 1) * maxf(0.4, b.efficiency)
	return v


func path_raw_level(owner: int, type: String) -> int:
	var v := 0
	for b: Building in buildings.values():
		if b.owner == owner and b.type == type and not b.constructing:
			v = maxi(v, b.level)
	return v


## Recompute the makeup of every fighter in a garrison from the owner's current buildings.
func _refresh_garrison(b: Building) -> void:
	var o := b.owner
	var mine := path_level(o, "mine")
	var forge := path_level(o, "forge") > 0.0 and mine > 0.0
	var stables := path_level(o, "stables")
	var paddock := path_level(o, "paddock") > 0.0 and stables > 0.0
	var shrine := path_level(o, "shrine")
	var temple := path_level(o, "temple") > 0.0 and shrine > 0.0
	var axe_share := 0.0
	if mine > 0.0:
		axe_share = minf(0.9, 0.3 * mine + (0.2 if forge else 0.0))
	var horse_share := 0.0
	if stables > 0.0:
		horse_share = minf(1.0, 0.5 * stables + (0.25 if paddock else 0.0))
	var armor := 0
	if path_raw_level(o, "mine") > 0:
		armor = mini(Data.MAX_ARMOR, path_raw_level(o, "mine") + (1 if forge else 0))
	var bow_lv := path_raw_level(o, "archery_range")
	var members: Array[Unit] = []
	for uid in b.garrison:
		if uid != -1 and units.has(uid):
			members.append(units[uid])
	var want := (1 if shrine > 0.0 else 0) + (1 if temple and b.garrison.size() >= 4 else 0)
	var healers := 0
	for m in members:
		m.healer = false
	for i in range(members.size() - 1, -1, -1):
		if healers < want and members.size() - healers > 1:
			members[i].healer = true
			healers += 1
	for m in members:
		var frac := m.hp / m.max_hp
		if m.healer:
			m.kind = "healer"
			m.bow = false
			m.axe = false
			m.horse = false
			m.armor_level = 0
			m.bow_level = 0
			var heal := Data.HEAL_BASE * (1.0 + 0.25 * (path_raw_level(o, "shrine") - 1)) * (1.5 if temple else 1.0)
			_set_stats(m, frac)
			m.heal_amount = heal
			continue
		m.axe = m.roll_axe < axe_share
		m.bow = not m.axe
		m.horse = m.roll_horse < horse_share
		m.armor_level = armor if m.axe else 0
		m.bow_level = bow_lv if m.bow else 0
		if m.axe:
			m.kind = "knight" if m.horse else "axe"
		else:
			m.kind = "mounted_archer" if m.horse else "bow"
		_set_stats(m, frac)


func _set_stats(u: Unit, hp_frac: float) -> void:
	var s: Dictionary = Data.UNITS[u.kind]
	u.max_hp = float(s["hp"]) * (1.0 + Data.ARMOR_HP * u.armor_level)
	u.hp = u.max_hp * hp_frac
	u.damage = float(s["damage"]) * (1.0 + Data.BOW_DMG * u.bow_level)
	u.attack_range = float(s["range"]) * (1.0 + Data.BOW_RANGE * u.bow_level)
	u.speed = s["speed"]
	u.cooldown_max = s["cooldown"]
	u.heal_amount = 0.0
