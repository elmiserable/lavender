class_name TrainingDummy
extends Node2D
## A straw target on a post to practise on. Takes hits, shows the damage,
## wobbles in the direction it was pushed, and heals back to full when left
## alone for a moment. Anything in the "targets" group works the same way:
## it needs hit_center(), hit_radius and take_hit().

signal hit_taken(damage: float, element: String)

@export var max_health := 30.0
@export var heal_delay := 2.5

var health := 30.0
var hit_radius := 7.0
var last_element := ""
var _since_hit := 99.0
var _tilt := 0.0
var _tilt_speed := 0.0
var _shove := Vector2.ZERO
var _flash := 0.0
## Seconds left being stunned (shows little stars).
var stunned_left := 0.0
var sprite: Sprite2D


func _init() -> void:
	name = "Dummy"
	var sh := Sprite2D.new()
	sh.texture = preload("res://art/shadow.png")
	sh.scale = Vector2(0.8, 0.8)
	sh.z_index = -1
	add_child(sh)
	sprite = Sprite2D.new()
	sprite.texture = preload("res://art/dummy.png")
	sprite.centered = false
	sprite.offset = Vector2(-8, -25)
	add_child(sprite)
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(6, 4)
	shape.shape = rect
	shape.position = Vector2(0, -2)
	body.add_child(shape)
	add_child(body)


func _ready() -> void:
	add_to_group("targets")
	health = max_health


func hit_center() -> Vector2:
	return global_position + Vector2(0, -12)


## Hit for `damage`, pushed by `push` (direction * strength).
func take_hit(damage: float, push: Vector2, element: String) -> void:
	health = maxf(0.0, health - damage)
	last_element = element
	_since_hit = 0.0
	_flash = 1.0
	_tilt_speed += clampf(push.x * 0.004, -0.9, 0.9) + signf(push.x) * 0.15
	_shove += push.limit_length(300.0) * 0.012
	var c: Color = Elements.STATS.get(element, Elements.STATS[Elements.TOOL])["color"]
	if is_inside_tree():
		Fx.number(get_parent(), hit_center() + Vector2(0, -22), damage, c.lightened(0.45))
		Fx.burst(get_parent(), hit_center(), c, 6.0 + damage)
		get_tree().call_group("camera", "add_trauma", 0.08 + damage * 0.03)
	hit_taken.emit(damage, element)
	queue_redraw()


## Stuns for `seconds` (the longest stun wins).
func stun(seconds: float) -> void:
	stunned_left = maxf(stunned_left, seconds)
	queue_redraw()


func is_stunned() -> bool:
	return stunned_left > 0.0


func _process(delta: float) -> void:
	_since_hit += delta
	if stunned_left > 0.0:
		stunned_left = maxf(0.0, stunned_left - delta)
		queue_redraw()
	if _since_hit > heal_delay and health < max_health:
		health = max_health
		queue_redraw()
	# Springy wobble back to upright.
	_tilt_speed += -_tilt * 120.0 * delta
	_tilt_speed *= exp(-6.0 * delta)
	_tilt += _tilt_speed * delta * 10.0
	sprite.rotation = clampf(_tilt, -0.6, 0.6)
	_shove = _shove.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
	sprite.position = _shove
	_flash = maxf(0.0, _flash - delta * 6.0)
	var c: Color = Elements.STATS.get(last_element, Elements.STATS[Elements.TOOL])["color"]
	sprite.modulate = Color.WHITE.lerp(Color(c.r * 2.0, c.g * 2.0, c.b * 2.0), _flash)
	if _since_hit < heal_delay + 0.1:
		queue_redraw()


func _draw() -> void:
	if stunned_left > 0.0:
		# Little stars circling the head.
		var t := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var a := t * 5.0 + TAU * i / 3.0
			var p := Vector2(cos(a) * 7.0, -27.0 + sin(a) * 2.5) + sprite.position
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(1.0, 0.9, 0.45))
			draw_rect(Rect2(p - Vector2(0, 2), Vector2(1, 1)) , Color(1.0, 0.95, 0.7))
	if health >= max_health:
		return
	# Little health bar above the head.
	var w := 16.0
	var pos := Vector2(-w / 2.0, -31)
	draw_rect(Rect2(pos - Vector2(1, 1), Vector2(w + 2, 4)), Color(0.13, 0.09, 0.18, 0.9))
	draw_rect(Rect2(pos, Vector2(w * health / max_health, 2)), Color(0.85, 0.35, 0.4))
