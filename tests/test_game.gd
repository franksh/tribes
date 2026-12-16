## Headless tests for the sim. Run: godot --headless --script res://tests/test_game.gd
extends SceneTree

const Game = preload("res://sim/game.gd")
const Data = preload("res://sim/data.gd")

var failures := 0


func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", what)


func _initialize() -> void:
	test_phase_cycle()
	test_building_cost_and_effects()
	test_building_rules()
	test_outpost_range_and_cost()
	test_offer_rules()
	test_winter_starvation()
	test_threat_win_and_loss()
	test_win_after_final_year()
	test_unknown_stat_rejected()
	test_content_valid()
	test_per_tag_and_names()
	test_food_cap_and_spoilage()
	test_upkeep_crowding()
	test_growth_follows_food()
	test_threat_loot_and_loss_costs()
	test_starvation_tracked()
	print("test_game: %d failure(s)" % failures)
	quit(failures)


func _to_autumn(g: Game) -> void:
	g.step(Data.GROWTH_SECONDS + 1.0)


func test_phase_cycle() -> void:
	var g := Game.new(1)
	check(g.phase == Game.Phase.GROWTH and g.year == 1, "starts in year 1 growth")
	var food0 := g.food
	g.step(10.0)
	check(g.food > food0 and g.phase_progress > 0.0, "growth accrues food")
	_to_autumn(g)
	check(g.phase == Game.Phase.AUTUMN and g.offers.size() == 3, "autumn after growth with 3 offers")
	g.step(100.0)
	check(g.phase == Game.Phase.AUTUMN, "autumn waits for a choice")
	g.choose_offer(0)
	check(g.phase == Game.Phase.WINTER and g.winter_report["year"] == 1, "choice starts winter with a report")
	g.step(Data.WINTER_SECONDS + 1.0)
	check(g.phase == Game.Phase.GROWTH and g.year == 2, "winter ends into next year")


func test_building_cost_and_effects() -> void:
	var g := Game.new(1)
	var m0 := g.materials
	var might0 := g.might()
	check(g.build("war_camp", 0), "war camp can be built")
	check(is_equal_approx(g.materials, m0 - 25.0), "war camp costs 25 materials")
	check(is_equal_approx(g.might() - might0, 6.0), "war camp adds 6 might")
	check(g.housing == Data.HOUSING_BASE + 2, "war camp adds 2 housing")
	check(g.tags.get("war", 0) == 1 and g.traditions.get("Raiders", 0) == 1, "building adds tags and tradition")
	check(not g.build("war_camp", 0), "cannot build twice in one settlement")


func test_building_rules() -> void:
	var g := Game.new(1)
	g.materials = 500.0
	check(not g.can_build("horse_corral", 0), "locked building not buildable")
	check(not g.can_build("granary", 0), "requires_tags blocks granary without fields")
	g.build("fields", 0)
	check(g.can_build("granary", 0), "granary buildable after fields")
	g.chosen_cards.append("masons_guild")
	g._recalc()
	check(g.can_build("stone_hall", 0), "card unlocks stone hall")
	check(g.building_cost("stone_hall") < 40.0, "build_cost_mult lowers cost")
	g.materials = 0.0
	check(not g.can_build("palisade", 0), "cannot build without materials")
	g.materials = 500.0
	_to_autumn(g)
	check(not g.can_build("palisade", 0), "cannot build outside growth")


func test_outpost_range_and_cost() -> void:
	var g := Game.new(3)
	g.materials = 1000.0
	var near := -1
	var far := -1
	for i in g.map.sites.size():
		if g.site_in_range(i):
			near = i if near < 0 else near
		else:
			far = i if far < 0 else far
	check(near >= 0, "some site is in range of the capital")
	if far >= 0:
		check(not g.can_found_outpost(far), "site out of range rejected")
	var c0 := g.outpost_cost()
	var m0 := g.materials
	check(g.found_outpost(near), "outpost founded")
	check(is_equal_approx(m0 - g.materials, c0), "outpost charged its cost")
	check(g.outpost_cost() > c0, "outpost cost rises")
	check(not g.can_found_outpost(near), "claimed site cannot be claimed again")
	check(g.settlements.size() == 2 and g.settlements[1]["site"] == near, "outpost settlement recorded")
	g.materials = 0.0
	var other := -1
	for i in g.map.sites.size():
		if not g.map.sites[i]["claimed"] and g.site_in_range(i):
			other = i
	if other >= 0:
		check(not g.can_found_outpost(other), "no outpost without materials")


func test_offer_rules() -> void:
	var failed := false
	for seed_value in 30:
		var g := Game.new(seed_value)
		g.chosen_cards.append_array(["fast_raids", "war_drums"] as Array[String])
		g.year = 3
		g._recalc()
		_to_autumn(g)
		var seen: Dictionary = {}
		var fresh := false
		for cid in g.offers:
			seen[cid] = true
			if cid in g.chosen_cards or Data.CARDS[cid]["rarity"] == "doctrine":
				failed = true
			if g.traditions.get(Data.CARDS[cid]["tradition"], 0) == 0:
				fresh = true
		if seen.size() != 3 or not fresh:
			failed = true
	check(not failed, "offers: 3 distinct, none chosen, no early doctrine, one new tradition")
	var doctrine_seen := false
	for seed_value in 60:
		var g := Game.new(seed_value)
		g.year = 8
		_to_autumn(g)
		for cid in g.offers:
			if Data.CARDS[cid]["rarity"] == "doctrine":
				doctrine_seen = true
	check(doctrine_seen, "doctrines can appear after year 4")


func test_winter_starvation() -> void:
	var g := Game.new(1)
	_to_autumn(g)
	g.population = 10.0
	g.food = 0.0
	g.choose_offer(0)
	check(g.winter_report["starved"] > 0 and g.population < 10.0, "no food starves people")
	check(g.food == 0.0, "food floors at zero")
	var h := Game.new(1)
	_to_autumn(h)
	h.population = 10.0
	h.food = 1000.0
	h.choose_offer(0)
	check(h.winter_report["starved"] == 0 and is_equal_approx(h.population, 10.0), "enough food, nobody starves")
	check(h.food < 1000.0, "winter eats food")


func _to_threat_year(tid: String) -> Game:
	var g := Game.new(1)
	for y in Data.THREAT_SCHEDULE:
		if Data.THREAT_SCHEDULE[y] == tid:
			g.year = y
	_to_autumn(g)
	g.offers = ["seed_corn"] as Array[String]  # neutral card, no combat stats
	g.food = 1000.0
	g.population = 20.0
	return g


func test_threat_win_and_loss() -> void:
	var g := _to_threat_year("wolves")
	g.chosen_cards.append_array(["plunder_rights", "war_drums"] as Array[String])
	g._recalc()
	g.materials = 0.0
	g.choose_offer(0)
	check(g.winter_report["threat_id"] == "wolves" and g.winter_report["won_fight"], "strong tribe beats wolves")
	check(g.winter_report["loot"] > 0.0 and g.materials > 0.0, "win pays loot")
	var l := _to_threat_year("wolves")
	var before := l.population
	l.choose_offer(0)
	check(not l.winter_report["won_fight"] and l.population < before, "weak tribe loses people to wolves")
	check(l.phase == Game.Phase.WINTER, "losing a mid-run fight is not fatal")
	var o := _to_threat_year("raiders")
	o.choose_offer(0)
	check(o.winter_report["threat_id"] == "raiders", "raiders arrive on schedule")


func test_win_after_final_year() -> void:
	var g := Game.new(1)
	g.year = Data.YEARS
	_to_autumn(g)
	g.offers = ["seed_corn"] as Array[String]  # neutral card
	g.food = 100000.0
	g.population = 140.0
	for cid: String in Data.CARDS:
		if Data.CARDS[cid]["tradition"] in ["Raiders", "Builders"] and Data.CARDS[cid]["rarity"] != "doctrine":
			g.chosen_cards.append(cid)
	g.settlements[0]["buildings"].append_array(["war_camp", "palisade", "quarry"] as Array[String])
	g._recalc()
	g.choose_offer(0)
	check(g.phase == Game.Phase.WINTER, "final fight won, winter still shown")
	g.step(Data.WINTER_SECONDS + 1.0)
	check(g.phase == Game.Phase.WON, "surviving the final year wins")
	var l := Game.new(1)
	l.year = Data.YEARS
	_to_autumn(l)
	l.food = 1000.0
	l.choose_offer(0)
	check(l.phase == Game.Phase.LOST, "losing the final war band loses the run")
	var d := Game.new(1)
	_to_autumn(d)
	d.food = 0.0
	d.population = 1.2
	d.choose_offer(0)
	check(d.phase == Game.Phase.LOST, "population dying out loses the run")


func test_unknown_stat_rejected() -> void:
	var g := Game.new(1)
	check(g.stat("no_such_stat") == 0.0 and g.bad_stats.size() == 1, "unknown stat is recorded")
	var g2 := Game.new(1)
	g2.stat("might")
	g2.stat("yield_steppe")
	check(g2.bad_stats.is_empty(), "known stats are accepted")


func test_content_valid() -> void:
	var bad := ""
	var sources: Array[Dictionary] = []
	for k in Data.BUILDINGS:
		sources.append(Data.BUILDINGS[k])
	for k in Data.CARDS:
		sources.append(Data.CARDS[k])
	for src in sources:
		if not Data.TRADITIONS.has(src["tradition"]):
			bad = "tradition " + str(src["tradition"])
		for e: Dictionary in src["effects"]:
			if not Data.is_known_stat(e["stat"]):
				bad = "stat " + str(e["stat"])
			if e["stat"] == "unlock" and not Data.BUILDINGS.has(e["building"]):
				bad = "unlock " + str(e["building"])
	for y in Data.THREAT_SCHEDULE:
		if not Data.THREATS.has(Data.THREAT_SCHEDULE[y]):
			bad = "threat " + str(y)
	check(bad == "", "content references valid stats, traditions, buildings, threats: " + bad)
	var g := Game.new(5)
	check(g.map.sites.size() >= 8 and g.map.sites.size() <= 12, "map has 8 to 12 sites")


func test_per_tag_and_names() -> void:
	var g := Game.new(1)
	check(g.people_name().contains("Foragers") and g.lifestyle() == "foragers", "starts as foragers")
	g.chosen_cards.append_array(["horse_breaking", "hit_and_run", "tamed_mares"] as Array[String])
	g._recalc()
	check(is_equal_approx(g.stat("might"), 1.0 + 2.0 * 2.0), "per_tag scales with tag count")
	check(g.people_name().begins_with("the Horse Lords of the") and g.lifestyle() == "nomadic", "herder names and lifestyle")
	g.chosen_cards.append_array(["seed_corn", "ploughs", "grain_stores", "village_elders"] as Array[String])
	g._recalc()
	check(g.lifestyle() == "settled", "farmers outweigh herders: settled")


func test_food_cap_and_spoilage() -> void:
	var g := Game.new(1)
	var base := g.food_cap()
	check(is_equal_approx(base, Data.FOOD_CAP_BASE), "base food cap")
	g.chosen_cards.append("grain_stores")
	g._recalc()
	check(is_equal_approx(g.food_cap(), base + Data.FOOD_CAP_PER_STORAGE), "storage tag raises the food cap")
	g.food = g.food_cap()
	g.step(20.0)
	check(g.food <= g.food_cap() + 0.001, "food above the cap spoils")


func test_upkeep_crowding() -> void:
	var g := Game.new(1)
	g.population = 10.0
	var per_head_small := g.food_upkeep() / 10.0
	g.population = 30.0
	check(g.food_upkeep() / 30.0 > per_head_small * 1.5, "bigger tribes eat more per head")


func test_growth_follows_food() -> void:
	var fed := Game.new(1)
	var hungry := Game.new(1)
	for g in [fed, hungry]:
		g.housing = 40
		g.population = 10.0
	fed.food = fed.food_cap()
	hungry.food = 0.0
	fed.step(10.0)
	hungry.step(10.0)
	check(fed.population - 10.0 > 3.0 * (hungry.population - 10.0), "growth is far slower when stores cannot cover winter")


func test_threat_loot_and_loss_costs() -> void:
	var w := _to_threat_year("raiders")
	w.population = 20.0
	w.chosen_cards.append_array(["war_drums", "hit_and_run"] as Array[String])
	w.settlements[0]["buildings"].append_array(["war_camp", "palisade"] as Array[String])
	w._recalc()
	w.materials = 0.0
	w.food = 200.0
	w.choose_offer(0)
	check(w.winter_report["won_fight"] and w.materials >= Data.THREATS["raiders"]["loot"]["materials"], "winning pays the threat's own loot")
	var l := _to_threat_year("raiders")
	l.food = 200.0
	var needed := l.food_upkeep()
	l.choose_offer(0)
	var expected := (200.0 - needed) * (1.0 - Data.THREATS["raiders"]["loss_food"])
	check(not l.winter_report["won_fight"] and absf(l.food - expected) < 1.0, "losing a fight plunders the food stores")


func test_starvation_tracked() -> void:
	var g := _to_threat_year("wolves")
	g.year = 1
	g.food = 0.0
	g.choose_offer(0)
	check(g.starved_total > 0 and g.starved_total == g.winter_report["starved"], "starved_total counts famine deaths")
