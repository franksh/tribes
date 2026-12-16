## Wires the simulation, the view, the camera and the HUD together.
extends Node2D

const World = preload("res://sim/world.gd")
const WorldView = preload("res://scripts/world_view.gd")

const MAP_SIZE := Vector2i(96, 64)
const SIM_DT := 1.0 / 30.0
const PAN_SPEED := 600.0

var world
var view := WorldView.new()
var camera := Camera2D.new()
var hud := Label.new()
var _accum := 0.0


func _ready() -> void:
	world = World.new(MAP_SIZE.x, MAP_SIZE.y, randi())
	view.setup(world)
	add_child(view)

	camera.position = Vector2(world.hq * WorldView.TILE)
	add_child(camera)

	var layer := CanvasLayer.new()
	hud.position = Vector2(12, 8)
	layer.add_child(hud)
	add_child(layer)


func _process(delta: float) -> void:
	# Fixed-step simulation, independent of frame rate.
	_accum += delta
	while _accum >= SIM_DT:
		world.step(SIM_DT)
		_accum -= SIM_DT

	var dir := Vector2(
		Input.get_axis("ui_left", "ui_right"),
		Input.get_axis("ui_up", "ui_down"))
	camera.position += dir * PAN_SPEED * delta / camera.zoom.x

	hud.text = "Villagers: %d   Food: %d   (left click: set gathering site, arrows: pan, wheel: zoom)" % [
		world.villagers.size(), world.stored_food]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				world.set_gathering_site(view.screen_to_cell(get_global_mouse_position()))
			MOUSE_BUTTON_WHEEL_UP:
				camera.zoom = (camera.zoom * 1.1).clamp(Vector2(0.3, 0.3), Vector2(4, 4))
			MOUSE_BUTTON_WHEEL_DOWN:
				camera.zoom = (camera.zoom / 1.1).clamp(Vector2(0.3, 0.3), Vector2(4, 4))
