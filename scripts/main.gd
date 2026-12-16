## Placeholder: owns a Game and steps it. The view layer is rebuilt on top of this.
extends Node2D

const Game = preload("res://sim/game.gd")

var game: Game


func _ready() -> void:
	game = Game.new(randi())


func _process(delta: float) -> void:
	if game.phase == Game.Phase.AUTUMN:
		game.choose_offer(0)
	game.step(delta)
