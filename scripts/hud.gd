## Season bar, population, pillars, build panel, log and site tooltip. Reads the sim, calls sim actions.
extends Control

const Game = preload("res://sim/game.gd")
const Data = preload("res://sim/data.gd")
const MapView = preload("res://scripts/map_view.gd")

const PILLAR_COLORS := MapView.PILLAR_COLORS
const GOOD := Color("8fe070")
const BAD := Color("ff7a66")
const DIM := Color("b8b2a2")
const GOLD := Color("f2c94c")
const LOG_LINES := 5


## Horizontal bar with a label inside. Optional tooltip callback returns the text.
class Bar extends Control:
	var ratio := 0.0
	var color := Color.GREEN
	var text := ""
	var marked := false
	var tip: Callable

	func _init() -> void:
		custom_minimum_size = Vector2(0, 26)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = " "

	func _get_tooltip(_at: Vector2) -> String:
		return tip.call() if tip.is_valid() else ""

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(ratio, 0.0, 1.0), size.y)), color)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.25), false, 1.0)
		var font := get_theme_default_font()
		var x := 8.0
		if marked:
			var c := Vector2(14, size.y / 2.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)]), Color("fff2b0"))
			x = 26.0
		var y := size.y / 2.0 + 6.0
		draw_string(font, Vector2(x + 1, y + 1), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - x, 16, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - x, 16, Color.WHITE)


## Row of dots showing used (filled) versus free actions.
class ActionDots extends Control:
	var used := 0
	var total := 3

	func _init() -> void:
		custom_minimum_size = Vector2(total * 20, 22)

	func _draw() -> void:
		for i in total:
			var c := Vector2(10 + i * 20, size.y / 2.0)
			if i < used:
				draw_circle(c, 7.0, Color("f2c94c"))
			else:
				draw_arc(c, 6.0, 0.0, TAU, 20, Color("f2c94c"), 2.0)


## Twelve year dots with major winters and foundings marked.
class Timeline extends Control:
	var game: Game
	const STEP := 46.0

	func _init() -> void:
		custom_minimum_size = Vector2(12 * STEP, 40)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = " "

	func _year_at(x: float) -> int:
		var y := int(x / STEP) + 1
		return y if y >= 1 and y <= Data.YEARS else 0

	func _get_tooltip(at: Vector2) -> String:
		var y := _year_at(at.x)
		if game == null or y == 0:
			return ""
		var id := game.winter_for_year(y)
		var w: Dictionary = Data.WINTERS[id]
		var fav: Array[String] = []
		var opp: Array[String] = []
		for p in Data.PILLARS:
			if w["weights"][p] > 1.0:
				fav.append(Data.PILLAR_NAMES[p])
			elif w["weights"][p] < 1.0:
				opp.append(Data.PILLAR_NAMES[p])
		var t := "Year %d: %s\n%s\nStrength %.0f" % [y, w["name"], w["desc"], game.winter_needed(y)]
		t += "\nFavours: %s" % (", ".join(fav) if not fav.is_empty() else "none")
		t += "\nOpposes: %s" % (", ".join(opp) if not opp.is_empty() else "none")
		if y in Data.FOUNDING_YEARS:
			t += "\nA new outpost is founded at the start of this year."
		return t

	func _draw() -> void:
		if game == null:
			return
		var font := get_theme_default_font()
		for y in range(1, Data.YEARS + 1):
			var c := Vector2((y - 0.5) * STEP, 24)
			var id := game.winter_for_year(y)
			var major: bool = Data.WINTERS[id]["major"]
			var past := y < game.year or (y == game.year and game.phase == Game.Phase.WINTER)
			var col := Color(0.75, 0.75, 0.7, 0.35 if past else 0.9)
			if major:
				var fav := ""
				for p in Data.PILLARS:
					if Data.WINTERS[id]["weights"][p] > 1.0:
						fav = p
				col = Color(MapView.PILLAR_COLORS[fav], 0.45 if past else 1.0)
				draw_rect(Rect2(c - Vector2(9, 9), Vector2(18, 18)), col)
				draw_rect(Rect2(c - Vector2(9, 9), Vector2(18, 18)), Color(0, 0, 0, 0.6), false, 1.5)
			else:
				draw_circle(c, 6.0, col)
			if y == game.year:
				draw_arc(c, 13.0, 0.0, TAU, 28, Color("fff2b0"), 2.5, true)
			if y in Data.FOUNDING_YEARS:
				var f := Vector2(c.x - 8, 4)
				draw_line(f, f + Vector2(0, 9), GOLD, 1.5)
				draw_colored_polygon(PackedVector2Array([f, f + Vector2(9, 3), f + Vector2(0, 6)]), GOLD)
			var label := str(y)
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(font, Vector2(c.x - w / 2.0 + 14.0, 12.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.55))


var game: Game
var map_view: Node2D
var _sig := ""
var _static_built := false

# Static widgets (created once).
var _year_label: Label
var _seg_panels: Array[PanelContainer] = []
var _action_dots: ActionDots
var _action_label: Label
var _winter_name: Label
var _winter_score: Label
var _next_label: Label
var _timeline: Timeline
var _pop_bar: Bar
var _pillar_bars := {}
var _banner: PanelContainer
var _build_panel: PanelContainer
var _build_box: VBoxContainer
var _log_label: Label
var _tip_panel: PanelContainer
var _tip_label: Label
var _seg_normal: StyleBoxFlat
var _seg_active: StyleBoxFlat


func setup(g: Game, mv: Node2D) -> void:
	game = g
	map_view = mv
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not _static_built:
		_build_static()
		_static_built = true
	_timeline.game = g
	_sig = ""


func _panel_style(alpha: float = 0.82) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.08, 0.07, alpha)
	sb.border_color = Color(0.85, 0.75, 0.5, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	return sb


func _button_style(c: Color) -> StyleBoxFlat:
	var sb := _panel_style(1.0)
	sb.bg_color = c
	sb.set_content_margin_all(6)
	return sb


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	t.set_stylebox("panel", "PanelContainer", _panel_style())
	t.set_stylebox("normal", "Button", _button_style(Color(0.2, 0.18, 0.14)))
	t.set_stylebox("hover", "Button", _button_style(Color(0.32, 0.27, 0.18)))
	t.set_stylebox("pressed", "Button", _button_style(Color(0.4, 0.33, 0.2)))
	t.set_stylebox("disabled", "Button", _button_style(Color(0.13, 0.12, 0.11)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color("f1e7cf"))
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.53, 0.5))
	t.set_color("font_color", "Label", Color("f1e7cf"))
	return t


func _label(text: String = "", font_size: int = 16, color: Color = Color("f1e7cf")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_static() -> void:
	theme = _make_theme()
	_seg_normal = _panel_style(0.0)
	_seg_normal.border_color = Color(1, 1, 1, 0.12)
	_seg_normal.set_content_margin_all(5)
	_seg_active = _panel_style(1.0)
	_seg_active.bg_color = Color(0.45, 0.35, 0.12)
	_seg_active.border_color = Color("f2c94c")
	_seg_active.set_border_width_all(2)
	_seg_active.set_content_margin_all(5)

	# Season bar, top centre.
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.offset_top = 8
	add_child(bar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	bar.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	_year_label = _label("", 20, GOLD)
	row.add_child(_year_label)
	for n in 3:
		var seg := PanelContainer.new()
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		seg.add_child(h)
		h.add_child(_label(["Spring", "Autumn", "Winter"][n]))
		if n == 0:
			_action_dots = ActionDots.new()
			h.add_child(_action_dots)
			_action_label = _label()
			h.add_child(_action_label)
		row.add_child(seg)
		_seg_panels.append(seg)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	col.add_child(row2)
	row2.add_child(_label("Next winter:", 16, DIM))
	_winter_name = _label()
	row2.add_child(_winter_name)
	_winter_score = _label()
	row2.add_child(_winter_score)
	_next_label = _label("", 16, DIM)
	col.add_child(_next_label)
	_timeline = Timeline.new()
	col.add_child(_timeline)

	# Population, top left.
	var pop_panel := PanelContainer.new()
	pop_panel.position = Vector2(8, 8)
	pop_panel.custom_minimum_size = Vector2(300, 0)
	add_child(pop_panel)
	_pop_bar = Bar.new()
	_pop_bar.tip = func() -> String:
		return "Your people. They feed on nothing but your winters: failing one costs lives."
	pop_panel.add_child(_pop_bar)

	# Pillars, left.
	var pil_panel := PanelContainer.new()
	pil_panel.position = Vector2(8, 66)
	pil_panel.custom_minimum_size = Vector2(300, 0)
	add_child(pil_panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 4)
	pil_panel.add_child(pv)
	pv.add_child(_label("Pillars", 16, DIM))
	for p in Data.PILLARS:
		var b := Bar.new()
		b.color = PILLAR_COLORS[p]
		b.tip = _pillar_tip.bind(p)
		pv.add_child(b)
		_pillar_bars[p] = b

	# Build panel, bottom left (grows upward).
	_build_panel = PanelContainer.new()
	_build_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_build_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_build_panel.offset_left = 8
	_build_panel.offset_bottom = -8
	_build_panel.custom_minimum_size = Vector2(470, 0)
	add_child(_build_panel)
	_build_box = VBoxContainer.new()
	_build_box.add_theme_constant_override("separation", 4)
	_build_panel.add_child(_build_box)

	# Log, bottom right.
	var log_panel := PanelContainer.new()
	log_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	log_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	log_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	log_panel.offset_right = -8
	log_panel.offset_bottom = -8
	log_panel.custom_minimum_size = Vector2(400, 0)
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(log_panel)
	_log_label = _label("", 15)
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.custom_minimum_size = Vector2(380, 0)
	log_panel.add_child(_log_label)

	# Founding banner.
	_banner = PanelContainer.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 190
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := _panel_style(0.92)
	bs.border_color = GOLD
	bs.set_border_width_all(2)
	bs.set_content_margin_all(14)
	_banner.add_theme_stylebox_override("panel", bs)
	_banner.add_child(_label("Choose a site to found an outpost", 28, GOLD))
	add_child(_banner)

	# Map tooltip.
	_tip_panel = PanelContainer.new()
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_label = _label("", 16)
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.custom_minimum_size = Vector2(300, 0)
	_tip_panel.add_child(_tip_label)
	_tip_panel.visible = false
	add_child(_tip_panel)


func _pillar_tip(p: String) -> String:
	var lines: Array[String] = ["%s: %.1f" % [Data.PILLAR_NAMES[p], game.pillar(p)]]
	for part in game.pillar_breakdown(p):
		lines.append("%s%.1f  %s" % ["+" if part["amount"] >= 0 else "", part["amount"], part["source"]])
	return "\n".join(lines)


func _process(_delta: float) -> void:
	if game == null:
		return
	var sel: int = map_view.selected
	var levels := 0
	for s in game.settlements:
		for slot in s["slots"]:
			levels += slot["level"]
	var sig := "%d|%d|%d|%d|%d|%d|%d|%d|%d" % [game.phase, game.year, game.actions_left, game.population,
		game.cards.size(), game.log.size(), game.settlements.size(), levels, sel]
	if sig != _sig:
		_sig = sig
		_refresh()
	_update_tip()


func _seg_style(active: bool) -> StyleBoxFlat:
	return _seg_active if active else _seg_normal


func _refresh() -> void:
	var phase: int = game.phase
	_year_label.text = "Year %d / %d" % [game.year, Data.YEARS]
	_seg_panels[0].add_theme_stylebox_override("panel", _seg_style(phase == Game.Phase.SPRING))
	_seg_panels[1].add_theme_stylebox_override("panel", _seg_style(phase == Game.Phase.AUTUMN))
	_seg_panels[2].add_theme_stylebox_override("panel", _seg_style(phase == Game.Phase.WINTER))
	var used := Data.ACTIONS_PER_SPRING - game.actions_left
	_action_dots.used = used if phase == Game.Phase.SPRING else (Data.ACTIONS_PER_SPRING if phase != Game.Phase.FOUNDING else 0)
	_action_dots.queue_redraw()
	_action_label.text = "%d of %d" % [_action_dots.used, Data.ACTIONS_PER_SPRING]

	var id := game.winter_for_year(game.year)
	_winter_name.text = Data.WINTERS[id]["name"]
	var score := game.winter_score(id)
	var needed := game.winter_needed(game.year)
	_winter_score.text = "%.0f / %.0f" % [score, needed]
	_winter_score.add_theme_color_override("font_color", GOOD if score >= needed else BAD)
	var next_major := 0
	for y in Data.MAJOR_STRENGTH:
		if y >= game.year and (next_major == 0 or y < next_major):
			next_major = y
	var parts: Array[String] = []
	if next_major != 0:
		parts.append("Next major: %s in year %d" % [Data.WINTERS[game.winter_for_year(next_major)]["name"], next_major])
	var nf := game.next_founding_year()
	if phase == Game.Phase.FOUNDING:
		parts.append("Founding now")
	elif nf != 0:
		parts.append("Next founding: year %d" % nf)
	_next_label.text = "   ".join(parts)
	_timeline.queue_redraw()

	_pop_bar.text = "Population  %d" % game.population
	_pop_bar.ratio = game.population / (Data.START_POP * 2.0)
	_pop_bar.color = Color("c0392b").lerp(Color("4caf50"), clampf(game.population / (Data.START_POP * 1.5), 0.0, 1.0))
	_pop_bar.queue_redraw()

	var top := game.dominant_pillars()
	var mx := 12.0
	for p in Data.PILLARS:
		mx = maxf(mx, game.pillar(p) * 1.15)
	for p in Data.PILLARS:
		var b: Bar = _pillar_bars[p]
		var v := game.pillar(p)
		b.ratio = v / mx
		b.marked = p in top
		b.text = "%s  %.1f" % [Data.PILLAR_NAMES[p], v]
		b.queue_redraw()

	var lines: Array[String] = []
	lines.assign(game.log.slice(maxi(0, game.log.size() - LOG_LINES)))
	_log_label.text = "\n".join(lines)
	_banner.visible = phase == Game.Phase.FOUNDING
	_build_panel.visible = phase != Game.Phase.WON and phase != Game.Phase.LOST
	_rebuild_build_panel()


func _yields(pillars: Dictionary) -> String:
	var out: Array[String] = []
	for p in Data.PILLARS:
		if pillars.has(p):
			out.append("%s +%d" % [Data.PILLAR_NAMES[p], pillars[p]])
	return ", ".join(out)


func _pillar_tint(pillars: Dictionary) -> Color:
	var best := ""
	var bv := -1
	for p in pillars:
		if pillars[p] > bv:
			bv = pillars[p]
			best = p
	return PILLAR_COLORS[best] if best != "" else Color.WHITE


func _rebuild_build_panel() -> void:
	for c in _build_box.get_children():
		_build_box.remove_child(c)
		c.queue_free()
	var si: int = map_view.selected
	var s: Dictionary = game.settlements[si]
	var spring: bool = game.phase == Game.Phase.SPRING
	var can_act: bool = spring and game.actions_left > 0
	var cap := game.slot_capacity(si)
	var title := "%s   %d / %d buildings" % [game.settlement_name(si), s["slots"].size(), cap]
	_build_box.add_child(_label(title, 18, GOLD))

	for i in cap:
		if i < s["slots"].size():
			var slot: Dictionary = s["slots"][i]
			var b: Dictionary = Data.BUILDINGS[slot["building"]]
			var pill: Dictionary = b["levels"][slot["level"] - 1]["pillars"]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var name_label := _label("%s %s" % [b["name"], ["", "I", "II", "III"][slot["level"]]], 16)
			name_label.custom_minimum_size = Vector2(170, 0)
			row.add_child(name_label)
			row.add_child(_label("%s" % b["keyword"], 14, DIM))
			var out := _label(_yields(pill), 16, _pillar_tint(pill))
			out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(out)
			if slot["level"] < Data.MAX_LEVEL:
				var up := Button.new()
				up.text = "Upgrade"
				up.disabled = not game.can_upgrade(si, i)
				up.pressed.connect(func() -> void: game.upgrade(si, i))
				row.add_child(up)
			_build_box.add_child(row)
		else:
			var empty := PanelContainer.new()
			var es := _panel_style(0.3)
			es.set_content_margin_all(3)
			empty.add_theme_stylebox_override("panel", es)
			empty.add_child(_label("empty slot", 14, Color(1, 1, 1, 0.35)))
			_build_box.add_child(empty)

	var options := game.buildable(si)
	if not options.is_empty():
		_build_box.add_child(_label("Build" if can_act else "Build (no actions)", 16, DIM))
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(0, 150 if cap > 1 else 200)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 3)
		scroll.add_child(list)
		_build_box.add_child(scroll)
		for id in options:
			var b: Dictionary = Data.BUILDINGS[id]
			var btn := Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.text = "%s  [%s]  %s\n%s" % [b["name"], b["keyword"], _yields(b["levels"][0]["pillars"]), b["desc"]]
			btn.disabled = not can_act
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.pressed.connect(func() -> void: game.build(id, si))
			list.add_child(btn)
	elif s["slots"].size() >= cap:
		_build_box.add_child(_label("All slots are filled. Upgrade to improve.", 14, DIM))

	if spring:
		var end := Button.new()
		end.text = "End spring"
		end.custom_minimum_size = Vector2(0, 44)
		end.add_theme_font_size_override("font_size", 20)
		var hot := game.actions_left == 0
		end.add_theme_stylebox_override("normal", _button_style(Color(0.55, 0.4, 0.1) if hot else Color(0.2, 0.18, 0.14)))
		end.add_theme_stylebox_override("hover", _button_style(Color(0.7, 0.52, 0.15) if hot else Color(0.32, 0.27, 0.18)))
		if hot:
			end.add_theme_color_override("font_color", Color.WHITE)
		end.pressed.connect(func() -> void: game.end_spring())
		_build_box.add_child(end)
	_build_panel.reset_size()


func _update_tip() -> void:
	var i: int = map_view.hover_site
	if i < 0:
		_tip_panel.visible = false
		return
	var site: Dictionary = game.map.sites[i]
	var info: Dictionary = Data.SITE_KINDS[site["kind"]]
	var lines: Array[String] = [info["name"] + ("  (wonder)" if info.get("wonder", false) else ""), info["desc"],
		"Pillar bonus: " + _yields(info["pillars"])]
	var names: Array[String] = []
	for b in info["outpost_buildings"]:
		names.append(Data.BUILDINGS[b]["name"])
	lines.append("Outpost buildings: " + ", ".join(names))
	match map_view.site_state(i):
		"claimed":
			lines.append("Your outpost.")
		"open":
			lines.append("Click to found an outpost here." if game.phase == Game.Phase.FOUNDING else "Can be founded at the next founding.")
		_:
			lines.append("Not linked yet. Found an outpost on a connecting site first.")
	var text := "\n".join(lines)
	if _tip_label.text != text:
		_tip_label.text = text
		_tip_panel.reset_size()
	_tip_panel.visible = true
	var mouse := get_viewport().get_mouse_position()
	var vp := get_viewport_rect().size
	var sz := _tip_panel.size
	_tip_panel.position = Vector2(minf(mouse.x + 18.0, vp.x - sz.x - 4.0), minf(mouse.y + 18.0, vp.y - sz.y - 4.0))
