class_name SunLight
extends Node2D
## The daylight: a cool light everywhere, the warm sun on top, and the shade
## map that says where the sun doesn't reach.
##
## The shade map is a second, small view of the same world, two pixels per
## art pixel. It only sees shadows: every tree's, person's and cloud's. The
## ground, people and trees look up "am I in shade?" in it (see
## shaders/lighting.gdshaderinc). That way shadows never add up to black
## where they overlap, whoever walks under a tree goes dark, and it costs
## almost nothing because the map is so small.
##
## The mood of a place is four values (sky, sun, slope, wind), so a cave or
## another region only needs different numbers. There is no day cycle.

@export var sky := Color(0.5, 0.54, 0.76)
@export var sun := Color(0.73, 0.59, 0.33)
## Which way shadows fall, per pixel of height (right and down: the light in
## all the art comes from the top left).
@export var slope := Vector2(0.55, 0.3)
@export var wind := Vector2(1.0, 0.35)

const MARGIN := 6
## Shade map pixels per art pixel. Coarser maps make soft, smudgy shadows.
const DETAIL := 2
const DETAIL_SLOW := 1  # on devices that can't keep up, see Quality
## The map grows in steps this big (art pixels) and never shrinks. Changing
## its size makes a new picture, which must not happen while the view moves.
const SIZE_STEP := 32

var shade_map: SubViewport
## How much of the world it covers, in art pixels.
var _area := Vector2i.ZERO
var _modulate: CanvasModulate
var _sun: DirectionalLight2D


func _ready() -> void:
	_modulate = CanvasModulate.new()
	add_child(_modulate)
	_sun = DirectionalLight2D.new()
	_sun.height = 0.6
	_sun.rotation = Vector2(0.55, 0.75).angle() - PI / 2.0
	_sun.range_item_cull_mask = Look.LIT_STANDING | Look.LIT_GROUND
	add_child(_sun)

	shade_map = SubViewport.new()
	shade_map.name = "ShadeMap"
	shade_map.world_2d = get_viewport().find_world_2d()
	shade_map.canvas_cull_mask = Look.LAYER_SHADE
	shade_map.transparent_bg = true
	shade_map.disable_3d = true
	shade_map.gui_disable_input = true
	shade_map.snap_2d_transforms_to_pixel = false
	shade_map.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(shade_map)
	get_viewport().canvas_cull_mask &= ~Look.LAYER_SHADE
	RenderingServer.global_shader_parameter_set("shade_map", shade_map.get_texture())
	apply()
	RenderingServer.frame_pre_draw.connect(_aim_shade_map)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_aim_shade_map):
		RenderingServer.frame_pre_draw.disconnect(_aim_shade_map)


## Puts changed values into effect.
func apply() -> void:
	_modulate.color = sky
	_sun.color = sun
	RenderingServer.global_shader_parameter_set("sun_slope", slope)
	RenderingServer.global_shader_parameter_set("wind", wind)


## Points the shade map at what the camera sees, just before drawing.
func _aim_shade_map() -> void:
	if not is_inside_tree():
		return
	var to_world := get_viewport().canvas_transform.affine_inverse()
	var seen := to_world * get_viewport().get_visible_rect()
	var from := Vector2i(seen.position.floor()) - Vector2i.ONE * MARGIN
	var detail := DETAIL_SLOW if Quality.level == Quality.Level.LOW else DETAIL
	_area = map_area(seen.size, _area)
	if shade_map.size != _area * detail:
		shade_map.size = _area * detail
	shade_map.canvas_transform = Transform2D(0.0, Vector2.ONE * detail, 0.0, -Vector2(from) * detail)
	RenderingServer.global_shader_parameter_set("shade_area",
		Vector4(from.x, from.y, _area.x, _area.y))


## How much of the world the map should cover, in art pixels, for a view of
## size `seen` when it covers `now` already.
static func map_area(seen: Vector2, now: Vector2i) -> Vector2i:
	var need := (seen + Vector2.ONE * (MARGIN * 2 + 1)) / SIZE_STEP
	return Vector2i(need.ceil()).max(now / SIZE_STEP) * SIZE_STEP
