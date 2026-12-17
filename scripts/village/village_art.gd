extends RefCounted
## Kenney "RTS medieval" art lookup. See assets/village/CATALOG.md.

const ROOT := "res://assets/village/"
const SHEET := ROOT + "tiles/medieval_tilesheet_corrected.png"
const TILE := 64
const MARGIN := 32
const SPACING := 32

# role -> unit file number (blue/owner 0 set)
const UNITS := {
	"worker": "01", "gatherer": "01b", "healer": "02", "swordsman": "03",
	"axeman": "04", "priest": "05",
	# no bow, horse or ranged sprites exist in the pack
	"archer": "03", "rider": "04",
}
# per owner (0..3) replacement file numbers; absent roles use the tint-free blue set
const UNIT_SETS := [
	{},
	{"worker": "07", "gatherer": "06", "healer": "08", "swordsman": "09", "axeman": "10", "priest": "11", "archer": "09", "rider": "10"},
	{"worker": "13", "gatherer": "12", "healer": "14", "swordsman": "15", "axeman": "16", "priest": "17", "archer": "15", "rider": "16"},
	{"worker": "19", "gatherer": "18", "healer": "20", "swordsman": "21", "axeman": "22", "priest": "23", "archer": "21", "rider": "22"},
]

const STRUCTURES := {
	"town_centre": "09", "house": "17", "hut": "10", "farm": "19",
	"lumber_camp": "16", "watchtower": "23", "outpost": "02", "war_camp": "05",
	"mine": "08", "stables": "21", "shrine": "04", "forge": "20",
	"market": "22", "longhouse": "09", "archery": "03", "statue": "12",
	"wall": "02",  # PLACEHOLDER: gatehouse; walls are best drawn from tiles
}

# name -> tile (column, row) in the sheet
const TILES := {
	"grass": Vector2i(0, 0), "grass2": Vector2i(1, 0),
	"sand": Vector2i(2, 0), "sand2": Vector2i(3, 0),
	"dirt": Vector2i(0, 1), "dirt2": Vector2i(1, 1),
	"stone_ground": Vector2i(2, 1), "stone_ground2": Vector2i(3, 1),
	"water": Vector2i(0, 2), "water2": Vector2i(1, 2),
	"snow": Vector2i(2, 2), "snow2": Vector2i(3, 2),
	"forest1": Vector2i(0, 3), "forest2": Vector2i(1, 3), "forest3": Vector2i(2, 3), "forest4": Vector2i(3, 3),
	"pine1": Vector2i(0, 4), "pine2": Vector2i(1, 4), "pine3": Vector2i(2, 4), "pine4": Vector2i(3, 4),
	"sprouts1": Vector2i(0, 5), "sprouts2": Vector2i(1, 5), "sprouts3": Vector2i(2, 5), "sprouts4": Vector2i(3, 5),
	"field1": Vector2i(0, 6), "field2": Vector2i(1, 6), "field3": Vector2i(2, 6), "field4": Vector2i(3, 6),
	# transparent object sprites (centred in the 64x64 cell, no grass behind)
	"tree_small": Vector2i(4, 3), "tree_tall": Vector2i(5, 3), "pine_small": Vector2i(6, 3), "pine_big": Vector2i(7, 3),
	"stump": Vector2i(8, 3), "log": Vector2i(9, 3),
	"rock1": Vector2i(4, 4), "rock2": Vector2i(5, 4), "rock3": Vector2i(6, 4), "rock4": Vector2i(7, 4),
	"ore_stone": Vector2i(8, 4), "ore_gold": Vector2i(9, 4), "bush": Vector2i(10, 4),
	"clay1": Vector2i(4, 5), "clay2": Vector2i(5, 5), "clay3": Vector2i(6, 5), "clay4": Vector2i(7, 5),
	"ore_copper": Vector2i(8, 5), "ore_copper_gold": Vector2i(9, 5),
	"berry_bush": Vector2i(10, 5),  # opaque: includes a grass background
	"campfire": Vector2i(17, 6),
	# flowers: none in this pack
}

# role -> tile name or structure for the non-unit, non-building roles
const ROLE_TILES := {
	"grass": "grass", "water": "water", "dirt": "dirt", "sand": "sand", "snow": "snow",
	"tree": "tree_tall", "pine": "pine_big", "berry_bush": "berry_bush",
	"stone": "rock3", "ore": "ore_gold", "iron_ore": "ore_copper",
	"mountain": "stone_ground",  # PLACEHOLDER: no mountain art, use grey ground + rocks
	"rock": "rock4", "flowers": "sprouts3",  # PLACEHOLDER: sprouts stand in for flowers
	"campfire": "campfire", "log": "log",
}

static var _cache := {}


## Loads PNGs straight from disk so the game works without Godot's import cache
## (a fresh checkout has no .godot/imported until the editor or `godot --import` has run).
## Revisit if we ever export a build.
static func _load(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D = null
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img != null:
		tex = ImageTexture.create_from_image(img)
	_cache[path] = tex
	return tex


static func sheet() -> Texture2D:
	return _load(SHEET)


static func roles() -> Array:
	var r: Array = []
	r.append_array(UNITS.keys())
	r.append_array(STRUCTURES.keys())
	r.append_array(ROLE_TILES.keys())
	return r


static func tile_region(name: String) -> Rect2i:
	var t: Vector2i = TILES[name]
	return Rect2i(MARGIN + t.x * (TILE + SPACING), MARGIN + t.y * (TILE + SPACING), TILE, TILE)


static func faction_tint(owner: int) -> Color:
	# Units and structures already come in per-owner colours (see texture());
	# this tint is for things that don't (tiles, structures), via modulate.
	match owner:
		0: return Color(0.75, 0.88, 1.0)
		1: return Color(1.0, 0.72, 0.68)
		2: return Color(0.72, 1.0, 0.72)
		3: return Color(0.85, 0.85, 0.85)
	return Color.WHITE


static func texture(role: String, owner: int = 0) -> Texture2D:
	var key := "%s@%d" % [role, owner]
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = null
	if UNITS.has(role):
		var n: String = UNITS[role]
		var variant: Dictionary = UNIT_SETS[clampi(owner, 0, UNIT_SETS.size() - 1)]
		if variant.has(role):
			n = variant[role]
		tex = _load(ROOT + "units/medievalUnit_%s.png" % n)
	elif STRUCTURES.has(role):
		tex = _load(ROOT + "structures/medievalStructure_%s.png" % STRUCTURES[role])
	elif ROLE_TILES.has(role):
		var at := AtlasTexture.new()
		at.atlas = sheet()
		at.region = Rect2(tile_region(ROLE_TILES[role]))
		tex = at
	_cache[key] = tex
	return tex
