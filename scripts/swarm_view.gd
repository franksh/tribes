## Visual-only villager dots. Reads the sim, owns no rules. Animated in presentation time.
extends Node2D

const Game = preload("res://sim/game.gd")
const Data = preload("res://sim/data.gd")
const MapView = preload("res://scripts/map_view.gd")

const MAX_DOTS := 200
const SPEED := 38.0
const FADE_SPEED := 2.5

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
var _settlement_count := -1
var _rng := RandomNumberGenerator.new()


func setup(g: Game) -> void:
	game = g
	_rng.randomize()
	_dots.clear()
	_settlement_count = -1
	var home := _capital_pos()
	for i in MAX_DOTS:
		var d := Dot.new()
		d.pos = home + _jitter(14.0)
		d.angle = _rng.randf() * TAU
		d.radius = _rng.randf_range(10.0, 34.0)
		d.timer = _rng.randf() * 2.0
		_dots.append(d)


func _capital_pos() -> Vector2:
	return MapView.cell_center(game.settlements[0]["cell"])


func _jitter(r: float) -> Vector2:
	return Vector2(_rng.randf_range(-r, r), _rng.randf_range(-r, r))


## Dots are spread over the settlements: the capital keeps a share, each outpost gets one.
func _assign_all() -> void:
	_settlement_count = game.settlements.size()
	var n := _settlement_count
	for d in _dots:
		d.target = 0
		if n > 1 and _rng.randf() < float(n - 1) / float(n + 1):
			d.target = _rng.randi_range(1, n - 1)
		d.state = 0
		d.spot = _jitter(10.0)


func _speck_color(idx: int) -> Color:
	var s: Dictionary = game.settlements[idx]
	if s["site"] < 0:
		return Color.WHITE
	var pillars: Dictionary = Data.SITE_KINDS[game.map.sites[s["site"]]["kind"]]["pillars"]
	var best := ""
	var best_v := -1
	for p in pillars:
		if pillars[p] > best_v:
			best_v = pillars[p]
			best = p
	return MapView.PILLAR_COLORS[best]


func _process(delta: float) -> void:
	if game.settlements.size() != _settlement_count:
		_assign_all()
	var home := _capital_pos()
	var winter := game.phase == Game.Phase.WINTER
	var active := mini(game.population, MAX_DOTS)
	for i in _dots.size():
		var d := _dots[i]
		d.alpha = move_toward(d.alpha, 1.0 if i < active else 0.0, FADE_SPEED * delta)
		if d.alpha <= 0.0:
			continue
		if winter:
			var goal := home + Vector2(cos(d.angle), sin(d.angle)) * d.radius
			d.pos = d.pos.move_toward(goal, SPEED * 1.5 * delta)
		else:
			_walk(d, home, delta)
	queue_redraw()


func _walk(d: Dot, home: Vector2, delta: float) -> void:
	var s: Dictionary = game.settlements[mini(d.target, game.settlements.size() - 1)]
	var dest := MapView.cell_center(s["cell"])
	if d.target == 0:
		# Capital dots mill about near home.
		d.timer -= delta
		if d.timer <= 0.0:
			d.timer = _rng.randf_range(1.0, 3.0)
			d.spot = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(10.0, 34.0)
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
	var winter := game.phase == Game.Phase.WINTER
	for d in _dots:
		if d.alpha <= 0.0:
			continue
		draw_circle(d.pos, 2.4, Color(0.97, 0.92, 0.8, d.alpha))
		if d.state == 2 and d.target != 0 and not winter:
			var c := _speck_color(mini(d.target, game.settlements.size() - 1))
			c.a = d.alpha
			draw_circle(d.pos + Vector2(0, -3.6), 2.0, c)
