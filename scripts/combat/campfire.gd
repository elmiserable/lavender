class_name Campfire
extends Node2D
## A fire burning on the ground: the source for fire attacks. Flickers, throws
## real light and shadows, and blocks the way. Water puts it out; it catches
## again from a flame, or by itself after a while.

const RELIGHT_TIME := 12.0

var sprite: Sprite2D
var light: PointLight2D
var _ground_light: PointLight2D
var out_left := 0.0
var _t := 0.0
var _ember := 0.5
var _wood: Sprite2D
var _crackle: AudioStreamPlayer2D


func _init() -> void:
	name = "Campfire"
	Look.contact_shadow(self, Vector2(18, 6), Vector2(0, -1))
	# The bottom of the picture (logs and stones) stays when the fire is out.
	_wood = Sprite2D.new()
	_wood.texture = preload("res://art/campfire.png")
	_wood.region_enabled = true
	_wood.region_rect = Rect2(0, 15, 16, 5)
	_wood.centered = false
	_wood.offset = Vector2(-8, -4)
	_wood.modulate = Color(0.45, 0.42, 0.5)
	_wood.visible = false
	add_child(_wood)
	sprite = Sprite2D.new()
	sprite.texture = preload("res://art/campfire.png")
	sprite.hframes = 4
	sprite.centered = false
	sprite.offset = -Vector2(8, 19)
	sprite.material = Look.plain()
	add_child(sprite)
	# Two lights in the same spot: one for the ground, with shadows, and one
	# for whatever stands around it.
	light = _make_light(Look.LIT_STANDING)
	_ground_light = _make_light(Look.LIT_GROUND)
	_ground_light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	_ground_light.shadow_filter_smooth = 2.0
	_ground_light.shadow_color = Color(0, 0, 0, 0.75)
	_ground_light.shadow_item_cull_mask = Look.LIT_GROUND
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 5)
	shape.shape = rect
	shape.position = Vector2(0, -2)
	body.add_child(shape)
	add_child(body)


func _make_light(mask: int) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = preload("res://art/light.png")
	l.color = Color(1.0, 0.5, 0.18)
	l.texture_scale = 1.7
	l.position = Vector2(0, -5)
	l.height = 16.0
	l.range_item_cull_mask = mask
	add_child(l)
	return l


func _ready() -> void:
	add_to_group("fire_sources")
	_crackle = Sound.loop_at(self, "fire_loop", -8.0, 150.0)


func is_lit() -> bool:
	return out_left <= 0.0


## Puts the fire out for a while.
func soak() -> void:
	if not is_lit():
		out_left = RELIGHT_TIME
		return
	out_left = RELIGHT_TIME
	_set_lit(false)
	if is_inside_tree():
		Debris.burst(get_tree(), Debris.STEAM, global_position, 14, 8.0)
		Sound.play_at("steam", global_position)


## Lights it again.
func ignite() -> void:
	if is_lit():
		return
	out_left = 0.0
	_set_lit(true)
	if is_inside_tree():
		Debris.burst(get_tree(), Debris.EMBERS, global_position, 10, 6.0)
		Sound.play_at("ignite", global_position, -4.0)


func _set_lit(on: bool) -> void:
	sprite.visible = on
	_wood.visible = not on
	light.enabled = on
	_ground_light.enabled = on
	if on:
		add_to_group("fire_sources")
		remove_from_group("cold_fires")
	else:
		remove_from_group("fire_sources")
		add_to_group("cold_fires")
	if _crackle:
		_crackle.stream_paused = not on


func _process(delta: float) -> void:
	if not is_lit():
		out_left -= delta
		if out_left <= 0.0:
			out_left = 0.01
			ignite()
		elif is_inside_tree():
			var field := ElementField.of(get_tree())
			if field and field.is_burning(global_position + Vector2(0, 5)):
				ignite()
		return
	_t += delta
	sprite.frame = int(_t * 8.0) % 4
	var e := 1.15 + sin(_t * 11.0) * 0.1 + sin(_t * 17.3) * 0.07 + sin(_t * 5.1) * 0.05
	light.energy = e
	_ground_light.energy = e
	_ground_light.shadow_enabled = Quality.fire_shadows
	# The light dances a little, and so do the shadows.
	_ground_light.position = Vector2(sin(_t * 7.0) * 0.6, -5.0 + sin(_t * 9.1) * 0.5)
	_ember -= delta
	if _ember <= 0.0 and is_inside_tree():
		_ember = randf_range(0.15, 0.6)
		Debris.burst(get_tree(), Debris.EMBERS, global_position, 1, 14.0)
