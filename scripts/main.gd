## Scene setup, camera and run lifecycle for the v2 turn-based game.
extends Node2D

const Game = preload("res://sim/game.gd")
const MapView = preload("res://scripts/map_view.gd")
const SwarmView = preload("res://scripts/swarm_view.gd")
const Hud = preload("res://scripts/hud.gd")
const Dialogs = preload("res://scripts/dialogs.gd")

const PAN_SPEED := 700.0
const ZOOM_STEP := 1.12
const MAX_ZOOM := 2.5

var game: Game
var camera: Camera2D
var map_view: Node2D
var swarm_view: Node2D
var hud: Control
var dialogs: Control


func _ready() -> void:
	map_view = MapView.new()
	add_child(map_view)
	swarm_view = SwarmView.new()
	add_child(swarm_view)
	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(MapView.world_size().x)
	camera.limit_bottom = int(MapView.world_size().y)
	add_child(camera)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	_full_rect(hud)
	layer.add_child(hud)
	dialogs = Dialogs.new()
	_full_rect(dialogs)
	layer.add_child(dialogs)
	dialogs.new_run_requested.connect(start_run)
	start_run()


func _full_rect(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0


func start_run() -> void:
	game = Game.new(randi())
	map_view.setup(game)
	swarm_view.setup(game)
	hud.setup(game, map_view)
	dialogs.setup(game)
	camera.position = MapView.cell_center(game.map.capital)
	camera.zoom = Vector2.ONE * 1.4


func _min_zoom() -> float:
	var vp := get_viewport_rect().size
	var w := MapView.world_size()
	return maxf(vp.x / w.x, vp.y / w.y)


func _clamp_zoom(z: float) -> float:
	return clampf(z, _min_zoom(), MAX_ZOOM)


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		dir.x += 1.0
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		dir.y -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		dir.y += 1.0
	camera.zoom = Vector2.ONE * _clamp_zoom(camera.zoom.x)
	if dir != Vector2.ZERO:
		camera.position += dir.normalized() * PAN_SPEED * delta / camera.zoom.x
	_clamp_camera()


func _clamp_camera() -> void:
	var half := get_viewport_rect().size / camera.zoom.x / 2.0
	var w := MapView.world_size()
	camera.position.x = clampf(camera.position.x, minf(half.x, w.x / 2.0), maxf(w.x - half.x, w.x / 2.0))
	camera.position.y = clampf(camera.position.y, minf(half.y, w.y / 2.0), maxf(w.y - half.y, w.y / 2.0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.zoom = Vector2.ONE * _clamp_zoom(camera.zoom.x * ZOOM_STEP)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom = Vector2.ONE * _clamp_zoom(camera.zoom.x / ZOOM_STEP)
	elif event is InputEventMouseMotion:
		var held := Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if held:
			camera.position -= event.relative / camera.zoom.x
