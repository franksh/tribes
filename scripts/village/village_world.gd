## Dynamic world view: resources, sites, buildings, units, territory, placement ghost and effects.
## Reads the sim only; main owns input and commands.
extends Node2D

const VillageArt = preload("res://scripts/village/village_art.gd")
const Data = preload("res://sim/village/village_data.gd")
const Terrain = preload("res://scripts/village/village_terrain.gd")

const OWNER_COLORS := [Color(0.25, 0.55, 1.0), Color(1.0, 0.3, 0.25)]
const SITE_COLORS := {
	"iron": Color(0.85, 0.6, 0.35), "grassland": Color(0.6, 0.9, 0.35),
	"holy": Color(1.0, 0.95, 0.6), "hunting": Color(0.95, 0.5, 0.35),
}
const SITE_ICON := {"iron": "role:ore", "grassland": "role:flowers", "holy": "structure:shrine", "hunting": "structure:archery"}
# building type -> art role when they differ
const ART_ROLE := {
	"berry_hut": "hut", "archery_range": "archery", "paddock": "market", "temple": "statue",
}
# structure art that runs off the bottom of its frame in the Kenney pack
const CUT_BOTTOM := ["outpost", "watchtower", "hut", "wall"]
const EFFECT_CAP := 400
const ARC_STEPS := 48

var game
var terrain: Node2D
var selected_id := -1
var ghost_type := ""
var ghost_pos := Vector2.ZERO
var ghost_reason := ""
var view_rect := Rect2(-1e6, -1e6, 2e6, 2e6)

var _effects: Array[Dictionary] = []
var _units: Array = []
var _font: Font = ThemeDB.fallback_font
var _clock := 0.0
var _facing := {}


func set_game(g) -> void:
	game = g
	_effects.clear()
	selected_id = -1
	if terrain == null:
		terrain = Terrain.new()
		terrain.z_index = -10  # children draw over the parent otherwise
		add_child(terrain)
	terrain.setup(g.map)


func add_events(events: Array) -> void:
	for e: Dictionary in events:
		var t: String = e["type"]
		var fx := {}
		match t:
			"shot":
				fx = {"k": "ranged" if e["ranged"] else "melee", "a": e["from"], "b": e["to"], "life": 0.28 if e["ranged"] else 0.15, "owner": e["owner"]}
			"heal":
				fx = {"k": "heal", "a": e["to"], "b": e["to"], "life": 0.8, "owner": 0}
			"unit_died":
				fx = {"k": "puff", "a": e["pos"], "b": e["pos"], "life": 0.5, "owner": e["owner"], "size": 22.0}
			"building_destroyed":
				fx = {"k": "puff", "a": e["pos"], "b": e["pos"], "life": 1.0, "owner": e["owner"], "size": 70.0}
			"building_done":
				fx = {"k": "ring", "a": e["pos"], "b": e["pos"], "life": 0.7, "owner": e["owner"]}
		if fx.is_empty():
			continue
		fx["t"] = 0.0
		if _effects.size() < EFFECT_CAP:
			_effects.append(fx)


func _process(delta: float) -> void:
	_clock += delta
	var i := _effects.size() - 1
	while i >= 0:
		_effects[i]["t"] += delta
		if _effects[i]["t"] >= _effects[i]["life"]:
			_effects.remove_at(i)
		i -= 1
	queue_redraw()


static func art_role(type: String) -> String:
	return ART_ROLE.get(type, type)


func _visible(p: Vector2, margin: float = 80.0) -> bool:
	return view_rect.grow(margin).has_point(p)


func _draw() -> void:
	if game == null:
		return
	_draw_territory()
	_draw_resources()
	_draw_sites()
	_draw_buildings()
	_draw_units()
	_draw_ghost()
	_draw_effects()


# --- Territory ---

func _circles(who: int) -> Array:
	var out := []
	for b in game.buildings.values():
		if b.owner == who and not b.constructing:
			var r: float = Data.BUILDINGS[b.type]["radius"]
			if r > 0.0:
				out.append([b.pos, r])
	return out


func _draw_territory() -> void:
	for o in 2:
		var cs := _circles(o)
		var col: Color = OWNER_COLORS[o]
		for c in cs:
			draw_circle(c[0], c[1], Color(col, 0.05))
		for i in cs.size():
			var cp: Vector2 = cs[i][0]
			var cr: float = cs[i][1]
			if not view_rect.grow(cr).has_point(cp):
				continue
			var prev := cp + Vector2(cr, 0)
			for s in range(1, ARC_STEPS + 1):
				var a0 := TAU * (s - 0.5) / ARC_STEPS
				var cur := cp + Vector2(cr, 0).rotated(TAU * s / ARC_STEPS)
				var mid := cp + Vector2(cr, 0).rotated(a0)
				var inside := false
				for j in cs.size():
					if j != i and mid.distance_to(cs[j][0]) < cs[j][1]:
						inside = true
						break
				if not inside:
					draw_line(prev, cur, Color(col, 0.8), 2.0)
				prev = cur


# --- Resources and sites ---

func _draw_resources() -> void:
	var tex := VillageArt.texture("berry_bush")
	for b: Dictionary in game.map.berries:
		var p: Vector2 = b["pos"]
		if not _visible(p):
			continue
		var amt: float = b["amount"]
		if amt <= 0.01:
			continue
		var frac := clampf(amt / maxf(float(b["max"]), 0.001), 0.0, 1.0)
		var s := 22.0 + 30.0 * frac
		draw_texture_rect(tex, Rect2(p.x - s * 0.5, p.y - s * 0.5, s, s), false)


func _draw_sites() -> void:
	var pulse := 0.5 + 0.5 * sin(_clock * 3.0)
	for s: Dictionary in game.map.sites:
		var p: Vector2 = s["pos"]
		if not _visible(p, 120.0):
			continue
		var type: String = s["type"]
		var col: Color = SITE_COLORS.get(type, Color.WHITE)
		var taken: bool = int(s["building"]) != -1
		var a := 0.3 if taken else 0.55 + 0.45 * pulse
		draw_circle(p, Data.SITE_SNAP, Color(col, 0.10 if taken else 0.18))
		draw_arc(p, Data.SITE_SNAP + (0.0 if taken else 4.0 * pulse), 0.0, TAU, 40, Color(col, a), 2.5 if not taken else 1.5)
		if taken:
			continue
		var icon := _site_icon(type)
		if icon != null:
			draw_texture_rect(icon, Rect2(p.x - 20, p.y - 20, 40, 40), false, Color(1, 1, 1, 0.85))
		var label: String = Data.BUILDINGS[Data.SITE_BUILDING[type]]["name"]
		draw_string(_font, p + Vector2(-60, Data.SITE_SNAP + 16), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, Color(col.lightened(0.3), 0.95))


func _site_icon(type: String) -> Texture2D:
	var spec: String = SITE_ICON.get(type, "")
	if spec == "":
		return null
	var parts := spec.split(":")
	return VillageArt.texture(parts[1])


# --- Buildings ---

func _draw_buildings() -> void:
	var list: Array = game.buildings.values()
	list.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for b in list:
		if not _visible(b.pos, 120.0):
			continue
		_draw_building(b)


func _draw_building(b) -> void:
	var d: Dictionary = Data.BUILDINGS[b.type]
	var tex := VillageArt.texture(art_role(b.type), 0)
	var size := 120.0 if b.type == "town_centre" else (96.0 if d["cls"] == "major" else 80.0)
	var tint := VillageArt.faction_tint(b.owner) if b.owner != 0 else Color.WHITE
	if b.constructing:
		tint.a = 0.35 + 0.5 * b.progress
	var r := Rect2(b.pos.x - size * 0.5, b.pos.y - size * 0.62, size, size)
	if b.id == selected_id:
		draw_rect(r.grow(2), Color(1, 0.95, 0.3, 0.9), false, 2.0)
		draw_circle(b.pos + Vector2(0, size * 0.3), size * 0.5, Color(1, 0.95, 0.3, 0.12))
	draw_texture_rect(tex, r, false, tint)
	if CUT_BOTTOM.has(art_role(b.type)):
		draw_rect(Rect2(r.position.x + size * 0.04, r.end.y - size * 0.06, size * 0.92, size * 0.06), Color(0.5, 0.5, 0.54, tint.a))
	var bottom := r.end.y
	var cx: float = b.pos.x
	if b.type == "town_centre" and b.owner == 0:
		_draw_growth(b, r)
	if b.constructing:
		_bar(Vector2(cx - 24, bottom - 4), 48.0, b.progress, Color(0.95, 0.8, 0.2))
		return
	if b.hp < b.max_hp - 0.01:
		_bar(Vector2(cx - 24, r.position.y - 4), 48.0, b.hp / b.max_hp, Color(0.3, 0.9, 0.3), Color(0.8, 0.15, 0.1))
	var cls: String = d["cls"]
	if cls == "major":
		for i in b.level:
			draw_circle(Vector2(cx - (b.level - 1) * 5.0 + i * 10.0, bottom + 6), 3.5, Color(1, 0.85, 0.2))
			draw_arc(Vector2(cx - (b.level - 1) * 5.0 + i * 10.0, bottom + 6), 3.5, 0, TAU, 8, Color.BLACK, 1.0)
	if cls == "econ" or cls == "major":
		var e: float = clampf(b.efficiency, 0.0, 9.99)
		var col := Color(1, 0.3, 0.25) if e < 0.5 else (Color(1, 0.85, 0.3) if e < 0.8 else Color(0.85, 1, 0.85))
		var txt := "%d%%" % int(round(e * 100.0))
		if b.exhausted:
			txt = "empty"
			col = Color(1, 0.3, 0.25)
		draw_string(_font, Vector2(cx - 30, bottom + (22 if cls == "major" else 14)), txt, HORIZONTAL_ALIGNMENT_CENTER, 60, 12, col)
	var slots: int = b.garrison.size()
	var rs: Dictionary = game.refill_state(b) if slots > 0 and b.owner == 0 else {}
	if not rs.is_empty():
		var y := bottom + (12.0 if b.type == "town_centre" else 4.0)
		_bar(Vector2(cx - 24.0, y), 48.0, rs["progress"], Color(0.6, 0.6, 0.6) if rs["blocked"] else Color(1.0, 0.6, 0.25))
	if slots > 0:
		var x0: float = cx - (slots - 1) * 5.0
		for i in slots:
			var c: Vector2 = Vector2(x0 + i * 10.0, r.position.y + 2)
			if b.garrison[i] != -1:
				draw_circle(c, 3.5, OWNER_COLORS[b.owner])
			else:
				draw_arc(c, 3.5, 0, TAU, 8, Color(0.9, 0.9, 0.9, 0.7), 1.0)


func _draw_growth(b, r: Rect2) -> void:
	var st: Dictionary = game.pop_status(0)
	var col := Color(0.5, 0.85, 1.0)
	match st["state"]:
		"housing":
			col = Color(1.0, 0.75, 0.3)
		"food":
			col = Color(1.0, 0.45, 0.4)
	_bar(Vector2(b.pos.x - 30.0, r.end.y + 4.0), 60.0, st["progress"], col)


func _bar(pos: Vector2, w: float, frac: float, fg: Color, bg: Color = Color(0, 0, 0, 0.6)) -> void:
	draw_rect(Rect2(pos, Vector2(w, 5)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(pos + Vector2(1, 1), Vector2(w - 2, 3)), bg)
	draw_rect(Rect2(pos + Vector2(1, 1), Vector2((w - 2) * clampf(frac, 0.0, 1.0), 3)), fg)


# --- Units ---

static func _by_y(a, b) -> bool:
	return a.pos.y < b.pos.y


static func unit_role(u) -> String:
	if u.healer:
		return "healer"
	if u.horse:
		return "rider"
	if u.bow:
		return "archer"
	if u.axe:
		return "axeman"
	return "worker"


func _draw_units() -> void:
	_units.clear()
	for u in game.units.values():
		if _visible(u.pos, 60.0):
			_units.append(u)
	_units.sort_custom(_by_y)
	for u in _units:
		var role := unit_role(u)
		if u.horse and not u.healer:
			role = "axeman" if u.axe else "archer"  # the horse is drawn separately
		var tex := VillageArt.texture(role, u.owner)
		var walking: bool = u.state == "walk" or u.state == "flee"
		var bob := 0.0
		if walking:
			bob = absf(sin(_clock * 12.0 + u.id * 1.7)) * 3.0
		elif u.state == "work" or u.state == "build":
			bob = sin(_clock * 8.0 + u.id) * 1.5
		var dx: float = u.target_pos.x - u.pos.x
		if absf(dx) > 3.0:
			_facing[u.id] = 1.0 if dx > 0.0 else -1.0
		var face: float = _facing.get(u.id, 1.0)
		var s := 80.0
		var lift := 16.0 if u.horse else 0.0
		var feet: Vector2 = u.pos + Vector2(0, -bob - lift)
		draw_circle(u.pos + Vector2(0, 1), 8.0 if not u.horse else 14.0, Color(0, 0, 0, 0.22))
		if u.horse:
			_draw_horse(u.pos + Vector2(0, -bob * 0.5), face, u.armor_level)
		# the 128px frame has its feet near (64, 88)
		var k := s / 128.0
		draw_texture_rect(tex, Rect2(feet.x - 64.0 * k, feet.y - 88.0 * k, s, s), false)
		if u.bow and not u.healer:
			var c := feet + Vector2(face * 15.0, -26.0)
			var a0 := -1.1 if face > 0 else PI - 1.1
			draw_arc(c, 11.0, a0, a0 + 2.2, 10, Color(0.55, 0.35, 0.15), 2.5)
			draw_line(c + Vector2(face * 11.0 * cos(1.1), -11.0 * sin(1.1)), c + Vector2(face * 11.0 * cos(1.1), 11.0 * sin(1.1)), Color(0.9, 0.9, 0.85), 1.0)
		if u.armor_level > 0 and not u.healer:
			draw_circle(feet + Vector2(-face * 14.0, -26.0), 5.0 + u.armor_level, Color(0.7, 0.72, 0.78))
			draw_arc(feet + Vector2(-face * 14.0, -26.0), 5.0 + u.armor_level, 0, TAU, 12, Color(0.25, 0.25, 0.3), 1.5)
		if u.hp < u.max_hp - 0.01:
			_bar(feet + Vector2(-10, -s * 0.62), 20.0, u.hp / u.max_hp, Color(0.3, 0.9, 0.3), Color(0.8, 0.15, 0.1))


func _draw_horse(p: Vector2, face: float, armor: int) -> void:
	var coat := Color(0.5, 0.33, 0.17)
	var dark := Color(0.3, 0.19, 0.09)
	var body := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		body.append(p + Vector2(0, -12) + Vector2(cos(a) * 24.0, sin(a) * 10.0))
	for lx in [-15.0, -8.0, 8.0, 15.0]:
		draw_line(p + Vector2(lx, -8), p + Vector2(lx * 1.05, 0), dark, 3.0)
	draw_line(p + Vector2(-face * 22.0, -14), p + Vector2(-face * 30.0, -4), dark, 3.0)
	draw_colored_polygon(body, coat)
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(face * 16.0, -18), p + Vector2(face * 24.0, -18),
		p + Vector2(face * 34.0, -30), p + Vector2(face * 27.0, -32)]), coat)
	draw_circle(p + Vector2(face * 32.0, -29), 5.5, coat)
	draw_circle(p + Vector2(face * 34.0, -30), 1.2, Color.BLACK)
	if armor > 0:
		draw_rect(Rect2(p + Vector2(-10, -20), Vector2(20, 9)), Color(0.7, 0.72, 0.78, 0.9))


# --- Placement ghost ---

func _draw_ghost() -> void:
	if ghost_type == "":
		return
	var d: Dictionary = Data.BUILDINGS[ghost_type]
	var ok := ghost_reason == ""
	var col := Color(0.4, 1, 0.4, 0.65) if ok else Color(1, 0.35, 0.35, 0.65)
	var size := 96.0 if d["cls"] == "major" else 80.0
	draw_texture_rect(VillageArt.texture(art_role(ghost_type), 0),
		Rect2(ghost_pos.x - size * 0.5, ghost_pos.y - size * 0.62, size, size), false, col)
	draw_circle(ghost_pos, Data.BUILD_SPACING * 0.5, Color(col, 0.12))
	var rad: float = d["radius"]
	if rad > 0.0:
		draw_circle(ghost_pos, rad, Color(0.5, 1, 0.5, 0.07))
		draw_arc(ghost_pos, rad, 0, TAU, 64, Color(0.5, 1, 0.5, 0.5), 1.5)
	if not ok:
		draw_string(_font, ghost_pos + Vector2(-80, size * 0.5 + 18), ghost_reason, HORIZONTAL_ALIGNMENT_CENTER, 160, 14, Color(1, 0.6, 0.55))


# --- Effects ---

func _draw_effects() -> void:
	for fx in _effects:
		var f: float = fx["t"] / fx["life"]
		var a: Vector2 = fx["a"]
		var b: Vector2 = fx["b"]
		match fx["k"]:
			"ranged":
				var head := a.lerp(b, f)
				var tail := a.lerp(b, maxf(f - 0.25, 0.0))
				draw_line(tail, head, Color(1, 0.95, 0.7), 2.0)
			"melee":
				draw_line(b + Vector2(-6, -6), b + Vector2(6, 6), Color(1, 1, 1, 1.0 - f), 2.0)
				draw_line(b + Vector2(6, -6), b + Vector2(-6, 6), Color(1, 1, 1, 1.0 - f), 2.0)
			"heal":
				for i in 4:
					var ang := i * TAU / 4.0 + f * 3.0
					var p := b + Vector2(cos(ang) * 10.0, -f * 28.0 + sin(ang) * 4.0)
					draw_circle(p, 2.5, Color(0.5, 1, 0.6, 1.0 - f))
			"puff":
				var sz: float = fx["size"]
				draw_circle(b, sz * (0.4 + 0.6 * f), Color(0.8, 0.75, 0.7, 0.5 * (1.0 - f)))
				draw_circle(b + Vector2(sz * 0.3, -sz * 0.2 * f), sz * 0.5 * f, Color(0.5, 0.45, 0.4, 0.4 * (1.0 - f)))
			"ring":
				draw_arc(b, 20.0 + 40.0 * f, 0, TAU, 24, Color(OWNER_COLORS[fx["owner"]], 1.0 - f), 2.0)
