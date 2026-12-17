## Static terrain layer: tiles, trees and mountain rocks. Drawn once and cached by the engine.
extends Node2D

const VillageArt = preload("res://scripts/village/village_art.gd")
const Data = preload("res://sim/village/village_data.gd")

var map
var _atlas: Texture2D = load(VillageArt.SHEET)


func setup(m) -> void:
	map = m
	queue_redraw()


func _tile_tex(tile: String) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = _atlas
	at.region = Rect2(VillageArt.tile_region(tile))
	return at


func _draw() -> void:
	if map == null:
		return
	var grass := [_tile_tex("grass"), _tile_tex("grass2")]
	var water := [_tile_tex("water"), _tile_tex("water2")]
	var stone := [_tile_tex("stone_ground"), _tile_tex("stone_ground2")]
	var rocks := [_tile_tex("rock1"), _tile_tex("rock2"), _tile_tex("rock3"), _tile_tex("rock4")]
	var trees := [_tile_tex("tree_tall"), _tile_tex("pine_big"), _tile_tex("tree_small"), _tile_tex("pine_small")]
	var ts := float(Data.TILE)
	for y in map.height:
		for x in map.width:
			var terr: int = map.terrain_at_tile(Vector2i(x, y))
			var h: int = (x * 73856093 ^ y * 19349663) & 0x7fffffff
			var r := Rect2(x * ts, y * ts, ts, ts)
			match terr:
				Data.Terrain.WATER:
					draw_texture_rect(water[h % 2], r, false)
				Data.Terrain.MOUNTAIN:
					draw_texture_rect(stone[h % 2], r, false)
					draw_texture_rect(rocks[(h >> 3) % 4], r, false)
				_:
					draw_texture_rect(grass[h % 2], r, false)
	for p: Vector2 in map.trees:
		var h: int = (int(p.x) * 31 + int(p.y) * 17) & 0x7fffffff
		var s := 72.0
		draw_texture_rect(trees[h % 4], Rect2(p.x - s * 0.5, p.y - s * 0.7, s, s), false)
