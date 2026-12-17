## Boots the village scene and plays about five simulated minutes through the view's input path.
extends SceneTree

const SIM_SECONDS := 300.0
const FRAMES := 1500

var _main: Node
var _frames := 0
var _ended := false


func _initialize() -> void:
	_main = load("res://scenes/village.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 1:
		_main.start_game(7)
		_main.fixed_delta = SIM_SECONDS / FRAMES
	if _main.game == null:
		return false
	var g = _main.game
	if _frames % 50 == 0 and g.winner == -1:
		_try_build()
	if _frames == 400:
		_main.hud.build_chosen.emit("house")
		assert(_main.placing == "house")
		_main.hud.build_chosen.emit("")
		assert(_main.placing == "")
	if _frames >= FRAMES:
		assert(g.buildings_of(0).size() > 1, "no player buildings were placed")
		print("village scene ended: %.0fs simulated, %d buildings, %d units, winner %d" % [g.time, g.buildings.size(), g.units.size(), g.winner])
		_ended = true
		return true
	return false


# Places through the view's click path, cycling through building types around the Town Centre.
func _try_build() -> void:
	var g = _main.game
	var types := ["lumber_camp", "berry_hut", "house", "farm", "watchtower", "outpost"]
	var type: String = types[int(_frames / 50.0) % types.size()]
	var tc = g.town_centre(0)
	var ang := _frames * 0.7
	var pos: Vector2 = tc.pos + Vector2(150.0 + (_frames % 200), 0).rotated(ang)
	g.tokens[0] += 1.0
	_main.hud.build_chosen.emit(type)
	_main._update_ghost()
	_main.world_click(pos)
	_main.hud.build_chosen.emit("")
	# select and deselect through clicks
	_main.world_click(tc.pos)
	assert(_main.world.selected_id == tc.id)
	_main.world_click(tc.pos + Vector2(900, 900))
	assert(_main.world.selected_id == -1)
