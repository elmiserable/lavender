class_name CameraRig
extends Camera2D
## The game camera. Follows a target, leans ahead where you're walking,
## leans into attacks, keeps nearby enemies in the picture, shakes on hits
## and stays inside the map.
##
## How close it is: set in tiles (how many 16px tiles fit top to bottom).
## The zoom is then picked so each art pixel covers a whole number of real
## screen pixels on this screen, and the camera only ever moves by whole
## screen pixels. Both keep pixel art sharp and stop it shimmering.

## The design size of the screen (project settings) before it is stretched.
const BASE := Vector2(640, 360)
## How many tiles fit top to bottom while playing.
const PLAY_TILES := 12.0
## How many tiles fit top to bottom in build mode (wider, to plan the base).
const BUILD_TILES := 16.0

## What to follow (usually the player).
@export var target: Node2D
## How many tiles fit top to bottom right now. Change it to zoom; the camera
## eases to the new view by itself.
@export var view_tiles := PLAY_TILES
## Higher = snappier follow, lower = floatier.
@export var follow_speed := 6.0
## How far ahead (world pixels) it leans at full walking speed. Wider than
## tall, because the screen is.
@export var lead_distance := Vector2(32, 18)
@export var lead_speed := 2.2
## How long (seconds) to ease to a new zoom.
@export var zoom_time := 0.25
## Largest shake in world pixels.
@export var max_shake := 5.0
## How far toward nearby enemies it shifts to keep a fight in view.
@export var fight_pull := 0.3
@export var fight_range := 120.0
@export var fight_max_shift := 28.0

var trauma := 0.0
var _focus := Vector2.ZERO
var _lead := Vector2.ZERO
var _fight := Vector2.ZERO
var _kick := Vector2.ZERO
var _punch := 0.0  # short zoom-in on big hits, 0..1
var _zoom_now := 0.0
var _last_target_pos := Vector2.ZERO
var _t := 0.0
# The target's position at the last two physics ticks, to work out where
# it is drawn in between (the game smooths movement between ticks).
var _tick_prev := Vector2.ZERO
var _tick_now := Vector2.ZERO
var _tick_target: Node2D


func _init() -> void:
	# Runs every drawn frame (not on physics ticks) and follows where the
	# target is *drawn*, so it doesn't stutter against physics smoothing.
	process_callback = Camera2D.CAMERA2D_PROCESS_IDLE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position_smoothing_enabled = false


func _ready() -> void:
	_zoom_now = zoom_for_tiles(view_tiles)
	zoom = Vector2(_zoom_now, _zoom_now)
	if target:
		snap_to_target()


## Jumps straight to the target and the right zoom, no easing (after
## teleports or loading).
func snap_to_target() -> void:
	_tick_target = null
	_focus = _target_pos()
	_last_target_pos = _focus
	_lead = Vector2.ZERO
	_fight = Vector2.ZERO
	_kick = Vector2.ZERO
	_zoom_now = zoom_for_tiles(view_tiles)
	zoom = Vector2(_zoom_now, _zoom_now)
	global_position = _snap(_focus)
	reset_smoothing()


## Follows something else, at a new distance (in tiles top to bottom).
func show_view(at: Node2D, tiles: float) -> void:
	target = at
	view_tiles = tiles


## Keeps the camera inside a rectangle in world pixels.
func set_bounds(rect: Rect2i) -> void:
	limit_left = rect.position.x
	limit_top = rect.position.y
	limit_right = rect.end.x
	limit_bottom = rect.end.y


## Adds screen shake. 0.3 = small bump, 1.0 = big hit. Wears off quickly.
## Big hits also zoom in a touch for a moment.
func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)
	if amount >= 0.3:
		_punch = clampf(_punch + amount * 0.6, 0.0, 1.0)


## A short shove in a direction (dashing, attacking, getting hit).
func kick(direction: Vector2, strength := 4.0) -> void:
	if direction != Vector2.ZERO:
		_kick += direction.normalized() * strength


## How big the game picture is stretched on this screen.
func screen_scale(win := Vector2.ZERO) -> float:
	if win == Vector2.ZERO:
		win = _window_size()
	return minf(win.x / BASE.x, win.y / BASE.y)


## The zoom that fits about `tiles` tiles top to bottom, rounded so that one
## art pixel is a whole number of real screen pixels.
func zoom_for_tiles(tiles: float, win := Vector2.ZERO) -> float:
	if win == Vector2.ZERO:
		win = _window_size()
	# On a tall (portrait) screen, go by the width instead, as if landscape.
	var tall := minf(win.y, win.x * 9.0 / 16.0)
	var art_px := maxf(1.0, roundf(tall / (tiles * 16.0)))
	return art_px / screen_scale(win)


func _process(delta: float) -> void:
	if not target or not is_instance_valid(target):
		return
	_t += delta
	var tp := _target_pos()

	# Lean ahead in the direction of travel, further the faster it goes.
	# Speed comes from the physics ticks, which is steadier than frames.
	var moved := (_tick_now - _tick_prev) * float(Engine.physics_ticks_per_second)
	_last_target_pos = tp
	var speed_frac := clampf(moved.length() / 70.0, 0.0, 1.0)
	var want_lead := Vector2.ZERO
	if moved.length() > 4.0 and moved.length() < 900.0:  # ignore teleports
		var d := moved.normalized()
		want_lead = Vector2(d.x * lead_distance.x, d.y * lead_distance.y) * speed_frac
	_lead = _lead.lerp(want_lead, 1.0 - exp(-lead_speed * delta))

	# Keep nearby enemies in the picture: shift toward the middle of the fight.
	_fight = _fight.lerp(_fight_shift(tp), 1.0 - exp(-2.0 * delta))

	_focus = _focus.lerp(tp, 1.0 - exp(-follow_speed * delta))
	_kick = _kick.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta))

	trauma = maxf(0.0, trauma - delta * 1.6)
	var s := trauma * trauma * max_shake
	var shake := Vector2(sin(_t * 47.0) + sin(_t * 31.0) * 0.5,
		cos(_t * 41.0) + sin(_t * 23.0) * 0.5) * s * 0.66

	# Zoom: ease toward the chosen view, plus a brief punch on big hits.
	var want_zoom := zoom_for_tiles(view_tiles)
	_zoom_now = lerpf(_zoom_now, want_zoom, 1.0 - exp(-delta * 4.0 / maxf(zoom_time, 0.01)))
	if absf(_zoom_now - want_zoom) < 0.002:
		_zoom_now = want_zoom
	_punch = maxf(0.0, _punch - delta * 5.0)
	var z := _zoom_now * (1.0 + 0.05 * _punch * _punch)
	zoom = Vector2(z, z)

	global_position = _snap(_focus + _lead + _fight + _kick + shake)
	offset = Vector2.ZERO


func _physics_process(_delta: float) -> void:
	_record_tick()


func _record_tick() -> void:
	if not target or not is_instance_valid(target):
		return
	if _tick_target != target:
		_tick_target = target
		_tick_prev = target.global_position
	else:
		_tick_prev = _tick_now
	_tick_now = target.global_position


## Where the target is drawn this frame (between physics ticks).
func _target_pos() -> Vector2:
	if _tick_target != target:
		_record_tick()
	if not get_tree() or not is_physics_interpolated_and_enabled_for(target):
		return target.global_position
	return _tick_prev.lerp(_tick_now, Engine.get_physics_interpolation_fraction())


func is_physics_interpolated_and_enabled_for(node: Node) -> bool:
	return node.is_inside_tree() and node.is_physics_interpolated_and_enabled()


func _fight_shift(tp: Vector2) -> Vector2:
	if not is_inside_tree():
		return Vector2.ZERO
	var sum := Vector2.ZERO
	var weight := 0.0
	for group in ["targets", "special_hush"]:
		for e in get_tree().get_nodes_in_group(group):
			if not (e is Node2D) or not is_instance_valid(e):
				continue
			var d: Vector2 = (e as Node2D).global_position - tp
			var dist := d.length()
			if dist < fight_range:
				var w := 1.0 - dist / fight_range
				sum += d * w
				weight += w
	if weight <= 0.0:
		return Vector2.ZERO
	return (sum / weight * fight_pull).limit_length(fight_max_shift)


## Rounds a position so the picture moves by whole screen pixels.
func _snap(p: Vector2) -> Vector2:
	var step := 1.0 / maxf(zoom.x * screen_scale(), 0.001)
	return Vector2(roundf(p.x / step) * step, roundf(p.y / step) * step)


func _window_size() -> Vector2:
	if is_inside_tree():
		return Vector2(get_window().size)
	return BASE * 2.0
