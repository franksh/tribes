## Bots play seeded full runs and print outcomes (balance check, never fails).
extends SceneTree

const Game = preload("res://sim/game.gd")
const Data = preload("res://sim/data.gd")

const RUNS := 40

var score_by_year := {}  # filled by _play for the run just finished
const OFF_FOCUS := 0.15
const STRATEGIES := ["nothing", "random", "might", "plenty", "craft", "faith",
	"might+craft", "plenty+faith", "craft+faith", "might+plenty", "spread"]


func _initialize() -> void:
	print("autoplay: %d runs per strategy" % RUNS)
	print("%-14s %6s %8s %7s  %-26s %s" % ["strategy", "wins", "avg pop", "avg yr", "avg score y3/6/9/12", "deaths by winter"])
	print("  (pillars shown as might/plenty/craft/faith at the end)")
	for strat: String in STRATEGIES:
		var wins := 0
		var pop_sum := 0
		var year_sum := 0
		var deaths := {}
		var bad := 0
		var pil := {"might": 0.0, "plenty": 0.0, "craft": 0.0, "faith": 0.0}
		var scores := {3: 0.0, 6: 0.0, 9: 0.0, 12: 0.0}
		for n in RUNS:
			var g := _play(strat, 1000 + n)
			for y in scores:
				scores[y] += score_by_year.get(y, 0.0) / RUNS
			if g.phase == Game.Phase.WON:
				wins += 1
			else:
				var w: String = g.winter_report["winter_id"]
				deaths[w] = deaths.get(w, 0) + 1
			pop_sum += g.population
			year_sum += g.year
			bad += g.bad_stats.size()
			for p in pil:
				pil[p] += g.pillar(p) / RUNS
		var dstr := ", ".join(deaths.keys().map(func(k: String) -> String: return "%s:%d" % [k, deaths[k]]))
		print("%-14s %5d%% %8.1f %7.1f  %-26s %s%s" % [strat, roundi(100.0 * wins / RUNS), float(pop_sum) / RUNS, float(year_sum) / RUNS, "/".join(scores.values().map(func(v: float) -> String: return str(roundi(v)))), dstr,
			"  UNKNOWN STATS" if bad > 0 else ""])
		print("      pillars %s" % "/".join(pil.values().map(func(v: float) -> String: return str(roundi(v)))))
	quit(0)


func _prefs(strat: String) -> Dictionary:
	var prefs := {}
	var focus: Array = []
	if strat in Data.PILLARS:
		focus = [strat]
	elif "+" in strat:
		focus = strat.split("+")
	for p in Data.PILLARS:
		prefs[p] = 1.0 if (strat == "spread" or p in focus) else OFF_FOCUS
	return prefs


func _play(strat: String, seed_value: int) -> Game:
	score_by_year = {}
	var g := Game.new(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var prefs := _prefs(strat)
	var guard := 0
	while g.phase != Game.Phase.WON and g.phase != Game.Phase.LOST and guard < 200:
		guard += 1
		match g.phase:
			Game.Phase.FOUNDING:
				g.found(_pick_site(g, strat, prefs, rng))
			Game.Phase.SPRING:
				if strat != "nothing":
					while g.actions_left > 0 and _act(g, strat, prefs, rng):
						pass
				g.end_spring()
			Game.Phase.AUTUMN:
				g.choose_offer(_pick_card(g.offers, g, strat, prefs, rng))
			Game.Phase.WINTER:
				score_by_year[g.year] = g.winter_report["score"]
				if not g.bonus_offers.is_empty():
					g.choose_bonus(_pick_card(g.bonus_offers, g, strat, prefs, rng))
				g.continue_year()
	return g


func _pick_site(g: Game, strat: String, prefs: Dictionary, rng: RandomNumberGenerator) -> int:
	var options := g.foundable_sites()
	if strat == "nothing":
		return options[0]
	if strat == "random":
		return options[rng.randi_range(0, options.size() - 1)]
	var best: int = options[0]
	var best_v := -1.0
	for i in options:
		var info: Dictionary = Data.SITE_KINDS[g.map.sites[i]["kind"]]
		var v := 0.0
		for p in info["pillars"]:
			v += info["pillars"][p] * prefs[p]
		# Ring 1 and 2 sites lead on to richer ones.
		v += 0.5 if info["ring"] < 3 else 0.0
		if v > best_v:
			best_v = v
			best = i
	return best


func _pick_card(ids: Array[String], g: Game, strat: String, prefs: Dictionary, rng: RandomNumberGenerator) -> int:
	if strat == "nothing":
		return 0
	if strat == "random":
		return rng.randi_range(0, ids.size() - 1)
	var best := 0
	var best_v := -1.0
	for i in ids.size():
		var c: Dictionary = Data.CARDS[ids[i]]
		var v: float = prefs.get(c["pillar"], 0.4) + {"common": 0.0, "rare": 0.6, "epic": 1.5}[c["rarity"]]
		if c.has("keyword") and g.keyword_count(c["keyword"]) > 0:
			v += 0.5 * minf(g.keyword_count(c["keyword"]), 3)
		if c.has("site") and g.site_count(c["site"]) > 0:
			v += 0.8
		if v > best_v:
			best_v = v
			best = i
	return best


## Spends one action. Returns false when nothing is worth doing.
func _act(g: Game, strat: String, prefs: Dictionary, rng: RandomNumberGenerator) -> bool:
	var options: Array[Dictionary] = []
	for si in g.settlements.size():
		for id in g.buildable(si):
			options.append({"build": id, "s": si, "v": _gain(g, id, 0, 1, prefs)})
		for k in g.settlements[si]["slots"].size():
			if g.can_upgrade(si, k):
				var slot: Dictionary = g.settlements[si]["slots"][k]
				options.append({"slot": k, "s": si, "v": _gain(g, slot["building"], slot["level"], slot["level"] + 1, prefs)})
	if options.is_empty():
		return false
	var pick: Dictionary = options[rng.randi_range(0, options.size() - 1)]
	if strat != "random":
		for o in options:
			if o["v"] > pick["v"] or pick["v"] < 0.0:
				pick = o
		if pick["v"] <= 0.0:
			return false
	if pick.has("build"):
		return g.build(pick["build"], pick["s"])
	return g.upgrade(pick["s"], pick["slot"])


## Preference-weighted pillar gain of taking a building from level `from` to `to`, including card synergy.
func _gain(g: Game, id: String, from: int, to: int, prefs: Dictionary) -> float:
	var b: Dictionary = Data.BUILDINGS[id]
	var v := 0.0
	for lvl in [from, to]:
		var sign_ := 1.0 if lvl == to else -1.0
		if lvl == 0:
			continue
		for p in b["levels"][lvl - 1]["pillars"]:
			v += sign_ * b["levels"][lvl - 1]["pillars"][p] * prefs[p]
	for cid in g.cards:
		for e in Data.CARDS[cid]["effects"]:
			if e.get("per_keyword", "") == b["keyword"] and e["stat"] in Data.PILLARS:
				v += (to - from) * e["add"] * prefs[e["stat"]]
	return v
