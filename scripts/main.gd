## Placeholder entry point: creates a Game and does nothing else until the v2 views exist.
extends Node2D

const Game = preload("res://sim/game.gd")

var game: Game


func _ready() -> void:
	game = Game.new(randi())
