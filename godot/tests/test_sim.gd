## Headless simulation check:
##   godot --headless --path godot --script res://tests/test_sim.gd
extends SceneTree

const World = preload("res://sim/world.gd")


func _init() -> void:
	var failures := 0
	var world = World.new(64, 48, 42)

	if not world.is_walkable(world.hq):
		failures += 1
		printerr("FAIL: HQ is not on a walkable tile")

	var start_pop: int = world.villagers.size()
	for i in 30 * 120:  # two simulated minutes
		world.step(1.0 / 30.0)
	if world.villagers.size() <= start_pop:
		failures += 1
		printerr("FAIL: population did not grow from foraging (%d)" % world.villagers.size())

	print("villagers: %d -> %d, stored food: %d" % [start_pop, world.villagers.size(), world.stored_food])
	print("OK" if failures == 0 else "%d failure(s)" % failures)
	quit(failures)
