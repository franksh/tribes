extends SceneTree

const VillageArt := preload("res://scripts/village/village_art.gd")


func _init() -> void:
	var failed := 0
	for role in VillageArt.roles():
		if VillageArt.texture(role) == null:
			push_error("missing texture: " + role)
			failed += 1
	for owner in 4:
		if VillageArt.texture("worker", owner) == null:
			failed += 1
	for name in VillageArt.TILES:
		if not Rect2i(0, 0, 1760, 704).encloses(VillageArt.tile_region(name)):
			push_error("bad tile: " + name)
			failed += 1
	print("village art: %d roles, %d failures" % [VillageArt.roles().size(), failed])
	quit(1 if failed > 0 else 0)
