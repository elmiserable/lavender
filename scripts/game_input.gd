extends Node
## Sets up the game's controls when the game starts.
## Keyboard: WASD or arrow keys to move, Space or Shift to dash.
## Gamepad: left stick to move, A / bottom button to dash.
## The on-screen touch controls press these same actions.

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
}


func _ready() -> void:
	for action in MOVE_ACTIONS:
		_ensure_action(action)
		for key in MOVE_ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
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


func _ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
