extends Node
## Sets up the game's controls when the game starts, and keeps track of
## which device the player is aiming with.
##
## Keyboard + mouse: WASD or arrow keys to move, Space or Shift to dash,
##   the mouse aims. Attacks: light = left click or J, heavy = right click
##   or K, AoE = F or L (or middle click). Tool hit = R.
##   1-4 pick a stance (earth, water, fire, air); Q / E or the mouse wheel
##   step through them.
## Gamepad: left stick to move, A / bottom button to dash, right stick aims.
##   Attacks: light = X / left face button (or RT), heavy = Y / top button,
##   AoE = B / right face button. Tool hit = LT.
##   D-pad picks a stance (down earth, left water, right fire, up air);
##   LB / RB step through them.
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
## Which attack the touch overlay asked for ("" = none waiting).
var _touch_attack := ""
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

	# Light attack.
	_ensure_action("attack", 0.4)
	_add_mouse("attack", MOUSE_BUTTON_LEFT)
	_add_key("attack", KEY_J)
	_add_button("attack", JOY_BUTTON_X)
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.0
	InputMap.action_add_event("attack", trigger)
	# Heavy attack.
	_ensure_action("attack_heavy")
	_add_mouse("attack_heavy", MOUSE_BUTTON_RIGHT)
	_add_key("attack_heavy", KEY_K)
	_add_button("attack_heavy", JOY_BUTTON_Y)
	# AoE attack.
	_ensure_action("attack_aoe")
	_add_mouse("attack_aoe", MOUSE_BUTTON_MIDDLE)
	_add_key("attack_aoe", KEY_F)
	_add_key("attack_aoe", KEY_L)
	_add_button("attack_aoe", JOY_BUTTON_B)
	# Tool hit.
	_ensure_action("tool_hit", 0.4)
	_add_key("tool_hit", KEY_R)
	var ltrigger := InputEventJoypadMotion.new()
	ltrigger.axis = JOY_AXIS_TRIGGER_LEFT
	ltrigger.axis_value = 1.0
	InputMap.action_add_event("tool_hit", ltrigger)

	_ensure_action("stance_next")
	_add_key("stance_next", KEY_E)
	_add_button("stance_next", JOY_BUTTON_RIGHT_SHOULDER)
	_add_mouse("stance_next", MOUSE_BUTTON_WHEEL_DOWN)
	_ensure_action("stance_prev")
	_add_key("stance_prev", KEY_Q)
	_add_button("stance_prev", JOY_BUTTON_LEFT_SHOULDER)
	_add_mouse("stance_prev", MOUSE_BUTTON_WHEEL_UP)
	for i in STANCE_KEYS.size():
		var action: String = "stance_%d" % i
		_ensure_action(action)
		_add_key(action, STANCE_KEYS[i])
		_add_button(action, STANCE_PAD[i])


func _add_mouse(action: String, button: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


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
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]):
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


## Called by the touch overlay when a finger lets go of an attack button.
## slot: "light", "aoe" or "heavy".
func queue_touch_attack(direction: Vector2, slot := "light") -> void:
	touch_aim = direction
	_touch_attack = slot


## The attack the touch overlay asked for, once ("" if none).
func take_touch_attack() -> String:
	var slot := _touch_attack
	_touch_attack = ""
	return slot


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
