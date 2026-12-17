extends Node
## Sets up the game's controls when the game starts, and keeps track of
## which device the player is aiming with.
##
## Keyboard + mouse: WASD or arrow keys to move, Space or Shift to dash,
##   the mouse aims, left click (or J) attacks.
## Gamepad: left stick to move, A / bottom button to dash, right stick aims,
##   right trigger (or X / left face button, or RB) attacks.
## Touch: see touch_controls.gd. It presses the same actions and hands its
##   aim direction to this script.

enum AimMode { KEYS, MOUSE, STICK, TOUCH }

const MOVE_ACTIONS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
}
const STICK := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_up": [JOY_AXIS_LEFT_Y, -1.0],
	"move_down": [JOY_AXIS_LEFT_Y, 1.0],
	"aim_left": [JOY_AXIS_RIGHT_X, -1.0],
	"aim_right": [JOY_AXIS_RIGHT_X, 1.0],
	"aim_up": [JOY_AXIS_RIGHT_Y, -1.0],
	"aim_down": [JOY_AXIS_RIGHT_Y, 1.0],
}

## What the player is aiming with right now. Switches to whatever was
## touched last, so you can swap between mouse, pad and touch at any time.
var aim_mode := AimMode.KEYS
## Aim direction from the touch overlay while a finger drags the attack button.
var touch_aim := Vector2.ZERO
var _touch_attack_queued := false


func _ready() -> void:
	for action in MOVE_ACTIONS:
		_ensure_action(action)
		for key in MOVE_ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for action in STICK:
		_ensure_action(action)
		var joy := InputEventJoypadMotion.new()
		joy.axis = STICK[action][0]
		joy.axis_value = STICK[action][1]
		InputMap.action_add_event(action, joy)

	_ensure_action("dash")
	for key in [KEY_SPACE, KEY_SHIFT]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event("dash", ev)
	var btn := InputEventJoypadButton.new()
	btn.button_index = JOY_BUTTON_A
	InputMap.action_add_event("dash", btn)

	_ensure_action("attack", 0.4)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", click)
	var key_j := InputEventKey.new()
	key_j.physical_keycode = KEY_J
	InputMap.action_add_event("attack", key_j)
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.0
	InputMap.action_add_event("attack", trigger)
	for b in [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER]:
		var pad_btn := InputEventJoypadButton.new()
		pad_btn.button_index = b
		InputMap.action_add_event("attack", pad_btn)


func _ensure_action(action: String, deadzone := 0.2) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)


func _input(event: InputEvent) -> void:
	update_aim_mode(event)


## Works out the aiming device from an input event.
func update_aim_mode(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		aim_mode = AimMode.TOUCH
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		if aim_mode != AimMode.TOUCH or event is InputEventMouseButton:
			aim_mode = AimMode.MOUSE
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value) > 0.4:
			aim_mode = AimMode.STICK
	elif event is InputEventJoypadButton:
		aim_mode = AimMode.STICK


## The right stick, as a vector (zero when it's resting).
func stick_aim() -> Vector2:
	var v := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.3)
	return v


## Called by the touch overlay when a finger lets go of the attack button.
func queue_touch_attack(direction: Vector2) -> void:
	touch_aim = direction
	_touch_attack_queued = true


## True once after the touch overlay asked for an attack.
func take_touch_attack() -> bool:
	var queued := _touch_attack_queued
	_touch_attack_queued = false
	return queued
