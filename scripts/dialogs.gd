## Season dialogs. Placeholder; the dialogs agent replaces this file.
extends Control

signal new_run_requested

var game


func setup(g) -> void:
	game = g
	mouse_filter = Control.MOUSE_FILTER_IGNORE
