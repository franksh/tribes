## Terrain, resource sites, capital and outposts. Handles clicking sites and settlements.
extends Node2D

const Game = preload("res://sim/game.gd")
const Data = preload("res://sim/data.gd")
const RegionMap = preload("res://sim/region_map.gd")

signal settlement_selected(idx: int)

const TILE := 16
const HIT_RADIUS := 12.0

const TERRAIN_COLORS := {
	RegionMap.Terrain.WATER: Color("4a6f86"),
	RegionMap.Terrain.SAND: Color("c9b88a"),
	RegionMap.Terrain.GRASS: Color("87976a"),
	RegionMap.Terrain.FOREST: Color("5a7556"),
	RegionMap.Terrain.HILLS: Color("9a8a68"),
	RegionMap.Terrain.STEPPE: Color("b5a56c"),
	RegionMap.Terrain.MOUNTAIN: Color("7d7a76"),
}
# Marker fill and polygon sides per site kind (0 = circle-ish).
const SITE_STYLE := {
	"forest": {"color": Color("2f7d3e"), "sides": 3},
	"river": {"color": Color("3d8fd1"), "sides": 0},
	"hills": {"color": Color("8a5a3a"), "sides": 4},
	"steppe": {"color": Color("e0b43c"), "sides": 5},
	"grove": {"color": Color("a05cc4"), "sides": 6},
}
const OUTLINE := Color("1d1a17")

var game: Game
var selected := 0
var _hover_site := -1
var _hover_settlement := -1
var _font: Font = ThemeDB.fallback_font
var _texture: ImageTexture


static func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * TILE


func setup(g: Game) -> void:
	game = g
	var img := Image.create(game.map.width, game.map.height, false, Image.FORMAT_RGB8)
	for y in game.map.height:
		for x in game.map.width:
			var c: Color = TERRAIN_COLORS[game.map.terrain_at(Vector2i(x, y))]
			# Light per-tile variation so large areas are not flat.
			var n := float((x * 73856093) ^ (y * 19349663)) / 1000.0
			c = c.lightened(0.04 * (sin(n) )) 
			img.set_pixel(x, y, c)
	_texture = ImageTexture.create_from_image(img)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(_delta: float) -> void:
	var m := get_local_mouse_position()
	_hover_settlement = -1
	_hover_site = -1
	var best := HIT_RADIUS
	for i in game.settlements.size():
		var d := m.distance_to(cell_center(game.settlements[i]["cell"]))
		if d < best:
			best = d
			_hover_settlement = i
	if _hover_settlement < 0:
		for i in game.map.sites.size():
			var d := m.distance_to(cell_center(game.map.sites[i]["cell"]))
			if d < best:
				best = d
				_hover_site = i
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEvent and event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if _hover_settlement >= 0:
		selected = _hover_settlement
		settlement_selected.emit(selected)
	elif _hover_site >= 0 and game.can_found_outpost(_hover_site):
		game.found_outpost(_hover_site)
		selected = game.settlements.size() - 1
		settlement_selected.emit(selected)


func _draw() -> void:
	draw_texture_rect(_texture, Rect2(Vector2.ZERO, Vector2(game.map.width, game.map.height) * TILE), false)
	var t := Time.get_ticks_msec() / 1000.0

	# Range ring while hovering anything of interest.
	if _hover_site >= 0 or _hover_settlement >= 0:
		for s in game.settlements:
			var p := cell_center(s["cell"])
			draw_circle(p, Data.OUTPOST_RANGE * TILE, Color(1, 1, 1, 0.07))
			draw_arc(p, Data.OUTPOST_RANGE * TILE, 0.0, TAU, 96, Color(1, 1, 1, 0.45), 1.5)

	for i in game.map.sites.size():
		_draw_site(i, t)
	for i in game.settlements.size():
		_draw_settlement(i)
	_draw_tooltip()


func _poly(center: Vector2, radius: float, sides: int, color: Color, outline := true) -> void:
	var pts := PackedVector2Array()
	var n := sides if sides > 0 else 16
	var rot := -PI / 2.0 if sides != 4 else PI / 4.0
	for k in n:
		var a := rot + TAU * k / n
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	draw_colored_polygon(pts, color)
	if outline:
		pts.append(pts[0])
		draw_polyline(pts, OUTLINE, 1.5)


func _draw_site(i: int, t: float) -> void:
	var site: Dictionary = game.map.sites[i]
	var p := cell_center(site["cell"])
	var style: Dictionary = SITE_STYLE[site["kind"]]
	var claimed: bool = site["claimed"]
	var in_range := game.site_in_range(i)
	var col: Color = style["color"]
	if not claimed and not in_range:
		col = col.darkened(0.35)
		col.a = 0.75
	if i == _hover_site:
		draw_circle(p, 13.0, Color(1, 1, 1, 0.35))
	if not claimed and in_range:
		var ok := game.can_found_outpost(i)
		var pulse := 0.5 + 0.5 * sin(t * 4.0)
		var ring := Color("f2e6a0") if ok else Color("c98f4a")
		draw_arc(p, 11.0 + 2.0 * pulse * (1.0 if ok else 0.0), 0.0, TAU, 24, ring, 2.0)
	_poly(p, 7.0, int(style["sides"]), col)
	# Richness pips under the marker.
	var r: int = site["richness"]
	for k in r:
		draw_circle(p + Vector2((k - (r - 1) / 2.0) * 5.0, 12.0), 1.8, Color("f6ecc0"))
		draw_arc(p + Vector2((k - (r - 1) / 2.0) * 5.0, 12.0), 1.8, 0.0, TAU, 8, OUTLINE, 0.8)
	if not claimed:
		_label(p + Vector2(0, -12), Data.SITE_KINDS[site["kind"]]["name"], 10, Color(1, 1, 1, 0.95 if in_range else 0.6))


func _draw_settlement(i: int) -> void:
	var s: Dictionary = game.settlements[i]
	var p := cell_center(s["cell"])
	var capital: bool = s["kind"] == "capital"
	if i == selected:
		draw_arc(p, 17.0 if capital else 13.0, 0.0, TAU, 32, Color("ffe27a"), 2.5)
	if i == _hover_settlement:
		draw_circle(p, 18.0 if capital else 14.0, Color(1, 1, 1, 0.25))
	if capital:
		# Keep with a flag.
		draw_rect(Rect2(p + Vector2(-9, -7), Vector2(18, 15)), Color("d9cfb8"))
		draw_rect(Rect2(p + Vector2(-9, -7), Vector2(18, 15)), OUTLINE, false, 1.5)
		for k in 3:
			draw_rect(Rect2(p + Vector2(-9 + k * 7, -11), Vector2(4, 4)), Color("d9cfb8"))
		draw_line(p + Vector2(0, -11), p + Vector2(0, -22), OUTLINE, 1.5)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -22), p + Vector2(9, -19), p + Vector2(0, -16)]), Color("c4412f"))
		_label(p + Vector2(0, 21), "Capital", 12, Color("fff3c8"))
	else:
		var roof := PackedVector2Array([p + Vector2(-6, -1), p + Vector2(0, -8), p + Vector2(6, -1)])
		draw_rect(Rect2(p + Vector2(-5, -1), Vector2(10, 7)), Color("e8dcc0"))
		draw_colored_polygon(roof, Color("b5452f"))
		draw_rect(Rect2(p + Vector2(-5, -1), Vector2(10, 7)), OUTLINE, false, 1.0)
		var kind: String = game.map.sites[s["site"]]["kind"]
		_label(p + Vector2(0, 20), "%s outpost" % Data.SITE_KINDS[kind]["name"], 10, Color("fff3c8"))


func _draw_tooltip() -> void:
	if _hover_site < 0:
		return
	var site: Dictionary = game.map.sites[_hover_site]
	var info: Dictionary = Data.SITE_KINDS[site["kind"]]
	var text := "%s (richness %d)" % [info["name"], site["richness"]]
	if not site["claimed"]:
		if not game.site_in_range(_hover_site):
			text += "\nOut of range"
		else:
			text += "\nFound outpost: %d materials" % ceili(game.outpost_cost())
			if game.phase != Game.Phase.GROWTH:
				text += " (not now)"
			elif not game.can_found_outpost(_hover_site):
				text += " (need more)"
	var p := cell_center(site["cell"]) + Vector2(14, 14)
	var lines := text.split("\n")
	var w := 0.0
	for l in lines:
		w = maxf(w, _font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	draw_rect(Rect2(p - Vector2(4, 12), Vector2(w + 8, lines.size() * 15 + 4)), Color(0.08, 0.07, 0.06, 0.85))
	for k in lines.size():
		draw_string(_font, p + Vector2(0, k * 15), lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("fff3c8"))


func _label(center: Vector2, text: String, size: int, color: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := center - Vector2(w / 2.0, -size * 0.35)
	draw_string_outline(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.1, 0.08, 0.06, 0.9))
	draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
