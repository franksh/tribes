## Bot plays seeded full runs with simple strategies and prints outcomes (balance check, never fails).
extends SceneTree

const Game = preload("res://sim/game.gd")
const Data = preload("res://sim/data.gd")

const RUNS := 20
const STRATEGIES := ["nothing", "random", "Herders", "Raiders", "Farmers", "Builders", "Herders+Raiders", "Farmers+Builders"]
const WANT_TRADITIONS := {
	"Herders": ["Herders"], "Raiders": ["Raiders"], "Farmers": ["Farmers"], "Builders": ["Builders"],
	"Herders+Raiders": ["Herders", "Raiders"], "Farmers+Builders": ["Farmers", "Builders"],
}


func _initialize() -> void:
	print("autoplay: %d runs per strategy" % RUNS)
	for strat: String in STRATEGIES:
		var wins := 0
		var year_sum := 0
		for n in RUNS:
			var g := _play(strat, 1000 + n)
			if g.phase == Game.Phase.WON:
				wins += 1
			year_sum += g.year
			if not g.bad_stats.is_empty():
				print("  bad stats: ", g.bad_stats)
		print("  %-18s win %3d%%  avg final year %.1f" % [strat, int(100.0 * wins / RUNS), float(year_sum) / RUNS])
	quit(0)


func _play(strat: String, seed_value: int) -> Game:
	var g := Game.new(seed_value)
	var bot_rng := RandomNumberGenerator.new()
	bot_rng.seed = seed_value * 7 + 1
	var wanted: Array = WANT_TRADITIONS.get(strat, [])
	var guard := 0
	while g.phase != Game.Phase.WON and g.phase != Game.Phase.LOST and guard < 5000:
		guard += 1
		if g.phase == Game.Phase.AUTUMN:
			g.choose_offer(_pick_offer(g, strat, wanted, bot_rng))
			continue
		if g.phase == Game.Phase.GROWTH and strat != "nothing":
			_act(g, strat, wanted, bot_rng)
		g.step(5.0)
	return g


func _score_tradition(strat: String, tradition: String, wanted: Array, bot_rng: RandomNumberGenerator) -> float:
	if strat == "random":
		return bot_rng.randf()
	return 10.0 if tradition in wanted else bot_rng.randf()


func _pick_offer(g: Game, strat: String, wanted: Array, bot_rng: RandomNumberGenerator) -> int:
	if strat == "nothing":
		return 0
	var best := 0
	var best_score := -1.0
	for i in g.offers.size():
		var s := _score_tradition(strat, Data.CARDS[g.offers[i]]["tradition"], wanted, bot_rng)
		if s > best_score:
			best_score = s
			best = i
	return best


func _act(g: Game, strat: String, wanted: Array, bot_rng: RandomNumberGenerator) -> void:
	# Expand first, but keep a reserve so buildings are not starved out.
	var expanded := true
	while expanded:
		expanded = false
		var want_outpost := g.outpost_count() < 2 + floori(g.year / 3.0)
		if want_outpost:
			var best := -1
			var best_value := -1.0
			for i in g.map.sites.size():
				if g.can_found_outpost(i):
					var site: Dictionary = g.map.sites[i]
					var info: Dictionary = Data.SITE_KINDS[site["kind"]]
					var v := (float(info["food"]) * 1.5 + float(info["materials"])) * float(site["richness"]) + bot_rng.randf() * 0.1
					if v > best_value:
						best_value = v
						best = i
			if best >= 0:
				expanded = g.found_outpost(best)
		for si in g.settlements.size():
			var options := g.buildable(si)
			if options.is_empty():
				continue
			var pick := ""
			var pick_score := -1.0
			for bid in options:
				var s := _score_tradition(strat, Data.BUILDINGS[bid]["tradition"], wanted, bot_rng)
				if s > pick_score:
					pick_score = s
					pick = bid
			if pick != "" and g.build(pick, si):
				expanded = true
