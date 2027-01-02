class_name Player
extends CharacterBody2D
## The player's movement: runs in any direction, picks up and loses speed
## quickly but not instantly, steps into attacks, and can do a quick dash
## (the roguelite "blink" move). How he looks is up to PlayerVisual.
##
## He runs by default; holding "walk" slows him to a walk. A stick, on a
## gamepad or the touch overlay, sets the speed by how far it is tilted.

signal dashed

## How hard he leans into things he walks against. Heavier ones move slower.
const PUSH := 620.0

@export var run_speed := 120.0
@export var dash_speed := 300.0
@export var dash_time := 0.15
@export var dash_cooldown := 0.5

## How fast he gets up to speed and comes to rest (pixels per second, per
## second): about a tenth of a second each way.
const ACCEL := 1300.0
const FRICTION := 1200.0
## Speed left over when a dash ends, which he then skids out of.
const DASH_EXIT_SPEED := 130.0
## Share of the running speed while holding "walk", and in the middle of a strike.
const WALK_SHARE := 0.55
const STRIKE_SHARE := 0.35

var facing := Vector2.DOWN
## The thing in front of him that he can use (null = none), and whether the
## button press of this frame went to it instead of a dash or a stance.
var in_reach: Interactable
var used_something := false
var _dash_left := 0.0
var _cooldown_left := 0.0
## Attack step ("magical martial arts"): speed, and time left.
var _lunge := Vector2.ZERO
var _lunge_left := 0.0
## What he was doing last frame, to notice when it ends.
var _was_dashing := false
var _was_lunging := false

@onready var visual: PlayerVisual = $Sprite2D


func _ready() -> void:
	add_to_group("player")
	add_to_group("grass_pushers")
	collision_mask = Layers.SOLID | Layers.WATER_EDGE
	visual.material = Look.standing()
	visual.texture = Look.texture("player")
	Look.contact_shadow(self, Vector2(15, 5.4))
	Look.cast_shadow(self, visual)
	Look.reflect(self, visual)
	Look.block_light(self, Vector2(8, 5), Vector2(0, -1))


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_pressed("walk"):
		input *= WALK_SHARE
	_use_things()
	if Input.is_action_just_pressed("dash") and not used_something:
		try_dash(input)
	tick(delta)
	velocity = next_velocity(input, delta)
	var wanted := velocity
	move_and_slide()
	_push_things(wanted, delta)
	# The real speed, so he stands still instead of walking into a wall.
	visual.animate(delta, get_real_velocity(), input != Vector2.ZERO, facing, is_dashing())


func _use_things() -> void:
	in_reach = Interactable.nearest(get_tree(), global_position)
	used_something = in_reach != null and in_reach.can_use() and Input.is_action_just_pressed("interact")
	if used_something:
		in_reach.use()


## Shoves whatever loose things he walked (or dashed) into.
func _push_things(wanted: Vector2, delta: float) -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var other := hit.get_collider() as LooseBody
		if other == null:
			continue
		var into := -hit.get_normal()
		var effort := clampf(wanted.normalized().dot(into), 0.0, 1.0)
		if effort <= 0.0:
			continue
		other.sleeping = false
		if is_dashing() and other.linear_velocity.length() < 60.0:
			other.shove(into * 130.0, 30.0)
			Haptics.pulse(0.4, 0.1)
		else:
			other.apply_central_impulse(into * PUSH * effort * delta)


## Starts a dash if the cooldown is over. Returns true if it dashed.
func try_dash(input: Vector2) -> bool:
	if _cooldown_left > 0.0 or _dash_left > 0.0:
		return false
	if input != Vector2.ZERO:
		facing = input.normalized()
	_dash_left = dash_time
	_cooldown_left = dash_cooldown
	if visual:
		visual.start_dash()
	Haptics.pulse(0.2, 0.06)
	dashed.emit()
	return true


func is_dashing() -> bool:
	return _dash_left > 0.0


## Counts down the dash and cooldown timers.
func tick(delta: float) -> void:
	_dash_left = max(0.0, _dash_left - delta)
	_lunge_left = max(0.0, _lunge_left - delta)
	_cooldown_left = max(0.0, _cooldown_left - delta)


## The speed he is aiming for. No physics here, so tests can call it directly.
func compute_velocity(input: Vector2) -> Vector2:
	if is_dashing():
		return facing * dash_speed
	if _lunge_left > 0.0:
		return _lunge
	if input.length() > 1.0:
		input = input.normalized()
	if input != Vector2.ZERO:
		facing = input.normalized()
	return input * run_speed


## The speed for this frame: dashes and attack steps are exact, everything
## else eases toward compute_velocity so he has some weight.
func next_velocity(input: Vector2, delta: float) -> Vector2:
	var goal := compute_velocity(input)
	var from := velocity
	if _was_dashing and not is_dashing():
		from = from.limit_length(DASH_EXIT_SPEED)
	if _was_lunging and not is_lunging():
		from = Vector2.ZERO  # an attack step covers its distance, no more
	_was_dashing = is_dashing()
	_was_lunging = is_lunging()
	if is_dashing() or is_lunging():
		return goal
	if current_pose() != "":
		goal *= STRIKE_SHARE
	return from.move_toward(goal, (FRICTION if goal == Vector2.ZERO else ACCEL) * delta)


## A quick step forward with an attack: `distance` world pixels along
## `dir`, over Elements.STEP_TIME. Walls still stop it.
func lunge(dir: Vector2, distance: float) -> void:
	if distance <= 0.0 or dir == Vector2.ZERO:
		return
	_lunge = dir.normalized() * distance / Elements.STEP_TIME
	_lunge_left = Elements.STEP_TIME


func is_lunging() -> bool:
	return _lunge_left > 0.0


## Strikes a martial arts pose (see PlayerVisual.POSES) toward `dir`. He is
## committed to it for `seconds`; the hands leave streaks of `color`.
func play_pose(pose: String, dir: Vector2, seconds := 0.22, color := Color.TRANSPARENT) -> void:
	if not visual.strike(pose, dir, seconds, color):
		return
	if dir != Vector2.ZERO:
		facing = dir.normalized()


## The pose he is committed to right now ("" if none).
func current_pose() -> String:
	return visual.committed_pose()
