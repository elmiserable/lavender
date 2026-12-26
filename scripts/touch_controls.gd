extends Control
## On-screen controls for phones and tablets:
##   left half - a joystick wherever your thumb lands (move)
##   bottom right, the stance's three attacks:
##     big LIGHT button - tap to attack the way you face (light aim assist
##                picks a nearby target), or drag your thumb out of it to
##                aim and let go to attack that way
##     HEAVY - same, tap or drag to aim
##     AOE - tap (it hits all around you)
##     The buttons dim when the stance's element isn't close by.
##   a column of four small buttons on the right edge - pick a stance
##                (earth at the bottom, then water, fire, air)
##   DASH - dash
##   USE - only there while something in front of you can be used (the map
##         table, a building spot)
##   BUILD - only in the base: opens building mode (see BuildMode, which has
##         its own buttons)
##   FPS - small, in the top right corner: shows how fast the game runs
## They press the same actions as the keyboard/gamepad, so the player code
## doesn't care where input comes from. Hidden on computers without a
## touchscreen.

const STICK_RADIUS := 48.0
const KNOB_RADIUS := 20.0
const ATTACK_RADIUS := 34.0
const SMALL_ATTACK_RADIUS := 22.0
const DASH_RADIUS := 22.0
const STANCE_RADIUS := 15.0
const USE_RADIUS := 24.0
const BUILD_RADIUS := 22.0
const SPEED_RADIUS := 12.0
## Drags shorter than this count as a tap.
const AIM_DEADZONE := 10.0
const AIM_RADIUS := 56.0
const SLOT_LABELS := {"light": "LIGHT", "aoe": "AOE", "heavy": "HEAVY"}

var _stick_finger := -1
var _stick_center := Vector2.ZERO
var _stick_offset := Vector2.ZERO
var _dash_finger := -1
var _speed_finger := -1
var _use_finger := -1
var _build_finger := -1
## The finger on an attack button, which button, and how far it dragged.
var _attack_finger := -1
var _attack_slot := ""
var _attack_offset := Vector2.ZERO


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = should_show()


static func should_show() -> bool:
	return DisplayServer.is_touchscreen_available() \
		or OS.has_feature("mobile") \
		or OS.has_feature("web_android") or OS.has_feature("web_ios")


## Centre of an attack button: "light", "aoe" or "heavy".
func slot_center(slot: String) -> Vector2:
	match slot:
		"heavy":
			return Vector2(size.x - 136.0, size.y - 50.0)
		"aoe":
			return Vector2(size.x - 60.0, size.y - 140.0)
	return Vector2(size.x - 64.0, size.y - 64.0)


func slot_radius(slot: String) -> float:
	return ATTACK_RADIUS if slot == "light" else SMALL_ATTACK_RADIUS


## Kept for older callers: the big (light) attack button.
func attack_center() -> Vector2:
	return slot_center("light")


func dash_center() -> Vector2:
	return Vector2(size.x - 190.0, size.y - 36.0)


func use_center() -> Vector2:
	return Vector2(size.x - 134.0, size.y - 112.0)


## True while there is something to use, so the USE button shows.
func can_use() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	return player != null and is_instance_valid(player.get("in_reach")) \
		and player.in_reach.can_use()


func build_center() -> Vector2:
	return Vector2(36.0, 84.0)


func can_build() -> bool:
	return get_tree().get_first_node_in_group("base_builder") != null


## Lets go of everything, for when a menu covers the buttons: the fingers
## would lift without this overlay hearing about it.
func release_all() -> void:
	for finger in [_stick_finger, _speed_finger, _dash_finger, _use_finger, _build_finger]:
		if finger != -1:
			touch_up(finger)
	_attack_finger = -1
	_attack_offset = Vector2.ZERO
	GameInput.touch_aim = Vector2.ZERO


## Centre of the button for the speed readout.
func speed_center() -> Vector2:
	return Vector2(size.x - 20.0, 20.0)


## Centre of stance button i (order of Elements.ORDER), bottom to top.
func stance_center(i: int) -> Vector2:
	return Vector2(size.x - 22.0, size.y - 182.0 - i * 34.0)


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
	if pos.distance_to(speed_center()) < SPEED_RADIUS * 1.5:
		_speed_finger = index
		Input.action_press("speed_readout")
		return
	if can_build() and pos.distance_to(build_center()) < BUILD_RADIUS * 1.25:
		_build_finger = index
		Input.action_press("build")
		queue_redraw()
		return
	if can_use() and pos.distance_to(use_center()) < USE_RADIUS * 1.25:
		_use_finger = index
		Input.action_press("interact")
		queue_redraw()
		return
	for i in Elements.ORDER.size():
		if pos.distance_to(stance_center(i)) < STANCE_RADIUS * 1.25:
			GameInput.queue_touch_stance(i)
			queue_redraw()
			return
	if _attack_finger == -1:
		for slot in ["light", "heavy", "aoe"]:
			if pos.distance_to(slot_center(slot)) < slot_radius(slot) * 1.25:
				_attack_finger = index
				_attack_slot = slot
				_attack_offset = Vector2.ZERO
				GameInput.touch_aim = Vector2.ZERO
				queue_redraw()
				return
	if pos.distance_to(dash_center()) < DASH_RADIUS * 1.4:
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
		if _attack_slot == "aoe":
			return  # hits all around you, nothing to aim
		_attack_offset = (pos - slot_center(_attack_slot)).limit_length(AIM_RADIUS)
		GameInput.touch_aim = _attack_offset.normalized() \
			if _attack_offset.length() > AIM_DEADZONE else Vector2.ZERO
	queue_redraw()


func touch_up(index: int) -> void:
	if index == _stick_finger:
		_stick_finger = -1
		_stick_offset = Vector2.ZERO
		_apply_stick()
	elif index == _speed_finger:
		_speed_finger = -1
		Input.action_release("speed_readout")
	elif index == _use_finger:
		_use_finger = -1
		Input.action_release("interact")
	elif index == _build_finger:
		_build_finger = -1
		Input.action_release("build")
	elif index == _dash_finger:
		_dash_finger = -1
		Input.action_release("dash")
	elif index == _attack_finger:
		_attack_finger = -1
		var dir := _attack_offset.normalized() if _attack_offset.length() > AIM_DEADZONE \
			else Vector2.ZERO
		GameInput.queue_touch_attack(dir, _attack_slot)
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

	# Attack buttons in the stance's colour; dim when they wouldn't work.
	var ec: Color = Elements.stats(stance)["color"]
	for slot in ["light", "heavy", "aoe"]:
		var has_move: bool = combat != null and combat.move_for(slot) != ""
		var on: bool = ready and has_move
		var ac := slot_center(slot)
		var rad := slot_radius(slot)
		var held: bool = _attack_finger != -1 and _attack_slot == slot
		draw_circle(ac, rad, Color(ec, (0.55 if held else 0.4) if on else 0.12))
		draw_arc(ac, rad, 0, TAU, 32, Color(ec, 0.85 if on else 0.3), 2.0)
		if held and _attack_offset.length() > AIM_DEADZONE:
			draw_arc(ac, AIM_RADIUS, 0, TAU, 32, Color(1, 1, 1, 0.2), 1.5)
			draw_line(ac, ac + _attack_offset, Color(1, 1, 1, 0.6), 2.0)
			draw_circle(ac + _attack_offset, 10.0, Color(1, 1, 1, 0.5))
		var fs := 12 if slot == "light" else 9
		draw_string(font, ac + Vector2(-30, 4), SLOT_LABELS[slot], HORIZONTAL_ALIGNMENT_CENTER, 60, fs,
			Color(1, 1, 1, 1.0 if on else 0.45))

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

	if can_use():
		var uc := use_center()
		draw_circle(uc, USE_RADIUS, Color(1.0, 0.89, 0.63, 0.85 if _use_finger != -1 else 0.6))
		draw_arc(uc, USE_RADIUS, 0, TAU, 32, Color.WHITE, 2.0)
		draw_string(font, uc + Vector2(-24, 5), "USE", HORIZONTAL_ALIGNMENT_CENTER, 48, 13, Color(0.13, 0.09, 0.18))

	if can_build():
		var bc := build_center()
		draw_circle(bc, BUILD_RADIUS, Color(0.4, 0.66, 0.32, 0.85 if _build_finger != -1 else 0.55))
		draw_arc(bc, BUILD_RADIUS, 0, TAU, 32, Color(1, 1, 1, 0.6), 1.5)
		draw_string(font, bc + Vector2(-22, 4), "BUILD", HORIZONTAL_ALIGNMENT_CENTER, 44, 10, Color.WHITE)

	draw_circle(speed_center(), SPEED_RADIUS, Color(0, 0, 0, 0.25))
	draw_string(font, speed_center() + Vector2(-15, 3), "FPS",
		HORIZONTAL_ALIGNMENT_CENTER, 30, 8, Color(1, 1, 1, 0.6))

	var pressed := _dash_finger != -1
	draw_circle(dash_center(), DASH_RADIUS, Color(1, 0.8, 0.3, 0.6 if pressed else 0.35))
	draw_string(font, dash_center() + Vector2(-20, 4), "DASH",
		HORIZONTAL_ALIGNMENT_CENTER, 40, 10, Color.WHITE)
