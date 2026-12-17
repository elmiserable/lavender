extends Node
## Sets up the game's controls when the game starts, and keeps track of
## which device the player is aiming with.
##
## Keyboard + mouse: WASD or arrow keys to move, Space or Shift to dash,
##   the mouse aims, left click (or J) uses the stance's element, right
##   click (or K) is the tool hit. 1-4 pick a stance (earth, water, fire,
##   air); Q / E or the mouse wheel step through them.
## Gamepad: left stick to move, A / bottom button to dash, right stick aims,
##   right trigger (or RB) uses the element, X / left face button is the
##   tool hit. D-pad picks a stance (down earth, left water, right fire,
##   up air); Y / top button steps to the next one.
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
var _touch_tool_queued := false
## Stance picked on the touch overlay (-1 = none waiting).
var _touch_stance := -1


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
	_add_button("attack", JOY_BUTTON_RIGHT_SHOULDER)

	_ensure_action("tool_hit")
	_add_key("tool_hit", KEY_K)
	_add_button("tool_hit", JOY_BUTTON_X)
	var rclick := InputEventMouseButton.new()
	rclick.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("tool_hit", rclick)

	_ensure_action("stance_next")
	_add_key("stance_next", KEY_E)
	_add_button("stance_next", JOY_BUTTON_Y)
	var wheel_down := InputEventMouseButton.new()
	wheel_down.button_index = MOUSE_BUTTON_WHEEL_DOWN
	InputMap.action_add_event("stance_next", wheel_down)
	_ensure_action("stance_prev")
	_add_key("stance_prev", KEY_Q)
	var wheel_up := InputEventMouseButton.new()
	wheel_up.button_index = MOUSE_BUTTON_WHEEL_UP
	InputMap.action_add_event("stance_prev", wheel_up)
	for i in STANCE_KEYS.size():
		var action: String = "stance_%d" % i
		_ensure_action(action)
		_add_key(action, STANCE_KEYS[i])
		_add_button(action, STANCE_PAD[i])


## Stance order matches Elements.ORDER: earth, water, fire, air.
const STANCE_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4]
const STANCE_PAD := [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
	JOY_BUTTON_DPAD_UP]


func _add_key(action: String, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _add_button(action: String, button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _ensure_action(action: String, deadzone := 0.2) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)


func _input(event: InputEvent) -> void:
	update_aim_mode(event)


## Works out the aiming device from an input event.
func update_aim_mode(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		aim_mode = AimMode.TOUCH
	elif event is InputEventMouseMotion or (event is InputEventMouseButton
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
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


## Called by the touch overlay's TOOL button.
func queue_touch_tool() -> void:
	_touch_tool_queued = true


func take_touch_tool() -> bool:
	var queued := _touch_tool_queued
	_touch_tool_queued = false
	return queued


## Called by the touch overlay's stance buttons (index into Elements.ORDER).
func queue_touch_stance(index: int) -> void:
	_touch_stance = index


func take_touch_stance() -> int:
	var i := _touch_stance
	_touch_stance = -1
	return i
