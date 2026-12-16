## Builds the scene tree, owns the Game and runs the fixed-step sim loop.
extends Node2D

const Game = preload("res://sim/game.gd")
const MapView = preload("res://scripts/map_view.gd")
const SwarmView = preload("res://scripts/swarm_view.gd")
const Hud = preload("res://scripts/hud.gd")
const Dialogs = preload("res://scripts/dialogs.gd")

const STEP := 1.0 / 20.0
const PAN_SPEED := 520.0
const ZOOM_MIN := 1.0
const ZOOM_MAX := 3.0

var game: Game
var camera: Camera2D
var _accum := 0.0


func _ready() -> void:
	game = Game.new(randi())

	var map_view := MapView.new()
	map_view.setup(game)
	add_child(map_view)

	var swarm := SwarmView.new()
	swarm.setup(game)
	add_child(swarm)

	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = game.map.width * MapView.TILE
	camera.limit_bottom = game.map.height * MapView.TILE
	camera.position = MapView.cell_center(game.map.capital)
	camera.zoom = Vector2(1.5, 1.5)
	add_child(camera)

	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Hud.new()
	hud.setup(game)
	layer.add_child(hud)
	var dialogs := Dialogs.new()
	dialogs.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialogs.setup(game)
	layer.add_child(dialogs)

	map_view.settlement_selected.connect(hud.set_selected)


func _process(delta: float) -> void:
	_accum = minf(_accum + delta, 0.5)
	while _accum >= STEP:
		game.step(STEP)
		_accum -= STEP

	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		dir.y += 1.0
	if dir != Vector2.ZERO:
		camera.position += dir.normalized() * PAN_SPEED * delta / camera.zoom.x
		camera.position = camera.position.clamp(Vector2.ZERO, Vector2(game.map.width, game.map.height) * MapView.TILE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var z := camera.zoom.x
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			z *= 1.15
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			z /= 1.15
		else:
			return
		z = clampf(z, ZOOM_MIN, ZOOM_MAX)
		camera.zoom = Vector2(z, z)
