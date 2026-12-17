## Seeded village map: terrain grid, berry bushes, trees, special sites, two start positions.
## The left half is generated, then mirrored, so both sides get the same land. Sites in the
## middle are neutral. World position = tile * TILE (tile centre = +TILE/2).
extends RefCounted

const Data = preload("res://sim/village/village_data.gd")

var width := Data.MAP_W
var height := Data.MAP_H
var map_seed := 0
var tiles := PackedByteArray()
## {id:int, pos:Vector2, amount:float, max:float}. Finite; the game depletes `amount`.
var berries: Array[Dictionary] = []
## Tree world positions (one per forest tile).
var trees: Array[Vector2] = []
## {id:int, type:String ("iron"|"grassland"|"holy"|"hunting"), pos:Vector2, tile:Vector2i,
##  building:int (id of the building on it, -1 = free; maintained by the game)}
var sites: Array[Dictionary] = []
## Start positions (Town Centre world positions) per player: [0] left, [1] right.
var starts: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]

var _rng := RandomNumberGenerator.new()


func _init(seed_value: int = 1) -> void:
	map_seed = seed_value
	_rng.seed = seed_value
	tiles.resize(width * height)
	tiles.fill(Data.Terrain.GRASS)
	var sy: int = (height >> 1) + _rng.randi_range(-3, 3)
	var left := Vector2i(6, sy)
	var right := Vector2i(mirror_x(6), sy)
	_blobs(Data.Terrain.FOREST, 10, 1.5, 3.5)
	_blobs(Data.Terrain.MOUNTAIN, 4, 1.0, 2.2)
	_blobs(Data.Terrain.WATER, 2, 1.5, 3.0, (width >> 1) - 3)
	# Guarantee wood near the start.
	_blob(Data.Terrain.FOREST, Vector2(left.x + 1, sy - 4.5), 2.6, width)
	_blob(Data.Terrain.FOREST, Vector2(left.x + 2, sy + 4.5), 2.6, width)
	for x in range((width >> 1), width):
		for y in height:
			tiles[y * width + x] = tiles[y * width + mirror_x(x)]
	for s: Vector2i in [left, right]:
		_clear(s, 3)
	starts = [tile_center(left), tile_center(right)]
	_place_berries(left, right)
	_place_sites(left)
	for x in width:
		for y in height:
			if tiles[y * width + x] == Data.Terrain.FOREST:
				trees.append(tile_center(Vector2i(x, y)))


func mirror_x(x: int) -> int:
	return width - 1 - x


func tile_center(t: Vector2i) -> Vector2:
	return (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE


func tile_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / Data.TILE), floori(pos.y / Data.TILE))


func in_bounds(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < width and t.y < height


func terrain_at_tile(t: Vector2i) -> int:
	if not in_bounds(t):
		return Data.Terrain.WATER
	return tiles[t.y * width + t.x]


func terrain_at(pos: Vector2) -> int:
	return terrain_at_tile(tile_of(pos))


func world_size() -> Vector2:
	return Vector2(width, height) * Data.TILE


func walkable(pos: Vector2) -> bool:
	var t: int = terrain_at(pos)
	return t != Data.Terrain.WATER and t != Data.Terrain.MOUNTAIN


func count_trees(pos: Vector2, radius: float) -> int:
	var n := 0
	var c: Vector2i = tile_of(pos)
	var r: int = ceili(radius / Data.TILE)
	for x in range(c.x - r, c.x + r + 1):
		for y in range(c.y - r, c.y + r + 1):
			var t := Vector2i(x, y)
			if terrain_at_tile(t) == Data.Terrain.FOREST and tile_center(t).distance_to(pos) <= radius:
				n += 1
	return n


func berries_near(pos: Vector2, radius: float) -> float:
	var total := 0.0
	for b in berries:
		var pb: Vector2 = b["pos"]
		if pb.distance_to(pos) <= radius:
			total += float(b["amount"])
	return total


func _blob(terrain: int, c: Vector2, r: float, x_max: int) -> void:
	for x in range(maxi(0, floori(c.x - r - 1)), mini(x_max, ceili(c.x + r + 1))):
		for y in range(maxi(0, floori(c.y - r - 1)), mini(height, ceili(c.y + r + 1))):
			if Vector2(x, y).distance_to(c) < r + _rng.randf_range(-0.5, 0.5):
				tiles[y * width + x] = terrain


func _blobs(terrain: int, n: int, r_min: float, r_max: float, x_max: int = -1) -> void:
	var limit: int = x_max if x_max > 0 else (width >> 1)
	for i in n:
		var c := Vector2(_rng.randf_range(0, limit), _rng.randf_range(0, height))
		_blob(terrain, c, _rng.randf_range(r_min, r_max), limit)


func _clear(c: Vector2i, r: int) -> void:
	for x in range(c.x - r, c.x + r + 1):
		for y in range(c.y - r, c.y + r + 1):
			if in_bounds(Vector2i(x, y)) and Vector2(x - c.x, y - c.y).length() <= r + 0.5:
				tiles[y * width + x] = Data.Terrain.GRASS


func _set_tile(t: Vector2i, terrain: int) -> void:
	if in_bounds(t):
		tiles[t.y * width + t.x] = terrain


func _place_berries(left: Vector2i, right: Vector2i) -> void:
	var a: float = _rng.randf_range(PI * 0.55, PI * 1.45)
	var off1 := Vector2.from_angle(a) * 3.5
	var off2 := Vector2.from_angle(_rng.randf_range(-0.9, 0.9)) * 10.0
	var jit: Array[Vector2] = []
	for i in 7:
		jit.append(Vector2(_rng.randf_range(-1.2, 1.2), _rng.randf_range(-1.2, 1.2)))
	for off: Vector2 in [off1, off2]:
		for side in 2:
			var base := Vector2(left) if side == 0 else Vector2(right)
			var o := off if side == 0 else Vector2(-off.x, off.y)
			for j in jit:
				var jj := j if side == 0 else Vector2(-j.x, j.y)
				var t := Vector2i((base + o + jj).round())
				t = Vector2i(clampi(t.x, 1, width - 2), clampi(t.y, 1, height - 2))
				_set_tile(t, Data.Terrain.GRASS)
				berries.append({"id": berries.size(), "pos": tile_center(t) + Vector2(_rng.randf_range(-12, 12), _rng.randf_range(-12, 12)),
					"amount": Data.BERRY_START, "max": Data.BERRY_START})


func _add_site(type: String, t: Vector2i) -> void:
	_set_tile(t, Data.Terrain.MOUNTAIN if type == "iron" else Data.Terrain.GRASS)
	# Open the ring around the site so villagers can reach it.
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var n := Vector2i(t.x + dx, t.y + dy)
			if (dx != 0 or dy != 0) and terrain_at_tile(n) != Data.Terrain.GRASS:
				_set_tile(n, Data.Terrain.GRASS)
	sites.append({"id": sites.size(), "type": type, "pos": tile_center(t), "tile": t, "building": -1})


func _free_tile(centre: Vector2i, d_min: float, d_max: float) -> Vector2i:
	for attempt in 80:
		var t := centre + Vector2i((Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(d_min, d_max)).round())
		if t.x < 2 or t.x >= (width >> 1) - 1 or t.y < 2 or t.y >= height - 2:
			continue
		var ok := true
		for s in sites:
			if Vector2(s["tile"]).distance_to(Vector2(t)) < 3.0 or Vector2(Vector2i(width - 1 - t.x, t.y)).distance_to(Vector2(s["tile"])) < 3.0:
				ok = false
		if ok:
			return t
	return centre + Vector2i(0, 5)


func _place_sites(left: Vector2i) -> void:
	var specs := [["hunting", 3.0, 5.0], ["iron", 5.0, 7.5], ["grassland", 4.0, 7.0]]
	for spec in specs:
		var t: Vector2i = _free_tile(left, spec[1], spec[2])
		_add_site(spec[0], t)
		_add_site(spec[0], Vector2i(mirror_x(t.x), t.y))
		if spec[0] == "hunting":
			for side in 2:
				var c: Vector2i = t if side == 0 else Vector2i(mirror_x(t.x), t.y)
				for k in 3:
					_set_tile(c + Vector2i((Vector2.from_angle(_rng.randf() * TAU) * 2.0).round()), Data.Terrain.FOREST)
	# Neutral holy sites in the middle, rotationally symmetric.
	var y1: int = _rng.randi_range(5, 9)
	var xm: int = (width >> 1) + _rng.randi_range(-1, 0)
	_add_site("holy", Vector2i(xm, y1))
	_add_site("holy", Vector2i(width - 1 - xm, height - 1 - y1))


## Sites of a type, optionally only free ones.
func sites_of(type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in sites:
		if s["type"] == type:
			out.append(s)
	return out
