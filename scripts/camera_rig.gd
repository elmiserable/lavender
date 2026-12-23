class_name CameraRig
extends Camera2D
## The game camera. Follows a target smoothly, leans a little ahead in the
## direction it's moving (so you see where you're going), can shake, and
## stays inside the map. Zoom is a whole number so pixels stay square.

## What to follow (usually the player).
@export var target: Node2D
## How many screen pixels each art pixel takes up, before the window scaling.
## 3 = close-up like Core Keeper; 2 = wider view.
@export_range(1, 6) var zoom_level := 3:
	set(value):
		zoom_level = value
		zoom = Vector2(value, value)
## Higher = snappier follow, lower = floatier.
@export var follow_speed := 7.0
## How far ahead (in world pixels) the camera leans when moving.
@export var look_ahead := 14.0
@export var look_ahead_speed := 2.5
## Largest shake offset in world pixels.
@export var max_shake := 5.0

var trauma := 0.0
var _focus := Vector2.ZERO
var _lead := Vector2.ZERO
var _kick := Vector2.ZERO
var _last_target_pos := Vector2.ZERO
var _t := 0.0


func _init() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


func _ready() -> void:
	zoom = Vector2(zoom_level, zoom_level)
	position_smoothing_enabled = false
	if target:
		snap_to_target()


## Jumps straight to the target, no easing (use after teleports/loading).
func snap_to_target() -> void:
	_focus = target.global_position
	_last_target_pos = _focus
	_lead = Vector2.ZERO
	global_position = _focus
	reset_smoothing()
	reset_physics_interpolation()


## Keeps the camera inside a rectangle in world pixels.
func set_bounds(rect: Rect2i) -> void:
	limit_left = rect.position.x
	limit_top = rect.position.y
	limit_right = rect.end.x
	limit_bottom = rect.end.y


## Adds screen shake. 0.3 = small bump, 1.0 = big hit. Wears off quickly.
func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


## A short shove in a direction (e.g. when dashing or getting hit).
func kick(direction: Vector2, strength := 4.0) -> void:
	_kick += direction.normalized() * strength


func _physics_process(delta: float) -> void:
	if not target:
		return
	_t += delta
	var tp := target.global_position
	var moved := (tp - _last_target_pos) / maxf(delta, 0.0001)
	_last_target_pos = tp
	var want_lead := Vector2.ZERO
	if moved.length() > 5.0:
		want_lead = moved.normalized() * look_ahead
	_lead = _lead.lerp(want_lead, 1.0 - exp(-look_ahead_speed * delta))
	_focus = _focus.lerp(tp, 1.0 - exp(-follow_speed * delta))
	_kick = _kick.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
	global_position = _focus + _lead + _kick

	trauma = maxf(0.0, trauma - delta * 1.6)
	var s := trauma * trauma * max_shake
	offset = Vector2(sin(_t * 47.0) + sin(_t * 31.0) * 0.5,
		cos(_t * 41.0) + sin(_t * 23.0) * 0.5) * s * 0.66
