class_name WaterReflection
extends Sprite2D
## The upside-down picture of a thing in the water in front of it. The
## reflection shader only draws it where there is water. Made by Look.reflect().

## How far below the feet water still counts as "in front".
const REACH := 40.0

var source: Sprite2D
## True for things that never move: checked once.
var still := false
var _check_in := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	visible = false
	_copy_shape()
	if still:
		visible = _water_in_front()
		set_process(false)


func _copy_shape() -> void:
	texture = source.texture
	hframes = source.hframes
	vframes = source.vframes
	centered = source.centered
	offset = source.offset
	frame = source.frame
	flip_h = source.flip_h
	# The shader draws it below the feet instead of above.
	var r := get_rect()
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true,
		Rect2(r.position.x - 4.0, -8.0, r.size.x + 8.0, r.size.y + 24.0))


func _process(delta: float) -> void:
	_check_in -= delta
	if _check_in <= 0.0:
		_check_in = 0.2
		visible = Quality.reflections and _water_in_front()
	if visible:
		if texture != source.texture:
			_copy_shape()
		frame = source.frame
		flip_h = source.flip_h
		modulate.a = source.get_parent().modulate.a


func _water_in_front() -> bool:
	if not is_inside_tree():
		return false
	var world := get_tree().get_first_node_in_group("world")
	if world == null or not world.has_method("tile_at"):
		return false
	for d in [6.0, 18.0, REACH]:
		for side in [-8.0, 0.0, 8.0]:
			var p := global_position + Vector2(side, d)
			if not world.is_open_ground(p):
				return true
	return false
