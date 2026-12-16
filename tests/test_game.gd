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
	test_phase_flow_and_founding_schedule()
	test_actions_limit_and_end_spring()
	test_build_rules()
	test_upgrade_rules()
	test_outpost_slot_is_one()
	test_link_graph_foundability()
	test_map_connectivity_many_seeds()
	test_pillar_breakdown_sums()
	test_card_per_keyword()
	test_card_per_site_and_site_mult()
	test_card_weight_and_growth_stats()
	test_unknown_stat_recorded()
	test_unlock_card_gates_building()
	test_offer_rules()
	test_offer_reasons()
	test_hybrid_epic_gating()
	test_giants_ruins_myth_gate()
	test_bonus_pick_after_major()
	test_winter_weights_and_pop_loss()
	test_winter_pass_costs_nothing()
	test_lose_final_winter()
	test_lose_at_zero_population()
	test_win_after_final()
	test_growth_report_adds_up()
	test_major_winters_shuffle_per_seed()
	test_people_name_and_timeline()
	test_content_valid()
	print("test_game: %d failure(s)" % failures)
	quit(failures)


# --- Helpers ---

func _spring(seed_value := 1) -> Game:
	var g := Game.new(seed_value)
	g.found(g.foundable_sites()[0])
	return g


## Plays one full year doing nothing special, from SPRING to the next SPRING (or end).
func _next_year(g: Game) -> void:
	g.end_spring()
	g.choose_offer(0)
	if not g.bonus_offers.is_empty():
		g.choose_bonus(0)
	g.continue_year()
	if g.phase == Game.Phase.FOUNDING:
		g.found(g.foundable_sites()[0])


func _to_year(g: Game, y: int) -> void:
	g.population = 9999
	while g.year < y:
		_next_year(g)


## Puts the game in AUTUMN of the given year with chosen card ids granted.
func _autumn_of(y: int, cards: Array[String] = [], seed_value := 1) -> Game:
	var g := _spring(seed_value)
	_to_year(g, y)
	g.cards.append_array(cards)
	g.end_spring()
	return g


func _give(g: Game, building: String, settlement := 0, level := 1) -> void:
	g.settlements[settlement]["slots"].append({"building": building, "level": level})


func _site_index(g: Game, kind: String) -> int:
	for i in g.map.sites.size():
		if g.map.sites[i]["kind"] == kind:
			return i
	return -1


# --- Tests ---

func test_phase_flow_and_founding_schedule() -> void:
	var g := Game.new(3)
	check(g.phase == Game.Phase.FOUNDING and g.year == 1, "run starts in FOUNDING in year 1")
	check(not g.found(-5) and g.phase == Game.Phase.FOUNDING, "founding an invalid site is refused")
	g.found(g.foundable_sites()[0])
	check(g.phase == Game.Phase.SPRING and g.settlements.size() == 2, "founding leads to SPRING with an outpost")
	check(g.actions_left == Data.ACTIONS_PER_SPRING, "spring starts with full actions")
	g.population = 9999
	var founding_years: Array[int] = [1]
	while g.phase != Game.Phase.WON and g.phase != Game.Phase.LOST:
		g.end_spring()
		check(g.phase == Game.Phase.AUTUMN and g.offers.size() == 3, "autumn has 3 offers")
		g.choose_offer(0)
		check(g.phase == Game.Phase.WINTER, "choosing a card resolves winter")
		if not g.bonus_offers.is_empty():
			check(not g.continue_year(), "continue is refused while a bonus pick is pending")
			g.choose_bonus(0)
		g.population = 9999
		g.continue_year()
		if g.phase == Game.Phase.FOUNDING:
			founding_years.append(g.year)
			g.found(g.foundable_sites()[0])
	check(founding_years == [1, 4, 7, 10], "foundings happen in years 1, 4, 7, 10 (got %s)" % [founding_years])
	check(g.settlements.size() == 5, "four outposts by the end")
	check(g.phase == Game.Phase.WON or g.phase == Game.Phase.LOST, "the run ends in WON or LOST after year 12")
	check(g.bad_stats.is_empty(), "a full run asks for no unknown stats")


func test_actions_limit_and_end_spring() -> void:
	var g := _spring()
	check(g.build("granary", 0) and g.build("barracks", 0) and g.build("temple", 0), "three actions spend")
	check(g.actions_left == 0, "actions_left reaches 0")
	check(not g.build("smithy", 0), "no fourth action")
	check(g.phase == Game.Phase.SPRING, "spring does not auto-advance at 0 actions")
	check(g.end_spring() and g.phase == Game.Phase.AUTUMN, "end_spring moves to autumn")
	check(not g.build("smithy", 0), "no building in autumn")
	var h := _spring()
	check(h.end_spring() and h.phase == Game.Phase.AUTUMN, "end_spring works with actions unspent")


func test_build_rules() -> void:
	var g := _spring()
	check(g.build("granary", 0), "build granary in capital")
	check(not g.build("granary", 0), "one of each building per settlement")
	check("granary" not in g.buildable(0), "built building leaves the list")
	check(not g.build("quarry", 0), "site-only building is refused in the capital")
	check(not g.build("bronze_foundry", 0), "locked building is refused")
	check(not g.build("granary", 9), "bad settlement index is refused")
	var h := _spring()
	h.actions_left = 99
	var built := 0
	for id in h.buildable(0):
		if h.build(id, 0):
			built += 1
	check(built == Data.CAPITAL_SLOTS and h.buildable(0).is_empty(), "capital holds exactly %d buildings" % Data.CAPITAL_SLOTS)


func test_upgrade_rules() -> void:
	var g := _spring()
	g.build("granary", 0)
	check(g.can_upgrade(0, 0), "level 1 can upgrade")
	check(g.upgrade(0, 0) and g.upgrade(0, 0), "two upgrades")
	check(g.settlements[0]["slots"][0]["level"] == 3 and not g.can_upgrade(0, 0), "level caps at III")
	check(g.actions_left == 0, "build plus two upgrades used 3 actions")
	check(not g.can_upgrade(0, 5), "bad slot cannot upgrade")


func test_outpost_slot_is_one() -> void:
	var g := _spring()
	var kind: String = g.map.sites[g.settlements[1]["site"]]["kind"]
	var options := g.buildable(1)
	check(not options.is_empty(), "outpost on %s offers buildings" % kind)
	for id in options:
		check(kind in Data.BUILDINGS[id]["where"], "%s fits %s" % [id, kind])
	g.build(options[0], 1)
	check(g.buildable(1).is_empty() and g.slot_capacity(1) == 1, "an outpost has one slot")


func test_link_graph_foundability() -> void:
	var g := Game.new(5)
	var first := g.foundable_sites()
	check(first.size() == 4 and first == g.map.capital_links, "only ring 1 is foundable at the start")
	for i in first:
		check(g.map.sites[i]["ring"] == 1, "capital links reach ring 1 only")
	var ring2 := -1
	for i in g.map.sites.size():
		if g.map.sites[i]["ring"] == 2:
			ring2 = i
			break
	check(ring2 not in first, "ring 2 is not foundable before a link is held")
	var linked: int = g.map.sites[ring2]["neighbors"][0]
	g.map.sites[linked]["claimed"] = true
	check(ring2 in g.foundable_sites(), "a site linked to a claimed site becomes foundable")
	check(linked not in g.foundable_sites(), "claimed sites are not foundable")


func test_map_connectivity_many_seeds() -> void:
	for s in 60:
		var m := Game.RegionMap.new(s)
		check(m.reachable_from_capital().size() == m.sites.size(), "seed %d: every site reachable from the capital" % s)
		var rings := {1: 0, 2: 0, 3: 0}
		var wonders := {}
		for site in m.sites:
			rings[site["ring"]] += 1
			if site["ring"] == 3:
				check(not wonders.has(site["kind"]), "seed %d: wonders are unique" % s)
				wonders[site["kind"]] = true
			check(m.terrain_at(site["cell"]) != Game.RegionMap.Terrain.WATER, "seed %d: sites sit on land" % s)
		check(rings == {1: 4, 2: 6, 3: 3}, "seed %d: ring sizes 4/6/3" % s)
		for site in m.sites:
			check(m.in_bounds(site["cell"]), "seed %d: site in bounds" % s)


func test_pillar_breakdown_sums() -> void:
	var g := _spring()
	_give(g, "smithy")
	g.cards.append_array(["flint_knappers", "stored_grain"] as Array[String])
	for p in Data.PILLARS:
		var total := 0.0
		for part in g.pillar_breakdown(p):
			total += part["amount"]
		check(absf(total - g.pillar(p)) < 0.001, "%s breakdown sums to the pillar" % p)
	check(g.pillar("might") >= 1.0, "capital gives a base of 1 to each pillar")


func _force_outpost(g: Game, kind: String) -> void:
	var i := _site_index(g, kind)
	g.map.sites[i]["claimed"] = true
	g.settlements.append({"kind": "outpost", "site": i, "cell": g.map.sites[i]["cell"], "slots": [] as Array[Dictionary]})


func test_card_per_keyword() -> void:
	var g := _spring()
	_give(g, "stonecutters", 0, 2)
	_give(g, "megalith", 0, 1)
	var before := g.pillar("craft")
	g.cards.append("flint_knappers")
	check(absf(g.pillar("craft") - before - 3.0) < 0.001, "per_keyword counts building levels (2 + 1 = +3 Craft)")
	check(g.keyword_count("Stone") == 2 and g.keyword_members("Stone").size() == 2, "keyword_count counts buildings")
	check(g.keyword_levels("Stone") == 3, "keyword_levels sums levels")


func test_card_per_site_and_site_mult() -> void:
	var g := _spring()
	_force_outpost(g, "iron_hills")
	_force_outpost(g, "river")
	var craft := g.pillar("craft")
	var plenty := g.pillar("plenty")
	g.cards.append("hill_prospectors")
	check(absf(g.pillar("craft") - craft - 3.0) < 0.001, "site_mult doubles Iron Hills output (+3)")
	g.cards.append("river_blessing")
	check(g.pillar("plenty") - plenty >= 2.0 - 0.001, "per_site adds per held river outpost")
	var found_mult := false
	for part in g.pillar_breakdown("craft"):
		found_mult = found_mult or (part["source"] == "Iron Hills" and absf(part["amount"] - 6.0) < 0.001)
	check(found_mult, "breakdown shows the doubled site amount")


func test_card_weight_and_growth_stats() -> void:
	var g := _spring()
	var base := g.winter_weights("hungry")
	g.cards.append("stored_grain")
	var after := g.winter_weights("hungry")
	check(after["plenty"] == base["plenty"] + 1.0 and after["might"] == base["might"], "weight_plenty_in_hungry changes only that pillar and winter")
	check(g.winter_weights("mild")["plenty"] == 1.0, "winter-specific weight does not leak into other winters")
	g.cards.append("elders_counsel")
	check(absf(g.winter_weights("mild")["faith"] - 1.5) < 0.001, "weight_<pillar> applies to every winter")
	var h := _spring()
	_give(h, "temple", 0, 3)
	_give(h, "oracle", 0, 3)
	var plain := _faith_growth(h)
	h.cards.append("pilgrim_roads")
	check(_faith_growth(h) >= plain * 2 - 1, "growth_faith doubles pilgrims (%d -> %d)" % [plain, _faith_growth(h)])


func _faith_growth(g: Game) -> int:
	for part in g._growth()["parts"]:
		if part["pillar"] == "faith":
			return part["amount"]
	return 0


func test_unknown_stat_recorded() -> void:
	var g := _spring()
	check(g.stat("bogus_stat") == 0.0 and "bogus_stat" in g.bad_stats, "unknown stats are recorded, not fatal")


func test_unlock_card_gates_building() -> void:
	var g := _spring()
	check("bronze_foundry" not in g.buildable(0), "bronze foundry is locked at the start")
	g.cards.append("bronze_working")
	check("bronze_foundry" in g.buildable(0), "its card unlocks it")


func test_offer_rules() -> void:
	for s in 25:
		var g := _autumn_of(3 + s % 6, [], s)
		check(g.offers.size() == 3 and g.offer_reasons.size() == 3, "seed %d: three offers with reasons" % s)
		var uniq := {}
		var top := g.dominant_pillars()[0]
		var off_top := false
		for id in g.offers:
			uniq[id] = true
			off_top = off_top or Data.CARDS[id]["pillar"] != top
			check(g.requirements_met(Data.CARDS[id].get("requires", {})), "offered %s meets its requirements" % id)
		check(uniq.size() == 3, "offers are distinct")
		check(off_top, "at least one offer is outside the strongest pillar")
	var h := _autumn_of(3, ["flint_knappers"])
	var n := h.cards.size()
	check("flint_knappers" not in h.offers, "owned cards are not offered again")
	h.choose_offer(0)
	check(h.cards.size() == n + 1, "choosing adds the card")


func test_offer_reasons() -> void:
	var g := _spring()
	_give(g, "stonecutters")
	check(g.offer_reason("flint_knappers") == "you own 1 Stone building", "keyword reason: %s" % g.offer_reason("flint_knappers"))
	_force_outpost(g, "river")
	check(g.offer_reason("river_blessing") == "you hold Silver River", "site reason")
	_give(g, "barracks", 0, 3)
	check(g.offer_reason("war_dances") == "Might is your strongest pillar", "top pillar reason: %s" % g.offer_reason("war_dances"))
	check(g.offer_reason("first_tools") == "a new path", "off-pillar reason")


func test_hybrid_epic_gating() -> void:
	var g := _spring()
	check("jewelled_warbands" not in g._pool(false), "epic is not offered without both pillars")
	for s in 40:
		var h := _autumn_of(2 + s % 8, [], s)
		check("jewelled_warbands" not in h.offers and "harvest_gods" not in h.offers, "seed %d: ungated epics never appear" % s)
	_give(g, "barracks", 0, 3)
	_give(g, "herd_pens", 0, 3)
	_give(g, "smithy", 0, 3)
	_give(g, "stonecutters", 0, 3)
	check(g.requirements_met(Data.CARDS["jewelled_warbands"]["requires"]), "Might 8 and Craft 8 unlock Jewelled Warbands")
	check("jewelled_warbands" in g._pool(false), "now it is in the offer pool")
	check(g.offer_reason("jewelled_warbands") == "you hold Might and Craft", "epic reason names both pillars")
	var seen := 0
	for s in 30:
		g.rng.seed = s
		g.end_spring()
		if "jewelled_warbands" in g.offers:
			seen += 1
		g.phase = Game.Phase.SPRING
	check(seen >= 8, "an eligible epic is offered often (%d/30)" % seen)


func test_giants_ruins_myth_gate() -> void:
	var g := _spring()
	check("giants_foundations" not in g._pool(false), "myth card needs the Giants' Ruins")
	_force_outpost(g, "giants_ruins")
	check("giants_foundations" in g._pool(false), "holding the Giants' Ruins unlocks it")
	check(g.offer_reason("giants_foundations") == "you hold Giants' Ruins", "myth reason")
	_give(g, "stonecutters", 0, 2)
	var might := g.pillar("might")
	g.cards.append("giants_foundations")
	check(absf(g.pillar("might") - might - 4.0 - 3.0) < 0.001, "Stone gives +2 Might per level and the ruins double (+4 +3)")


func _strong(g: Game) -> void:
	_give(g, "barracks", 0, 3)
	_give(g, "herd_pens", 0, 3)
	_give(g, "smithy", 0, 3)
	_give(g, "temple", 0, 3)


func test_bonus_pick_after_major() -> void:
	var g := _spring()
	_to_year(g, 3)
	_strong(g)
	g.end_spring()
	g.choose_offer(0)
	check(g.winter_report["passed"] and Data.WINTERS[g.winter_report["winter_id"]]["major"], "year 3 is a major winter and a strong tribe passes")
	check(g.bonus_offers.size() == 3, "passing a major winter offers a bonus pick")
	for id in g.bonus_offers:
		check(Data.CARDS[id]["rarity"] != "common", "bonus cards are rare or better")
	var n := g.cards.size()
	check(g.choose_bonus(1) and g.cards.size() == n + 1 and g.bonus_offers.is_empty(), "choose_bonus adds a card")
	check(g.continue_year() and g.phase == Game.Phase.FOUNDING and g.year == 4, "then year 4 begins with a founding")
	var f := _autumn_of(3)
	f.choose_offer(0)
	check(not f.winter_report["passed"] and f.bonus_offers.is_empty(), "failing a major winter gives no bonus")
	var m := _autumn_of(2)
	m.choose_offer(0)
	check(m.bonus_offers.is_empty(), "minor winters give no bonus")


func test_winter_weights_and_pop_loss() -> void:
	var g := _autumn_of(3)
	var before := g.population
	g.choose_offer(0)
	var r: Dictionary = g.winter_report
	var base: Dictionary = Data.WINTERS[r["winter_id"]]["weights"]
	check(base.values().has(2.0) and base.values().has(0.5), "a major winter has a favoured and an opposed pillar")
	for p in Data.PILLARS:
		check(r["weights"][p] == base[p], "%s weight comes from the winter" % p)
	var sum := 0.0
	for p in Data.PILLARS:
		sum += r["contributions"][p]
	check(absf(sum - r["score"]) < 0.001, "contributions add up to the score")
	check(not r["passed"] and r["pop_lost"] == ceili((r["needed"] - r["score"]) * Data.LOSS_PER_POINT), "loss is the shortfall scaled")
	check(g.population == before - r["pop_lost"], "population drops by pop_lost")
	check(r["name"] == Data.WINTERS[g.winter_for_year(3)]["name"] and r["year"] == 3, "report names the winter")
	check(r["needed"] == Data.MAJOR_STRENGTH[3], "major strength belongs to the year slot")


func test_winter_pass_costs_nothing() -> void:
	var g := _autumn_of(1)
	var before := g.population
	g.choose_offer(0)
	check(g.winter_report["passed"] and g.winter_report["pop_lost"] == 0 and g.population == before, "an easy winter passes for free")


func test_lose_final_winter() -> void:
	var g := _autumn_of(12)
	g.choose_offer(0)
	check(not g.winter_report["passed"] and g.winter_report["year"] == 12, "do-nothing fails the final winter")
	check(g.population > 0 and g.continue_year() and g.phase == Game.Phase.LOST, "failing the final threat loses even with people left")


func test_lose_at_zero_population() -> void:
	var g := _autumn_of(3)
	g.population = 1
	g.choose_offer(0)
	check(g.population == 0 and g.phase == Game.Phase.WINTER, "winter report shows before the end")
	g.continue_year()
	check(g.phase == Game.Phase.LOST, "population 0 loses")


func test_win_after_final() -> void:
	var g := _autumn_of(12)
	for b in ["temple", "oracle", "megalith", "smithy", "bronze_foundry", "stonecutters"]:
		_give(g, b, 0, 3)
	g.cards.assign(Data.CARDS.keys())
	g.choose_offer(0)
	check(g.winter_report["passed"], "a stacked tribe passes the final winter (%.1f vs %.1f)" % [g.winter_report["score"], g.winter_report["needed"]])
	g.continue_year()
	check(g.phase == Game.Phase.WON, "passing year 12 wins")


func test_growth_report_adds_up() -> void:
	var g := _spring()
	_strong(g)
	g.cards.assign(Data.CARDS.keys())
	var rep := g._growth()
	var sum := 0
	for part in rep["parts"]:
		sum += part["amount"]
		check(part["text"] != "", "each growth part has text")
	check(sum == rep["total"] and rep["total"] >= 2, "growth parts add up to the total (%d)" % rep["total"])
	var first := Game.new(2)
	first.found(first.foundable_sites()[0])
	check(first.growth_report.has("total") and first.population == Data.START_POP + first.growth_report["total"], "entering spring applies growth once")


func test_major_winters_shuffle_per_seed() -> void:
	var orders := {}
	for s in 20:
		var g := Game.new(s)
		var ids: Array = []
		for y in [3, 6, 9, 12]:
			ids.append(g.winter_for_year(y))
		var sorted_ids := ids.duplicate()
		sorted_ids.sort()
		check(sorted_ids == ["famine", "long_night", "tyrant", "wolves"], "seed %d: majors are a permutation of the four" % s)
		orders[str(ids)] = true
		for y in [1, 2, 4, 5, 7, 8, 10, 11]:
			check(g.winter_for_year(y) == Data.SCHEDULE[y], "minor winters stay fixed")
		check(Game.new(s).timeline() == g.timeline(), "same seed, same schedule")
	check(orders.size() > 4, "different seeds order the majors differently")


func test_people_name_and_timeline() -> void:
	var g := Game.new(4)
	check(g.people_name().ends_with("of the First Camp"), "no outposts: first camp")
	g.found(g.foundable_sites()[0])
	_give(g, "barracks", 0, 3)
	_give(g, "herd_pens", 0, 3)
	_give(g, "smithy", 0, 3)
	_give(g, "stonecutters", 0, 3)
	check(g.people_name().begins_with("Bronze Smiths of "), "might and craft make Bronze Smiths: %s" % g.people_name())
	_force_outpost(g, "gold_seam")
	check(g.people_name().ends_with("the Gold Seam"), "the highest ring held names the place")
	var t := g.timeline()
	var majors: Array[int] = []
	var foundings: Array[int] = []
	for e in t:
		if e["major"]:
			majors.append(e["year"])
		if e["founding_after"]:
			foundings.append(e["year"])
	check(t.size() == 12 and majors == [3, 6, 9, 12] and foundings == [3, 6, 9], "timeline: majors 3/6/9/12, foundings after 3/6/9")
	check(g.next_founding_year() == 4, "next founding after year 1 is year 4")


func test_content_valid() -> void:
	var kw := Data.KEYWORDS
	var rarity := {"common": 0, "rare": 0, "epic": 0}
	var re := RegEx.create_from_string("\\[kw\\](.*?)\\[/kw\\]")
	for id in Data.CARDS:
		var c: Dictionary = Data.CARDS[id]
		rarity[c["rarity"]] += 1
		check(c["pillar"] == "" or c["pillar"] in Data.PILLARS, "%s: pillar affinity valid" % id)
		check(c["text"].length() > 10, "%s: has text" % id)
		for e in c["effects"]:
			check(Data.stat_valid(e["stat"]), "%s: stat %s resolves" % [id, e["stat"]])
			if e.has("per_keyword"):
				check(e["per_keyword"] in kw, "%s: per_keyword resolves" % id)
				check(("[kw]%s[/kw]" % e["per_keyword"]) in c["text"], "%s: text marks keyword %s" % [id, e["per_keyword"]])
			if e.has("per_site"):
				check(Data.SITE_KINDS.has(e["per_site"]), "%s: per_site resolves" % id)
			if e["stat"] == "unlock":
				check(Data.BUILDINGS.has(e["building"]) and Data.BUILDINGS[e["building"]]["requires"] == id, "%s: unlock matches building.requires" % id)
		for m in re.search_all(c["text"]):
			check(m.get_string(1) in kw, "%s: marked [kw] is a keyword" % id)
		if c.has("keyword"):
			check(c["keyword"] in kw, "%s: keyword affinity valid" % id)
		if c.has("site"):
			check(Data.SITE_KINDS.has(c["site"]), "%s: site affinity valid" % id)
		var req: Dictionary = c.get("requires", {})
		for k in req:
			check(k in Data.PILLARS or k in ["keyword", "site", "count"], "%s: requirement key %s" % [id, k])
		if c["rarity"] == "epic":
			check(not req.is_empty(), "%s: epics are gated" % id)
	check(Data.CARDS.size() >= 34 and rarity["common"] >= 18 and rarity["rare"] >= 9 and rarity["epic"] >= 4, "card mix %s" % [rarity])
	var settable := {}
	for id in Data.BUILDINGS:
		var b: Dictionary = Data.BUILDINGS[id]
		check(b["keyword"] in kw, "%s: keyword valid" % id)
		check(b["levels"].size() == 3, "%s: three levels" % id)
		var last := 0.0
		for lv in b["levels"]:
			var tot := 0.0
			for p in lv["pillars"]:
				check(p in Data.PILLARS, "%s: level pillar valid" % id)
				tot += lv["pillars"][p]
			check(tot > last, "%s: levels strictly improve" % id)
			last = tot
		check(b["requires"] == "" or Data.CARDS.has(b["requires"]), "%s: requires resolves" % id)
		for w in b["where"]:
			check(w == "capital" or Data.SITE_KINDS.has(w), "%s: where %s resolves" % [id, w])
			if w != "capital":
				check(id in Data.SITE_KINDS[w]["outpost_buildings"], "%s listed by site %s" % [id, w])
		settable[id] = true
	for k in Data.SITE_KINDS:
		var info: Dictionary = Data.SITE_KINDS[k]
		check(not info["outpost_buildings"].is_empty(), "%s: has outpost buildings" % k)
		for b in info["outpost_buildings"]:
			check(Data.BUILDINGS.has(b) and k in Data.BUILDINGS[b]["where"], "%s: building %s fits" % [k, b])
		for p in info["pillars"]:
			check(p in Data.PILLARS, "%s: site pillar valid" % k)
	for k in kw:
		var n := 0
		for id in Data.BUILDINGS:
			n += 1 if Data.BUILDINGS[id]["keyword"] == k else 0
		check(n >= 2, "keyword %s has buildings" % k)
	check(Data.SCHEDULE.size() == 12, "schedule covers 12 years")
	for y in Data.SCHEDULE:
		var w: Dictionary = Data.WINTERS[Data.SCHEDULE[y]]
		check(w["major"] == (y % 3 == 0), "year %d: major only at 3/6/9/12" % y)
	for id in Data.WINTERS:
		for p in Data.PILLARS:
			check(Data.WINTERS[id]["weights"][p] in [0.5, 1.0, 2.0], "%s: weight for %s" % [id, p])
	for a in Data.PILLARS:
		for b in Data.PILLARS:
			if a < b:
				check(Data.PEOPLE_PAIR.has("%s|%s" % [a, b]), "people name for %s|%s" % [a, b])
