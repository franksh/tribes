## Boots the real main scene and plays full runs through the Game API while the
## views update every frame, so view code is exercised against every phase.
extends SceneTree

const Game = preload("res://sim/game.gd")

var _main: Node
var _frames := 0
var _runs := 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames % 3 != 0:
		return false  # let views redraw between actions
	var g = _main.game
	match g.phase:
		Game.Phase.FOUNDING:
			g.found(g.foundable_sites()[0])
		Game.Phase.SPRING:
			var options: Array = g.buildable(0)
			if g.actions_left > 0 and not options.is_empty():
				g.build(options[0], 0)
			elif g.actions_left > 0 and g.can_upgrade(0, 0):
				g.upgrade(0, 0)
			else:
				g.end_spring()
		Game.Phase.AUTUMN:
			g.choose_offer(0)
		Game.Phase.WINTER:
			if not g.bonus_offers.is_empty():
				g.choose_bonus(0)
			else:
				g.continue_year()
		_:
			_runs += 1
			print("scene run %d ended: phase %d, year %d, population %d" % [_runs, g.phase, g.year, g.population])
			if _runs == 2:
				return true
			_main.start_run()
	return _frames > 20000
