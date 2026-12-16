## Top bar, build panel, threat timeline, traditions and event log.
extends Control

const Game = preload("res://sim/game.gd")
const Data = preload("res://sim/data.gd")

const BAD := Color("e0644f")
const GOOD := Color("a9d88a")
const TEXT := Color("f1e8d0")
const DIM := Color("b8ad94")
const GOLD := Color("ffd166")
const SIDE_W := 300.0
const LOG_LINES := 6

var game: Game
var selected := 0

var _year: Label
var _season: Label
var _bar: ProgressBar
var _food: Label
var _mats: Label
var _pop: Label
var _might: Label
var _defence: Label
var _style: Label
var _skip: Button

var _build_box: VBoxContainer
var _threat_box: VBoxContainer
var _trad_label: Label
var _log_label: Label
var _build_sig := ""
var _threat_sig := ""


func setup(g: Game) -> void:
	game = g
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = _make_theme()
	_build_top_bar()
	_build_build_panel()
	_build_right_column()


func set_selected(idx: int) -> void:
	selected = idx


func _make_theme() -> Theme:
	var th := Theme.new()
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.09, 0.08, 0.07, 0.82)
	panel.set_corner_radius_all(6)
	panel.set_content_margin_all(8)
	panel.border_color = Color(0.45, 0.38, 0.27, 0.8)
	panel.set_border_width_all(1)
	th.set_stylebox("panel", "PanelContainer", panel)
	th.set_default_font_size(14)
	th.set_color("font_color", "Label", TEXT)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(4)
		sb.set_content_margin_all(6)
		sb.bg_color = {
			"normal": Color(0.3, 0.25, 0.17, 0.95), "hover": Color(0.42, 0.34, 0.2, 1.0),
			"pressed": Color(0.5, 0.4, 0.22, 1.0), "disabled": Color(0.2, 0.19, 0.17, 0.8),
		}[state]
		th.set_stylebox(state, "Button", sb)
	th.set_color("font_color", "Button", TEXT)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color("857d6c"))
	return th


func _panel(parent: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	return v


func _label(parent: Control, text := "", font_size := 14, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 6
	bar.offset_right = -6
	bar.offset_top = 6
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	bar.add_child(row)
	_year = _label(row, "", 15, GOLD)
	var season_box := VBoxContainer.new()
	row.add_child(season_box)
	_season = _label(season_box)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(110, 8)
	season_box.add_child(_bar)
	_food = _label(row)
	_mats = _label(row)
	_pop = _label(row)
	_might = _label(row)
	_defence = _label(row)
	_style = _label(row, "", 14, DIM)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_skip = Button.new()
	_skip.pressed.connect(func() -> void: game.skip_phase())
	row.add_child(_skip)


func _build_build_panel() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	col.offset_left = 6
	col.offset_top = 64
	col.offset_bottom = -6
	col.offset_right = 6 + SIDE_W
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_END
	add_child(col)
	_build_box = _panel(col)


func _build_right_column() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	col.offset_left = -6 - SIDE_W
	col.offset_right = -6
	col.offset_top = 64
	col.offset_bottom = -6
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	_threat_box = _panel(col)
	var trad := _panel(col)
	_trad_label = _label(trad, "", 13)
	_trad_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)
	var log_box := _panel(col)
	_label(log_box, "Events", 13, GOLD)
	_log_label = _label(log_box, "", 12, DIM)
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.custom_minimum_size = Vector2(SIDE_W - 20, 0)


func _txt(l: Label, text: String, color := TEXT) -> void:
	if l.text != text:
		l.text = text
	l.add_theme_color_override("font_color", color)


func _process(_delta: float) -> void:
	_update_top_bar()
	_update_build_panel()
	_update_threats()
	_update_side_text()


func _update_top_bar() -> void:
	var g := game
	_txt(_year, "Year %d/%d" % [mini(g.year, Data.YEARS), Data.YEARS], GOLD)
	var season := "Spring-Summer"
	match g.phase:
		Game.Phase.AUTUMN: season = "Autumn"
		Game.Phase.WINTER: season = "Winter"
		Game.Phase.WON: season = "Victory"
		Game.Phase.LOST: season = "Defeat"
	_txt(_season, season)
	_bar.value = g.phase_progress

	var prod := g.production()
	var left := (1.0 - g.phase_progress) * Data.GROWTH_SECONDS if g.phase == Game.Phase.GROWTH else 0.0
	var upkeep := g.food_upkeep()
	var short := g.food + float(prod["food"]) * left < upkeep
	_txt(_food, "Food %d (%+.1f/s)  winter needs %d" % [int(g.food), prod["food"], ceili(upkeep)], BAD if short else TEXT)
	_txt(_mats, "Materials %d (%+.1f/s)" % [int(g.materials), prod["materials"]])
	var full := g.population >= float(g.housing) - 0.01
	_txt(_pop, "Pop %d/%d" % [int(g.population), g.housing], GOLD if full else TEXT)
	_txt(_might, "Might %d" % int(g.might()))
	_txt(_defence, "Defence %d" % int(g.defence()))
	_txt(_style, g.lifestyle().capitalize())

	match g.phase:
		Game.Phase.GROWTH:
			_skip.text = "Skip to autumn"
			_skip.disabled = false
		Game.Phase.WINTER:
			_skip.text = "Skip winter"
			_skip.disabled = false
		_:
			_skip.text = "Skip to autumn"
			_skip.disabled = true


# Buildings worth listing for a settlement: everything that could ever apply
# here, so unaffordable ones show greyed out. Enabled state comes from the sim.
func _listed(bid: String, idx: int) -> bool:
	var b: Dictionary = Data.BUILDINGS[bid]
	var s: Dictionary = game.settlements[idx]
	var capital: bool = s["kind"] == "capital"
	var where: String = b["where"]
	if (where == "capital" and not capital) or (where == "outpost" and capital):
		return false
	if bid in s["buildings"]:
		return false
	if b.get("locked", false) and not game.unlocked.has(bid):
		return false
	var req: Dictionary = b.get("requires_tags", {})
	for t: String in req:
		if int(game.tags.get(t, 0)) < int(req[t]):
			return false
	return true


func _update_build_panel() -> void:
	if selected >= game.settlements.size():
		selected = 0
	var s: Dictionary = game.settlements[selected]
	var capital: bool = s["kind"] == "capital"
	var slots: int = Data.CAPITAL_SLOTS if capital else Data.OUTPOST_SLOTS
	var full: bool = s["buildings"].size() >= slots
	var entries: Array = []
	if not full:
		for bid: String in Data.BUILDINGS:
			if _listed(bid, selected):
				entries.append([bid, game.can_build(bid, selected), int(ceil(game.building_cost(bid)))])
	var sig := "%d|%s|%s|%s" % [selected, str(s["buildings"]), str(entries), game.phase == Game.Phase.GROWTH]
	if sig == _build_sig:
		return
	_build_sig = sig

	for c in _build_box.get_children():
		c.queue_free()
	var title := "Capital"
	if not capital:
		var site: Dictionary = game.map.sites[s["site"]]
		title = "%s outpost (richness %d)" % [Data.SITE_KINDS[site["kind"]]["name"], site["richness"]]
	_label(_build_box, title, 16, GOLD)
	_label(_build_box, "Buildings %d/%d" % [s["buildings"].size(), slots], 12, DIM)
	for bid: String in s["buildings"]:
		var b: Dictionary = Data.BUILDINGS[bid]
		var l := _label(_build_box, "%s: %s" % [b["name"], b["desc"]], 12, GOOD)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(SIDE_W - 20, 0)
	if full:
		_label(_build_box, "No free building slots.", 12, DIM)
	elif entries.is_empty():
		_label(_build_box, "Nothing to build here yet.", 12, DIM)
	else:
		_label(_build_box, "Build:", 13, TEXT)
	for e: Array in entries:
		var bid: String = e[0]
		var b: Dictionary = Data.BUILDINGS[bid]
		var btn := Button.new()
		btn.text = "%s  (%d materials)\n%s" % [b["name"], e[2], b["desc"]]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 12)
		btn.disabled = not e[1]
		btn.tooltip_text = "%s (%s)\n%s\nTags: %s" % [b["name"], b["tradition"], b["desc"], ", ".join(b["tags"])]
		btn.pressed.connect(func() -> void: game.build(bid, selected))
		_build_box.add_child(btn)


func _counter_hint(th: Dictionary) -> String:
	var c: Dictionary = th["counters"]
	var m: float = c["might"]
	var d: float = c["defence"]
	if absf(m - d) < 0.25:
		return "needs might and defence"
	return "beat with %s" % ("might" if m > d else "defence")


func _update_threats() -> void:
	var up := game.upcoming_threats()
	var sig := str(up) + str(game.year) + str(game.phase == Game.Phase.WINTER)
	if sig == _threat_sig:
		return
	_threat_sig = sig
	for c in _threat_box.get_children():
		c.queue_free()
	_label(_threat_box, "Threats", 14, GOLD)
	if up.is_empty():
		_label(_threat_box, "None remain.", 12, DIM)
	for n in up.size():
		var th: Dictionary = Data.THREATS[up[n]["id"]]
		var first := n == 0
		var l := _label(_threat_box, "Year %d: %s\n%s" % [up[n]["year"], th["name"], _counter_hint(th)],
			14 if first else 12, BAD if first else DIM)
		if first:
			var d := _label(_threat_box, th["desc"], 12, TEXT)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.custom_minimum_size = Vector2(SIDE_W - 20, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(SIDE_W - 20, 0)


func _update_side_text() -> void:
	var parts: Array[String] = []
	for t: String in game.traditions:
		parts.append("%s x%d" % [t, game.traditions[t]])
	_txt(_trad_label, "Traditions: " + (", ".join(parts) if not parts.is_empty() else "none yet"))
	var start := maxi(0, game.log.size() - LOG_LINES)
	_txt(_log_label, "\n".join(game.log.slice(start)), DIM)
