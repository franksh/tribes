## Terrain grid, ring sites and the path graph. Pure data, generated from a seed.
extends RefCounted

const Data = preload("res://sim/data.gd")

enum Terrain { WATER, SAND, GRASS, FOREST, HILLS, STEPPE, MOUNTAIN }

const RING_RADIUS := {1: Vector2(8.0, 12.0), 2: Vector2(16.0, 22.0), 3: Vector2(26.0, 31.0)}
const RING_COUNT := {1: 4, 2: 6, 3: 3}
const Y_SQUASH := 0.8  # the map is wider than tall

var width: int = Data.MAP_W
var height: int = Data.MAP_H
var terrain := PackedByteArray()
var capital := Vector2i.ZERO
## {kind, ring, cell, neighbors: Array[int], claimed: bool}
var sites: Array[Dictionary] = []
## Indices of the ring 1 sites linked to the capital.
var capital_links: Array[int] = []


func _init(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_generate_terrain(seed_value)
	capital = _find_capital()
	_place_sites(rng)
	_link_sites(rng)


func idx(cell: Vector2i) -> int:
	return cell.y * width + cell.x


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func terrain_at(cell: Vector2i) -> int:
	return terrain[idx(cell)]


## Site indices reachable through links from the capital.
func reachable_from_capital() -> Array[int]:
	var seen: Array[int] = []
	var todo: Array[int] = capital_links.duplicate()
	while not todo.is_empty():
		var i: int = todo.pop_back()
		if i in seen:
			continue
		seen.append(i)
		for n in sites[i]["neighbors"]:
			todo.append(n)
	return seen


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
	terrain[idx(centre)] = Terrain.GRASS
	return centre


func _kinds_for_ring(ring: int) -> Array[String]:
	var out: Array[String] = []
	for k in Data.SITE_KINDS:
		if Data.SITE_KINDS[k]["ring"] == ring:
			out.append(k)
	return out


func _terrain_for(kind: String) -> int:
	match kind:
		"forest":
			return Terrain.FOREST
		"iron_hills", "giants_ruins":
			return Terrain.HILLS
		"steppe":
			return Terrain.STEPPE
		"river", "mother_river":
			return Terrain.SAND
	return Terrain.GRASS


func _place_sites(rng: RandomNumberGenerator) -> void:
	for ring in [1, 2, 3]:
		var kinds := _kinds_for_ring(ring)
		var picked: Array[String] = []
		if ring == 3:
			_shuffle(kinds, rng)
			picked = kinds.slice(0, RING_COUNT[ring])
		else:
			# Every kind appears at least once, the rest are random.
			picked = kinds.duplicate()
			while picked.size() < RING_COUNT[ring]:
				picked.append(kinds[rng.randi_range(0, kinds.size() - 1)])
			_shuffle(picked, rng)
		var count: int = RING_COUNT[ring]
		var offset := rng.randf() * TAU
		for n in count:
			var angle := offset + TAU * n / count + rng.randf_range(-0.25, 0.25)
			var radius := rng.randf_range(RING_RADIUS[ring].x, RING_RADIUS[ring].y)
			var cell := _land_cell(capital + Vector2i(roundi(cos(angle) * radius), roundi(sin(angle) * radius * Y_SQUASH)))
			var kind := picked[n]
			# Carve the matching terrain so the site looks right.
			terrain[idx(cell)] = _terrain_for(kind)
			sites.append({"kind": kind, "ring": ring, "cell": cell, "neighbors": [] as Array[int], "claimed": false})


func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _land_cell(c: Vector2i) -> Vector2i:
	c = Vector2i(clampi(c.x, 3, width - 4), clampi(c.y, 3, height - 4))
	# Keep sites apart from each other and the capital.
	for attempt in 12:
		var ok := Vector2(c - capital).length() >= 5.0
		for s in sites:
			if Vector2(c - (s["cell"] as Vector2i)).length() < 4.0:
				ok = false
		if ok:
			return c
		c = Vector2i(clampi(c.x + (1 if attempt % 2 == 0 else -2), 3, width - 4), clampi(c.y + (2 if attempt % 3 == 0 else -1), 3, height - 4))
	return c


func _nearest(from: int, ring: int, count: int) -> Array[int]:
	var cands: Array[int] = []
	for i in sites.size():
		if sites[i]["ring"] == ring:
			cands.append(i)
	var origin: Vector2i = sites[from]["cell"]
	cands.sort_custom(func(a: int, b: int) -> bool:
		return Vector2(sites[a]["cell"] - origin).length() < Vector2(sites[b]["cell"] - origin).length())
	return cands.slice(0, count)


func _connect(a: int, b: int) -> void:
	if b not in sites[a]["neighbors"]:
		sites[a]["neighbors"].append(b)
	if a not in sites[b]["neighbors"]:
		sites[b]["neighbors"].append(a)


func _link_sites(rng: RandomNumberGenerator) -> void:
	for i in sites.size():
		match sites[i]["ring"]:
			1:
				capital_links.append(i)
			2:
				for j in _nearest(i, 1, rng.randi_range(1, 2)):
					_connect(i, j)
			3:
				for j in _nearest(i, 2, rng.randi_range(1, 2)):
					_connect(i, j)
