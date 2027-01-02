class_name PlayerVisual
extends Sprite2D
## Draws the player: picks the animation for what he is doing, turns him
## through eight directions, and adds dust, dash afterimages and the element
## streaks behind his hands.
##
## The sheet and its frame table (PlayerFrames) are made by
## tools/art/character.py. Walking and running advance by distance covered, not by
## time, so the steps fit the ground at any speed.

## A foot touches the ground.
signal stepped

## The martial arts poses attacks can use.
const POSES := ["strike_a", "strike_b", "burst", "slam", "raise"]
## The three ways he moves, slow to fast, and how long a full cycle (two
## steps) of each is on the ground.
const GAITS := {"walk": PlayerFrames.WALK_CYCLE, "stride": PlayerFrames.STRIDE_CYCLE, "run": PlayerFrames.RUN_CYCLE}
## From these speeds on he walks normally instead of strolling, and runs.
## Slower than MOVING he stands.
const STRIDE_FROM := 46.0
const RUN_FROM := 85.0
const MOVING := 8.0
## How fast he turns (degrees per second): quick, but passes through the
## directions in between.
const TURN_SPEED := 1300.0
## A direction is kept until the turn is this far past the halfway line, so
## a stick held between two directions doesn't flicker.
const TURN_SLACK := 6.0
## After a fight he keeps his guard up for a moment.
const GUARD_TIME := 1.6
const BLINK_TIME := 0.12
## Where in the walk cycle (and half a cycle later) the legs pass each
## other, and how fast he gets there when he stops (cycles per second).
const LEGS_TOGETHER := 0.3
const SETTLE_SPEED := 2.0

## The animation showing, the frame in it, and how long that frame has shown.
var anim := "idle"
var _index := 0
var _frame_time := 0.0
## Where he is in the walk cycle, 0 to 1.
var _stride := 0.0
## True while he brings his legs together after walking.
var _settling := false
## Which way the body points: degrees (0 = down, 90 = right) and in eighths.
var _angle := 0.0
var _sector := 0
## A strike: how long he's committed to it, and which way it goes.
var _commit_left := 0.0
var _strike_angle := 0.0
var _guard_left := 0.0
var _blink_in := 2.0
var _ghost_timer := 0.0

@onready var dust: CPUParticles2D = $"../Dust"
@onready var streaks: HandStreaks = $HandStreaks


func _ready() -> void:
	hframes = PlayerFrames.COLS
	vframes = PlayerFrames.ROWS
	offset = Vector2(0, PlayerFrames.SIZE.y / 2.0 - PlayerFrames.GROUND)


## Called every physics frame after moving. `moving` = the player is
## pushing a direction, `velocity` = what came of it.
func animate(delta: float, velocity: Vector2, moving: bool, facing: Vector2, dashing: bool) -> void:
	_commit_left = maxf(0.0, _commit_left - delta)
	_guard_left = maxf(0.0, _guard_left - delta)
	_blink_in -= delta
	if _blink_in < -BLINK_TIME:
		_blink_in = randf_range(1.8, 5.0)
	var speed := velocity.length()
	_choose(speed, moving, dashing)
	_turn(delta, facing)
	if _settling and anim in GAITS:
		_settle(delta)
	elif anim in GAITS:
		_step(speed * delta)
	else:
		_advance(delta)
	_show()
	modulate = Color(1.25, 1.25, 1.2) if dashing else Color.WHITE
	if dashing:
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghost_timer = 0.03
			_spawn_ghost()


## Starts a strike. Returns false if there's no such pose.
func strike(pose: String, dir: Vector2, seconds: float, color: Color) -> bool:
	if pose not in POSES:
		return false
	if dir != Vector2.ZERO:
		_strike_angle = angle_of(dir)
	else:
		_strike_angle = _angle
	_commit_left = seconds
	_guard_left = seconds + GUARD_TIME
	_start(pose)
	_angle = _strike_angle
	_sector = sector_of(_angle, _sector)
	_show()
	streaks.begin(color)
	return true


func start_dash() -> void:
	_commit_left = 0.0
	_guard_left = 0.0
	_ghost_timer = 0.0
	_start("dash")
	_puff(6)


func committed_pose() -> String:
	return anim if _commit_left > 0.0 and anim in POSES else ""


## Degrees for a direction: 0 = down, 90 = right, -90 = left, 180 = up.
static func angle_of(dir: Vector2) -> float:
	return rad_to_deg(atan2(dir.x, dir.y))


## The eighth of a turn an angle belongs to, -4 to 4 (negative = left).
## `current` is kept while the angle is only just outside it.
static func sector_of(angle: float, current: int) -> int:
	if absf(wrapf(angle - current * 45.0, -180.0, 180.0)) <= 22.5 + TURN_SLACK:
		return current
	return roundi(wrapf(angle, -180.0, 180.0) / 45.0)


func _choose(speed: float, moving: bool, dashing: bool) -> void:
	if _commit_left > 0.0 and anim in POSES:
		return
	if dashing:
		if anim != "dash":
			_start("dash")
		return
	if speed > MOVING and moving:
		_settling = false
		var gait := "run" if speed >= RUN_FROM else "stride" if speed >= STRIDE_FROM else "walk"
		if anim not in GAITS:
			# Set off from standing: legs together, one about to swing.
			_stride = LEGS_TOGETHER
		if anim != gait:
			_start(gait)
		return
	match anim:
		"dash":
			_start("skid")
			_puff(4)
		"run":
			# Feet down first: he walks out of a run.
			_start("stride")
			_settling = true
		"stride", "walk":
			_settling = true
		"idle", "guard":
			if anim == "guard" and _guard_left <= 0.0:
				_rest()
		_:
			if _finished():
				_rest()


func _rest() -> void:
	_start("guard" if _guard_left > 0.0 else "idle")


func _start(which: String) -> void:
	anim = which
	if which not in GAITS:
		_settling = false
	_index = 0
	_frame_time = 0.0


## Finishes a walk: the legs come together the shortest way before he
## stands, so he never snaps out of the middle of a step.
func _settle(delta: float) -> void:
	var left := wrapf(LEGS_TOGETHER - _stride, -0.25, 0.25)
	if absf(left) <= SETTLE_SPEED * delta:
		_settling = false
		_rest()
		return
	_stride = fposmod(_stride + signf(left) * SETTLE_SPEED * delta, 1.0)
	_index = int(_stride * PlayerFrames.ANIMS[anim]["times"].size())


func _finished() -> bool:
	var times: Array = PlayerFrames.ANIMS[anim]["times"]
	return _index == times.size() - 1 and _frame_time >= times[_index]


func _turn(delta: float, facing: Vector2) -> void:
	# Through a strike and the guard after it he keeps facing the target.
	var goal := _strike_angle if anim in POSES or anim == "guard" else angle_of(facing)
	var left := wrapf(goal - _angle, -180.0, 180.0)
	if anim == "dash":
		_angle = goal
	else:
		_angle = wrapf(_angle + clampf(left, -TURN_SPEED * delta, TURN_SPEED * delta), -180.0, 180.0)
	_sector = sector_of(_angle, _sector)


## Moves along the walk cycle by the distance covered.
func _step(distance: float) -> void:
	var cycle: float = GAITS[anim]
	var before := _stride
	_stride = fmod(_stride + distance / cycle, 1.0)
	if _stride < before or (before < 0.5 and _stride >= 0.5):
		stepped.emit()
	var count: int = PlayerFrames.ANIMS[anim]["times"].size()
	var next := int(_stride * count)
	_index = next


func _advance(delta: float) -> void:
	var info: Dictionary = PlayerFrames.ANIMS[anim]
	var times: Array = info["times"]
	_frame_time += delta
	while _frame_time >= times[_index]:
		if _index == times.size() - 1 and not info["loop"]:
			return
		_frame_time -= times[_index]
		_index = (_index + 1) % times.size()


func _show() -> void:
	var sheet := "blink" if anim == "idle" and _blink_in <= 0.0 else anim
	var col: int = PlayerFrames.ANIMS[sheet]["first"] + _index
	var row := absi(_sector)
	frame_coords = Vector2i(col, row)
	flip_h = _sector < 0
	var h: Array = PlayerFrames.HANDS[row][col]
	var side := -1.0 if flip_h else 1.0
	# From the side and behind, streaks go under the body so arms stay clear.
	streaks.show_behind_parent = row >= 2
	streaks.follow(Vector2(h[0] * side, h[1]), Vector2(h[2] * side, h[3]), _commit_left > 0.0)


func _puff(amount: int) -> void:
	if dust.emitting:
		return
	dust.amount = amount
	dust.restart()


## Leaves a fading teal copy of the sprite behind (dash afterimage).
func _spawn_ghost() -> void:
	var parent := get_parent().get_parent()
	if parent == null:
		return
	var g := Sprite2D.new()
	g.texture = texture
	g.hframes = hframes
	g.vframes = vframes
	g.frame = frame
	g.flip_h = flip_h
	g.offset = offset
	g.modulate = Color(0.55, 1.0, 0.85, 0.6)
	g.z_index = -1
	g.material = Look.plain()
	g.position = parent.to_local(global_position) if parent is Node2D else global_position
	parent.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)
