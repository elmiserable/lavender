class_name Boulder
extends Node2D
## A boulder lying on the ground. Blocks the way, and is the source for
## earth: stand next to one and attack to throw it. Where it lands it lies
## again, ready to be thrown once more.

var sprite: Sprite2D
var _glow := 0.0


func _init() -> void:
	name = "Boulder"
	var sh := Sprite2D.new()
	sh.texture = preload("res://art/shadow.png")
	sh.scale = Vector2(22 / 16.0, 1.0)
	sh.position = Vector2(1, 0)
	sh.z_index = -1
	add_child(sh)
	sprite = Sprite2D.new()
	sprite.texture = preload("res://art/rock.png")
	sprite.centered = false
	sprite.offset = -Vector2(11, 15)
	add_child(sprite)
	var body := StaticBody2D.new()
	body.name = "Body"
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 6)
	shape.shape = rect
	shape.position = Vector2(0, -3)
	body.add_child(shape)
	add_child(body)


func _ready() -> void:
	add_to_group("boulders")


## Lights the boulder up a little while it's the one you'd throw.
func set_highlight(on: bool) -> void:
	_glow = 1.0 if on else 0.0
	sprite.modulate = Color(1.25, 1.2, 1.1) if on else Color.WHITE
