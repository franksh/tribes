## Pure game state and rules. Knows nothing about rendering or input,
## so it can be tested headless and redrawn in 2D or 3D later.
extends RefCounted

const Villager = preload("res://sim/villager.gd")

enum Terrain { WATER, SAND, GRASS, FOREST, STONE }

const FOOD_PER_BUSH := 20
const FOOD_PER_VILLAGER := 10
const POP_CAP := 40

var width: int
var height: int
var terrain := PackedByteArray()
var food := PackedInt32Array()  # berries left on each tile
var astar := AStarGrid2D.new()
var rng := RandomNumberGenerator.new()

var hq := Vector2i.ZERO
var gathering_site := Vector2i.ZERO
var stored_food := 0
var villagers: Array[Villager] = []
var food_changed := false  # lets the view know it must redraw tiles


func _init(w: int, h: int, seed_value: int) -> void:
	width = w
	height = h
	rng.seed = seed_value
	_generate(seed_value)
	_setup_pathfinding()
	hq = _nearest_walkable(Vector2i(floori(w / 2.0), floori(h / 2.0)))
	gathering_site = hq
	for i in 5:
		spawn_villager()


func step(dt: float) -> void:
	for v in villagers:
		v.step(self, dt)
	if stored_food >= FOOD_PER_VILLAGER and villagers.size() < POP_CAP:
		stored_food -= FOOD_PER_VILLAGER
		spawn_villager()


func spawn_villager() -> void:
	villagers.append(Villager.new(Vector2(hq)))


func idx(cell: Vector2i) -> int:
	return cell.y * width + cell.x


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func is_walkable(cell: Vector2i) -> bool:
	if not in_bounds(cell):
		return false
	var t := terrain[idx(cell)]
	return t == Terrain.SAND or t == Terrain.GRASS


func set_gathering_site(cell: Vector2i) -> void:
	if in_bounds(cell):
		gathering_site = cell


func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	return astar.get_id_path(from, to)


## Closest tile with food within `radius` of `center`, or (-1, -1).
func find_food_near(center: Vector2i, radius: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_dist := INF
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			var c := Vector2i(x, y)
			if in_bounds(c) and food[idx(c)] > 0:
				var d := (c - center).length_squared()
				if d < best_dist:
					best_dist = d
					best = c
	return best


## Removes up to `amount` food from a tile, returns how much was taken.
func take_food(cell: Vector2i, amount: int) -> int:
	var i := idx(cell)
	var taken := mini(amount, food[i])
	food[i] -= taken
	if taken > 0:
		food_changed = true
	return taken


func random_walkable_near(center: Vector2i, radius: int) -> Vector2i:
	for attempt in 20:
		var c := center + Vector2i(rng.randi_range(-radius, radius), rng.randi_range(-radius, radius))
		if is_walkable(c):
			return c
	return center


func _generate(seed_value: int) -> void:
	# Elevation + moisture noise, same idea as the old redblobgames-based generator.
	var elevation := FastNoiseLite.new()
	elevation.seed = seed_value
	elevation.frequency = 0.04
	var moisture := FastNoiseLite.new()
	moisture.seed = seed_value + 1
	moisture.frequency = 0.08

	terrain.resize(width * height)
	food.resize(width * height)
	for y in height:
		for x in width:
			var e := (elevation.get_noise_2d(x, y) + 1.0) / 2.0
			var m := (moisture.get_noise_2d(x, y) + 1.0) / 2.0
			var t: int
			if e < 0.35:
				t = Terrain.WATER
			elif e < 0.4:
				t = Terrain.SAND
			elif e > 0.75:
				t = Terrain.STONE
			elif m > 0.6:
				t = Terrain.FOREST
			else:
				t = Terrain.GRASS
			var i := y * width + x
			terrain[i] = t
			food[i] = FOOD_PER_BUSH if t == Terrain.GRASS and m > 0.45 and rng.randf() < 0.15 else 0


func _setup_pathfinding() -> void:
	astar.region = Rect2i(0, 0, width, height)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in height:
		for x in width:
			var c := Vector2i(x, y)
			astar.set_point_solid(c, not is_walkable(c))


func _nearest_walkable(center: Vector2i) -> Vector2i:
	for r in maxi(width, height):
		for y in range(center.y - r, center.y + r + 1):
			for x in range(center.x - r, center.x + r + 1):
				if is_walkable(Vector2i(x, y)):
					return Vector2i(x, y)
	return center
