## Headless tests for the village sim. Run:
## HOME=/tmp/godot-home-tribes godot --headless --path . --debug --script res://tests/test_village.gd < /dev/null
extends SceneTree

const Game = preload("res://sim/village/village_game.gd")
const Data = preload("res://sim/village/village_data.gd")
const VillageMap = preload("res://sim/village/village_map.gd")

var failures := 0


func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", what)


func _initialize() -> void:
	test_map_deterministic_and_sites()
	test_map_fair_sites()
	test_first_token_fast()
	test_place_reasons()
	test_major_needs_matching_site()
	test_construction_builds_itself()
	test_berries_deplete_farm_does_not()
	test_staffing_efficiency()
	test_upkeep_and_deficit()
	test_food_drives_population()
	test_garrison_converts_villagers()
	test_defensive_leash_vs_aggressive()
	test_shooting_kills_and_events()
	test_refill_timer_and_food_gate()
	test_tc_needs_defenders_dead_and_wins()
	test_territory_shrinks()
	test_makeup_from_paths()
	test_support_needs_level_two()
	test_healer_heals()
	test_priority_staffs_first()
	test_stand_down_returns_fighters()
	test_econ_upgrades()
	test_regen_out_of_combat()
	test_autoplay()
	print("village tests: ", "no errors or warnings" if failures == 0 else "%d failures" % failures)
	quit(1 if failures > 0 else 0)


func _g() -> Game:
	var g := Game.new(3, false)
	return g


func _run(g: Game, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		g.step(0.1)
		t += 0.1


func _spot(g: Game, type: String, owner: int = 0, min_r: float = 120.0) -> Vector2:
	var tc := g.town_centre(owner)
	for i in 200:
		var p := tc.pos + Vector2.from_angle(i * 0.7) * (min_r + i * 2.0)
		if g.can_place(owner, type, p) in ["", "not enough wood"]:
			return p
	return Vector2.INF


func test_map_deterministic_and_sites() -> void:
	var a := VillageMap.new(7)
	var b := VillageMap.new(7)
	check(a.tiles == b.tiles, "same seed gives same terrain")
	check(a.width == Data.MAP_W and a.height == Data.MAP_H, "map size")
	for t in ["iron", "grassland", "holy", "hunting"]:
		check(a.sites_of(t).size() >= 2, "sites of " + t)
	check(a.starts[0].distance_to(a.starts[1]) > 1800.0, "starts far apart")
	check(a.terrain_at(a.sites_of("iron")[0]["pos"]) == Data.Terrain.MOUNTAIN, "iron on mountain")


func test_map_fair_sites() -> void:
	for seed_value in [1, 2, 3, 4, 5, 6]:
		var m := VillageMap.new(seed_value)
		for side in 2:
			for t in ["iron", "grassland", "hunting"]:
				var near := false
				for s in m.sites_of(t):
					if Vector2(s["pos"]).distance_to(m.starts[side]) < 520.0:
						near = true
				check(near, "seed %d side %d has %s in its start territory" % [seed_value, side, t])
			check(m.count_trees(m.starts[side], 320.0) >= 8, "wood near start seed %d" % seed_value)
			check(m.berries_near(m.starts[side], 400.0) > 100.0, "berries near start seed %d" % seed_value)


func test_first_token_fast() -> void:
	var g := _g()
	_run(g, 32.0)
	check(g.tokens[0] >= 1.0, "first token within ~30s (got %.2f, meter %.2f)" % [g.tokens[0], g.build_meter(0)])


func test_place_reasons() -> void:
	var g := _g()
	var tc := g.town_centre(0)
	var p := _spot(g, "house")
	g.tokens[0] = 0.0
	check(g.can_place(0, "house", p) == "not enough wood", "no tokens reason")
	g.tokens[0] = 5.0
	check(g.can_place(0, "house", p) == "", "house placeable")
	check(g.can_place(0, "house", g.town_centre(1).pos + Vector2(0, 200)) == "outside territory", "outside territory")
	check(g.can_place(0, "house", tc.pos + Vector2(10, 0)) == "too close to another building", "spacing")
	var id := g.place(0, "house", p)
	check(id != -1 and absf(g.tokens[0] - 4.0) < 0.001, "place charges 1 token")


func test_major_needs_matching_site() -> void:
	var g := _g()
	g.tokens[0] = 5.0
	var iron: Dictionary = g.map.sites_of("iron")[0]
	check(g.can_place(0, "stables", iron["pos"]) == "needs a grassland site", "stables on iron site")
	check(g.can_place(0, "mine", _spot(g, "house")) == "needs an iron site", "mine away from site")
	check(g.can_place(0, "mine", iron["pos"]) == "", "mine on own iron site")
	var far: Dictionary = g.map.sites_of("iron")[1]
	check(g.can_place(0, "mine", far["pos"]) == "outside territory", "enemy iron site is outside territory")
	var id := g.place(0, "mine", iron["pos"])
	check(g.can_place(0, "mine", iron["pos"]) == "site already taken", "one building per site")
	check(id != -1 and absf(g.tokens[0] - 3.0) < 0.001, "major costs 2")


func test_construction_builds_itself() -> void:
	var g := _g()
	g.tokens[0] = 3.0
	var id := g.place(0, "house", _spot(g, "house", 0, 300.0))
	g.step(0.2)
	check(g.buildings[id].progress > 0.0, "construction progresses without any builder")
	_run(g, 30.0)
	check(not g.buildings[id].constructing, "house completes on its own")
	check(g.housing(0) == 23, "house raises housing cap")


func _done(g: Game, owner: int, type: String, pos: Vector2) -> Game.Building:
	return g.spawn_building(owner, type, pos, true)


func test_berries_deplete_farm_does_not() -> void:
	var g := _g()
	var hut := _done(g, 0, "berry_hut", _spot(g, "berry_hut"))
	g.step(1.0)
	var e0 := hut.efficiency
	for bush in g.map.berries:
		if Vector2(bush["pos"]).distance_to(hut.pos) <= Data.WORK_RADIUS:
			bush["amount"] = 0.0
	g.step(1.0)
	check(e0 >= 0.0 and hut.efficiency == 0.0, "hut with no berries has 0 efficiency")
	var farm := _done(g, 0, "farm", _spot(g, "farm"))
	farm.workers = 8
	g._update_efficiencies(0)
	var e1 := farm.efficiency
	_run(g, 300.0)
	farm.workers = 8
	g._update_efficiencies(0)
	check(e1 > 0.9 and absf(farm.efficiency - e1) < 0.001, "farm efficiency does not decay")


func test_staffing_efficiency() -> void:
	var g := _g()
	var camp := _done(g, 0, "lumber_camp", _spot(g, "lumber_camp"))
	camp.workers = 8
	g._update_efficiencies(0)
	var full := camp.efficiency
	camp.workers = 2
	g._update_efficiencies(0)
	check(full > 0.0 and absf(camp.efficiency - full * 0.25) < 0.001, "2 of 8 workers gives 25% of full efficiency")


func test_upkeep_and_deficit() -> void:
	var g := _g()
	var tc := g.town_centre(0)
	tc.workers = 8
	g._update_efficiencies(0)
	var prod := g.wood_prod(0)
	var mine := _done(g, 0, "mine", g.map.sites_of("iron")[0]["pos"])
	g._update_efficiencies(0)
	check(absf(g.wood_upkeep(0) - 1.0) < 0.001 and absf(g.wood_prod(0) - g.wood_upkeep(0) - (prod - 1.0)) < 0.001, "mine L1 upkeep 1 wood")
	mine.level = 3
	g._update_efficiencies(0)
	check(g.wood_prod(0) - g.wood_upkeep(0) < 0.0, "level 3 mine puts wood in deficit")
	check(absf(g.wood_net(0) - Data.BASE_WOOD_INCOME) < 0.001, "wood income never drops below the base income")
	check(absf(mine.efficiency - prod / 3.0) < 0.001, "major efficiency = production / upkeep in deficit")


func test_food_drives_population() -> void:
	var g := _g()
	var p0 := g.population(0)
	_done(g, 0, "farm", _spot(g, "farm"))
	_done(g, 0, "house", _spot(g, "house"))
	_run(g, 150.0)
	check(g.population(0) > p0, "positive net food adds people")
	var g2 := _g()
	for bush in g2.map.berries:
		bush["amount"] = 0.0
	g2.town_centre(0).workers = 0
	for i in 20:
		g2.spawn_unit(0, "villager", g2.town_centre(0).pos)
	g2._econ_tick(0.5)
	check(g2.food_net(0) < 0.0, "many people, no berries: food negative")
	var pop := g2.population(0)
	for u: Game.Unit in g2.units.values():
		u.job = -1
	_run(g2, 120.0)
	check(g2.population(0) < pop, "negative net food removes people")


func test_garrison_converts_villagers() -> void:
	var g := _g()
	var tower := _done(g, 0, "watchtower", _spot(g, "watchtower"))
	for i in 12:
		g.spawn_unit(0, "villager", g.town_centre(0).pos)
	var v0 := g.villager_count(0)
	_run(g, 60.0)
	check(tower.garrison_alive() == 3, "watchtower fills 3 slots")
	check(g.villager_count(0) < v0, "garrison fighters come out of the villagers")
	check(g.villager_count(0) >= Data.MIN_VILLAGERS, "never drains villagers below the minimum")


func _bare() -> Game:
	var g := _g()
	g.town_centre(0).garrison.fill(-1)
	g.map.tiles.fill(Data.Terrain.GRASS)
	return g


func test_defensive_leash_vs_aggressive() -> void:
	var g := _bare()
	var base := g.map.starts[0] + Vector2(0, 700)
	g.spawn_building(0, "watchtower", base, true)
	var tower := g.buildings_of(0, "watchtower")[0]
	var f := g.spawn_unit(0, "axe", base)
	f.home = tower.id
	tower.garrison[0] = f.id
	var e := g.spawn_unit(1, "villager", base + Vector2(400, 0))
	e.job = -1
	_run(g, 5.0)
	check(f.pos.distance_to(tower.pos) < 150.0, "defensive fighter stays near its building")
	var g2 := _bare()
	var camp := g2.spawn_building(0, "war_camp", base, true)
	var f2 := g2.spawn_unit(0, "axe", base)
	f2.home = camp.id
	camp.garrison[0] = f2.id
	g2.spawn_unit(1, "villager", base + Vector2(400, 0))
	_run(g2, 3.0)
	check(f2.pos.distance_to(camp.pos) > 150.0, "aggressive fighter chases enemies")


func test_shooting_kills_and_events() -> void:
	var g := _bare()
	var base := g.map.starts[0] + Vector2(0, 700)
	var tower := g.spawn_building(0, "watchtower", base, true)
	var f := g.spawn_unit(0, "bow", base)
	f.home = tower.id
	tower.garrison[0] = f.id
	var v := g.spawn_unit(1, "villager", base + Vector2(150, 0))
	var vid := v.id
	_run(g, 0.2)
	g.drain_events()
	g.spawn_unit(1, "villager", base + Vector2(150, 40))
	_run(g, 20.0)
	var evs := g.drain_events()
	var shots := 0
	var died := 0
	for ev in evs:
		if ev["type"] == "shot":
			shots += 1
		if ev["type"] == "unit_died":
			died += 1
	check(shots > 0 and died > 0 or not g.units.has(vid), "archer shoots and kills an enemy in range")


func test_refill_timer_and_food_gate() -> void:
	var g := _g()
	var tower := _done(g, 0, "watchtower", _spot(g, "watchtower"))
	for i in 12:
		g.spawn_unit(0, "villager", g.town_centre(0).pos)
	_run(g, 40.0)
	check(tower.garrison_alive() == 3, "tower garrisoned")
	var uid: int = tower.garrison[0]
	g.units[uid].hp = 0.0
	g._dead.append(uid)
	g._finish_dead()
	check(tower.garrison_alive() == 2, "slot opens on death")
	_run(g, 10.0)
	check(tower.garrison_alive() == 2, "not refilled before the timer")
	_run(g, 14.0)
	check(tower.garrison_alive() == 3, "refilled one at a time after the timer")
	# no food surplus: no refill
	uid = tower.garrison[1]
	g.units[uid].hp = 0.0
	g._dead.append(uid)
	g._finish_dead()
	for bush in g.map.berries:
		bush["amount"] = 0.0
	for u: Game.Unit in g.units.values():
		u.job = -1
	g._econ_tick(0.5)
	check(g.food_net(0) <= 0.0, "food gone")
	g._pop_progress[0] = 0.0
	for i in 60:
		g._update_garrisons(1.0)
	check(tower.garrison_alive() == 2, "no refill without food surplus")


func test_tc_needs_defenders_dead_and_wins() -> void:
	var g := _bare()
	var tc := g.town_centre(1)
	var def := g.spawn_unit(1, "axe", tc.pos)
	def.home = tc.id
	tc.garrison[0] = def.id
	check(not g._attackable(tc), "defended Town Centre cannot be damaged")
	def.hp = 0.0
	g._dead.append(def.id)
	g._finish_dead()
	check(g._attackable(tc), "undefended Town Centre can be attacked")
	var camp := g.spawn_building(0, "war_camp", tc.pos + Vector2(-400, 0), true)
	for i in 4:
		var k := g.spawn_unit(0, "knight", camp.pos)
		k.home = camp.id
		camp.garrison[i] = k.id
	_run(g, 120.0)
	check(g.winner == 0, "destroying the Town Centre makes the attacker win (winner %d)" % g.winner)


func test_territory_shrinks() -> void:
	var g := _bare()
	var tc := g.town_centre(0)
	var out := tc.pos + Vector2(Data.BUILDINGS["town_centre"]["radius"] + 250.0, 0)
	var op := g.spawn_building(0, "outpost", tc.pos + Vector2(500, 0), true)
	check(g.in_territory(0, out), "outpost extends territory")
	g.spawn_building(0, "stables", out, true)
	g.tokens[0] = 5.0
	g.demolish(0, op.id)
	check(not g.in_territory(0, out), "losing the outpost shrinks territory")
	check(g.can_place(0, "house", out) == "outside territory", "cannot build outside territory")
	var s: Dictionary = g.map.sites_of("grassland")[0]
	var st := g.spawn_building(0, "stables", s["pos"], true)
	st.pos = out
	check(g.can_upgrade(0, st.id) == "outside territory", "stranded building cannot be upgraded")


func _garrison_of(g: Game, owner: int, n: int) -> Array[Game.Unit]:
	var tc := g.town_centre(owner)
	tc.garrison.resize(n)
	tc.garrison.fill(-1)
	var out: Array[Game.Unit] = []
	for i in n:
		var u := g.spawn_unit(owner, "bow", tc.pos)
		u.home = tc.id
		u.slot = i
		u.roll_axe = 0.0
		u.roll_horse = 0.0
		tc.garrison[i] = u.id
		out.append(u)
	return out


func test_makeup_from_paths() -> void:
	var g := _g()
	var gar := _garrison_of(g, 0, 4)
	g._refresh_garrison(g.town_centre(0))
	check(gar[0].kind == "bow" and gar[0].bow and not gar[0].axe, "base fighters are bow skirmishers")
	var mine := g.spawn_building(0, "mine", g.map.sites_of("iron")[0]["pos"], true)
	check(gar[0].axe and gar[0].kind == "axe" and gar[0].armor_level == 1, "building a mine upgrades existing fighters in place")
	var hp1 := gar[0].max_hp
	mine.level = 2
	g._refresh_all(0)
	check(gar[0].armor_level == 2 and gar[0].max_hp > hp1, "mine level raises armour and hp")
	g.spawn_building(0, "stables", g.map.sites_of("grassland")[0]["pos"], true)
	check(gar[0].kind == "knight" and gar[0].horse and gar[0].axe, "mine + stables gives knights")
	g.spawn_building(0, "shrine", g.map.sites_of("holy")[0]["pos"], true)
	var healers := 0
	for u in gar:
		if u.healer:
			healers += 1
	check(healers == 1, "shrine puts one healer per garrison")
	g.spawn_building(0, "archery_range", g.map.sites_of("hunting")[0]["pos"], true)
	var g2 := _g()
	var gar2 := _garrison_of(g2, 0, 2)
	g2.spawn_building(0, "archery_range", g2.map.sites_of("hunting")[0]["pos"], true)
	check(gar2[0].damage > Data.UNITS["bow"]["damage"], "archery range strengthens archers")


func test_support_needs_level_two() -> void:
	var g := _g()
	g.tokens[0] = 5.0
	var mine := g.spawn_building(0, "mine", g.map.sites_of("iron")[0]["pos"], true)
	var p := mine.pos + Vector2(100, 0)
	var r := g.can_place(0, "forge", p)
	check(r.begins_with("needs a Mine") or r != "", "forge refused at mine level 1: " + r)
	mine.level = 2
	var ok := ""
	for i in 16:
		ok = g.can_place(0, "forge", mine.pos + Vector2.from_angle(i * 0.4) * 110.0)
		if ok == "":
			break
	check(ok == "", "forge placeable next to a level 2 mine: " + ok)


func test_healer_heals() -> void:
	var g := _bare()
	var base := g.map.starts[0] + Vector2(0, 700)
	var tower := g.spawn_building(0, "watchtower", base, true)
	var a := g.spawn_unit(0, "bow", base)
	var h := g.spawn_unit(0, "healer", base)
	for u in [a, h]:
		u.home = tower.id
	a.slot = 0
	h.slot = 1
	tower.garrison[0] = a.id
	tower.garrison[1] = h.id
	h.heal_amount = 4.0
	a.hp = 10.0
	_run(g, 6.0)
	check(a.hp > 10.0, "healer heals nearby fighters")


func _workers_on(g: Game, id: int) -> int:
	var n := 0
	for u: Game.Unit in g.units.values():
		if u.job == id:
			n += 1
	return n


func test_priority_staffs_first() -> void:
	var g := _g()
	var a := _done(g, 0, "lumber_camp", _spot(g, "lumber_camp"))
	var b := _done(g, 0, "lumber_camp", _spot(g, "lumber_camp", 1, 200.0))
	g._assign_workers(0)
	check(_workers_on(g, a.id) >= _workers_on(g, b.id), "without priority the older camp fills first")
	g.set_priority(0, b.id, true)
	check(_workers_on(g, b.id) > 0 and _workers_on(g, a.id) == 0, "a prioritised camp is staffed before the other camp")


func test_stand_down_returns_fighters() -> void:
	var g := _g()
	var tower := _done(g, 0, "watchtower", _spot(g, "watchtower"))
	for i in 12:
		g.spawn_unit(0, "villager", g.town_centre(0).pos)
	_run(g, 40.0)
	check(tower.garrison_alive() == 3, "garrisoned before standing down")
	var vil := g.villager_count(0)
	g.set_stand_down(0, tower.id, true)
	check(tower.garrison_alive() == 0 and g.villager_count(0) == vil + 3, "stand down turns fighters back into villagers")
	_run(g, 60.0)
	check(tower.garrison_alive() == 0, "a stood-down garrison does not recruit")
	g.set_stand_down(0, tower.id, false)
	_run(g, 40.0)
	check(tower.garrison_alive() > 0, "recruiting resumes after the garrison is re-enabled")


func test_econ_upgrades() -> void:
	var g := _g()
	var house := _done(g, 0, "house", _spot(g, "house"))
	var h0 := g.housing(0)
	g.tokens[0] = 5.0
	check(g.can_upgrade(0, house.id) == "", "houses can be upgraded")
	g.upgrade(0, house.id)
	check(g.housing(0) == h0 + 4, "house level 2 houses 50% more (8 -> 12)")
	var camp := _done(g, 0, "lumber_camp", _spot(g, "lumber_camp"))
	camp.workers = Data.WORKERS_PER_BUILDING
	g._update_efficiencies(0)
	var p1 := g.wood_prod(0)
	g.upgrade(0, camp.id)
	camp.workers = Data.WORKERS_PER_BUILDING
	g._update_efficiencies(0)
	check(g.wood_prod(0) > p1 + 0.3, "camp level 2 produces more wood")


func test_regen_out_of_combat() -> void:
	var g := _g()
	var tower := _done(g, 0, "watchtower", _spot(g, "watchtower"))
	for i in 12:
		g.spawn_unit(0, "villager", g.town_centre(0).pos)
	_run(g, 40.0)
	var f: Game.Unit = g.units[tower.garrison[0]]
	f.hp = f.max_hp * 0.5
	f.last_hit = g.time
	_run(g, 3.0)
	check(f.hp <= f.max_hp * 0.5 + 0.001, "no regen right after being hit")
	_run(g, 20.0)
	check(f.hp > f.max_hp * 0.8, "fighters regain hp when out of combat")


func test_autoplay() -> void:
	var g := Game.new(11, true)
	var player := preload("res://sim/village/village_ai.gd").new(g, 0, 99)
	g.ais.append(player)
	var samples: Array[float] = []
	var t := 0.0
	var tick := 0.25
	while t < 25.0 * 60.0 and g.winner == -1:
		g.step(tick)
		t += tick
		if int(t) % 300 == 0 and absf(t - round(t)) < 0.01 and int(t) > 0:
			samples.append(g.wood_prod(0) + g.food_prod(0))
			print("t=%4ds  P0 income w%.2f f%.2f net w%.2f tok %.1f pop %d/%d bld %d | P1 income w%.2f f%.2f pop %d bld %d" % [
				int(t), g.wood_prod(0), g.food_prod(0), g.wood_net(0), g.tokens[0], g.population(0), g.housing(0),
				g.buildings_of(0).size(), g.wood_prod(1), g.food_prod(1), g.population(1), g.buildings_of(1).size()])
		if g.events.size() > 2500:
			g.drain_events()
	print("autoplay ended t=%d winner=%d" % [int(t), g.winner])
	check(g.winner in [-1, 0, 1], "autoplay finishes or times out sanely")
	check(g.buildings_of(1).size() > 5 or g.winner == 0, "rival built a base")
	var ratio := 1.0
	if samples.size() >= 2 and samples[0] > 0.0:
		ratio = samples[samples.size() - 1] / samples[0]
	print("income growth first->last sample: x%.1f" % ratio)
	check(ratio < 8.0, "economy is roughly linear (growth x%.1f)" % ratio)
