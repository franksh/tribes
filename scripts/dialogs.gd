## Modal dialogs driven by game.phase: autumn card choice, winter report, end screen.
extends Control

signal new_run_requested

const Data := preload("res://sim/data.gd")
const GameScript := preload("res://sim/game.gd")
const GamePhase := GameScript.Phase

const TRADITION_COLORS := {
	"Herders": Color("8fae5a"), "Raiders": Color("c25a43"),
	"Farmers": Color("d4b44a"), "Builders": Color("7f9bb5"),
	"Mystics": Color("a77fb5"), "Tinkers": Color("d38f4e"),
}
const INK := Color("e8dcc0")
const MUTED := Color("a89c82")
const GOLD := Color("e8c25a")

var game
var _shown_key := ""
var _root: Control = null


func setup(g) -> void:
	game = g
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(_dt: float) -> void:
	if game == null:
		return
	var key := ""
	match game.phase:
		GamePhase.AUTUMN:
			key = "autumn:%d:%s" % [game.year, ",".join(game.offers)]
		GamePhase.WINTER:
			key = "winter:%d" % game.year
		GamePhase.WON, GamePhase.LOST:
			key = "end:%d" % game.phase
	if key == _shown_key:
		return
	_shown_key = key
	if _root != null:
		_root.queue_free()
		_root = null
	visible = key != ""
	mouse_filter = Control.MOUSE_FILTER_STOP if visible else Control.MOUSE_FILTER_IGNORE
	if key.begins_with("autumn"):
		_build_autumn()
	elif key.begins_with("winter"):
		_build_winter()
	elif key.begins_with("end"):
		_build_end()


func _unhandled_key_input(event: InputEvent) -> void:
	if game == null or game.phase != GamePhase.AUTUMN or not event.is_pressed() or event.is_echo():
		return
	var k := event as InputEventKey
	if k == null:
		return
	var i := k.keycode - KEY_1
	if i >= 0 and i < game.offers.size():
		get_viewport().set_input_as_handled()
		game.choose_offer(i)


# --- helpers ---

func _panel_style(bg: Color, border: Color, width := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(14)
	return s


func _label(text: String, font_size: int, color := INK, wrapped := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrapped:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(160, 40)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	return b


func _dim_layer(alpha: float) -> Control:
	var c := ColorRect.new()
	c.color = Color(0.05, 0.04, 0.03, alpha)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(c)
	_root = c
	return c


func _center(parent: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cc)
	return cc


func _chip(text: String, held: bool) -> PanelContainer:
	var p := PanelContainer.new()
	var s := _panel_style(
		Color(0.55, 0.45, 0.15, 0.9) if held else Color(0.25, 0.22, 0.17, 0.9),
		GOLD if held else Color(0.4, 0.36, 0.28), 1)
	s.set_content_margin_all(3)
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.set_corner_radius_all(10)
	p.add_theme_stylebox_override("panel", s)
	p.add_child(_label(("* " if held else "") + text, 13, Color("fff3cf") if held else MUTED))
	return p


# --- autumn ---

func _build_autumn() -> void:
	var dim := _dim_layer(0.72)
	var cc := _center(dim)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	cc.add_child(col)
	var title := _label("Autumn of Year %d" % game.year, 38, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := _label("The elders gather. Choose the way your people will walk (press 1, 2 or 3).", 18, MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	for i in game.offers.size():
		row.add_child(_card(i, game.offers[i]))


func _card(i: int, cid: String) -> Control:
	var card: Dictionary = Data.CARDS[cid]
	var trad: String = card["tradition"]
	var tc: Color = TRADITION_COLORS.get(trad, INK)
	var rarity: String = card.get("rarity", "common")
	var doctrine := rarity == "doctrine"
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(340, 330)
	btn.focus_mode = Control.FOCUS_NONE
	var border := GOLD if doctrine else (tc if rarity == "rare" else tc.darkened(0.45))
	var bw := 4 if doctrine else 2
	var bg := Color(0.22, 0.17, 0.08, 0.96) if doctrine else Color(0.13, 0.11, 0.08, 0.95)
	btn.add_theme_stylebox_override("normal", _panel_style(bg, border, bw))
	btn.add_theme_stylebox_override("hover", _panel_style(bg.lightened(0.12), border.lightened(0.3), bw + 1))
	btn.add_theme_stylebox_override("pressed", _panel_style(bg.lightened(0.2), GOLD, bw + 1))
	btn.pressed.connect(func(): game.choose_offer(i))

	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 14)
	btn.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)

	v.add_child(_label("%d" % (i + 1), 14, MUTED))
	v.add_child(_label(card["name"], 26, GOLD if doctrine else INK, true))
	v.add_child(_label(trad, 18, tc))
	var rl := _label("DOCTRINE" if doctrine else rarity.capitalize(), 14,
		GOLD if doctrine else (tc.lightened(0.3) if rarity == "rare" else MUTED))
	v.add_child(rl)
	var chips := HFlowContainer.new()
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t in card.get("tags", []):
		var chip := _chip(t, game.tags.get(t, 0) > 0)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chips.add_child(chip)
	v.add_child(chips)
	var d := _label(card.get("desc", ""), 17, INK, true)
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(d)
	var held := 0
	for t in card.get("tags", []):
		if game.tags.get(t, 0) > 0:
			held += 1
	if held > 0:
		v.add_child(_label("Synergy: builds on tags you hold", 14, GOLD))
	for c in v.get_children():
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return btn


# --- winter ---

func _build_winter() -> void:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_root = holder
	var r: Dictionary = game.winter_report
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.1, 0.13, 0.9), Color("6d819a")))
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.position = Vector2(-210, 60)
	panel.custom_minimum_size = Vector2(420, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	holder.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	panel.add_child(v)
	v.add_child(_label("Winter of Year %d" % r.get("year", game.year), 26, Color("b9cde6")))
	var needed: float = r.get("food_needed", 0.0)
	var had: float = r.get("food_had", 0.0)
	var fed := had >= needed
	v.add_child(_label("Food: %d needed, %d stored" % [int(round(needed)), int(round(had))], 17,
		INK if fed else Color("e0795f")))
	if r.get("starved", 0) > 0:
		v.add_child(_label("%d people starved." % r["starved"], 17, Color("e0795f")))
	var tid: String = r.get("threat_id", "")
	if tid != "":
		var th: Dictionary = Data.THREATS[tid]
		var won: bool = r.get("won_fight", false)
		v.add_child(_label(th["name"], 20, GOLD))
		v.add_child(_label("Enemy %d vs our %d: %s" % [
			int(round(r.get("enemy_strength", 0.0))), int(round(r.get("our_strength", 0.0))),
			"VICTORY" if won else "DEFEAT"], 18, Color("8fc070") if won else Color("e0795f")))
		if won and r.get("loot", 0.0) > 0.0:
			v.add_child(_label("Loot: %d materials" % int(round(r["loot"])), 16, INK))
		v.add_child(_label("The host breaks on your people." if won else "The host sweeps through the land.",
			15, MUTED, true))
	else:
		v.add_child(_label("A quiet winter. Smoke rises from the camps." if fed
			else "A hard winter. The cold eats into the stores.", 15, MUTED, true))
	for l in r.get("losses", []):
		v.add_child(_label("- " + str(l), 15, Color("e0795f")))
	var b := _button("Continue", func(): game.skip_phase())
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(b)


# --- end screen ---

func _build_end() -> void:
	var won: bool = game.phase == GamePhase.WON
	var dim := _dim_layer(0.82)
	var cc := _center(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.1, 0.08, 0.06, 0.96), GOLD if won else Color("8a4a3a"), 3))
	panel.custom_minimum_size = Vector2(640, 0)
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var name_str: String = game.people_name()
	if name_str.length() > 0:
		name_str = name_str.substr(0, 1).to_upper() + name_str.substr(1)
	var t := _label(name_str, 34, GOLD, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var verdict := _label(
		"Your people endure. The Bronze King's host is broken." if won else "Your people are scattered to the winds.",
		20, Color("8fc070") if won else Color("e0795f"), true)
	verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(verdict)
	v.add_child(_label("Reached year %d of %d. Final population: %d." % [game.year, Data.YEARS, int(game.population)], 18))
	var trads: Array[String] = []
	for k in game.traditions:
		trads.append("%s (%d)" % [k, game.traditions[k]])
	v.add_child(_label("Traditions: " + (", ".join(trads) if trads.size() > 0 else "none"), 16, MUTED, true))
	var names: Array[String] = []
	for cid in game.chosen_cards:
		names.append(Data.CARDS[cid]["name"])
	v.add_child(_label("Customs adopted: " + (", ".join(names) if names.size() > 0 else "none"), 16, MUTED, true))
	var b := _button("New run", _on_new_run)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)


func _on_new_run() -> void:
	if get_signal_connection_list("new_run_requested").is_empty():
		get_tree().reload_current_scene()
	else:
		new_run_requested.emit()
