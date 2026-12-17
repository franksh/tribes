## Village mini-game: scene setup, real-time stepping, camera, input, placement and commands.
extends Node2D

const VillageGame = preload("res://sim/village/village_game.gd")
const Data = preload("res://sim/village/village_data.gd")
const World = preload("res://scripts/village/village_world.gd")
const Hud = preload("res://scripts/village/village_hud.gd")

const PAN_SPEED := 900.0
const ZOOM_STEP := 1.12
const MIN_ZOOM := 0.2
const MAX_ZOOM := 2.5
const SNAP := 32.0
const MAX_SUBSTEP := 0.1
const MAX_SUBSTEPS := 60

var game
var world: Node2D
var camera: Camera2D
var hud: Control
var layer: CanvasLayer
var speed := 1.0
## Tests set this to a fixed simulated seconds per frame instead of real delta.
var fixed_delta := -1.0
var placing := ""
var _prev_speed := 1.0
var _over_announced := false
var _drag_moved := 0.0


func _ready() -> void:
	world = World.new()
	add_child(world)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	layer = CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud)
	hud.build_chosen.connect(_on_build_chosen)
	hud.upgrade_pressed.connect(_on_upgrade)
	hud.demolish_pressed.connect(_on_demolish)
	hud.priority_pressed.connect(func(id: int) -> void: game.set_priority(0, id, not game.buildings[id].priority))
	hud.stand_down_pressed.connect(func(id: int) -> void: game.set_stand_down(0, id, not game.buildings[id].stood_down))
	hud.speed_changed.connect(_on_speed_changed)
	start_game()


func start_game(seed_value: int = -1) -> void:
	if seed_value < 0:
		seed_value = randi() % 1000000
	game = VillageGame.new(seed_value, true)
	world.set_game(game)
	hud.setup(game)
	hud.set_selected_building(-1)
	_set_placing("")
	speed = 1.0
	_over_announced = false
	var ws := Vector2(game.map.width, game.map.height) * float(Data.TILE)
	var tc = game.town_centre(0)
	camera.position = tc.pos if tc != null else ws * 0.5
	camera.zoom = Vector2.ONE


# --- Frame loop ---

func _process(delta: float) -> void:
	_pan(delta)
	var dt := fixed_delta if fixed_delta > 0.0 else delta * speed
	if game.winner == -1:
		var remaining := dt
		var n := 0
		while remaining > 0.0 and n < MAX_SUBSTEPS:
			var s := minf(remaining, MAX_SUBSTEP)
			game.step(s)
			remaining -= s
			n += 1
	var events: Array = game.drain_events()
	for e: Dictionary in events:
		if e["type"] == "recruit" and e["owner"] == 0:
			hud.show_message("A villager took up arms at the %s" % String(Data.BUILDINGS[e["building"]]["name"]).to_lower())
	world.add_events(events)
	if game.winner != -1 and not _over_announced:
		_over_announced = true
		hud.show_message("Victory!" if game.winner == 0 else "Defeat. Press R to restart")
	_update_view_rect()
	if placing != "":
		_update_ghost()


func _pan(delta: float) -> void:
	var v := Vector2(
		Input.get_axis("ui_left", "ui_right") + _key_axis(KEY_A, KEY_D),
		Input.get_axis("ui_up", "ui_down") + _key_axis(KEY_W, KEY_S))
	if v != Vector2.ZERO:
		camera.position += v.limit_length(1.0) * PAN_SPEED * delta / camera.zoom.x
		_clamp_camera()


func _key_axis(neg: Key, pos: Key) -> float:
	return (1.0 if Input.is_physical_key_pressed(pos) else 0.0) - (1.0 if Input.is_physical_key_pressed(neg) else 0.0)


func _clamp_camera() -> void:
	var ws := Vector2(game.map.width, game.map.height) * float(Data.TILE)
	camera.position = camera.position.clamp(Vector2.ZERO, ws)


func _update_view_rect() -> void:
	var size := get_viewport_rect().size / camera.zoom
	world.view_rect = Rect2(camera.get_screen_center_position() - size * 0.5, size)


# --- Input ---

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_on_key(event.keycode)
		return
	var over_ui := _over_gui()
	if event is InputEventMouseMotion:
		if event.button_mask & (MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT):
			_drag_moved += event.relative.length()
			camera.position -= event.relative / camera.zoom.x
			_clamp_camera()
	elif event is InputEventMagnifyGesture and not over_ui:
		_zoom(event.factor)
	elif event is InputEventPanGesture and not over_ui:
		# trackpad two-finger scroll zooms (up = in), like the mouse wheel
		_zoom(pow(ZOOM_STEP, -event.delta.y * 2.0))
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if not over_ui:
				_zoom(ZOOM_STEP if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP)
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				_drag_moved = 0.0
			elif mb.button_index == MOUSE_BUTTON_RIGHT and _drag_moved < 5.0 and placing != "":
				_set_placing("")
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not over_ui:
			world_click(get_global_mouse_position())


func _over_gui() -> bool:
	var c := get_viewport().gui_get_hovered_control()
	return c != null and c != hud


func _on_key(key: Key) -> void:
	match key:
		KEY_SPACE:
			if speed > 0.0:
				_prev_speed = speed
				speed = 0.0
			else:
				speed = _prev_speed
		# F-keys: the HUD uses 1-9 for its build palette
		KEY_F1: speed = 1.0
		KEY_F2: speed = 2.0
		KEY_F3: speed = 4.0
		KEY_R: start_game()
		KEY_ESCAPE:
			if placing != "":
				_set_placing("")


func _zoom(factor: float) -> void:
	var z := clampf(camera.zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	camera.zoom = Vector2.ONE * z


# --- Placement and selection ---

func _on_speed_changed(multiplier: float) -> void:
	speed = multiplier


func _on_build_chosen(type: String) -> void:
	_set_placing(type if Data.BUILDINGS.has(type) else "")


func _set_placing(type: String) -> void:
	placing = type
	world.ghost_type = type
	world.ghost_reason = ""
	hud.set_placing(type)
	if type != "":
		_update_ghost()


## Snapped position and reason for the ghost at a world position.
func placement_at(type: String, pos: Vector2) -> Dictionary:
	var p := (pos / SNAP).round() * SNAP
	var d: Dictionary = Data.BUILDINGS[type]
	if d["cls"] == "major":
		var best := Data.SITE_SNAP + 1.0
		for s: Dictionary in game.map.sites:
			if s["type"] != d["site"]:
				continue
			var dist: float = pos.distance_to(s["pos"])
			if dist < best:
				best = dist
				p = s["pos"]
	return {"pos": p, "reason": game.can_place(0, type, p)}


func _update_ghost() -> void:
	var r := placement_at(placing, get_global_mouse_position())
	world.ghost_pos = r["pos"]
	world.ghost_reason = r["reason"]


## Left click at a world position: place, or select / deselect.
func world_click(pos: Vector2) -> void:
	if placing != "":
		var r := placement_at(placing, pos)
		if r["reason"] != "":
			hud.show_message(r["reason"])
			return
		if game.place(0, placing, r["pos"]) == -1:
			hud.show_message("cannot build here")
			return
		return  # stay in placing mode; right click or Escape cancels
	var id := building_at(pos)
	_select(id)


func building_at(pos: Vector2) -> int:
	var best := -1
	var best_d := 1e9
	for b in game.buildings.values():
		var reach := 80.0 if b.type == "town_centre" else 44.0
		var dist: float = b.pos.distance_to(pos)
		if dist < reach and dist < best_d:
			best_d = dist
			best = b.id
	return best


func _select(id: int) -> void:
	world.selected_id = id
	hud.set_selected_building(id)


func _on_upgrade(id: int) -> void:
	var why: String = game.can_upgrade(0, id)
	if why != "":
		hud.show_message(why)
	else:
		game.upgrade(0, id)


func _on_demolish(id: int) -> void:
	if game.demolish(0, id):
		if world.selected_id == id:
			_select(-1)
	else:
		hud.show_message("cannot demolish that")
