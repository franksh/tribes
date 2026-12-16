## Run state and rules for prototype v2 (turn based). No nodes, rendering or input.
extends RefCounted

const Data = preload("res://sim/data.gd")
const RegionMap = preload("res://sim/region_map.gd")

enum Phase { FOUNDING, SPRING, AUTUMN, WINTER, WON, LOST }

var map: RegionMap
var rng := RandomNumberGenerator.new()
var year := 1
var phase: int = Phase.FOUNDING
var actions_left := 0
var population := Data.START_POP
## {kind: "capital"|"outpost", site: int (-1 capital), cell: Vector2i, slots: Array[{building, level}]}
var settlements: Array[Dictionary] = []
var cards: Array[String] = []
var offers: Array[String] = []
var offer_reasons: Array[String] = []
var bonus_offers: Array[String] = []
var bonus_offer_reasons: Array[String] = []
var growth_report: Dictionary = {}
var winter_report: Dictionary = {}
@warning_ignore("shadowed_global_identifier")  # the spec names this field `log`
var log: Array[String] = []
## Stat names asked for that Data.stat_valid rejects. Content tests expect this to stay empty.
var bad_stats: Array[String] = []
## Year -> winter id for this run. Minors are fixed, the four major winters are shuffled over years 3/6/9/12.
var schedule: Dictionary = {}
var last_error := ""
var _top: Array[String] = []  # dominant pillars while offers are being weighed


func _init(seed_value: int) -> void:
	map = RegionMap.new(seed_value)
	rng.seed = seed_value + 7919
	_make_schedule()
	settlements.append({"kind": "capital", "site": -1, "cell": map.capital, "slots": [] as Array[Dictionary]})
	_log("Your people make camp. Choose where they will found their first outpost.")


# --- Stats and pillars ---

func _effect_value(e: Dictionary) -> float:
	var v: float = e.get("add", 0.0)
	if e.has("per_keyword"):
		return v * keyword_levels(e["per_keyword"])
	if e.has("per_site"):
		return v * site_count(e["per_site"])
	if e.has("per_outposts"):
		return v * (settlements.size() - 1)
	if e.has("per_wonders"):
		return v * wonder_count()
	return v


## Sum of card effects for a stat. Unknown stats are recorded in bad_stats and give 0.
func stat(stat_name: String) -> float:
	if not Data.stat_valid(stat_name):
		if stat_name not in bad_stats:
			bad_stats.append(stat_name)
		return 0.0
	var total := 0.0
	for cid in cards:
		for e in Data.CARDS[cid]["effects"]:
			if e["stat"] == stat_name:
				total += _effect_value(e)
	return total


func pillar_breakdown(p: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"source": "Your capital", "amount": 1.0})
	var subtotal := 1.0
	for s in settlements:
		if s["site"] >= 0:
			var kind: String = map.sites[s["site"]]["kind"]
			var base: float = Data.SITE_KINDS[kind]["pillars"].get(p, 0.0)
			if base > 0.0:
				var amount := base * (1.0 + stat("site_mult_" + kind))
				out.append({"source": Data.SITE_KINDS[kind]["name"], "amount": amount})
				subtotal += amount
		for slot in s["slots"]:
			var b: Dictionary = Data.BUILDINGS[slot["building"]]
			var amount: float = b["levels"][slot["level"] - 1]["pillars"].get(p, 0.0)
			if amount > 0.0:
				var where: String = "capital" if s["site"] < 0 else Data.SITE_KINDS[map.sites[s["site"]]["kind"]]["name"]
				out.append({"source": "%s %s (%s)" % [b["name"], _roman(slot["level"]), where], "amount": amount})
				subtotal += amount
	for cid in cards:
		var amount := 0.0
		for e in Data.CARDS[cid]["effects"]:
			if e["stat"] == p:
				amount += _effect_value(e)
		if amount != 0.0:
			out.append({"source": Data.CARDS[cid]["name"], "amount": amount})
			subtotal += amount
	var mult := stat("mult_" + p) if Data.stat_valid("mult_" + p) else 0.0
	if mult != 0.0:
		out.append({"source": "Bonuses", "amount": subtotal * mult})
	return out


func pillar(p: String) -> float:
	var total := 0.0
	for part in pillar_breakdown(p):
		total += part["amount"]
	return total


func dominant_pillars() -> Array[String]:
	var order: Array[String] = []
	order.assign(Data.PILLARS)
	order.sort_custom(func(a: String, b: String) -> bool: return pillar(a) > pillar(b))
	return order.slice(0, 2)


func people_name() -> String:
	var top := dominant_pillars()
	var pair := top.duplicate()
	pair.sort()
	var name_: String = Data.PEOPLE_PAIR["|".join(pair)]
	# Place: the most recently held wonder, else the richest held site, else the first camp.
	var place := "the First Camp"
	var best := -1
	for s in settlements:
		if s["site"] >= 0:
			var info: Dictionary = Data.SITE_KINDS[map.sites[s["site"]]["kind"]]
			if info["ring"] >= best:
				best = info["ring"]
				place = info["place"]
	return "%s of %s" % [name_, place]


# --- Queries ---

func keyword_count(keyword: String) -> int:
	return keyword_members(keyword).size()


func keyword_members(keyword: String) -> Array[String]:
	var out: Array[String] = []
	for s in settlements:
		for slot in s["slots"]:
			if Data.BUILDINGS[slot["building"]]["keyword"] == keyword:
				out.append(Data.BUILDINGS[slot["building"]]["name"])
	return out


## Sum of building levels with the keyword (what per_keyword effects scale with).
func keyword_levels(keyword: String) -> int:
	var n := 0
	for s in settlements:
		for slot in s["slots"]:
			if Data.BUILDINGS[slot["building"]]["keyword"] == keyword:
				n += slot["level"]
	return n


func site_count(kind: String) -> int:
	var n := 0
	for s in settlements:
		if s["site"] >= 0 and map.sites[s["site"]]["kind"] == kind:
			n += 1
	return n


func wonder_count() -> int:
	var n := 0
	for s in settlements:
		if s["site"] >= 0 and Data.SITE_KINDS[map.sites[s["site"]]["kind"]].get("wonder", false):
			n += 1
	return n


func _make_schedule() -> void:
	schedule = Data.SCHEDULE.duplicate()
	var majors: Array = []
	for y in Data.MAJOR_STRENGTH:
		majors.append(Data.SCHEDULE[y])
	for i in range(majors.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = majors[i]
		majors[i] = majors[j]
		majors[j] = tmp
	var n := 0
	for y in Data.MAJOR_STRENGTH:
		schedule[y] = majors[n]
		n += 1


func winter_for_year(y: int) -> String:
	return schedule[y]


func winter_needed(y: int) -> float:
	if Data.MAJOR_STRENGTH.has(y):
		return Data.MAJOR_STRENGTH[y]
	return Data.WINTERS[schedule[y]]["strength"] * (1.0 + Data.MINOR_SCALE * (y - 1))


func winter_weights(winter_id: String) -> Dictionary:
	var out := {}
	for p in Data.PILLARS:
		var w: float = Data.WINTERS[winter_id]["weights"][p]
		w += stat("weight_" + p) + stat("weight_%s_in_%s" % [p, winter_id])
		out[p] = maxf(w, 0.0)
	return out


func winter_score(winter_id: String) -> float:
	var weights := winter_weights(winter_id)
	var total := 0.0
	for p in Data.PILLARS:
		total += pillar(p) * weights[p]
	return total


func timeline() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for y in range(1, Data.YEARS + 1):
		var id: String = schedule[y]
		out.append({"year": y, "winter_id": id, "major": Data.WINTERS[id]["major"],
			"founding_after": (y + 1) in Data.FOUNDING_YEARS})
	return out


## Year of the next founding after the current year, 0 if none left.
func next_founding_year() -> int:
	for y in Data.FOUNDING_YEARS:
		if y > year:
			return y
	return 0


func capital_slots() -> int:
	return Data.CAPITAL_SLOTS


func slot_capacity(settlement_idx: int) -> int:
	return Data.CAPITAL_SLOTS if settlements[settlement_idx]["site"] < 0 else 1


func settlement_name(settlement_idx: int) -> String:
	var s: Dictionary = settlements[settlement_idx]
	return "Capital" if s["site"] < 0 else Data.SITE_KINDS[map.sites[s["site"]]["kind"]]["name"]


func is_unlocked(building_id: String) -> bool:
	var req: String = Data.BUILDINGS[building_id]["requires"]
	return req == "" or req in cards


func buildable(settlement_idx: int) -> Array[String]:
	var out: Array[String] = []
	var s: Dictionary = settlements[settlement_idx]
	if s["slots"].size() >= slot_capacity(settlement_idx):
		return out
	var here: String = "capital" if s["site"] < 0 else map.sites[s["site"]]["kind"]
	for id in Data.BUILDINGS:
		var b: Dictionary = Data.BUILDINGS[id]
		if here not in b["where"] or not is_unlocked(id):
			continue
		var owned := false
		for slot in s["slots"]:
			owned = owned or slot["building"] == id
		if not owned:
			out.append(id)
	return out


func can_upgrade(settlement_idx: int, slot_idx: int) -> bool:
	if phase != Phase.SPRING or actions_left <= 0:
		return false
	if settlement_idx < 0 or settlement_idx >= settlements.size():
		return false
	var slots: Array = settlements[settlement_idx]["slots"]
	return slot_idx >= 0 and slot_idx < slots.size() and slots[slot_idx]["level"] < Data.MAX_LEVEL


func card_text(card_id: String) -> String:
	return Data.CARDS[card_id]["text"]


# --- Founding ---

## Unclaimed sites linked to the capital or to a claimed site.
func foundable_sites() -> Array[int]:
	var out: Array[int] = []
	for i in map.sites.size():
		if map.sites[i]["claimed"]:
			continue
		var linked := i in map.capital_links
		for n in map.sites[i]["neighbors"]:
			linked = linked or map.sites[n]["claimed"]
		if linked:
			out.append(i)
	return out


func found(site_idx: int) -> bool:
	if phase != Phase.FOUNDING or site_idx not in foundable_sites():
		return _fail("Cannot found there.")
	map.sites[site_idx]["claimed"] = true
	var kind: String = map.sites[site_idx]["kind"]
	settlements.append({"kind": "outpost", "site": site_idx, "cell": map.sites[site_idx]["cell"], "slots": [] as Array[Dictionary]})
	_log("Year %d: your people found an outpost at the %s." % [year, Data.SITE_KINDS[kind]["name"]])
	_enter_spring()
	return true


# --- Spring actions ---

func build(building_id: String, settlement_idx: int) -> bool:
	if phase != Phase.SPRING or actions_left <= 0:
		return _fail("No actions left.")
	if settlement_idx < 0 or settlement_idx >= settlements.size() or building_id not in buildable(settlement_idx):
		return _fail("Cannot build that here.")
	settlements[settlement_idx]["slots"].append({"building": building_id, "level": 1})
	actions_left -= 1
	_log("Year %d: raised a %s at the %s." % [year, Data.BUILDINGS[building_id]["name"], settlement_name(settlement_idx)])
	return true


func upgrade(settlement_idx: int, slot_idx: int) -> bool:
	if not can_upgrade(settlement_idx, slot_idx):
		return _fail("Cannot upgrade that.")
	var slot: Dictionary = settlements[settlement_idx]["slots"][slot_idx]
	slot["level"] += 1
	actions_left -= 1
	_log("Year %d: the %s at the %s grows to level %s." % [year, Data.BUILDINGS[slot["building"]]["name"], settlement_name(settlement_idx), _roman(slot["level"])])
	return true


func end_spring() -> bool:
	if phase != Phase.SPRING:
		return _fail("Not spring.")
	phase = Phase.AUTUMN
	offers.clear()
	offer_reasons.clear()
	_make_offers(offers, offer_reasons, false)
	return true


# --- Autumn ---

func choose_offer(i: int) -> bool:
	if phase != Phase.AUTUMN or i < 0 or i >= offers.size():
		return _fail("No such offer.")
	_take_card(offers[i])
	offers.clear()
	offer_reasons.clear()
	_resolve_winter()
	return true


func choose_bonus(i: int) -> bool:
	if i < 0 or i >= bonus_offers.size():
		return _fail("No such bonus.")
	_take_card(bonus_offers[i])
	bonus_offers.clear()
	bonus_offer_reasons.clear()
	return true


func continue_year() -> bool:
	if phase != Phase.WINTER or not bonus_offers.is_empty():
		return _fail("Cannot continue yet.")
	if population <= 0 or (year == Data.YEARS and not winter_report["passed"]):
		phase = Phase.LOST
		_log("Your people are no more." if population <= 0 else "The final test is failed.")
	elif year == Data.YEARS:
		phase = Phase.WON
		_log("%s endure." % people_name())
	else:
		year += 1
		if year in Data.FOUNDING_YEARS and not foundable_sites().is_empty():
			phase = Phase.FOUNDING
		else:
			_enter_spring()
	return true


func _take_card(card_id: String) -> void:
	cards.append(card_id)
	_log("Year %d: %s." % [year, Data.CARDS[card_id]["name"]])


func _resolve_winter() -> void:
	var id := winter_for_year(year)
	var w: Dictionary = Data.WINTERS[id]
	var weights := winter_weights(id)
	var contributions := {}
	var score := 0.0
	for p in Data.PILLARS:
		contributions[p] = pillar(p) * weights[p]
		score += contributions[p]
	var needed := winter_needed(year)
	var passed := score >= needed
	var lost := 0 if passed else ceili((needed - score) * Data.LOSS_PER_POINT)
	population = maxi(population - lost, 0)
	winter_report = {"year": year, "winter_id": id, "name": w["name"], "score": score, "needed": needed,
		"weights": weights, "contributions": contributions, "passed": passed, "pop_lost": lost}
	phase = Phase.WINTER
	_log("Winter %d, %s: %.1f against %.1f. %s" % [year, w["name"], score, needed,
		"Passed." if passed else "Failed, %d people lost." % lost])
	if passed and w["major"] and year < Data.YEARS:
		_make_offers(bonus_offers, bonus_offer_reasons, true)


# --- Spring growth ---

func _enter_spring() -> void:
	phase = Phase.SPRING
	actions_left = Data.ACTIONS_PER_SPRING
	growth_report = _growth()
	population += growth_report["total"]
	if growth_report["total"] > 0:
		_log("Year %d: the people grow by %d." % [year, growth_report["total"]])


func _growth() -> Dictionary:
	var raw := {}
	var sum := 0.0
	for p in Data.PILLARS:
		raw[p] = pillar(p) * Data.GROWTH_PER_POINT * (1.0 + stat("growth_" + p))
		sum += raw[p]
	# Whole people per pillar, largest remainders get the leftover so parts add up to the total.
	var total := roundi(sum)
	var amounts := {}
	var given := 0
	for p in Data.PILLARS:
		amounts[p] = floori(raw[p])
		given += amounts[p]
	var order: Array[String] = []
	order.assign(Data.PILLARS)
	order.sort_custom(func(a: String, b: String) -> bool: return raw[a] - floorf(raw[a]) > raw[b] - floorf(raw[b]))
	var i := 0
	while given < total:
		amounts[order[i % 4]] += 1
		given += 1
		i += 1
	var parts: Array[Dictionary] = []
	for p in Data.PILLARS:
		if amounts[p] > 0:
			parts.append({"pillar": p, "amount": amounts[p], "text": "+%d %s" % [amounts[p], Data.GROWTH_TEXT[p]]})
	return {"total": total, "parts": parts}


# --- Offers ---

func requirements_met(req: Dictionary) -> bool:
	for k in req:
		if k in Data.PILLARS:
			if pillar(k) < req[k]:
				return false
		elif k == "keyword":
			if keyword_count(req["keyword"]) < req.get("count", 1):
				return false
		elif k == "site":
			if site_count(req["site"]) == 0:
				return false
	return true


func _card_weight(id: String) -> float:
	var c: Dictionary = Data.CARDS[id]
	var w: float = {"common": 10.0, "rare": 4.0, "epic": Data.EPIC_WEIGHT}[c["rarity"]]
	var top := _top
	var pil: String = c["pillar"]
	if pil != "" and pil == top[0]:
		w *= 3.0
	elif pil != "" and pil == top[1]:
		w *= 2.0
	if c.has("keyword") and keyword_count(c["keyword"]) > 0:
		w *= 1.0 + minf(keyword_count(c["keyword"]), 3)
	if c.has("site") and site_count(c["site"]) > 0:
		w *= 3.0
	return w


func _pool(bonus: bool) -> Array[String]:
	var out: Array[String] = []
	for id in Data.CARDS:
		var c: Dictionary = Data.CARDS[id]
		if id in cards or not requirements_met(c.get("requires", {})):
			continue
		if bonus and c["rarity"] == "common":
			continue
		out.append(id)
	return out


func _make_offers(into: Array[String], reasons: Array[String], bonus: bool) -> void:
	var pool := _pool(bonus)
	_top = dominant_pillars()
	var top := _top[0]
	into.clear()
	reasons.clear()
	while into.size() < Data.OFFER_COUNT and not pool.is_empty():
		var pick := _weighted_pick(pool)
		into.append(pick)
		pool.erase(pick)
	# At least one offer outside the strongest pillar.
	var off_top := false
	for id in into:
		off_top = off_top or Data.CARDS[id]["pillar"] != top
	if not off_top and not into.is_empty():
		var alt: Array[String] = []
		for id in pool:
			if Data.CARDS[id]["pillar"] != top:
				alt.append(id)
		if not alt.is_empty():
			into[into.size() - 1] = _weighted_pick(alt)
	for id in into:
		reasons.append(offer_reason(id))


func _weighted_pick(pool: Array[String]) -> String:
	var total := 0.0
	for id in pool:
		total += _card_weight(id)
	var r := rng.randf() * total
	for id in pool:
		r -= _card_weight(id)
		if r <= 0.0:
			return id
	return pool[pool.size() - 1]


func offer_reason(id: String) -> String:
	var c: Dictionary = Data.CARDS[id]
	var req: Dictionary = c.get("requires", {})
	var held: Array[String] = []
	for k in req:
		if k in Data.PILLARS:
			held.append(Data.PILLAR_NAMES[k])
	if held.size() == 2:
		return "you hold %s and %s" % [held[0], held[1]]
	if req.has("site"):
		return "you hold %s" % Data.SITE_KINDS[req["site"]]["name"]
	if c.has("keyword") and keyword_count(c["keyword"]) > 0:
		var n := keyword_count(c["keyword"])
		return "you own %d %s building%s" % [n, c["keyword"], "" if n == 1 else "s"]
	if c.has("site") and site_count(c["site"]) > 0:
		return "you hold %s" % Data.SITE_KINDS[c["site"]]["name"]
	var top := dominant_pillars()
	if c["pillar"] != "" and c["pillar"] == top[0]:
		return "%s is your strongest pillar" % Data.PILLAR_NAMES[c["pillar"]]
	if c["pillar"] != "" and c["pillar"] == top[1]:
		return "%s is your second strongest pillar" % Data.PILLAR_NAMES[c["pillar"]]
	return "a new path"


# --- Helpers ---

func _fail(msg: String) -> bool:
	last_error = msg
	return false


func _log(line: String) -> void:
	log.append(line)


func _roman(level: int) -> String:
	return ["", "I", "II", "III"][level]
