extends SceneTree
## Headless test of the village HUD. Run:
## HOME=/tmp/godot-home-tribes godot --headless --path . --debug --script res://tests/test_village_hud.gd < /dev/null

const VillageGame = preload("res://sim/village/village_game.gd")
const Hud = preload("res://scripts/village/village_hud.gd")

var _failed := false
var _built: Array[String] = []


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		print("FAIL: ", what)


func _init() -> void:
	var game := VillageGame.new(3, true)
	var holder := Control.new()
	get_root().add_child(holder)
	var hud: Control = Hud.new()
	holder.add_child(hud)
	hud.build_chosen.connect(func(t: String) -> void: _built.append(t))
	hud.setup(game)
	for i in 600:
		game.step(0.1)
	await process_frame
	await process_frame

	_check(hud._tokens_label.text != "", "tokens label")
	_check(hud._wood_label.text.begins_with("wood "), "wood label: " + hud._wood_label.text)
	_check(hud._people_label.text.begins_with("people "), "people label: " + hud._people_label.text)
	_check(hud._time_label.text == "01:00", "time label: " + hud._time_label.text)
	_check(hud._buttons.size() == 14, "14 palette buttons")

	var tc := game.town_centre(0)
	hud.set_selected_building(tc.id)
	hud.set_placing("farm")
	await process_frame
	await process_frame
	_check(hud._sel_panel.visible, "selected panel visible")
	_check(hud._sel_info.text.contains("garrison"), "garrison line: " + hud._sel_info.text)
	_check(not hud._sel_demolish.visible, "no demolish for town centre")
	_check((hud._buttons["farm"] as Button).get_theme_stylebox("normal") != null, "farm active style")

	hud._on_build_pressed("farm")
	hud._on_build_pressed("house")
	_check(_built == ["" , "house"], "build_chosen emits cancel for active: " + str(_built))

	hud.show_message("hello")
	_check(hud._toast.visible and hud._toast.text == "hello", "toast")

	hud.set_selected_building(999999)
	await process_frame
	_check(not hud._sel_panel.visible, "panel closes for missing building")

	game.winner = 0
	await process_frame
	_check(hud._over_panel.visible and hud._over_label.text.begins_with("Victory"), "victory banner")
	game.winner = 1
	await process_frame
	_check(hud._over_label.text == "Defeat", "defeat banner")

	print("village hud test: ", "FAILED" if _failed else "ok")
	quit(1 if _failed else 0)
