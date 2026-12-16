## Terrain grid, sites and capital cell. Pure data, generated from a seed.
extends RefCounted

const Data = preload("res://sim/data.gd")

enum Terrain { WATER, SAND, GRASS, FOREST, HILLS, STEPPE, MOUNTAIN }

const SITE_PLAN := ["forest", "river", "hills", "steppe", "forest", "river", "hills", "steppe", "grove", "forest"]
const NEAR_SITES := 4  # the first sites are placed close to the capital

var width: int = Data.MAP_W
var height: int = Data.MAP_H
var terrain := PackedByteArray()
var capital := Vector2i.ZERO
var sites: Array[Dictionary] = []  # {kind, cell, richness, claimed}


func _init(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_generate_terrain(seed_value)
	capital = _find_capital()
	_place_sites(rng)


func idx(cell: Vector2i) -> int:
	return cell.y * width + cell.x


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func terrain_at(cell: Vector2i) -> int:
	return terrain[idx(cell)]


func _generate_terrain(seed_value: int) -> void:
	var elevation := FastNoiseLite.new()
	elevation.seed = seed_value
	elevation.frequency = 0.035
	var moisture := FastNoiseLite.new()
	moisture.seed = seed_value + 1
	moisture.frequency = 0.07
	terrain.resize(width * height)
	for y in height:
		for x in width:
			var e := (elevation.get_noise_2d(x, y) + 1.0) / 2.0
			var m := (moisture.get_noise_2d(x, y) + 1.0) / 2.0
			var t: int
			if e < 0.34:
				t = Terrain.WATER
			elif e < 0.38:
				t = Terrain.SAND
			elif e > 0.74:
				t = Terrain.MOUNTAIN
			elif e > 0.64:
				t = Terrain.HILLS
			elif m > 0.56:
				t = Terrain.FOREST
			elif m < 0.44:
				t = Terrain.STEPPE
			else:
				t = Terrain.GRASS
			terrain[y * width + x] = t


func _find_capital() -> Vector2i:
	var centre := Vector2i(floori(width / 2.0), floori(height / 2.0))
	for r in maxi(width, height):
		for y in range(centre.y - r, centre.y + r + 1):
			for x in range(centre.x - r, centre.x + r + 1):
				var c := Vector2i(x, y)
				if in_bounds(c) and terrain_at(c) == Terrain.GRASS:
					return c
	return centre


func _fits(kind: String, c: Vector2i) -> bool:
	var t := terrain_at(c)
	match kind:
		"forest":
			return t == Terrain.FOREST
		"hills":
			return t == Terrain.HILLS
		"steppe":
			return t == Terrain.STEPPE
		"grove":
			return t == Terrain.GRASS or t == Terrain.FOREST
		"river":
			if t != Terrain.GRASS and t != Terrain.SAND and t != Terrain.FOREST:
				return false
			for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				if in_bounds(c + d) and terrain_at(c + d) == Terrain.WATER:
					return true
			return false
	return false


func _spaced(c: Vector2i, min_site_gap: float) -> bool:
	if Vector2(c - capital).length() < 4.0:
		return false
	for s in sites:
		if Vector2(c - (s["cell"] as Vector2i)).length() < min_site_gap:
			return false
	return true


func _place_sites(rng: RandomNumberGenerator) -> void:
	for n in SITE_PLAN.size():
		var kind: String = SITE_PLAN[n]
		var lo := 5.0
		var hi := 13.0 if n < NEAR_SITES else 30.0
		var cell := Vector2i(-1, -1)
		# Prefer matching terrain, then any land, relaxing spacing last.
		for pass_i in 3:
			for attempt in 400:
				var c := capital + Vector2i(rng.randi_range(-int(hi), int(hi)), rng.randi_range(-int(hi), int(hi)))
				if not in_bounds(c):
					continue
				var dist := Vector2(c - capital).length()
				if dist < lo or dist > hi:
					continue
				if terrain_at(c) == Terrain.WATER or terrain_at(c) == Terrain.MOUNTAIN:
					continue
				if pass_i == 0 and not _fits(kind, c):
					continue
				if not _spaced(c, 5.0 if pass_i < 2 else 2.0):
					continue
				cell = c
				break
			if cell.x >= 0:
				break
		if cell.x < 0:
			continue
		sites.append({"kind": kind, "cell": cell, "richness": rng.randi_range(1, 3), "claimed": false})
