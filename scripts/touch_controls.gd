extends Control
## On-screen controls for phones and tablets:
##   left half  - a joystick wherever your thumb lands (move)
##   big button - ATTACK with your stance's element, bottom right. Tap to
##                attack the way you face (light aim assist picks a nearby
##                target), or drag your thumb out of it to aim and let go to
##                attack that way. Dim when the element isn't close by.
##   four small buttons in an arc around it - pick a stance
##                (earth, water, fire, air)
##   TOOL - the weak tool hit, works anywhere
##   DASH - dash
## They press the same actions as the keyboard/gamepad, so the player code
## doesn't care where input comes from. Hidden on computers without a
## touchscreen.

const STICK_RADIUS := 48.0
const KNOB_RADIUS := 20.0
const ATTACK_RADIUS := 36.0
const DASH_RADIUS := 22.0
const TOOL_RADIUS := 20.0
const STANCE_RADIUS := 15.0
const STANCE_ARC := 68.0
const STANCE_ANGLES := [190.0, 220.0, 250.0, 280.0]
## Drags shorter than this count as a tap.
const AIM_DEADZONE := 10.0
const AIM_RADIUS := 56.0

var _stick_finger := -1
var _stick_center := Vector2.ZERO
var _stick_offset := Vector2.ZERO
var _dash_finger := -1
var _attack_finger := -1
var _attack_offset := Vector2.ZERO
var _tool_finger := -1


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
	return Vector2(size.x - 152.0, size.y - 34.0)


func tool_center() -> Vector2:
	return Vector2(size.x - 172.0, size.y - 92.0)


## Centre of stance button i (order of Elements.ORDER).
func stance_center(i: int) -> Vector2:
	return attack_center() + Vector2.from_angle(deg_to_rad(STANCE_ANGLES[i])) * STANCE_ARC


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
	for i in Elements.ORDER.size():
		if pos.distance_to(stance_center(i)) < STANCE_RADIUS * 1.25:
			GameInput.queue_touch_stance(i)
			queue_redraw()
			return
	if pos.distance_to(attack_center()) < ATTACK_RADIUS * 1.2 and _attack_finger == -1:
		_attack_finger = index
		_attack_offset = Vector2.ZERO
		GameInput.touch_aim = Vector2.ZERO
	elif pos.distance_to(tool_center()) < TOOL_RADIUS * 1.4:
		_tool_finger = index
		GameInput.queue_touch_tool()
	elif pos.distance_to(dash_center()) < DASH_RADIUS * 1.4:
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
	elif index == _tool_finger:
		_tool_finger = -1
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


func _combat() -> Node:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_node("Combat"):
		return player.get_node("Combat")
	return null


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

	var combat := _combat()
	var stance: String = combat.stance if combat else Elements.EARTH
	var ready: bool = combat.has_source() if combat else false

	# Attack button in the stance's colour; dim when its element isn't near.
	var ec: Color = Elements.stats(stance)["color"]
	var ac := attack_center()
	var held := _attack_finger != -1
	var fill := (0.55 if held else 0.4) if ready else 0.12
	draw_circle(ac, ATTACK_RADIUS, Color(ec, fill))
	draw_arc(ac, ATTACK_RADIUS, 0, TAU, 32, Color(ec, 0.85 if ready else 0.35), 2.0)
	if held and _attack_offset.length() > AIM_DEADZONE:
		draw_arc(ac, AIM_RADIUS, 0, TAU, 32, Color(1, 1, 1, 0.2), 1.5)
		draw_line(ac, ac + _attack_offset, Color(1, 1, 1, 0.6), 2.0)
		draw_circle(ac + _attack_offset, 10.0, Color(1, 1, 1, 0.5))
	var label: String = Elements.NAMES[stance].to_upper()
	draw_string(font, ac + Vector2(-30, 4 if ready else 0), label, HORIZONTAL_ALIGNMENT_CENTER, 60, 13,
		Color(1, 1, 1, 1.0 if ready else 0.5))
	if not ready:
		draw_string(font, ac + Vector2(-30, 13), "not near", HORIZONTAL_ALIGNMENT_CENTER, 60, 8,
			Color(1, 1, 1, 0.5))

	# Stance buttons.
	for i in Elements.ORDER.size():
		var e: String = Elements.ORDER[i]
		var c: Color = Elements.stats(e)["color"]
		var sc := stance_center(i)
		var near: bool = combat.in_reach.get(e, false) if combat else false
		draw_circle(sc, STANCE_RADIUS, Color(c, 0.6 if e == stance else 0.25))
		if e == stance:
			draw_arc(sc, STANCE_RADIUS + 2.0, 0, TAU, 24, Color.WHITE, 2.0)
		if near:
			draw_circle(sc + Vector2(STANCE_RADIUS - 3, -STANCE_RADIUS + 3), 3.0, Color(1, 1, 0.7))
		draw_string(font, sc + Vector2(-20, 3), Elements.NAMES[e].to_upper(),
			HORIZONTAL_ALIGNMENT_CENTER, 40, 8, Color.WHITE)

	draw_circle(tool_center(), TOOL_RADIUS, Color(0.95, 0.92, 0.85, 0.45 if _tool_finger != -1 else 0.25))
	draw_string(font, tool_center() + Vector2(-20, 4), "TOOL", HORIZONTAL_ALIGNMENT_CENTER, 40, 10, Color.WHITE)

	var pressed := _dash_finger != -1
	draw_circle(dash_center(), DASH_RADIUS, Color(1, 0.8, 0.3, 0.6 if pressed else 0.35))
	draw_string(font, dash_center() + Vector2(-20, 4), "DASH",
		HORIZONTAL_ALIGNMENT_CENTER, 40, 10, Color.WHITE)
