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
## Wet or on fire.
var afflictions: Afflictions
var _marks: Node2D


func _init() -> void:
	name = "Dummy"
	Look.contact_shadow(self, Vector2(13, 5))
	sprite = Sprite2D.new()
	sprite.texture = Look.texture("dummy")
	sprite.material = Look.standing()
	sprite.centered = false
	sprite.offset = Vector2(-8, -25)
	add_child(sprite)
	Look.cast_shadow(self, sprite, true)
	Look.block_light(self, Vector2(6, 4), Vector2(0, -2))
	afflictions = Afflictions.new()
	afflictions.sprite = sprite
	add_child(afflictions)
	_marks = Node2D.new()
	_marks.material = Look.plain()
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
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


## Hit for `damage`, knocked back by `push` (a distance in world pixels).
## A dummy stands on a post, so it rocks back that far and springs upright.
func take_hit(damage: float, push: Vector2, element: String) -> void:
	health = maxf(0.0, health - damage)
	last_element = element
	_since_hit = 0.0
	_flash = 1.0
	_tilt_speed += clampf(push.x * 0.08, -0.9, 0.9) + signf(push.x) * 0.15
	_shove += push.limit_length(16.0)
	var c: Color = Elements.color_of(element)
	if is_inside_tree():
		Fx.number(get_parent(), hit_center() + Vector2(0, -22), damage, c.lightened(0.45))
		Fx.burst(get_parent(), hit_center(), c, 6.0 + damage)
		get_tree().call_group("camera", "add_trauma", 0.08 + damage * 0.03)
	hit_taken.emit(damage, element)
	afflictions.hit_by(element)
	_marks.queue_redraw()


func ignite() -> void:
	afflictions.ignite()


func soak() -> void:
	afflictions.soak()


## Hurt by being on fire (it's straw, after all).
func burn_hurt(damage: float) -> void:
	health = maxf(0.0, health - damage)
	last_element = Elements.FIRE
	_since_hit = 0.0
	_flash = 0.5
	if is_inside_tree():
		Fx.number(get_parent(), hit_center() + Vector2(0, -22), damage,
			Elements.color_of(Elements.FIRE).lightened(0.3))
	_marks.queue_redraw()


## Stuns for `seconds` (the longest stun wins).
func stun(seconds: float) -> void:
	stunned_left = maxf(stunned_left, seconds)
	_marks.queue_redraw()


func is_stunned() -> bool:
	return stunned_left > 0.0


func _process(delta: float) -> void:
	_since_hit += delta
	if stunned_left > 0.0:
		stunned_left = maxf(0.0, stunned_left - delta)
		_marks.queue_redraw()
	if _since_hit > heal_delay and health < max_health:
		health = max_health
		_marks.queue_redraw()
	# Springy wobble back to upright.
	_tilt_speed += -_tilt * 120.0 * delta
	_tilt_speed *= exp(-6.0 * delta)
	_tilt += _tilt_speed * delta * 10.0
	sprite.rotation = clampf(_tilt, -0.6, 0.6)
	_shove = _shove.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
	sprite.position = _shove
	_flash = maxf(0.0, _flash - delta * 6.0)
	var c: Color = Elements.color_of(last_element)
	sprite.modulate = Color.WHITE.lerp(Color(c.r * 2.0, c.g * 2.0, c.b * 2.0), _flash)
	if _since_hit < heal_delay + 0.1:
		_marks.queue_redraw()


func _draw_marks() -> void:
	if stunned_left > 0.0:
		TargetMarks.stun_stars(_marks, Vector2(0, -27) + sprite.position)
	if health < max_health:
		TargetMarks.health_bar(_marks, Vector2(0, -31), health / max_health)
