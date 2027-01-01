class_name ResourceDrop
extends Node2D
## A shiny little blob of wood, stone, clay or metal. It pops out of what you
## broke, bounces, lies there for a beat and then flies to you in a curve,
## wherever you are. Small crumbs come along just for the look.

const GRAVITY := 300.0
const BOUNCE := 0.45
## When the first one leaves, and how long after it each next one does.
const LIE_TIME := 0.55
const NEXT_AFTER := 0.045
## How long the flight takes: a base, plus more from further away.
const FLY_TIME := 0.34
const FLY_TIME_FAR := 0.75
## Where on the hero they arrive, above the feet.
const CHEST := 21.0
const CELL := 9
const PICTURE := preload("res://art/blobs.png")
const COLORS := {"wood": Color("#dcaa6c"), "stone": Color("#bdbccb"), "clay": Color("#e6a880"), "metal": Color("#58b7a0")}
## Steps of a cheerful scale, in semitones: every catch in a row is one higher.
const SCALE := [0, 2, 4, 7, 9, 12, 14, 16]
const STREAK_MS := 600
const TAIL := 6

static var _streak := 0
static var _last_catch := -STREAK_MS

var resource := "wood"
## How much it adds to the bag (0 = only a crumb).
var worth := 1
var _height := 6.0
var _up := 70.0
var _slide := Vector2.ZERO
var _age := 0.0
var _leaves_at := LIE_TIME
var _landed := false
var _squash := 0.0
## The flight: from where, how high, over which corner, how long, how far along.
var _from := Vector2.ZERO
var _from_height := 0.0
var _corner := Vector2.ZERO
var _fly_time := 0.0
var _flown := 0.0
var _tail: Array[Vector2] = []
var _sprite: Sprite2D


## Throws `count` pieces out of the spot `at` (in `parent`'s own space).
static func scatter(parent: Node, at: Vector2, which: String, count: int) -> void:
	Sound.play("blob_pop", -5.0)
	for i in count * 2:
		var d := ResourceDrop.new()
		d.resource = which
		d.worth = 1 if i % 2 == 0 else 0
		d.position = at
		d._slide = Vector2.from_angle(TAU * (i + randf() * 0.6) / (count * 2)) * randf_range(28.0, 52.0)
		d._slide.y *= 0.7
		d._up = randf_range(75.0, 115.0)
		d._leaves_at = LIE_TIME + i * NEXT_AFTER
		parent.add_child.call_deferred(d)  # things can break in the middle of a physics step


## The pitch for the next catch: climbs while they keep coming.
static func next_pitch() -> float:
	var now := Time.get_ticks_msec()
	_streak = _streak + 1 if now - _last_catch < STREAK_MS else 0
	_last_catch = now
	return pow(2.0, SCALE[mini(_streak, SCALE.size() - 1)] / 12.0)


static func end_streak() -> void:
	_streak = 0
	_last_catch = -STREAK_MS


func is_flying() -> bool:
	return _fly_time > 0.0


func _ready() -> void:
	add_to_group("drops")
	material = Look.plain()
	Look.contact_shadow(self, Vector2(9, 4) if worth > 0 else Vector2(5, 2))
	_sprite = Sprite2D.new()
	_sprite.texture = PICTURE
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(Progress.RESOURCES.find(resource) * CELL, 0 if worth > 0 else CELL, CELL, CELL)
	_sprite.material = Look.plain()  # bright everywhere, so you can follow them
	add_child(_sprite)
	_show()


func _physics_process(delta: float) -> void:
	_age += delta
	if is_flying():
		_fly(delta)
		return
	_fall(delta)
	_show()
	if _age >= _leaves_at:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player:
			_take_off(player)


func _fall(delta: float) -> void:
	_squash = move_toward(_squash, 0.0, delta * 5.0)
	if _height <= 0.0 and _up <= 0.0:
		return
	_up -= GRAVITY * delta
	_height += _up * delta
	position += _slide * delta
	if _height > 0.0:
		return
	_height = 0.0
	_squash = clampf(-_up / 110.0, 0.0, 1.0)
	if not _landed and worth > 0:
		Sound.play_at("blob_land", global_position, -9.0, 0.2)
	_landed = true
	_up = -_up * BOUNCE if _up < -35.0 else 0.0
	_slide *= 0.5


## It first swings out, away from you, and then shoots in.
func _take_off(player: Node2D) -> void:
	var to := player.global_position - global_position
	_from = global_position
	_from_height = _height
	_fly_time = minf(FLY_TIME + to.length() / 700.0, FLY_TIME_FAR)
	var side := to.orthogonal().normalized() * randf_range(-34.0, 34.0)
	_corner = -to.limit_length(20.0) + side
	z_index = 5


func _fly(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	_flown += delta / _fly_time
	if _flown >= 1.0:
		_arrive(player)
		return
	var k := pow(_flown, 1.7)  # slow at first, then faster and faster
	var before := global_position - Vector2(0, _height)
	var corner := _from + _corner
	global_position = _from.lerp(corner, k).lerp(corner.lerp(player.global_position, k), k)
	_height = lerpf(_from_height, CHEST, k) + sin(PI * k) * 12.0
	var now := global_position - Vector2(0, _height)
	_tail.push_front(before)
	if _tail.size() > TAIL:
		_tail.pop_back()
	var speed := (now - before).length() / maxf(delta, 0.0001)
	var stretch := clampf(speed / 700.0, 0.0, 0.35)
	_sprite.position = Vector2(0, -_height)
	_sprite.rotation = (now - before).angle()
	_sprite.scale = Vector2(1.0 + stretch, 1.0 - stretch * 0.6)
	queue_redraw()


func _arrive(player: Node2D) -> void:
	if worth > 0:
		Progress.add_resource(resource, worth)
		Sound.play("blob_catch", -7.0, 0.0, next_pitch())
		Haptics.pulse(0.12, 0.03)
		Fx.burst(get_parent(), player.global_position - Vector2(0, CHEST), Color(COLORS[resource], 0.7), 2.0)
	queue_free()


## Lying or bouncing: flat when it hits the ground, tall while it jumps.
func _show() -> void:
	var tall := clampf(absf(_up) / 400.0, 0.0, 0.25) if _height > 0.0 else 0.0
	var flat := _squash * 0.4
	_sprite.scale = Vector2(1.0 + flat - tall, 1.0 - flat + tall)
	_sprite.position = Vector2(0, -_height - (4.0 if worth > 0 else 2.0) * _sprite.scale.y)


## The tail it draws behind it in the air.
func _draw() -> void:
	for i in _tail.size():
		var left := 1.0 - float(i + 1) / (TAIL + 1)
		Fx.disc(self, _tail[i] - global_position, (2.6 if worth > 0 else 1.4) * left, Color(COLORS[resource], 0.55 * left))
