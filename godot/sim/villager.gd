## One autonomous villager. The player never controls it directly; it reads
## tribe-level orders (the gathering site) and decides on its own.
extends RefCounted

enum State { SEARCHING, TO_FOOD, GATHERING, TO_HOME }

const SPEED := 3.0  # tiles per second
const CAPACITY := 5
const SEARCH_RADIUS := 8
const GATHER_TIME := 0.5  # seconds per berry

var pos: Vector2  # in tile units
var state := State.SEARCHING
var carrying := 0
var target := Vector2i.ZERO
var path: Array[Vector2i] = []
var timer := 0.0


func _init(start: Vector2) -> void:
	pos = start


func cell() -> Vector2i:
	return Vector2i(roundi(pos.x), roundi(pos.y))


func step(world, dt: float) -> void:
	if not path.is_empty():
		_follow_path(dt)
		return

	match state:
		State.SEARCHING:
			var found: Vector2i = world.find_food_near(world.gathering_site, SEARCH_RADIUS)
			if found.x >= 0:
				target = found
				state = State.TO_FOOD
				_go(world, found)
			else:
				_go(world, world.random_walkable_near(world.gathering_site, SEARCH_RADIUS))
		State.TO_FOOD:
			state = State.GATHERING if cell() == target else State.SEARCHING
		State.GATHERING:
			timer += dt
			if timer >= GATHER_TIME:
				timer = 0.0
				carrying += world.take_food(target, 1)
				if carrying >= CAPACITY:
					state = State.TO_HOME
					_go(world, world.hq)
				elif world.food[world.idx(target)] == 0:
					state = State.SEARCHING
		State.TO_HOME:
			if cell() == world.hq:
				world.stored_food += carrying
				carrying = 0
				state = State.SEARCHING
			else:
				_go(world, world.hq)


func _go(world, to: Vector2i) -> void:
	path = world.find_path(cell(), to)
	if path.is_empty() and state != State.SEARCHING:
		state = State.SEARCHING  # unreachable, try something else


func _follow_path(dt: float) -> void:
	var next := Vector2(path[0])
	pos = pos.move_toward(next, SPEED * dt)
	if pos.is_equal_approx(next):
		path.remove_at(0)
