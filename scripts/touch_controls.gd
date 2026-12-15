extends Control
## On-screen controls for phones and tablets: a joystick on the left half
## of the screen, a DASH button on the right. They press the same actions
## as the keyboard, so the player code doesn't care where input comes from.
## Hidden on computers without a touchscreen.

const STICK_RADIUS := 48.0
const KNOB_RADIUS := 20.0
const DASH_RADIUS := 34.0

var _stick_finger := -1
var _stick_center := Vector2.ZERO
var _stick_offset := Vector2.ZERO
var _dash_finger := -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = should_show()


static func should_show() -> bool:
	return DisplayServer.is_touchscreen_available() \
		or OS.has_feature("mobile") \
		or OS.has_feature("web_android") or OS.has_feature("web_ios")


func dash_center() -> Vector2:
	return Vector2(size.x - 70.0, size.y - 70.0)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.distance_to(dash_center()) < DASH_RADIUS * 1.5:
				_dash_finger = event.index
				Input.action_press("dash")
			elif event.position.x < size.x * 0.5 and _stick_finger == -1:
				_stick_finger = event.index
				_stick_center = event.position
				_stick_offset = Vector2.ZERO
		else:
			if event.index == _stick_finger:
				_stick_finger = -1
				_stick_offset = Vector2.ZERO
				_apply_stick()
			elif event.index == _dash_finger:
				_dash_finger = -1
				Input.action_release("dash")
		queue_redraw()
	elif event is InputEventScreenDrag and event.index == _stick_finger:
		_stick_offset = (event.position - _stick_center).limit_length(STICK_RADIUS)
		_apply_stick()
		queue_redraw()


func _apply_stick() -> void:
	var v := _stick_offset / STICK_RADIUS
	_set_axis("move_left", "move_right", v.x)
	_set_axis("move_up", "move_down", v.y)


func _set_axis(neg: String, pos: String, value: float) -> void:
	Input.action_release(neg)
	Input.action_release(pos)
	if value < -0.2:
		Input.action_press(neg, -value)
	elif value > 0.2:
		Input.action_press(pos, value)


func _draw() -> void:
	var white := Color(1, 1, 1, 0.35)
	if _stick_finger != -1:
		draw_circle(_stick_center, STICK_RADIUS, Color(0, 0, 0, 0.25))
		draw_arc(_stick_center, STICK_RADIUS, 0, TAU, 32, white, 2.0)
		draw_circle(_stick_center + _stick_offset, KNOB_RADIUS, white)
	else:
		var hint := Vector2(90, size.y - 80)
		draw_arc(hint, STICK_RADIUS, 0, TAU, 32, Color(1, 1, 1, 0.2), 2.0)
	var pressed := _dash_finger != -1
	draw_circle(dash_center(), DASH_RADIUS, Color(1, 0.8, 0.3, 0.6 if pressed else 0.35))
	draw_string(ThemeDB.fallback_font, dash_center() + Vector2(-20, 5), "DASH",
		HORIZONTAL_ALIGNMENT_CENTER, 40, 14, Color.WHITE)
