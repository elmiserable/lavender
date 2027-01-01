class_name SunShadow
extends Sprite2D
## A thing's shadow on the ground: the same picture as its sprite, laid flat
## by the sun_shadow shader. It lives on the shade map's layer, so it's never
## drawn directly. Made by Look.cast_shadow().

var source: Sprite2D
## How high the thing is above the ground; the shadow slides away from it.
var lift := 0.0:
	set(value):
		if value != lift:
			lift = value
			self_modulate.r = value / 64.0
## How much it moves in the wind, like the thing itself.
var sway := 0.0:
	set(value):
		sway = value
		self_modulate.g = value
## For things whose outline never holds still: the shadow keeps one shape.
var steady := false
var _shown: Texture2D


func _init() -> void:
	self_modulate = Color(0.0, 0.0, 0.0)


func _process(_delta: float) -> void:
	copy_source()


func copy_source() -> void:
	if texture != source.texture or _shown == null:
		_shown = source.texture
		texture = source.texture
		hframes = source.hframes
		vframes = source.vframes
		centered = source.centered
		offset = source.offset
		_widen_reach()
	if steady:
		frame_coords = Vector2i(0, source.frame_coords.y)
	else:
		frame = source.frame
	flip_h = source.flip_h
	visible = source.visible


## The shadow falls outside the picture's own box, so tell the renderer how
## far it reaches. Otherwise it would vanish at the edge of the screen.
func _widen_reach() -> void:
	var r := get_rect()
	var reach := maxf(r.size.y, 24.0) + 20.0
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true,
		Rect2(r.position.x - 8.0, r.position.y, r.size.x + reach, r.size.y + reach))
