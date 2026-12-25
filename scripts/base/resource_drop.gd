class_name ResourceDrop
extends Node2D
## A piece of wood, stone, clay or metal lying around. It pops out of what you broke, lies
## there a moment, then flies to you once you're close.

const PULL_FROM := 90.0
const GRAVITY := 260.0

var resource := "wood"
var _height := 6.0
var _up := 70.0
var _slide := Vector2.ZERO
var _age := 0.0
var _speed := 40.0
var _sprite: Sprite2D


## Throws `count` pieces out of the spot `at` (in `parent`'s own space).
static func scatter(parent: Node, at: Vector2, which: String, count: int) -> void:
	for i in count:
		var d := ResourceDrop.new()
		d.resource = which
		d.position = at
		d._slide = Vector2.from_angle(TAU * (i + randf() * 0.6) / count) * randf_range(22.0, 40.0)
		d._up = randf_range(60.0, 90.0)
		parent.add_child.call_deferred(d)  # things can break in the middle of a physics step


func _ready() -> void:
	add_to_group("drops")
	Look.contact_shadow(self, Vector2(10, 4))
	_sprite = Sprite2D.new()
	_sprite.texture = Look.texture(resource + "_icon")
	_sprite.material = Look.standing()
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	_age += delta
	_up -= GRAVITY * delta
	_height = maxf(0.0, _height + _up * delta)
	if _height > 0.0:
		position += _slide * delta
	_sprite.position.y = -4.0 - _height
	if _age < 0.45:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var to := player.global_position - global_position
	if to.length() < 9.0:
		Progress.add_resource(resource, 1)
		Sound.play("knock", -12.0, 0.2)
		queue_free()
	elif to.length() < PULL_FROM:
		_speed += 420.0 * delta
		global_position += to.limit_length(_speed * delta)
