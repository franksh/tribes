## Stub: the real dialogs (autumn choice, winter report, end screen) replace this file.
extends Control

const Game = preload("res://sim/game.gd")

var game: Game


func setup(g: Game) -> void:
	game = g
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if game != null and game.phase == Game.Phase.AUTUMN:
		game.choose_offer(0)
