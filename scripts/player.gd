extends CharacterBody2D
## The player: walks in 8 directions and can do a quick dash
## (the roguelite "blink" move).

signal dashed

@export var walk_speed := 90.0
@export var dash_speed := 320.0
@export var dash_time := 0.15
@export var dash_cooldown := 0.5

var facing := Vector2.DOWN
var _dash_left := 0.0
var _cooldown_left := 0.0
var _anim_time := 0.0

@onready var sprite: Sprite2D = $Sprite2D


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
	dashed.emit()
	return true


func is_dashing() -> bool:
	return _dash_left > 0.0


## Counts down the dash and cooldown timers.
func tick(delta: float) -> void:
	_dash_left = max(0.0, _dash_left - delta)
	_cooldown_left = max(0.0, _cooldown_left - delta)


## Works out how fast and which way to move. No physics here, so tests
## can call it directly.
func compute_velocity(input: Vector2) -> Vector2:
	if is_dashing():
		return facing * dash_speed
	if input.length() > 1.0:
		input = input.normalized()
	if input != Vector2.ZERO:
		facing = input.normalized()
	return input * walk_speed


func _animate(delta: float, input: Vector2) -> void:
	if input == Vector2.ZERO and not is_dashing():
		sprite.frame = 0
		_anim_time = 0.0
		return
	_anim_time += delta * (16.0 if is_dashing() else 8.0)
	sprite.frame = int(_anim_time) % 4
	if facing.x != 0.0:
		sprite.flip_h = facing.x < 0.0
	sprite.modulate = Color(1.3, 1.3, 1.6) if is_dashing() else Color.WHITE
