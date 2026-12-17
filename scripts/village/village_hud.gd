extends Control
## HUD of the village mini-game: top bar, build palette, selected-building panel,
## army/paths summary, message toast and game-over banner. Reads the sim in _process.
## Add as a child of a CanvasLayer. See docs/village-design.md.

signal build_chosen(type: String)  ## empty string = cancel placement
signal upgrade_pressed(building_id: int)
signal demolish_pressed(building_id: int)
signal speed_changed(multiplier: float)
signal priority_pressed(building_id: int)
signal stand_down_pressed(building_id: int)

const Data = preload("res://sim/village/village_data.gd")
const VillageGame = preload("res://sim/village/village_game.gd")
const Art = preload("res://scripts/village/village_art.gd")

const SHORT_NAMES := {
	"lumber_camp": "Lumber", "berry_hut": "Berries", "watchtower": "Tower", "war_camp": "War Camp",
	"archery_range": "Archery",
}
const FONT_PATH := "res://assets/village/fonts/Kenney_Future_Narrow.ttf"
const PLAYER := 0
const TEXT := Color("f3e9d2")
const DIM := Color("a89f8a")
const GOLD := Color("ffd76a")
const BAD := Color("ff8a70")
const GOOD := Color("9ee07a")
const TOAST_SECONDS := 2.5

const GROUPS := [
	["Economy", ["lumber_camp", "berry_hut", "farm", "house"]],
	["Military", ["outpost", "watchtower", "war_camp"]],
	["Major", ["mine", "stables", "shrine", "archery_range"]],
	["Support", ["forge", "paddock", "temple"]],
]
const SPEEDS := [["||", 0.0], ["1x", 1.0], ["2x", 2.0], ["4x", 4.0]]

# The data tables carry no prose, so one-liners live here. Numbers come from Data.
const DESCRIPTIONS := {
	"lumber_camp": "Villagers chop nearby trees for wood.",
	"berry_hut": "Villagers pick berries for food. Bushes run out.",
	"farm": "Endless food, no bushes needed.",
	"house": "Houses 8 people. Upgrade for more.",
	"outpost": "Extends your territory. Garrisons 3 fighters.",
	"watchtower": "Cheap, small territory. Garrisons 3 fighters.",
	"war_camp": "Garrisons 6 fighters that chase enemies.",
	"mine": "Needs an iron site. Fighters get axes and armour.",
	"stables": "Needs a grassland site. Fighters ride horses.",
	"shrine": "Needs a holy site. Each garrison gets a healer.",
	"archery_range": "Needs a hunting ground. Archers hit harder, farther.",
	"forge": "Needs a Mine at level 2. More axes and armour.",
	"paddock": "Needs Stables at level 2. More mounted fighters.",
	"temple": "Needs a Shrine at level 2. Second healer, stronger heals.",
}
const ICONS := {
	"berry_hut": "hut", "archery_range": "archery", "paddock": "market", "temple": "statue",
}
const PATHS := [
	["mine", "Iron", "forge"], ["stables", "Horses", "paddock"],
	["shrine", "Faith", "temple"], ["archery_range", "Archery", ""],
]
const KIND_NAMES := {
	"bow": ["archer", "archers"], "axe": ["axeman", "axemen"],
	"mounted_archer": ["horse archer", "horse archers"],
	"knight": ["knight", "knights"], "healer": ["healer", "healers"],
}

var _game: VillageGame
var _font: FontFile
var _placing := ""
var _selected := -1
var _cache := {}

var _tokens_label: Label
var _meter: ProgressBar
var _wood_label: Label
var _food_label: Label
var _people_label: Label
var _time_label: Label
var _speed_buttons: Array[Button] = []
var _speed := 1.0
var _buttons: Dictionary = {}
var _hover_panel: PanelContainer
var _hover_label: Label
var _hover_type := ""
var _army_panel: PanelContainer
var _paths_box: HFlowContainer
var _army_label: Label
var _sel_panel: PanelContainer
var _sel_title: Label
var _sel_info: Label
var _sel_upgrade: Button
var _sel_demolish: Button
var _sel_priority: Button
var _sel_stand: Button
var _toast: Label
var _toast_tween: Tween
var _over_panel: PanelContainer
var _over_label: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ff := FontFile.new()  # from disk: works without the import cache
	ff.data = FileAccess.get_file_as_bytes(FONT_PATH)
	_font = ff
	var th := Theme.new()
	th.default_font = _font
	th.default_font_size = 16
	th.set_color("font_color", "Label", TEXT)
	theme = th


func setup(game) -> void:
	_game = game
	for c in get_children():
		c.queue_free()
	_buttons.clear()
	_speed_buttons.clear()
	_cache.clear()
	_build_top_bar()
	_build_palette()
	_build_army_panel()
	_build_selected_panel()
	_build_toast()
	_build_game_over()
	_refresh()


func set_selected_building(id: int) -> void:
	_selected = id
	_cache.erase("sel")
	if _game != null:
		_refresh_selected()


func set_placing(type: String) -> void:
	_placing = type
	if _game != null:
		_refresh_palette()


func show_message(text: String) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast.modulate.a = 1.0
	_toast.visible = true
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_SECONDS - 0.5)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(_toast.hide)


func _process(_delta: float) -> void:
	if _game != null:
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if _game == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if key == KEY_ESCAPE and _placing != "":
		build_chosen.emit("")
		get_viewport().set_input_as_handled()
	elif key >= KEY_1 and key <= KEY_9:
		var order := _palette_order()
		var i := key - KEY_1
		if i < order.size() and not (_buttons[order[i]] as Button).disabled:
			_on_build_pressed(order[i])
			get_viewport().set_input_as_handled()


# --- Construction -------------------------------------------------------------

func _panel(alpha: float = 0.72) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.05, alpha)
	sb.border_color = Color(0.55, 0.42, 0.22, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(p)
	return p


func _label(parent: Node, text: String = "", font_size: int = 16, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 3)
	parent.add_child(l)
	return l


func _icon(parent: Node, role: String, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Art.texture(role)
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


## An icon followed by a value label.
func _stat(parent: Node, role: String) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	parent.add_child(h)
	_icon(h, role, 28)
	return _label(h, "", 16)


func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(4)
	return sb


func _style_button(b: Button, active: bool = false) -> void:
	var border := GOLD if active else Color(0.5, 0.38, 0.2)
	var bg := Color(0.32, 0.24, 0.1, 0.95) if active else Color(0.17, 0.13, 0.09, 0.9)
	b.add_theme_stylebox_override("normal", _button_style(bg, border))
	b.add_theme_stylebox_override("hover", _button_style(bg.lightened(0.15), GOLD))
	b.add_theme_stylebox_override("pressed", _button_style(bg.lightened(0.25), GOLD))
	b.add_theme_stylebox_override("disabled", _button_style(Color(0.1, 0.09, 0.08, 0.7), Color(0.3, 0.26, 0.2)))
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.47, 0.42))
	b.focus_mode = Control.FOCUS_NONE


func _build_top_bar() -> void:
	var p := _panel()
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	p.add_child(row)
	var tok := HBoxContainer.new()
	tok.add_theme_constant_override("separation", 8)
	row.add_child(tok)
	_icon(tok, "log", 30)
	_tokens_label = _label(tok, "0", 26, GOLD)
	_tokens_label.custom_minimum_size.x = 44
	_meter = ProgressBar.new()
	_meter.min_value = 0.0
	_meter.max_value = 1.0
	_meter.show_percentage = false
	_meter.custom_minimum_size = Vector2(110, 22)
	_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meter.add_theme_stylebox_override("background", _button_style(Color(0, 0, 0, 0.6), Color(0.4, 0.3, 0.15)))
	_meter.add_theme_stylebox_override("fill", _button_style(Color("d9a441"), Color("d9a441")))
	tok.add_child(_meter)
	_wood_label = _stat(row, "log")
	_food_label = _stat(row, "berry_bush")
	_people_label = _stat(row, "worker")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	_time_label = _label(row, "00:00", 20)
	var sp := HBoxContainer.new()
	sp.add_theme_constant_override("separation", 3)
	row.add_child(sp)
	for s in SPEEDS:
		var b := Button.new()
		b.text = s[0]
		b.custom_minimum_size = Vector2(38, 28)
		_style_button(b)
		var mult: float = s[1]
		b.pressed.connect(_on_speed.bind(mult))
		sp.add_child(b)
		_speed_buttons.append(b)


func _palette_order() -> Array[String]:
	var out: Array[String] = []
	for g in GROUPS:
		for t: String in g[1]:
			out.append(t)
	return out


func _build_palette() -> void:
	var p := _panel()
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 6)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(row)
	var hotkey := 1
	for g in GROUPS:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		_label(col, g[0], 12, DIM)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 3)
		col.add_child(hb)
		for t: String in g[1]:
			var d: Dictionary = Data.BUILDINGS[t]
			var b := Button.new()
			b.icon = Art.texture(ICONS.get(t, t))
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.add_theme_constant_override("icon_max_width", 30)
			b.add_theme_font_size_override("font_size", 12)
			var key := "" if hotkey > 9 else "%d " % hotkey
			b.text = "%s%s\n%s" % [key, SHORT_NAMES.get(t, d["name"]), _cost_text(float(d["cost"]))]
			b.autowrap_mode = TextServer.AUTOWRAP_OFF
			b.clip_text = true
			b.custom_minimum_size = Vector2(80, 66)
			_style_button(b)
			b.pressed.connect(_on_build_pressed.bind(t))
			b.mouse_entered.connect(_on_hover.bind(t))
			b.mouse_exited.connect(_on_hover.bind(""))
			hb.add_child(b)
			_buttons[t] = b
			hotkey += 1
	_hover_panel = _panel(0.88)
	_hover_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 112)
	_hover_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hover_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hover_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_panel.visible = false
	_hover_label = _label(_hover_panel, "", 15)


func _build_army_panel() -> void:
	_army_panel = _panel(0.6)
	_army_panel.position = Vector2(6, 64)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_army_panel.add_child(v)
	_label(v, "ARMY", 12, DIM)
	_paths_box = HFlowContainer.new()
	_paths_box.add_theme_constant_override("h_separation", 4)
	_paths_box.custom_minimum_size.x = 220
	v.add_child(_paths_box)
	_army_label = _label(v, "", 14)


func _build_selected_panel() -> void:
	_sel_panel = _panel(0.8)
	_sel_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 6)
	_sel_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_sel_panel.offset_top = 64
	_sel_panel.custom_minimum_size.x = 270
	_sel_panel.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	_sel_panel.add_child(v)
	_sel_title = _label(v, "", 20, GOLD)
	_sel_info = _label(v, "", 15)
	_sel_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sel_info.custom_minimum_size.x = 250
	_sel_upgrade = Button.new()
	_sel_upgrade.add_theme_font_size_override("font_size", 14)
	_style_button(_sel_upgrade)
	_sel_upgrade.pressed.connect(func() -> void: upgrade_pressed.emit(_selected))
	v.add_child(_sel_upgrade)
	_sel_priority = Button.new()
	_sel_priority.add_theme_font_size_override("font_size", 14)
	_style_button(_sel_priority)
	_sel_priority.pressed.connect(func() -> void: priority_pressed.emit(_selected))
	v.add_child(_sel_priority)
	_sel_stand = Button.new()
	_sel_stand.add_theme_font_size_override("font_size", 14)
	_style_button(_sel_stand)
	_sel_stand.pressed.connect(func() -> void: stand_down_pressed.emit(_selected))
	v.add_child(_sel_stand)
	_sel_demolish = Button.new()
	_sel_demolish.text = "Demolish"
	_sel_demolish.add_theme_font_size_override("font_size", 14)
	_style_button(_sel_demolish)
	_sel_demolish.pressed.connect(func() -> void: demolish_pressed.emit(_selected))
	v.add_child(_sel_demolish)


func _build_toast() -> void:
	_toast = _label(self, "", 22, GOLD)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 90)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false


func _build_game_over() -> void:
	_over_panel = _panel(0.9)
	_over_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_over_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_over_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_over_panel.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_over_panel.add_child(v)
	_over_label = _label(v, "", 34, GOLD)
	_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hint := _label(v, "press R to restart", 18, DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


# --- Handlers -----------------------------------------------------------------

func _on_speed(mult: float) -> void:
	_speed = mult
	_refresh_speed()
	speed_changed.emit(mult)


func _on_build_pressed(type: String) -> void:
	build_chosen.emit("" if type == _placing else type)


func _on_hover(type: String) -> void:
	_hover_type = type
	_cache.erase("hover")
	_refresh_hover()


# --- Refresh ------------------------------------------------------------------

## Assign only when the value changed, so idle frames do no UI work.
func _upd(key: String, value: Variant, apply: Callable) -> void:
	if _cache.get(key) != value:
		_cache[key] = value
		apply.call(value)


func _refresh() -> void:
	var g := _game
	var tokens := g.tokens[PLAYER]
	var shown := floorf(tokens * 2.0 + 0.0001) / 2.0
	_upd("tokens", shown, func(v: float) -> void: _tokens_label.text = _fmt(v))
	_upd("meter", snappedf(g.build_meter(PLAYER), 0.005), func(v: float) -> void: _meter.value = v)
	var wp := snappedf(g.wood_prod(PLAYER), 0.1)
	var wu := snappedf(g.wood_upkeep(PLAYER), 0.1)
	var wn := snappedf(g.wood_net(PLAYER), 0.1)
	_upd("wood", [wn, wp, wu], func(_v: Array) -> void:
		var short := wp < wu
		_wood_label.text = "%+.1f" % wn
		if wu > 0.0:
			_wood_label.text += "  (%.1f - %.1f%s)" % [wp, wu, " upkeep, too high" if short else " upkeep"]
		_wood_label.add_theme_color_override("font_color", BAD if short else TEXT))
	var fn := snappedf(g.food_net(PLAYER), 0.1)
	_upd("food", fn, func(_v: float) -> void:
		_food_label.text = "%+.1f" % fn
		_food_label.add_theme_color_override("font_color", BAD if fn <= 0.0 else TEXT))
	var pop := g.population(PLAYER)
	var vil := g.villager_count(PLAYER)
	var hous := g.housing(PLAYER)
	_upd("people", [pop, hous, vil], func(_v: Array) -> void:
		_people_label.text = "%d/%d  (%d working, %d fighting)" % [pop, hous, vil, pop - vil])
	var secs := int(g.time)
	_upd("time", secs, func(_v: int) -> void: _time_label.text = "%02d:%02d" % [int(secs / 60.0), secs % 60])
	_refresh_speed()
	_refresh_palette()
	_refresh_army()
	_refresh_selected()
	_refresh_hover()
	_upd("over", g.winner, func(w: int) -> void: _update_game_over(w))


func _fmt(v: float) -> String:
	return "%d" % int(v) if is_equal_approx(v, floorf(v)) else "%.1f" % v


func _cost_text(cost: float) -> String:
	return "%s wood" % _fmt(cost)


func _refresh_speed() -> void:
	_upd("speed", _speed, func(_v: float) -> void:
		for i in _speed_buttons.size():
			_style_button(_speed_buttons[i], is_equal_approx(SPEEDS[i][1], _speed)))


## "" if the player could build this now, else a short reason.
func _block_reason(type: String) -> String:
	var d: Dictionary = Data.BUILDINGS[type]
	if _game.tokens[PLAYER] < float(d["cost"]) - 0.0001:
		return "not enough wood"
	if d["cls"] == "major":
		var free := false
		for s in _game.map.sites_of(d["site"]):
			if s["building"] == -1 and _game.in_territory(PLAYER, s["pos"]):
				free = true
		if not free:
			return "no free %s site in your territory" % d["site"]
	elif d["cls"] == "support":
		var ok := false
		for b in _game.buildings_of(PLAYER, d["parent"]):
			if not b.constructing and b.level >= int(d["parent_level"]):
				ok = true
		if not ok:
			return "needs a %s at level %d" % [Data.BUILDINGS[d["parent"]]["name"], d["parent_level"]]
	return ""


func _refresh_palette() -> void:
	for t: String in _buttons:
		var b: Button = _buttons[t]
		var reason := _block_reason(t)
		var active := t == _placing
		var key := "pal_" + t
		_upd(key, [reason == "" or active, active], func(_v: Array) -> void:
			b.disabled = reason != "" and not active
			_style_button(b, active))


func _refresh_hover() -> void:
	_hover_panel.visible = _hover_type != ""
	if _hover_type == "":
		return
	var t := _hover_type
	var reason := _block_reason(t)
	_upd("hover", [t, reason], func(_v: Array) -> void:
		var d: Dictionary = Data.BUILDINGS[t]
		var s: String = "%s\n%s\n" % [d["name"], DESCRIPTIONS[t]]
		s += "Cost %s" % _cost_text(float(d["cost"]))
		var up := int(d["upkeep"])
		if up > 0:
			s += ", upkeep %d wood%s" % [up, " per level" if d["cls"] == "major" else ""]
		if int(d["garrison"]) > 0:
			s += ", garrison %d" % int(d["garrison"])
		if reason != "":
			s += "\nCannot build: " + reason
		_hover_label.text = s)


func _paths_summary() -> Array:
	var out: Array = []
	for p in PATHS:
		var lv := _game.path_raw_level(PLAYER, p[0])
		if lv > 0:
			var s: String = "%s L%d" % [p[1], lv]
			if p[2] != "" and _game.path_level(PLAYER, p[2]) > 0.0:
				s += " +"
			out.append(s)
	return out


func _makeup_text(counts: Dictionary) -> String:
	var parts: PackedStringArray = []
	for kind: String in KIND_NAMES:
		var n: int = counts.get(kind, 0)
		if n > 0:
			parts.append("%d %s" % [n, KIND_NAMES[kind][0 if n == 1 else 1]])
	return ", ".join(parts)


func _refresh_army() -> void:
	var counts := {}
	for u: VillageGame.Unit in _game.units.values():
		if u.owner == PLAYER and u.home != -1:
			counts[u.kind] = counts.get(u.kind, 0) + 1
	var chips := _paths_summary()
	_upd("army", [chips, counts], func(_v: Array) -> void:
		for c in _paths_box.get_children():
			c.queue_free()
		if chips.is_empty():
			_label(_paths_box, "no paths yet", 13, DIM)
		for c: String in chips:
			var chip := PanelContainer.new()
			chip.add_theme_stylebox_override("panel", _button_style(Color(0.3, 0.22, 0.1, 0.9), Color(0.7, 0.55, 0.25)))
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_label(chip, c, 14, GOLD)
			_paths_box.add_child(chip)
		var m := _makeup_text(counts)
		_army_label.text = "fighters: " + (m if m != "" else "none yet"))


func _efficiency_hint(b: VillageGame.Building, d: Dictionary) -> String:
	var cls: String = d["cls"]
	if cls == "econ" or (cls == "home" and not (d["produces"] as Dictionary).is_empty()):
		if b.exhausted:
			return "resource used up, workers left"
		var res: Dictionary = d["res"]
		if b.potential < 0.6:
			if res.values().has("berries"):
				return "berries running out"
			if res.values().has("trees"):
				return "few trees nearby"
		if b.type != "town_centre" and b.assigned < Data.WORKERS_PER_BUILDING:
			return "only %d of %d workers" % [b.assigned, Data.WORKERS_PER_BUILDING]
		return "fully staffed" if b.efficiency > 0.95 else "crowded by other camps"
	if cls == "major" or cls == "support":
		return "full strength" if b.efficiency > 0.95 else "short of wood: upkeep exceeds production"
	return ""


func _refresh_selected() -> void:
	var b: VillageGame.Building = _game.buildings.get(_selected) if _selected >= 0 else null
	if b == null:
		_sel_panel.visible = false
		_cache.erase("sel")
		return
	_sel_panel.visible = true
	var d: Dictionary = Data.BUILDINGS[b.type]
	var grs: Array = []
	for uid in b.garrison:
		var u: VillageGame.Unit = _game.units.get(uid)
		grs.append(u.kind if u != null else "")
	var reason := _game.can_upgrade(PLAYER, b.id)
	var sig := [b.id, b.level, int(b.hp), snappedf(b.progress, 0.02), snappedf(b.efficiency, 0.01),
		b.assigned, b.workers, b.exhausted, grs, int(b.refill_timer + 1.0), reason, b.constructing,
		b.priority, b.stood_down,
		roundi(_game.wood_net(PLAYER))]
	_upd("sel", sig, func(_v: Array) -> void: _fill_selected(b, d, grs, reason))


func _fill_selected(b: VillageGame.Building, d: Dictionary, grs: Array, reason: String) -> void:
	var cls: String = d["cls"]
	var upgradable := cls == "major" or Data.UPGRADABLE_ECON.has(b.type)
	_sel_title.text = "%s%s" % [d["name"], " (level %d)" % b.level if upgradable else ""]
	var s := "HP %d/%d" % [ceili(b.hp), ceili(b.max_hp)]
	if b.constructing:
		s += "\nunder construction: %d%%" % roundi(b.progress * 100.0)
	else:
		var hint := _efficiency_hint(b, d)
		if hint != "":
			s += "\nefficiency %d%%: %s" % [roundi(b.efficiency * 100.0), hint]
		var up: int = b.level if cls == "major" else int(d["upkeep"])
		if up > 0:
			s += "\nupkeep %d wood" % up
		if cls == "econ":
			s += "\nworkers %d of %d" % [b.assigned, Data.WORKERS_PER_BUILDING]
		if int(d["housing"]) > 0:
			s += "\nhouses %d people" % roundi(float(d["housing"]) * (1.0 + Data.LEVEL_BONUS * (b.level - 1)))
		if not b.garrison.is_empty():
			var counts := {}
			var alive := 0
			for k: String in grs:
				if k != "":
					alive += 1
					counts[k] = counts.get(k, 0) + 1
			s += "\ngarrison %d/%d" % [alive, b.garrison.size()]
			var m := _makeup_text(counts)
			if m != "":
				s += ": " + m
			if b.stood_down:
				s += "\nstood down: fighters are working"
			elif alive < b.garrison.size() and b.refill_timer >= 0.0:
				s += "\nnext fighter in %ds" % ceili(b.refill_timer)
	_sel_info.text = s
	var can_up := upgradable and not b.constructing and b.level < Data.MAX_LEVEL
	_sel_upgrade.visible = can_up
	if can_up:
		var cost: float = Data.UPGRADE_COST[b.level + 1]
		var effect := ", upkeep +1"
		if cls != "major":
			effect = ", +50% housing" if int(d["housing"]) > 0 else ", +50% output"
		_sel_upgrade.text = "Upgrade: %s%s" % [_cost_text(cost), effect]
		if reason != "":
			_sel_upgrade.text += "\n(%s)" % reason
		_sel_upgrade.disabled = reason != ""
	_sel_priority.visible = cls == "econ" and not b.constructing
	_sel_priority.text = "Workers first: ON" if b.priority else "Workers first: off"
	_style_button(_sel_priority, b.priority)
	_sel_stand.visible = not b.garrison.is_empty() and not b.constructing
	_sel_stand.text = "Re-garrison" if b.stood_down else "Stand down (fighters go back to work)"
	_sel_demolish.visible = b.type != "town_centre"


func _update_game_over(w: int) -> void:
	_over_panel.visible = w >= 0
	if w == PLAYER:
		_over_label.text = "Victory! The rival Town Centre has fallen"
	elif w >= 0:
		_over_label.text = "Defeat"
