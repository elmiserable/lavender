class_name Campfire
extends Node2D
## A fire burning on the ground: the source for fire attacks. Flickers,
## glows, and blocks the way.

var sprite: Sprite2D
var light: PointLight2D
var _t := 0.0


func _init() -> void:
	name = "Campfire"
	sprite = Sprite2D.new()
	sprite.texture = preload("res://art/campfire.png")
	sprite.hframes = 4
	sprite.centered = false
	sprite.offset = -Vector2(8, 19)
	add_child(sprite)
	light = PointLight2D.new()
	light.texture = preload("res://art/light.png")
	light.color = Color(1.0, 0.65, 0.35)
	light.texture_scale = 1.1
	light.position = Vector2(0, -8)
	light.energy = 0.5
	add_child(light)
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 5)
	shape.shape = rect
	shape.position = Vector2(0, -2)
	body.add_child(shape)
	add_child(body)


func _ready() -> void:
	add_to_group("fire_sources")


func _process(delta: float) -> void:
	_t += delta
	sprite.frame = int(_t * 8.0) % 4
	light.energy = 0.45 + sin(_t * 11.0) * 0.06 + sin(_t * 17.0) * 0.04
