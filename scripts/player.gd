extends CharacterBody2D
## The player: walks in 8 directions and can do a quick dash
## (the roguelite "blink" move). Picks the right facing (down/up/side)
## from the sprite sheet, kicks up dust and leaves afterimages when dashing.

signal dashed

@export var walk_speed := 80.0
@export var dash_speed := 300.0
@export var dash_time := 0.15
@export var dash_cooldown := 0.5

## Sprite sheet: columns per row, and the pose columns (see character.py).
const SHEET_COLS := 9
const POSES := {"strike_a": 5, "strike_b": 6, "raise": 7, "slam": 8}
## Sprite sheet rows.
enum Facing { DOWN, UP, SIDE }

var facing := Vector2.DOWN
var _dash_left := 0.0
## Attack step ("magical martial arts"): speed, and time left.
var _lunge := Vector2.ZERO
var _lunge_left := 0.0
## Martial arts pose being held (a column of the sprite sheet, -1 = none)
## and for how long.
var _pose_col := -1
var _pose_left := 0.0
var _cooldown_left := 0.0
var _anim_time := 0.0
var _ghost_timer := 0.0
var _step_index := -1

@onready var sprite: Sprite2D = $Sprite2D
@onready var dust: CPUParticles2D = $Dust


func _ready() -> void:
	add_to_group("player")


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_just_pressed("dash"):
		try_dash(input)
	tick(delta)
	velocity = compute_velocity(input)
	move_and_slide()
	_animate(delta, input)


## Starts a dash if the cooldown is over. Returns true if it dashed.
func try_dash(input: Vector2) -> bool:
	if _cooldown_left > 0.0 or _dash_left > 0.0:
		return false
	if input != Vector2.ZERO:
		facing = input.normalized()
	_dash_left = dash_time
	_cooldown_left = dash_cooldown
	_ghost_timer = 0.0
	if is_inside_tree() and dust:
		dust.restart()
		dust.emitting = true
	dashed.emit()
	return true


func is_dashing() -> bool:
	return _dash_left > 0.0


## Counts down the dash and cooldown timers.
func tick(delta: float) -> void:
	_dash_left = max(0.0, _dash_left - delta)
	_lunge_left = max(0.0, _lunge_left - delta)
	_cooldown_left = max(0.0, _cooldown_left - delta)


## Works out how fast and which way to move. No physics here, so tests
## can call it directly.
func compute_velocity(input: Vector2) -> Vector2:
	if is_dashing():
		return facing * dash_speed
	if _lunge_left > 0.0:
		return _lunge
	if input.length() > 1.0:
		input = input.normalized()
	if input != Vector2.ZERO:
		facing = input.normalized()
	return input * walk_speed


## A quick step forward with an attack: `distance` world pixels along
## `dir`, over Elements.STEP_TIME. Walls still stop it.
func lunge(dir: Vector2, distance: float) -> void:
	if distance <= 0.0 or dir == Vector2.ZERO:
		return
	_lunge = dir.normalized() * distance / Elements.STEP_TIME
	_lunge_left = Elements.STEP_TIME


func is_lunging() -> bool:
	return _lunge_left > 0.0


## Strikes a martial arts pose ("strike_a", "strike_b", "raise", "slam")
## for `seconds`, facing `dir`.
func play_pose(pose: String, dir: Vector2, seconds := 0.22) -> void:
	if not POSES.has(pose):
		return
	_pose_col = POSES[pose]
	_pose_left = seconds
	if dir != Vector2.ZERO:
		facing = dir.normalized()


func current_pose() -> String:
	if _pose_left <= 0.0:
		return ""
	return POSES.find_key(_pose_col)


## Which sheet row to use for a direction. Sideways wins only when the
## direction is clearly more sideways than up/down.
static func facing_row(dir: Vector2) -> int:
	if absf(dir.x) > absf(dir.y) * 1.1:
		return Facing.SIDE
	return Facing.UP if dir.y < 0.0 else Facing.DOWN


func _animate(delta: float, input: Vector2) -> void:
	var row := facing_row(facing)
	sprite.flip_h = row == Facing.SIDE and facing.x < 0.0
	var col := 0
	if input != Vector2.ZERO or is_dashing():
		_anim_time += delta * (14.0 if is_dashing() else 9.0)
		col = 1 + int(_anim_time) % 4
		# A puff of dust on each footfall.
		if col != _step_index and (col == 1 or col == 3) and not is_dashing():
			_puff()
		_step_index = col
	else:
		_anim_time = 0.0
		_step_index = -1
	if _pose_left > 0.0:
		_pose_left -= delta
		col = _pose_col
	sprite.frame = row * SHEET_COLS + col
	sprite.modulate = Color(1.25, 1.25, 1.2) if is_dashing() else Color.WHITE
	if is_dashing():
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghost_timer = 0.03
			_spawn_ghost()


func _puff() -> void:
	if dust and not dust.emitting:
		dust.amount = 3
		dust.restart()


## Leaves a fading teal copy of the sprite behind (dash afterimage).
func _spawn_ghost() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var g := Sprite2D.new()
	g.texture = sprite.texture
	g.hframes = sprite.hframes
	g.vframes = sprite.vframes
	g.frame = sprite.frame
	g.flip_h = sprite.flip_h
	g.offset = sprite.offset
	g.global_position = global_position
	g.modulate = Color(0.55, 1.0, 0.85, 0.6)
	g.z_index = -1
	parent.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)
