## Season dialogs: growth toast, autumn and bonus card picks, winter report, end screen.
## Polls the game and rebuilds only when what it shows changes. Never owns rules.
extends Control

signal new_run_requested

const Data = preload("res://sim/data.gd")
const Game = preload("res://sim/game.gd")

const PILLAR_COLORS := {
	"might": Color("c0603c"), "plenty": Color("8aa24a"), "craft": Color("c9a24a"), "faith": Color("8f7cc0"),
	"": Color("9a9484"),
}
const RARITY_NAMES := {"common": "Common", "rare": "Rare", "epic": "Epic"}
const KW_COLOR := "e8c36a"
const TEXT_COLOR := Color("e6dcc6")
const MUTED := Color("a89f8a")
const GOOD := Color("8fc16a")
const BAD := Color("d9674f")
const TOAST_SECONDS := 4.0

var game

var _sig := ""
var _toast_year := 0
var _toast: PanelContainer
var _toast_tween: Tween
var _dim: ColorRect
var _center: CenterContainer
var _card_count := 0
var _card_picker: Callable
var _bonus_view := false  # winter dialog is showing the reward cards instead of the report


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.025, 0.02, 0.62)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	_center = CenterContainer.new()
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)
	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", _box(Color(0.1, 0.085, 0.065, 0.92), Color("8a7650"), 1, 8))
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.mouse_filter = Control.MOUSE_FILTER_STOP
	_toast.gui_input.connect(_on_toast_input)
	_toast.visible = false
	add_child(_toast)
	_refresh_visibility()


func setup(g) -> void:
	game = g
	_sig = ""
	_toast_year = 0
	_bonus_view = false
	_hide_toast()
	_clear()
	_refresh_visibility()


func _process(_delta: float) -> void:
	if game == null:
		return
	_check_toast()
	var sig := _signature()
	if sig != _sig:
		_sig = sig
		_rebuild()
	_refresh_visibility()


func _input(event: InputEvent) -> void:
	if _card_count == 0 or not _dim.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var i: int = event.keycode - KEY_1
		if i >= 0 and i < _card_count:
			get_viewport().set_input_as_handled()
			_card_picker.call(i)


# --- State polling ---

func _signature() -> String:
	var g = game
	match g.phase:
		Game.Phase.AUTUMN:
			return "autumn|%d|%s" % [g.year, ",".join(g.offers)]
		Game.Phase.WINTER:
			if g.winter_report.is_empty():
				return ""
			return "winter|%d|%s|%s" % [g.year, ",".join(g.bonus_offers), _bonus_view]
		Game.Phase.WON, Game.Phase.LOST:
			return "end|%d" % g.phase
	_bonus_view = false
	return ""


func _check_toast() -> void:
	var g = game
	if g.phase != Game.Phase.SPRING or _toast_year == g.year:
		return
	_toast_year = g.year
	var total: int = g.growth_report.get("total", 0)
	if total <= 0:
		return
	var bits: PackedStringArray = []
	for part in g.growth_report["parts"]:
		var words: String = part["text"].substr(part["text"].find(" ") + 1)
		bits.append("%d %s (%s)" % [part["amount"], words, Data.PILLAR_NAMES[part["pillar"]]])
	_show_toast("+%d people: %s" % [total, ", ".join(bits)])


func _refresh_visibility() -> void:
	if _dim == null:
		return
	var blocking := _sig != ""
	_dim.visible = blocking
	_center.visible = blocking
	visible = blocking or _toast.visible
	mouse_filter = Control.MOUSE_FILTER_IGNORE


# --- Toast ---

func _show_toast(text: String) -> void:
	for c in _toast.get_children():
		c.queue_free()
	var m := MarginContainer.new()
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 18)
	for s in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 10)
	m.add_child(_label(text, 18, TEXT_COLOR))
	_toast.add_child(m)
	_toast.reset_size()
	_toast.position = Vector2((size.x - _toast.size.x) * 0.5, 56)
	_toast.modulate.a = 0.0
	_toast.visible = true
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.3)
	_toast_tween.tween_interval(TOAST_SECONDS)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.8)
	_toast_tween.tween_callback(_hide_toast)


func _hide_toast() -> void:
	if _toast_tween:
		_toast_tween.kill()
		_toast_tween = null
	if _toast:
		_toast.visible = false


func _on_toast_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_hide_toast()


# --- Building dialogs ---

func _clear() -> void:
	_card_count = 0
	if _center == null:
		return
	for c in _center.get_children():
		c.queue_free()


func _rebuild() -> void:
	_clear()
	var g = game
	match g.phase:
		Game.Phase.AUTUMN:
			_build_cards("Autumn of Year %d" % g.year, "Choose a gift for your people.",
				g.offers, g.offer_reasons, func(i: int) -> void: g.choose_offer(i))
		Game.Phase.WINTER:
			if _bonus_view and not g.bonus_offers.is_empty():
				_build_cards("Reward: the tribe is emboldened", "Your people stood firm. Choose a further gift.",
					g.bonus_offers, g.bonus_offer_reasons, func(i: int) -> void: g.choose_bonus(i))
			else:
				_build_winter()
		Game.Phase.WON, Game.Phase.LOST:
			_build_end()


func _panel(min_size: Vector2, border: Color = Color("8a7650")) -> VBoxContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
	p.add_theme_stylebox_override("panel", _box(Color(0.09, 0.075, 0.06, 0.95), border, 2, 10))
	_center.add_child(p)
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 24)
	p.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	return v


func _build_cards(title: String, subtitle: String, ids: Array, reasons: Array, picker: Callable) -> void:
	var v := _panel(Vector2(0, 0))
	v.add_child(_label(title, 32, Color("e8d9b0"), true))
	v.add_child(_label(subtitle + "  (keys 1-3)", 16, MUTED, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	_card_count = ids.size()
	_card_picker = picker
	for i in ids.size():
		row.add_child(_card(i, ids[i], reasons[i] if i < reasons.size() else "", picker))


func _card(i: int, id: String, reason: String, picker: Callable) -> Control:
	var info: Dictionary = Data.CARDS[id]
	var rarity: String = info["rarity"]
	var accent: Color = PILLAR_COLORS[info["pillar"]]
	var frame := Color("6f675a")
	var bg := Color(0.13, 0.12, 0.105, 1.0)
	var width := 2
	match rarity:
		"rare":
			frame = Color("c4ccd6")
			width = 3
			bg = Color(0.14, 0.15, 0.17, 1.0)
		"epic":
			frame = Color("e8b838")
			width = 4
			bg = Color(0.19, 0.15, 0.08, 1.0)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(320, 360)
	var sb := _box(bg, frame, width, 8)
	if rarity == "epic":
		sb.shadow_color = Color(0.95, 0.72, 0.2, 0.55)
		sb.shadow_size = 18
	card.add_theme_stylebox_override("panel", sb)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			picker.call(i))
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 16)
	card.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var key := _label("%d" % (i + 1), 16, MUTED)
	top.add_child(key)
	var rar := _label(RARITY_NAMES[rarity].to_upper(), 14, frame)
	rar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rar.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(rar)
	v.add_child(_label(info["name"], 26, TEXT_COLOR, true))
	var bar := ColorRect.new()
	bar.color = accent
	bar.custom_minimum_size = Vector2(0, 4)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	var pname: String = Data.PILLAR_NAMES.get(info["pillar"], "Any pillar")
	v.add_child(_label(pname, 16, accent, true))
	var hint := _label("", 14, MUTED)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", 17)
	body.add_theme_font_size_override("bold_font_size", 17)
	body.add_theme_color_override("default_color", TEXT_COLOR)
	body.text = _keyword_bbcode(game.card_text(id))
	body.meta_hover_started.connect(func(meta: Variant) -> void:
		var tip := _keyword_tip(str(meta))
		hint.text = tip
		body.tooltip_text = tip)
	body.meta_hover_ended.connect(func(_meta: Variant) -> void:
		hint.text = ""
		body.tooltip_text = "")
	v.add_child(body)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(0, 40)
	v.add_child(hint)
	var why := RichTextLabel.new()
	why.bbcode_enabled = true
	why.fit_content = true
	why.scroll_active = false
	why.mouse_filter = Control.MOUSE_FILTER_IGNORE
	why.add_theme_font_size_override("italics_font_size", 16)
	why.add_theme_color_override("default_color", MUTED)
	why.text = "[i]Offered because %s[/i]" % reason.replace("[", "[lb]")
	v.add_child(why)
	return card


func _keyword_bbcode(text: String) -> String:
	var re := RegEx.create_from_string("\\[kw\\](.*?)\\[/kw\\]")
	var out := ""
	var last := 0
	for m in re.search_all(text):
		out += text.substr(last, m.get_start() - last)
		var kw := m.get_string(1)
		out += "[url=%s][b][color=#%s]%s[/color][/b][/url]" % [kw, KW_COLOR, kw]
		last = m.get_end()
	return out + text.substr(last)


func _keyword_tip(kw: String) -> String:
	var members: Array[String] = game.keyword_members(kw)
	if members.is_empty():
		return "%s buildings: none yet (0)" % kw
	return "%s buildings: %s (%d)" % [kw, ", ".join(members), members.size()]


func _build_winter() -> void:
	var g = game
	var r: Dictionary = g.winter_report
	var passed: bool = r["passed"]
	var v := _panel(Vector2(640, 0), GOOD if passed else BAD)
	v.add_child(_label("Winter of Year %d" % r["year"], 18, MUTED, true))
	v.add_child(_label(r["name"], 32, Color("e8d9b0"), true))
	v.add_child(_label(Data.WINTERS[r["winter_id"]]["desc"], 17, TEXT_COLOR, true))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grid)
	for h in ["Pillar", "Value", "Weight", "Contribution"]:
		grid.add_child(_label(h, 16, MUTED))
	for p in Data.PILLARS:
		var w: float = r["weights"][p]
		var wcol := TEXT_COLOR
		if w > 1.0:
			wcol = GOOD
		elif w < 1.0:
			wcol = BAD
		grid.add_child(_label(Data.PILLAR_NAMES[p], 18, PILLAR_COLORS[p], true))
		grid.add_child(_label("%.1f" % g.pillar(p), 18, TEXT_COLOR))
		grid.add_child(_label("x %.1f" % w, 18, wcol, true))
		grid.add_child(_label("= %.1f" % r["contributions"][p], 18, TEXT_COLOR))
	v.add_child(_label("Strength %.1f against %.1f needed" % [r["score"], r["needed"]], 18, TEXT_COLOR, true))
	v.add_child(_score_bar(r["score"], r["needed"], passed))
	v.add_child(_label("PASSED" if passed else "FAILED", 44, GOOD if passed else BAD, true))
	var lost: int = r["pop_lost"]
	var tail := "No one was lost." if lost == 0 else "%d people were lost." % lost
	v.add_child(_label("%s  Population now %d." % [tail, g.population], 18, BAD if lost > 0 else TEXT_COLOR, true))
	v.add_child(_label(_flavour(passed, r["year"]), 16, MUTED, true))
	var btn := _button("Continue")
	if not g.bonus_offers.is_empty():
		btn.text = "Claim your reward"
		btn.pressed.connect(func() -> void:
			_bonus_view = true)
	else:
		btn.pressed.connect(func() -> void: g.continue_year())
	v.add_child(btn)


func _flavour(passed: bool, year: int) -> String:
	var good := ["The fires burn low, but the huts are warm.", "Children are told how the cold was beaten.",
		"The elders nod. This winter will be remembered kindly."]
	var bad := ["The cold finds every gap in the walls.", "Graves are dug in frozen ground.",
		"The elders speak of what was not done in time."]
	var pool: Array = good if passed else bad
	return pool[year % pool.size()]


func _score_bar(score: float, needed: float, passed: bool) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 26)
	bar.draw.connect(func() -> void:
		var top := maxf(maxf(score, needed) * 1.15, 1.0)
		var w := bar.size.x
		bar.draw_rect(Rect2(0, 4, w, 18), Color(0.2, 0.18, 0.15))
		bar.draw_rect(Rect2(0, 4, w * score / top, 18), GOOD if passed else BAD)
		var x := w * needed / top
		bar.draw_rect(Rect2(x - 2, 0, 4, 26), Color("e8d9b0"))
		bar.draw_rect(Rect2(0, 4, w, 18), Color("6f675a"), false, 1.0))
	return bar


func _build_end() -> void:
	var g = game
	var won: bool = g.phase == Game.Phase.WON
	var v := _panel(Vector2(600, 0), GOOD if won else BAD)
	v.add_child(_label(g.people_name(), 36, Color("e8d9b0"), true))
	var line := "Your people endure." if won else (
		"Your people are no more." if g.population <= 0 else "The final winter was too much.")
	v.add_child(_label(line, 28, GOOD if won else BAD, true))
	v.add_child(_label("Year %d of %d  |  Population %d" % [g.year, Data.YEARS, g.population], 18, TEXT_COLOR, true))
	var pr := HBoxContainer.new()
	pr.alignment = BoxContainer.ALIGNMENT_CENTER
	pr.add_theme_constant_override("separation", 24)
	v.add_child(pr)
	for p in Data.PILLARS:
		pr.add_child(_label("%s %.1f" % [Data.PILLAR_NAMES[p], g.pillar(p)], 18, PILLAR_COLORS[p], true))
	var names: PackedStringArray = []
	for id in g.cards:
		names.append(Data.CARDS[id]["name"])
	var cards := _label("Cards taken: " + (", ".join(names) if not names.is_empty() else "none"), 16, MUTED, true)
	cards.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cards.custom_minimum_size = Vector2(540, 0)
	v.add_child(cards)
	var btn := _button("New run")
	btn.pressed.connect(func() -> void:
		if new_run_requested.get_connections().is_empty():
			get_tree().reload_current_scene()
		else:
			new_run_requested.emit())
	v.add_child(btn)


# --- Widgets ---

func _box(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	return sb


func _label(text: String, font_size: int, color: Color, bold_look := false) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if bold_look:
		l.add_theme_color_override("font_outline_color", color)
		l.add_theme_constant_override("outline_size", 1)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 48)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", _box(Color("4a3f2c"), Color("8a7650"), 2, 6))
	b.add_theme_stylebox_override("hover", _box(Color("6a5a3c"), Color("c9a24a"), 2, 6))
	b.add_theme_stylebox_override("pressed", _box(Color("2f281c"), Color("c9a24a"), 2, 6))
	return b
