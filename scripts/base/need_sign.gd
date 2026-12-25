class_name NeedSign
extends Node2D
## The small sign over something you can gather: the symbol of the only
## element it gives in to. Fades in when you come close, and shakes its head
## when hit with the wrong one.

const SIGNS := preload("res://art/element_signs.png")
const CELL := 13
const SEEN_FROM := 72.0
const SHAKE_TIME := 0.45

var element := Elements.EARTH
var _shake_left := 0.0
var _shown := 0.0
var _t := 0.0


## `above` is how far over the thing's feet it floats.
static func create(for_element: String, above: float) -> NeedSign:
	var s := NeedSign.new()
	s.name = "NeedSign"
	s.element = for_element
	s.position = Vector2(0, -above)
	return s


func _ready() -> void:
	z_index = 6
	material = Look.plain()
	light_mask = 0
	modulate.a = 0.0


func shake() -> void:
	if _shake_left <= 0.0:
		_shake_left = SHAKE_TIME


func is_shaking() -> bool:
	return _shake_left > 0.0


func _process(delta: float) -> void:
	_t += delta
	_shake_left = maxf(0.0, _shake_left - delta)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var near: bool = player != null and get_parent().global_position.distance_to(player.global_position) < SEEN_FROM
	var goal := 1.0 if near or is_shaking() else 0.0
	if _shown == 0.0 and goal == 0.0:
		return
	_shown = move_toward(_shown, goal, delta * 5.0)
	modulate.a = _shown
	queue_redraw()


func _draw() -> void:
	var at := Vector2(-CELL / 2.0, -CELL + sin(_t * 2.5) * 1.0)
	at.x += sin(_shake_left * 45.0) * 3.0 * (_shake_left / SHAKE_TIME)
	at = at.round()
	draw_rect(Rect2(at - Vector2(1, 1), Vector2(CELL + 2, CELL + 2)), Color(0.1, 0.07, 0.15, 0.6))
	draw_texture_rect_region(SIGNS, Rect2(at, Vector2(CELL, CELL)),
		Rect2(Elements.ORDER.find(element) * CELL, 0, CELL, CELL))
