## Visual-only villager dots. Reads the sim, owns no rules.
extends Node2D

const Game = preload("res://sim/game.gd")
const Data = preload("res://sim/data.gd")
const MapView = preload("res://scripts/map_view.gd")

const MAX_DOTS := 200
const SPEED := 38.0
const FADE_SPEED := 2.5
const FOOD_COLOR := Color("7fd35a")
const MATERIAL_COLOR := Color("9b6a3c")
const ENEMY_COLOR := Color("c4412f")

class Dot:
	var pos := Vector2.ZERO
	var alpha := 0.0
	var target := 0  # settlement index
	var state := 0  # 0 outbound, 1 working, 2 homebound
	var timer := 0.0
	var spot := Vector2.ZERO  # personal offset at the destination
	var angle := 0.0  # personal angle for winter gathering
	var radius := 0.0

var game: Game
var _dots: Array[Dot] = []
var _enemies: Array[Dot] = []
var _enemy_alpha := 0.0
var _settlement_count := -1
var _rng := RandomNumberGenerator.new()


func setup(g: Game) -> void:
	game = g
	_rng.randomize()
	var home := _capital_pos()
	for i in MAX_DOTS:
		var d := Dot.new()
		d.pos = home + _jitter(14.0)
		d.angle = _rng.randf() * TAU
		d.radius = _rng.randf_range(6.0, 26.0)
		d.timer = _rng.randf() * 2.0
		_dots.append(d)
	for i in 14:
		var e := Dot.new()
		e.angle = _rng.randf() * TAU
		e.radius = _rng.randf_range(46.0, 60.0)
		_enemies.append(e)


func _capital_pos() -> Vector2:
	return MapView.cell_center(game.settlements[0]["cell"])


func _jitter(r: float) -> Vector2:
	return Vector2(_rng.randf_range(-r, r), _rng.randf_range(-r, r))


func _weight(s: Dictionary) -> float:
	if s["site"] < 0:
		return 0.5
	var site: Dictionary = game.map.sites[s["site"]]
	var info: Dictionary = Data.SITE_KINDS[site["kind"]]
	return (float(info["food"]) + float(info["materials"])) * float(site["richness"]) * 4.0 + 0.2


func _assign_all() -> void:
	_settlement_count = game.settlements.size()
	var total := 0.0
	for s in game.settlements:
		total += _weight(s)
	for d in _dots:
		var r := _rng.randf() * total
		d.target = 0
		for i in game.settlements.size():
			r -= _weight(game.settlements[i])
			if r <= 0.0:
				d.target = i
				break
		d.state = 0
		d.spot = _jitter(9.0)


func _carry_color(idx: int) -> Color:
	var s: Dictionary = game.settlements[idx]
	if s["site"] < 0:
		return FOOD_COLOR
	var info: Dictionary = Data.SITE_KINDS[game.map.sites[s["site"]]["kind"]]
	return FOOD_COLOR if float(info["food"]) >= float(info["materials"]) else MATERIAL_COLOR


func _process(delta: float) -> void:
	if game.settlements.size() != _settlement_count:
		_assign_all()
	var home := _capital_pos()
	var winter := game.phase == Game.Phase.WINTER
	var report: Dictionary = game.winter_report
	var fight: bool = winter and report.get("threat_id", "") != ""
	var active := mini(int(game.population), MAX_DOTS)

	for i in _dots.size():
		var d := _dots[i]
		d.alpha = move_toward(d.alpha, 1.0 if i < active else 0.0, FADE_SPEED * delta)
		if d.alpha <= 0.0:
			continue
		if winter:
			var r := d.radius + (24.0 if fight else 0.0)
			var goal := home + Vector2(cos(d.angle), sin(d.angle)) * r
			d.pos = d.pos.move_toward(goal, SPEED * 1.5 * delta)
			if fight and d.pos.distance_to(goal) < 3.0:
				d.pos += _jitter(40.0 * delta)
			continue
		_walk(d, home, delta)

	var want_enemy := 1.0 if fight else 0.0
	_enemy_alpha = move_toward(_enemy_alpha, want_enemy, FADE_SPEED * delta)
	if _enemy_alpha > 0.0:
		var n := clampi(int(float(report.get("enemy_strength", 0.0)) / 3.0), 4, _enemies.size())
		for i in n:
			var e := _enemies[i]
			e.pos = home + Vector2(cos(e.angle), sin(e.angle)) * (e.radius + 4.0 * sin(Time.get_ticks_msec() / 90.0 + i))
	queue_redraw()


func _walk(d: Dot, home: Vector2, delta: float) -> void:
	var s: Dictionary = game.settlements[mini(d.target, game.settlements.size() - 1)]
	var dest := MapView.cell_center(s["cell"])
	if d.target == 0:
		# Capital foragers mill about near home.
		d.timer -= delta
		if d.timer <= 0.0:
			d.timer = _rng.randf_range(1.0, 3.0)
			d.spot = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(8.0, 30.0)
		d.pos = d.pos.move_toward(home + d.spot, SPEED * 0.4 * delta)
		return
	match d.state:
		0:
			d.pos = d.pos.move_toward(dest + d.spot, SPEED * delta) + _jitter(8.0 * delta)
			if d.pos.distance_to(dest + d.spot) < 2.0:
				d.state = 1
				d.timer = _rng.randf_range(1.0, 3.0)
		1:
			d.timer -= delta
			d.pos += _jitter(6.0 * delta)
			if d.timer <= 0.0:
				d.state = 2
		2:
			d.pos = d.pos.move_toward(home + d.spot, SPEED * delta) + _jitter(8.0 * delta)
			if d.pos.distance_to(home + d.spot) < 3.0:
				d.state = 0


func _draw() -> void:
	for d in _dots:
		if d.alpha <= 0.0:
			continue
		var carrying := d.state == 2 and d.target != 0 and game.phase != Game.Phase.WINTER
		draw_circle(d.pos, 2.2, Color(0.96, 0.9, 0.78, d.alpha))
		if carrying:
			var c := _carry_color(mini(d.target, game.settlements.size() - 1))
			c.a = d.alpha
			draw_circle(d.pos + Vector2(0, -3.2), 1.6, c)
	if _enemy_alpha > 0.0:
		for e in _enemies:
			draw_circle(e.pos, 2.4, Color(ENEMY_COLOR, _enemy_alpha))
