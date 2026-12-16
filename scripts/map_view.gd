## Terrain, rings, paths, sites and settlements. Reads the sim; clicks call sim actions.
extends Node2D

const Game = preload("res://sim/game.gd")
const Data = preload("res://sim/data.gd")
const RegionMap = preload("res://sim/region_map.gd")

const CELL := 16.0
const PICK_RADIUS := 18.0
const GOLD := Color("f2c94c")
const PILLAR_COLORS := {
	"might": Color("d2493a"), "plenty": Color("6fcf4f"), "craft": Color("d9962f"), "faith": Color("a070e0"),
}
const TERRAIN_COLORS := {
	RegionMap.Terrain.WATER: Color("3b5a6b"), RegionMap.Terrain.SAND: Color("b3a479"),
	RegionMap.Terrain.GRASS: Color("788f55"), RegionMap.Terrain.FOREST: Color("4d6944"),
	RegionMap.Terrain.HILLS: Color("8b7b5d"), RegionMap.Terrain.STEPPE: Color("a29a5f"),
	RegionMap.Terrain.MOUNTAIN: Color("86827d"),
}
const KIND_COLORS := {
	"forest": Color("3f8a4a"), "river": Color("55a8d8"), "meadow": Color("b4d45e"), "iron_hills": Color("9aa0ab"),
	"steppe": Color("d08c4a"), "marsh": Color("74a898"), "sacred_grove": Color("c49cf0"),
	"gold_seam": Color("f2c94c"), "giants_ruins": Color("e2dac4"), "mother_river": Color("63d0ff"),
}
const RING_CELLS := [10.0, 19.0, 28.5]

## Selected settlement index (for the build panel).
var selected := 0
## Site index under the mouse, -1 if none.
var hover_site := -1
var game: Game
var _tex: ImageTexture
var _foundable: Array[int] = []
var _time := 0.0


static func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL


static func world_size() -> Vector2:
	return Vector2(Data.MAP_W, Data.MAP_H) * CELL


func setup(g: Game) -> void:
	game = g
	selected = 0
	hover_site = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_build_texture()


func _build_texture() -> void:
	var m := game.map
	var img := Image.create(m.width, m.height, false, Image.FORMAT_RGB8)
	for y in m.height:
		for x in m.width:
			var c: Color = TERRAIN_COLORS[m.terrain_at(Vector2i(x, y))]
			var h := float((x * 73856093) ^ (y * 19349663)) 
			var v := (fposmod(h, 97.0) / 97.0 - 0.5) * 0.08
			img.set_pixel(x, y, Color(c.r + v, c.g + v, c.b + v))
	_tex = ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	_time += delta
	_foundable = game.foundable_sites()
	if selected >= game.settlements.size():
		selected = 0
	hover_site = _site_at(get_global_mouse_position()) if not _over_gui() else -1
	queue_redraw()


func _over_gui() -> bool:
	return get_viewport().gui_get_hovered_control() != null


func _site_at(pos: Vector2) -> int:
	var best := -1
	var best_d := PICK_RADIUS
	for i in game.map.sites.size():
		var d := pos.distance_to(cell_center(game.map.sites[i]["cell"]))
		if d < best_d:
			best_d = d
			best = i
	return best


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var pos := get_global_mouse_position()
	if game.phase == Game.Phase.FOUNDING:
		var i := _site_at(pos)
		if i in _foundable and game.found(i):
			selected = game.settlements.size() - 1
	else:
		var best := -1
		var best_d := PICK_RADIUS
		for i in game.settlements.size():
			var d := pos.distance_to(cell_center(game.settlements[i]["cell"]))
			if d < best_d:
				best_d = d
				best = i
		if best >= 0:
			selected = best


func _site_state(i: int) -> String:
	if game.map.sites[i]["claimed"]:
		return "claimed"
	return "open" if i in _foundable else "far"


## Public so the HUD tooltip and the map agree on what a site's state is.
func site_state(i: int) -> String:
	return _site_state(i)


func _draw() -> void:
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, world_size()), false)
	_draw_rings()
	_draw_paths()
	for i in game.map.sites.size():
		_draw_site(i)
	_draw_capital()
	_draw_selection()


func _draw_rings() -> void:
	var centre := cell_center(game.map.capital)
	for r in RING_CELLS:
		var pts := PackedVector2Array()
		for k in 97:
			var a := TAU * k / 96.0
			pts.append(centre + Vector2(cos(a) * r, sin(a) * r * RegionMap.Y_SQUASH) * CELL)
		draw_polyline(pts, Color(1, 1, 1, 0.13), 1.5, true)


func _draw_paths() -> void:
	var m := game.map
	var home := cell_center(m.capital)
	for i in m.capital_links:
		_draw_path(home, cell_center(m.sites[i]["cell"]), m.sites[i]["claimed"])
	for i in m.sites.size():
		for n in m.sites[i]["neighbors"]:
			if n > i:
				_draw_path(cell_center(m.sites[i]["cell"]), cell_center(m.sites[n]["cell"]),
					m.sites[i]["claimed"] and m.sites[n]["claimed"])


func _draw_path(a: Vector2, b: Vector2, claimed: bool) -> void:
	if claimed:
		draw_line(a, b, Color(0.1, 0.07, 0.04, 0.55), 6.0, true)
		draw_line(a, b, Color("f0dca0"), 3.5, true)
	else:
		draw_dashed_line(a, b, Color(1, 1, 1, 0.3), 1.5, 7.0)


func _draw_site(i: int) -> void:
	var site: Dictionary = game.map.sites[i]
	var info: Dictionary = Data.SITE_KINDS[site["kind"]]
	var pos := cell_center(site["cell"])
	var state := _site_state(i)
	var wonder: bool = info.get("wonder", false)
	var dim := 0.6 if state == "far" else 1.0
	var col: Color = KIND_COLORS[site["kind"]]
	var radius := 15.0 if wonder else 9.0
	if wonder:
		var glow := 0.5 + 0.5 * sin(_time * 2.0 + i)
		for k in 4:
			draw_circle(pos, radius + 16.0 - k * 4.0, Color(GOLD, (0.05 + 0.04 * glow) * dim * (k + 1) * 0.6))
	if state == "open":
		var pulse := 0.5 + 0.5 * sin(_time * 4.0)
		draw_arc(pos, radius + 6.0 + pulse * 5.0, 0.0, TAU, 32, Color(1, 0.95, 0.6, 0.9 - pulse * 0.5), 3.0, true)
		draw_circle(pos, radius + 4.0, Color(1, 0.95, 0.6, 0.18 + 0.15 * pulse))
	draw_circle(pos, radius + 2.0, Color(GOLD if wonder else Color(0.08, 0.06, 0.04), dim))
	draw_circle(pos, radius, Color(col, dim))
	_draw_glyph(site["kind"], pos, radius * 0.55, Color(0.1, 0.08, 0.06, 0.8 * dim))
	if state == "claimed":
		_draw_outpost(pos + Vector2(0, -radius - 6.0), 1.0)
	var font := ThemeDB.fallback_font
	var text: String = info["name"]
	var size := 17 if wonder else 13
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := pos + Vector2(-w / 2.0, radius + 16.0)
	draw_string(font, at + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.8 * dim))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(GOLD if wonder else Color(1, 1, 1), 0.95 * (1.0 if wonder else dim)))


func _draw_glyph(kind: String, pos: Vector2, r: float, c: Color) -> void:
	match kind:
		"forest", "sacred_grove":
			draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -r), pos + Vector2(r, r), pos + Vector2(-r, r)]), c)
		"iron_hills", "giants_ruins", "gold_seam", "steppe":
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-r, r), pos + Vector2(-r * 0.2, -r), pos + Vector2(r * 0.4, 0), pos + Vector2(r, r)]), c)
		"river", "mother_river":
			draw_polyline(PackedVector2Array([pos + Vector2(-r, -r * 0.4), pos + Vector2(0, r * 0.2), pos + Vector2(r, -r * 0.4)]), c, 2.0)
		_:
			draw_circle(pos, r * 0.6, c)


func _draw_outpost(pos: Vector2, s: float) -> void:
	# Tent with a flag.
	draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -8) * s, pos + Vector2(8, 4) * s, pos + Vector2(-8, 4) * s]), Color("e9d9b0"))
	draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -8) * s, pos + Vector2(2, 4) * s, pos + Vector2(-2, 4) * s]), Color("5a3d24"))
	draw_line(pos + Vector2(0, -8) * s, pos + Vector2(0, -15) * s, Color("3a2a1a"), 1.5)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -15) * s, pos + Vector2(7, -12) * s, pos + Vector2(0, -9) * s]), Color("d2493a"))


func _draw_capital() -> void:
	var pos := cell_center(game.map.capital)
	draw_circle(pos, 17.0, Color(0.08, 0.06, 0.04, 0.8))
	draw_circle(pos, 15.0, Color("c9a86a"))
	# Hut.
	draw_rect(Rect2(pos + Vector2(-8, -2), Vector2(16, 10)), Color("6b4a2c"))
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-11, -2), pos + Vector2(0, -12), pos + Vector2(11, -2)]), Color("a5472f"))
	var font := ThemeDB.fallback_font
	var w := font.get_string_size("Capital", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, pos + Vector2(-w / 2.0 + 1, 33), "Capital", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0, 0, 0, 0.8))
	draw_string(font, pos + Vector2(-w / 2.0, 32), "Capital", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)


func _draw_selection() -> void:
	if game.phase == Game.Phase.FOUNDING or selected >= game.settlements.size():
		return
	var pos := cell_center(game.settlements[selected]["cell"])
	var r := 24.0 if game.settlements[selected]["site"] < 0 else 22.0
	draw_arc(pos, r + sin(_time * 3.0) * 1.5, 0.0, TAU, 40, Color("fff2b0"), 2.5, true)
