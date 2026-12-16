## Draws the simulation. Swap this out (e.g. for a 3D view) without touching sim/.
extends Node2D

const TILE := 16
const TERRAIN_COLORS := [
	Color("3b6ea5"),  # water
	Color("d8c89a"),  # sand
	Color("6aa84f"),  # grass
	Color("2f5d2f"),  # forest
	Color("8a8a8a"),  # stone
]
const FOOD_COLOR := Color("b0306a")

var world
var _image: Image
var _texture: ImageTexture
var _map_sprite := Sprite2D.new()


func setup(w) -> void:
	world = w
	_image = Image.create(world.width, world.height, false, Image.FORMAT_RGB8)
	_redraw_tiles()
	_texture = ImageTexture.create_from_image(_image)
	_map_sprite.texture = _texture
	_map_sprite.centered = false
	_map_sprite.scale = Vector2(TILE, TILE)
	_map_sprite.show_behind_parent = true
	add_child(_map_sprite)


func _process(_delta: float) -> void:
	if world.food_changed:
		world.food_changed = false
		_redraw_tiles()
		_texture.update(_image)
	queue_redraw()


func _draw() -> void:
	var half := Vector2(TILE, TILE) / 2
	draw_rect(Rect2(Vector2(world.hq * TILE), Vector2(TILE, TILE)).grow(4), Color.SADDLE_BROWN)
	var flag := Vector2(world.gathering_site * TILE) + half
	draw_line(flag, flag - Vector2(0, 20), Color.WHITE, 2)
	draw_rect(Rect2(flag - Vector2(0, 20), Vector2(10, 6)), Color.RED)
	for v in world.villagers:
		var p: Vector2 = v.pos * TILE + half
		draw_circle(p, 4, Color.ORANGE if v.carrying > 0 else Color.WHITE)


func screen_to_cell(global_pos: Vector2) -> Vector2i:
	return Vector2i((to_local(global_pos) / TILE).floor())


func _redraw_tiles() -> void:
	for y in world.height:
		for x in world.width:
			var i: int = world.idx(Vector2i(x, y))
			var c: Color = FOOD_COLOR if world.food[i] > 0 else TERRAIN_COLORS[world.terrain[i]]
			_image.set_pixel(x, y, c)
