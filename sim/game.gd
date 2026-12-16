## The whole run state and rules. No nodes, rendering or input.
extends RefCounted

const Data = preload("res://sim/data.gd")
const RegionMap = preload("res://sim/region_map.gd")

enum Phase { GROWTH, AUTUMN, WINTER, WON, LOST }

var rng := RandomNumberGenerator.new()
var year := 1
var phase: int = Phase.GROWTH
var phase_progress := 0.0
var food := Data.START_FOOD
var materials := Data.START_MATERIALS
var faith := 0.0
var population := Data.START_POP
var housing := Data.HOUSING_BASE
var map: RegionMap
var settlements: Array[Dictionary] = []
var tags: Dictionary = {}
var traditions: Dictionary = {}
var chosen_cards: Array[String] = []
var offers: Array[String] = []
var winter_report: Dictionary = {}
@warning_ignore("shadowed_global_identifier")  # name is part of the view contract
var log: Array[String] = []
var unlocked: Dictionary = {}
var starved_total := 0  # people lost to famine over the whole run
var bad_stats: Array[String] = []  # unknown stat names asked of stat(), a bug if non-empty

var _phase_time := 0.0
var _effects: Array[Dictionary] = []


func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value
	map = RegionMap.new(seed_value)
	settlements.append({"kind": "capital", "site": -1, "cell": map.capital, "buildings": [] as Array[String]})
	_recalc()
	_log("A small band settles near %s." % _region_name())


# --- Modifier system ---

func stat(stat_name: String) -> float:
	if not Data.is_known_stat(stat_name):
		bad_stats.append(stat_name)
		return 0.0
	var total := 0.0
	for e in _effects:
		if e["stat"] != stat_name:
			continue
		var amount: float = e.get("add", 0.0)
		if e.has("per_tag"):
			amount *= float(tags.get(e["per_tag"], 0))
		total += amount
	return total


## Rebuilds tags, traditions, unlocks, effects and housing from buildings and cards.
func _recalc() -> void:
	tags.clear()
	traditions.clear()
	unlocked.clear()
	_effects.clear()
	var sources: Array[Dictionary] = []
	for s in settlements:
		for bid: String in s["buildings"]:
			sources.append(Data.BUILDINGS[bid])
	for cid in chosen_cards:
		sources.append(Data.CARDS[cid])
	for src in sources:
		var trad: String = src["tradition"]
		traditions[trad] = int(traditions.get(trad, 0)) + 1
		for t: String in src["tags"]:
			tags[t] = int(tags.get(t, 0)) + 1
		for e: Dictionary in src["effects"]:
			_effects.append(e)
			if e["stat"] == "unlock":
				unlocked[e["building"]] = true
	housing = Data.HOUSING_BASE + int(stat("housing"))


# --- Queries ---

func production() -> Dictionary:
	var f := Data.FORAGE_FOOD + stat("food_flat")
	var m := Data.FORAGE_MATERIALS + stat("materials_flat")
	for s in settlements:
		if s["site"] < 0:
			continue
		var site: Dictionary = map.sites[s["site"]]
		var kind: String = site["kind"]
		var info: Dictionary = Data.SITE_KINDS[kind]
		var k := float(site["richness"]) * (1.0 + stat("yield_" + kind))
		f += float(info["food"]) * k
		m += float(info["materials"]) * k
	var workers := Data.WORKER_BASE + Data.WORKER_PER_POP * population
	return {
		"food": f * workers * (1.0 + stat("food_mult")),
		"materials": m * workers * (1.0 + stat("materials_mult")),
	}


## Most food the stores can hold; the rest spoils. Storage-tagged buildings and cards raise it.
func food_cap() -> float:
	return Data.FOOD_CAP_BASE + Data.FOOD_CAP_PER_STORAGE * float(tags.get("storage", 0))


func food_upkeep() -> float:
	return population * Data.UPKEEP_PER_POP * (1.0 + population / Data.UPKEEP_CROWDING) * maxf(0.2, 1.0 + stat("upkeep_mult"))


func might() -> float:
	return maxf(0.0, population * Data.MIGHT_PER_POP + stat("might"))


func defence() -> float:
	return maxf(0.0, Data.DEFENCE_BASE + stat("defence"))


func threat_for_year(y: int) -> String:
	return Data.THREAT_SCHEDULE.get(y, "")


func upcoming_threats() -> Array:
	var out: Array = []
	var from := year + 1 if phase == Phase.WINTER else year
	for y in range(from, Data.YEARS + 1):
		var id := threat_for_year(y)
		if id != "":
			out.append({"year": y, "id": id})
	return out


func building_cost(building_id: String) -> float:
	var base: float = Data.BUILDINGS[building_id]["cost"]["materials"]
	return base * maxf(0.3, 1.0 + stat("build_cost_mult"))


func can_build(building_id: String, settlement_idx: int) -> bool:
	if phase != Phase.GROWTH or not Data.BUILDINGS.has(building_id):
		return false
	if settlement_idx < 0 or settlement_idx >= settlements.size():
		return false
	var b: Dictionary = Data.BUILDINGS[building_id]
	var s := settlements[settlement_idx]
	var is_capital: bool = s["kind"] == "capital"
	var where: String = b["where"]
	if where == "capital" and not is_capital:
		return false
	if where == "outpost" and is_capital:
		return false
	if building_id in s["buildings"]:
		return false
	if s["buildings"].size() >= (Data.CAPITAL_SLOTS if is_capital else Data.OUTPOST_SLOTS):
		return false
	if b.get("locked", false) and not unlocked.has(building_id):
		return false
	var req: Dictionary = b.get("requires_tags", {})
	for t: String in req:
		if int(tags.get(t, 0)) < int(req[t]):
			return false
	return materials >= building_cost(building_id)


func buildable(settlement_idx: int) -> Array[String]:
	var out: Array[String] = []
	for bid: String in Data.BUILDINGS:
		if can_build(bid, settlement_idx):
			out.append(bid)
	return out


func outpost_count() -> int:
	return settlements.size() - 1


func outpost_cost() -> float:
	var c := Data.OUTPOST_BASE_COST * (1.0 + Data.OUTPOST_COST_STEP * outpost_count())
	return c * maxf(0.3, 1.0 + stat("outpost_cost_mult"))


func site_in_range(site_idx: int) -> bool:
	var cell: Vector2i = map.sites[site_idx]["cell"]
	for s in settlements:
		if Vector2(cell - (s["cell"] as Vector2i)).length() <= Data.OUTPOST_RANGE:
			return true
	return false


func can_found_outpost(site_idx: int) -> bool:
	if phase != Phase.GROWTH or site_idx < 0 or site_idx >= map.sites.size():
		return false
	if map.sites[site_idx]["claimed"] or not site_in_range(site_idx):
		return false
	return materials >= outpost_cost()


func lifestyle() -> String:
	var wander := int(traditions.get("Herders", 0)) + int(traditions.get("Raiders", 0))
	var settled := int(traditions.get("Farmers", 0)) + int(traditions.get("Builders", 0))
	if wander + settled == 0:
		return "foragers"
	return "nomadic" if wander > settled else "settled"


func people_name() -> String:
	var ranked: Array = []
	for t: String in Data.TRADITIONS:
		if int(traditions.get(t, 0)) > 0:
			ranked.append(t)
	if ranked.is_empty():
		return "the Wandering Foragers of %s" % _region_name()
	ranked.sort_custom(func(a: String, b: String) -> bool: return int(traditions[a]) > int(traditions[b]))
	var title: String = Data.PEOPLE_SOLO[ranked[0]]
	if ranked.size() > 1 and float(traditions[ranked[1]]) >= 0.6 * float(traditions[ranked[0]]):
		var pair: Array = [ranked[0], ranked[1]]
		pair.sort()
		title = Data.PEOPLE_PAIR["|".join(pair)]
	return "the %s of the %s" % [title, _region_name()]


func _region_name() -> String:
	var votes: Dictionary = {}
	var radius := 8
	for y in range(map.capital.y - radius, map.capital.y + radius + 1):
		for x in range(map.capital.x - radius, map.capital.x + radius + 1):
			var c := Vector2i(x, y)
			if map.in_bounds(c):
				var key := _terrain_key(map.terrain_at(c))
				if key != "":
					votes[key] = int(votes.get(key, 0)) + 1
	for s in settlements:
		if s["site"] >= 0:
			var kind: String = map.sites[s["site"]]["kind"]
			votes[kind] = int(votes.get(kind, 0)) + 25
	var best := "grass"
	var best_n := -1
	for key: String in votes:
		# Plain grass is the default, so other terrain wins on a lower count.
		var n := int(votes[key]) * (1 if key == "grass" else 2)
		if n > best_n:
			best_n = n
			best = key
	return Data.REGION_NAMES[best]


func _terrain_key(t: int) -> String:
	match t:
		RegionMap.Terrain.GRASS: return "grass"
		RegionMap.Terrain.FOREST: return "forest"
		RegionMap.Terrain.HILLS: return "hills"
		RegionMap.Terrain.STEPPE: return "steppe"
		RegionMap.Terrain.MOUNTAIN: return "mountain"
		RegionMap.Terrain.SAND: return "sand"
	return ""


# --- Actions ---

func build(building_id: String, settlement_idx: int) -> bool:
	if not can_build(building_id, settlement_idx):
		return false
	materials -= building_cost(building_id)
	settlements[settlement_idx]["buildings"].append(building_id)
	_recalc()
	_log("Built %s." % Data.BUILDINGS[building_id]["name"])
	return true


func found_outpost(site_idx: int) -> bool:
	if not can_found_outpost(site_idx):
		return false
	materials -= outpost_cost()
	var site: Dictionary = map.sites[site_idx]
	site["claimed"] = true
	settlements.append({"kind": "outpost", "site": site_idx, "cell": site["cell"], "buildings": [] as Array[String]})
	_recalc()
	_log("Founded an outpost on the %s." % Data.SITE_KINDS[site["kind"]]["name"].to_lower())
	return true


func choose_offer(i: int) -> void:
	if phase != Phase.AUTUMN or i < 0 or i >= offers.size():
		return
	var cid := offers[i]
	chosen_cards.append(cid)
	_recalc()
	_log("Adopted %s." % Data.CARDS[cid]["name"])
	offers.clear()
	_resolve_winter()


func skip_phase() -> void:
	if phase == Phase.GROWTH:
		_begin_autumn()
	elif phase == Phase.WINTER:
		_end_winter()


func step(dt: float) -> void:
	if phase == Phase.GROWTH:
		var d := minf(dt, Data.GROWTH_SECONDS - _phase_time)
		_grow(d)
		_phase_time += d
		phase_progress = _phase_time / Data.GROWTH_SECONDS
		if _phase_time >= Data.GROWTH_SECONDS:
			_begin_autumn()
	elif phase == Phase.WINTER:
		_phase_time += dt
		phase_progress = minf(1.0, _phase_time / Data.WINTER_SECONDS)
		if _phase_time >= Data.WINTER_SECONDS:
			_end_winter()


# --- Internals ---

func _grow(dt: float) -> void:
	var p := production()
	food = minf(food + p["food"] * dt, maxf(food, food_cap()))
	materials += p["materials"] * dt
	if p["food"] > 0.0 and population < housing:
		# Growth follows the food surplus: slow while stores can't cover next winter.
		var cover := clampf(food / (food_upkeep() * Data.GROWTH_FOOD_COVER), 0.0, 1.0)
		var rate := Data.POP_GROWTH * (1.0 + stat("growth_mult")) * cover
		population += rate * population * (1.0 - population / float(housing)) * dt
		population = minf(population, float(housing))


func _begin_autumn() -> void:
	phase = Phase.AUTUMN
	phase_progress = 1.0
	offers = _make_offers()


func _end_winter() -> void:
	if year >= Data.YEARS:
		phase = Phase.WON
		_log("The people endure. Remember %s." % people_name())
		return
	year += 1
	phase = Phase.GROWTH
	_phase_time = 0.0
	phase_progress = 0.0


func _make_offers() -> Array[String]:
	var weights: Dictionary = {}
	for cid: String in Data.CARDS:
		if cid in chosen_cards:
			continue
		var c: Dictionary = Data.CARDS[cid]
		var w := 1.0 + 2.0 * float(traditions.get(c["tradition"], 0))
		for t: String in c["tags"]:
			if Data.SITE_KINDS.has(t) and _holds_site_kind(t):
				w += 1.0
		match c["rarity"]:
			"rare": w *= 0.4
			"doctrine":
				w = 0.0 if year < Data.DOCTRINE_MIN_YEAR else w * 0.3
		if w > 0.0:
			weights[cid] = w
	var out: Array[String] = []
	# One card from a tradition the player has none of (if any remain).
	var fresh: Dictionary = {}
	for cid: String in weights:
		if int(traditions.get(Data.CARDS[cid]["tradition"], 0)) == 0 and Data.CARDS[cid]["rarity"] == "common":
			fresh[cid] = weights[cid]
	if not fresh.is_empty():
		var pick := _weighted_pick(fresh)
		out.append(pick)
		weights.erase(pick)
	var doctrine_taken := false
	while out.size() < Data.OFFER_COUNT and not weights.is_empty():
		var pick := _weighted_pick(weights)
		weights.erase(pick)
		if Data.CARDS[pick]["rarity"] == "doctrine":
			if doctrine_taken:
				continue
			doctrine_taken = true
		out.append(pick)
	# Seeded shuffle (Array.shuffle uses the global RNG, which would make runs unreproducible).
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


func _holds_site_kind(kind: String) -> bool:
	for s in settlements:
		if s["site"] >= 0 and map.sites[s["site"]]["kind"] == kind:
			return true
	return false


func _weighted_pick(weights: Dictionary) -> String:
	var total := 0.0
	for k: String in weights:
		total += float(weights[k])
	var r := rng.randf() * total
	var last := ""
	for k: String in weights:
		last = k
		r -= float(weights[k])
		if r <= 0.0:
			return k
	return last


func _resolve_winter() -> void:
	phase = Phase.WINTER
	_phase_time = 0.0
	phase_progress = 0.0
	var report := {
		"year": year, "food_needed": food_upkeep(), "food_had": food, "starved": 0,
		"threat_id": "", "enemy_strength": 0.0, "our_strength": 0.0,
		"won_fight": false, "losses": [] as Array[String], "loot": 0.0,
	}
	winter_report = report
	var losses: Array[String] = report["losses"]

	var needed: float = report["food_needed"]
	if food < needed:
		var shortfall := (needed - food) / needed
		var dead := minf(population, population * shortfall * Data.STARVE_FACTOR)
		population -= dead
		report["starved"] = int(round(dead))
		starved_total += int(round(dead))
		losses.append("%d people starved" % int(round(dead)))
		_log("Famine: %d starved." % int(round(dead)))
		food = 0.0
	else:
		food -= needed

	var tid := threat_for_year(year)
	if tid != "":
		_fight(tid, report)
	if population < 1.0:
		_lose("The last of the people are gone.")
	elif phase == Phase.WINTER:
		_log("Year %d winter passes." % year)


func _fight(tid: String, report: Dictionary) -> void:
	var th: Dictionary = Data.THREATS[tid]
	var counters: Dictionary = th["counters"]
	var ours := might() * float(counters["might"]) + defence() * float(counters["defence"])
	report["threat_id"] = tid
	report["enemy_strength"] = th["strength"]
	report["our_strength"] = ours
	if ours >= float(th["strength"]):
		report["won_fight"] = true
		var spoils: Dictionary = th.get("loot", {})
		var bonus := stat("loot")
		var loot_food := maxf(0.0, float(spoils.get("food", 0.0)) + bonus)
		var loot_mats := maxf(0.0, float(spoils.get("materials", 0.0)) + bonus)
		report["loot"] = loot_food
		food = minf(food + loot_food, maxf(food, food_cap()))
		materials += loot_mats
		_log("%s driven off%s." % [th["name"], (", %d loot" % int(loot_food)) if loot_food > 0.0 else ""])
		return
	var losses: Array[String] = report["losses"]
	var lost_pop := population * float(th.get("loss_pop", Data.LOSS_POP_FRACTION))
	population -= lost_pop
	losses.append("%d people killed" % int(round(lost_pop)))
	_log("%s wins. %d people killed." % [th["name"], int(round(lost_pop))])
	var lost_food := food * float(th.get("loss_food", 0.0))
	if lost_food >= 1.0:
		food -= lost_food
		losses.append("%d food was plundered" % int(round(lost_food)))
	match th["on_loss"]:
		"outpost":
			var outposts: Array[int] = []
			for n in range(1, settlements.size()):
				outposts.append(n)
			if not outposts.is_empty():
				var n: int = outposts[rng.randi_range(0, outposts.size() - 1)]
				var site: Dictionary = map.sites[settlements[n]["site"]]
				site["claimed"] = false
				settlements.remove_at(n)
				losses.append("an outpost on the %s was lost" % Data.SITE_KINDS[site["kind"]]["name"].to_lower())
		"building":
			var held: Array = []
			for n in settlements.size():
				for bid: String in settlements[n]["buildings"]:
					held.append([n, bid])
			if not held.is_empty():
				var pick: Array = held[rng.randi_range(0, held.size() - 1)]
				settlements[pick[0]]["buildings"].erase(pick[1])
				losses.append("%s was destroyed" % Data.BUILDINGS[pick[1]]["name"])
	_recalc()
	for l in losses:
		_log(l)
	if year >= Data.YEARS:
		_lose("The final war band breaks the capital.")


func _lose(why: String) -> void:
	phase = Phase.LOST
	_log(why)


func _log(msg: String) -> void:
	log.append("Year %d: %s" % [year, msg])
