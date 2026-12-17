class_name WindZone
extends Node2D
## An area where the wind blows. Air attacks only work while you stand in
## one. Shows itself with streaks of wind drifting across.

## The area, relative to this node's position, in world pixels.
@export var area := Rect2(0, 0, 64, 48)
## Which way the wind blows (only for the look for now).
@export var wind_dir := Vector2(1, -0.15)

var _particles: CPUParticles2D


func _ready() -> void:
	add_to_group("wind_zones")
	z_index = 4
	_particles = CPUParticles2D.new()
	_particles.amount = int(clampf(area.get_area() / 120.0, 10, 60))
	_particles.lifetime = 1.4
	_particles.preprocess = 1.4
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_particles.emission_rect_extents = area.size / 2.0
	_particles.position = area.get_center()
	_particles.direction = wind_dir.normalized()
	_particles.spread = 6.0
	_particles.gravity = Vector2.ZERO
	_particles.initial_velocity_min = 40.0
	_particles.initial_velocity_max = 70.0
	_particles.scale_amount_min = 1.0
	_particles.scale_amount_max = 1.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(0.9, 0.97, 1, 0.55),
		Color(0.9, 0.97, 1, 0.55), Color(1, 1, 1, 0)])
	_particles.color_ramp = ramp
	# Each particle is a short horizontal streak.
	var img := Image.create(1, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_particles.texture = ImageTexture.create_from_image(img)
	_particles.particle_flag_align_y = true
	add_child(_particles)


## True if a world position is inside the wind.
func contains(world_pos: Vector2) -> bool:
	var r := Rect2(global_position + area.position, area.size)
	return r.has_point(world_pos)


func _draw() -> void:
	# Faint dashed outline so you can see where the wind is.
	var c := Color(0.85, 0.95, 1.0, 0.18)
	var r := area
	var step := 6.0
	var x := r.position.x
	while x < r.end.x:
		draw_line(Vector2(x, r.position.y), Vector2(minf(x + 3, r.end.x), r.position.y), c)
		draw_line(Vector2(x, r.end.y), Vector2(minf(x + 3, r.end.x), r.end.y), c)
		x += step
	var y := r.position.y
	while y < r.end.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.position.x, minf(y + 3, r.end.y)), c)
		draw_line(Vector2(r.end.x, y), Vector2(r.end.x, minf(y + 3, r.end.y)), c)
		y += step
