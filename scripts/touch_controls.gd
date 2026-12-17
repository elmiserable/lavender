extends Control
## On-screen controls for phones and tablets:
##   left half  - a joystick wherever your thumb lands (move)
##   big button - ATTACK, bottom right. Tap to attack the way you face
##                (light aim assist picks a nearby target), or drag your
##                thumb out of it to aim and let go to attack that way.
##   small button - DASH, left of the attack button.
## They press the same actions as the keyboard/gamepad, so the player code
## doesn't care where input comes from. Hidden on computers without a
## touchscreen.

const STICK_RADIUS := 48.0
const KNOB_RADIUS := 20.0
const ATTACK_RADIUS := 36.0
const DASH_RADIUS := 24.0
## Drags shorter than this count as a tap.
const AIM_DEADZONE := 10.0
const AIM_RADIUS := 56.0

var _stick_finger := -1
var _stick_center := Vector2.ZERO
var _stick_offset := Vector2.ZERO
var _dash_finger := -1
var _attack_finger := -1
var _attack_offset := Vector2.ZERO


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = should_show()


static func should_show() -> bool:
	return DisplayServer.is_touchscreen_available() \
		or OS.has_feature("mobile") \
		or OS.has_feature("web_android") or OS.has_feature("web_ios")


func attack_center() -> Vector2:
	return Vector2(size.x - 64.0, size.y - 64.0)


func dash_center() -> Vector2:
	return Vector2(size.x - 138.0, size.y - 40.0)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()  # the attack button shows the element in reach


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_down(event.index, event.position)
		else:
			touch_up(event.index)
	elif event is InputEventScreenDrag:
		touch_drag(event.index, event.position)


func touch_down(index: int, pos: Vector2) -> void:
	if pos.distance_to(attack_center()) < ATTACK_RADIUS * 1.4 and _attack_finger == -1:
		_attack_finger = index
		_attack_offset = Vector2.ZERO
		GameInput.touch_aim = Vector2.ZERO
	elif pos.distance_to(dash_center()) < DASH_RADIUS * 1.5:
		_dash_finger = index
		Input.action_press("dash")
	elif pos.x < size.x * 0.5 and _stick_finger == -1:
		_stick_finger = index
		_stick_center = pos
		_stick_offset = Vector2.ZERO
	queue_redraw()


func touch_drag(index: int, pos: Vector2) -> void:
	if index == _stick_finger:
		_stick_offset = (pos - _stick_center).limit_length(STICK_RADIUS)
		_apply_stick()
	elif index == _attack_finger:
		_attack_offset = (pos - attack_center()).limit_length(AIM_RADIUS)
		GameInput.touch_aim = _attack_offset.normalized() \
			if _attack_offset.length() > AIM_DEADZONE else Vector2.ZERO
	queue_redraw()


func touch_up(index: int) -> void:
	if index == _stick_finger:
		_stick_finger = -1
		_stick_offset = Vector2.ZERO
		_apply_stick()
	elif index == _dash_finger:
		_dash_finger = -1
		Input.action_release("dash")
	elif index == _attack_finger:
		_attack_finger = -1
		var dir := _attack_offset.normalized() if _attack_offset.length() > AIM_DEADZONE \
			else Vector2.ZERO
		GameInput.queue_touch_attack(dir)
		GameInput.touch_aim = Vector2.ZERO
		_attack_offset = Vector2.ZERO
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


func _element_in_reach() -> String:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_node("Combat"):
		return player.get_node("Combat").current_element()
	return Elements.TOOL


func _draw() -> void:
	var white := Color(1, 1, 1, 0.35)
	var font := ThemeDB.fallback_font
	if _stick_finger != -1:
		draw_circle(_stick_center, STICK_RADIUS, Color(0, 0, 0, 0.25))
		draw_arc(_stick_center, STICK_RADIUS, 0, TAU, 32, white, 2.0)
		draw_circle(_stick_center + _stick_offset, KNOB_RADIUS, white)
	else:
		var hint := Vector2(90, size.y - 80)
		draw_arc(hint, STICK_RADIUS, 0, TAU, 32, Color(1, 1, 1, 0.2), 2.0)

	# Attack button, tinted with the element you'd use.
	var element := _element_in_reach()
	var ec: Color = Elements.stats(element)["color"]
	var ac := attack_center()
	var held := _attack_finger != -1
	draw_circle(ac, ATTACK_RADIUS, Color(ec, 0.55 if held else 0.35))
	draw_arc(ac, ATTACK_RADIUS, 0, TAU, 32, Color(ec, 0.8), 2.0)
	if held and _attack_offset.length() > AIM_DEADZONE:
		draw_arc(ac, AIM_RADIUS, 0, TAU, 32, Color(1, 1, 1, 0.2), 1.5)
		draw_line(ac, ac + _attack_offset, Color(1, 1, 1, 0.6), 2.0)
		draw_circle(ac + _attack_offset, 10.0, Color(1, 1, 1, 0.5))
	var label: String = Elements.NAMES[element].to_upper()
	draw_string(font, ac + Vector2(-30, 5), label, HORIZONTAL_ALIGNMENT_CENTER, 60, 13, Color.WHITE)

	var pressed := _dash_finger != -1
	draw_circle(dash_center(), DASH_RADIUS, Color(1, 0.8, 0.3, 0.6 if pressed else 0.35))
	draw_string(font, dash_center() + Vector2(-20, 4), "DASH",
		HORIZONTAL_ALIGNMENT_CENTER, 40, 11, Color.WHITE)
