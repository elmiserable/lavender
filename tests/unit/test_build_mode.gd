extends GutTest
## Plays building mode with real key presses, mouse clicks, controller
## buttons and touches.

const MAKER_AT := Vector2(320, 200)

var main: Node2D
var player: Player
var mode: BuildMode
var base: BaseBuilder


func before_each():
	Progress.save_file = ""
	Progress.start_over()
	Progress.region = Regions.BASE
	Progress.people.assign(["forest"])
	for r in Progress.RESOURCES:
		Progress.bag[r] = 100
	GameInput.aim_mode = GameInput.AimMode.KEYS
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	player = main.player
	mode = main.build_mode
	base = main.get_node("BaseBuilder")
	await wait_physics_frames(2)


func after_each():
	for key in [KEY_B, KEY_ENTER, KEY_DELETE, KEY_ESCAPE, KEY_E, KEY_Q, KEY_D, KEY_A]:
		_key(key, false)
	for b in [JOY_BUTTON_START, JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER]:
		_button(b, false)
	_stick(Vector2.ZERO)
	Input.flush_buffered_events()
	get_tree().paused = false
	main.free()
	Progress.start_over()
	GameInput.aim_mode = GameInput.AimMode.MOUSE


func _key(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	Input.parse_input_event(e)


func _button(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


func _stick(to: Vector2) -> void:
	for axis in 2:
		var e := InputEventJoypadMotion.new()
		e.axis = axis as JoyAxis
		e.axis_value = to[axis]
		Input.parse_input_event(e)


func _tap_key(key: Key) -> void:
	_key(key, true)
	await wait_process_frames(3)
	_key(key, false)
	await wait_process_frames(3)


func _tap_button(button: JoyButton) -> void:
	_button(button, true)
	await wait_process_frames(3)
	_button(button, false)
	await wait_process_frames(3)


func _mouse_to(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)
	GameInput.aim_mode = GameInput.AimMode.MOUSE
	await wait_process_frames(3)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	await _mouse_to(at)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = at
		e.global_position = at
		e.pressed = down
		get_viewport().push_input(e, true)
		await wait_process_frames(3)


func _touch(finger: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = at
	e.pressed = down
	get_viewport().push_input(e, true)
	GameInput.aim_mode = GameInput.AimMode.TOUCH
	await wait_process_frames(3)


func _tap(at: Vector2) -> void:
	await _touch(1, at, true)
	await _touch(1, at, false)


func _drag(from: Vector2, to: Vector2) -> void:
	await _touch(1, from, true)
	for at in [from.lerp(to, 0.5), to]:
		var e := InputEventScreenDrag.new()
		e.index = 1
		e.position = at
		get_viewport().push_input(e, true)
		await wait_process_frames(3)
	await _touch(1, to, false)


func _screen(world_at: Vector2) -> Vector2:
	return mode.get_viewport().canvas_transform * world_at


## Until the camera has zoomed out. (wait_seconds stands still in a pause.)
func _settle() -> void:
	for i in 600:
		if is_equal_approx(main.camera.zoom.x, main.camera.zoom_for_tiles(CameraRig.BUILD_TILES)):
			break
		await wait_process_frames(1)
	await wait_process_frames(10)


## Walks the pointer with keys or the stick until it is at `to`.
func _steer(to: Vector2, push: Callable) -> void:
	for i in 400:
		var way := to - mode.cursor
		if way.length() < 3.0:
			break
		push.call(way.normalized())
		await wait_process_frames(1)
	push.call(Vector2.ZERO)
	await wait_process_frames(2)


func _push_keys(way: Vector2) -> void:
	_key(KEY_A, way.x < -0.3)
	_key(KEY_D, way.x > 0.3)
	_key(KEY_W, way.y < -0.3)
	_key(KEY_S, way.y > 0.3)


func _last() -> Placed:
	return Progress.placed[-1]


func _count(kind: String) -> int:
	return Progress.count(kind)


# The whole round, on every device: place the maker, choose a bench, place it,
# pick it up, move it, remove it, leave.

func _check_opened() -> void:
	assert_true(mode.visible)
	assert_true(get_tree().paused)
	assert_eq(mode.kind, Placeables.MAKER, "starts with what comes next")
	assert_eq(main.camera.view_tiles, CameraRig.BUILD_TILES)


func _check_closed() -> void:
	assert_false(mode.visible)
	assert_false(get_tree().paused)
	assert_eq(main.camera.view_tiles, CameraRig.PLAY_TILES)
	assert_eq(main.camera.target, player)
	assert_false(player.is_dashing())
	assert_eq(player.get_node("Combat").cooldown_left, 0.0, "no attack slipped out")
	assert_true(base.rules().can_walk_to(player.global_position))


func test_the_whole_round_with_a_keyboard():
	await _tap_key(KEY_B)
	_check_opened()
	await _steer(MAKER_AT, _push_keys)
	await _tap_key(KEY_ENTER)
	assert_eq(_last().kind, Placeables.MAKER)
	assert_eq(_last().at, MAKER_AT)
	for i in 9:
		if mode.kind == "bench":
			break
		await _tap_key(KEY_E)
	await _tap_key(KEY_Q)
	assert_eq(mode.kind, "fence")
	await _tap_key(KEY_E)
	await _steer(Vector2(408, 200), _push_keys)
	await _tap_key(KEY_ENTER)
	assert_eq(_last().kind, "bench")
	var bench := _last()
	await _tap_key(KEY_ENTER)
	assert_eq(mode.carrying, bench, "picked up")
	await _steer(Vector2(424, 232), _push_keys)
	await _tap_key(KEY_ENTER)
	assert_null(mode.carrying)
	assert_eq(bench.at, Vector2(424, 232))
	assert_eq(_count("bench"), 1)
	await _tap_key(KEY_DELETE)
	assert_eq(_count("bench"), 0)
	assert_eq(Progress.bag["wood"], 91, "all of its wood is back")
	await _tap_key(KEY_ESCAPE)
	_check_closed()


func test_the_whole_round_with_a_controller():
	await _tap_button(JOY_BUTTON_START)
	_check_opened()
	await _steer(MAKER_AT, _stick)
	await _tap_button(JOY_BUTTON_A)
	assert_eq(_last().at, MAKER_AT)
	for i in 9:
		if mode.kind == "bench":
			break
		await _tap_button(JOY_BUTTON_RIGHT_SHOULDER)
	await _steer(Vector2(408, 200), _stick)
	await _tap_button(JOY_BUTTON_A)
	var bench := _last()
	assert_eq(bench.kind, "bench")
	await _tap_button(JOY_BUTTON_A)
	assert_eq(mode.carrying, bench)
	await _steer(Vector2(424, 232), _stick)
	await _tap_button(JOY_BUTTON_A)
	assert_eq(bench.at, Vector2(424, 232))
	await _tap_button(JOY_BUTTON_X)
	assert_eq(_count("bench"), 0)
	await _tap_button(JOY_BUTTON_START)
	_check_closed()


func test_the_whole_round_with_a_mouse():
	await _tap_key(KEY_B)
	_check_opened()
	await _settle()
	await _click(_screen(MAKER_AT))
	assert_eq(_last().at, MAKER_AT)
	await _click(mode.slot_rect(mode._shown_entries().find("bench")).get_center())
	assert_eq(mode.kind, "bench")
	assert_eq(_count("bench"), 0, "a click on the bar places nothing")
	await _click(_screen(Vector2(408, 200)))
	var bench := _last()
	assert_eq(bench.kind, "bench")
	await _click(_screen(Vector2(410, 195)))
	assert_eq(mode.carrying, bench)
	assert_eq(mode.spot(), bench.at, "it doesn't jump when you take it")
	await _click(_screen(Vector2(426, 227)))
	assert_eq(bench.at, Vector2(424, 232))
	await _click(_screen(Vector2(424, 228)), MOUSE_BUTTON_RIGHT)
	assert_eq(_count("bench"), 0)
	await _click(mode.done_rect().get_center())
	_check_closed()


func test_the_whole_round_with_touches():
	var tc: Control = main.get_node("UI/TouchControls")
	tc.visible = true
	tc.touch_down(4, tc.build_center())
	await wait_process_frames(4)
	_check_opened()
	assert_false(tc.visible, "its own buttons take over")
	assert_false(Input.is_action_pressed("build"), "nothing stays pressed")
	await _settle()
	var lift := Vector2(0, BuildMode.FLOAT)
	await _drag(Vector2(150, 200), _screen(MAKER_AT) + lift)
	assert_eq(_count(Placeables.MAKER), 0, "letting go places nothing")
	assert_eq(mode.spot(), MAKER_AT, "it floats above the finger")
	await _tap(mode.place_center())
	assert_eq(_last().at, MAKER_AT)
	await _tap(mode.slot_rect(mode._shown_entries().find("bench")).get_center())
	await _drag(Vector2(150, 200), _screen(Vector2(408, 200)) + lift)
	await _tap(mode.place_center())
	var bench := _last()
	assert_eq(bench.kind, "bench")
	await _tap(_screen(Vector2(410, 195)))
	assert_eq(mode.carrying, bench, "a tap takes it")
	await _drag(Vector2(150, 200), _screen(Vector2(424, 232)) + lift)
	await _tap(mode.place_center())
	assert_eq(bench.at, Vector2(424, 232))
	await _tap(_screen(Vector2(424, 228)))
	await _tap(mode.remove_center())
	assert_eq(_count("bench"), 0)
	await _tap(mode.done_rect().get_center())
	_check_closed()


func test_cancel_puts_back_what_you_carry():
	await _tap_key(KEY_B)
	var ruin: Placed = Progress.placed[0]
	var at := ruin.at
	mode.cursor = at + Vector2(0, -4)
	await _tap_key(KEY_ENTER)
	assert_eq(mode.carrying, ruin)
	assert_false(base.nodes[ruin][0].visible)
	mode.cursor = MAKER_AT
	await _tap_key(KEY_ESCAPE)
	assert_true(mode.visible, "still building")
	assert_eq(ruin.at, at)
	assert_true(base.nodes[ruin][0].visible)
	mode.cursor = at + Vector2(0, -4)
	await _tap_key(KEY_ENTER)
	await _tap_key(KEY_B)
	assert_false(mode.visible)
	assert_true(base.nodes[ruin][0].visible, "leaving puts it back too")
	assert_eq(Progress.placed[0], ruin)


func test_a_bad_spot_says_why_and_costs_nothing():
	await _tap_key(KEY_B)
	mode.cursor = Vector2(232, 130)
	await wait_process_frames(2)
	assert_eq(mode.message()[1], "Still forest")
	await _tap_key(KEY_ENTER)
	assert_eq(_count(Placeables.MAKER), 0)
	assert_eq(Progress.bag["wood"], 100)
	mode.choose("bench")
	mode.cursor = MAKER_AT
	await wait_process_frames(2)
	assert_eq(mode.message()[1], "First build the decoration maker")


func test_a_building_stays_when_you_try_to_remove_it():
	await _tap_key(KEY_B)
	mode.cursor = MAKER_AT
	await _tap_key(KEY_ENTER)
	await _tap_key(KEY_DELETE)
	assert_eq(_count(Placeables.MAKER), 1)


func test_holding_the_button_paints_a_fence():
	await _tap_key(KEY_B)
	mode.cursor = Vector2(400, 200)
	await _tap_key(KEY_ENTER)
	mode.choose("fence")
	mode.cursor = Vector2(280, 184)
	await wait_process_frames(2)
	_key(KEY_ENTER, true)
	await wait_process_frames(2)
	for x in range(280, 345, 8):
		mode.cursor.x = x
		await wait_process_frames(2)
	_key(KEY_ENTER, false)
	await wait_process_frames(2)
	assert_eq(_count("fence"), 5)
	assert_eq(Progress.bag["wood"], 100 - 9 - 5)
	mode.cursor = Vector2(280, 230)
	await wait_process_frames(3)
	assert_eq(_count("fence"), 5, "not after letting go")


func test_clearing_forest_from_the_bar():
	await _tap_key(KEY_B)
	mode.cursor = MAKER_AT
	await _tap_key(KEY_ENTER)
	mode.choose(BuildMode.LAND)
	mode.cursor = Vector2(400, 200)
	await wait_process_frames(2)
	assert_eq(mode.message(), PackedStringArray(["Clear forest: 12 wood, 12 stone", ""]))
	await _tap_key(KEY_ENTER)
	assert_eq(Progress.land, 1)
	await _tap_key(KEY_ENTER)
	assert_eq(Progress.land, 2)
	assert_does_not_have(mode.entries(), BuildMode.LAND)
	assert_has(mode.entries(), mode.kind)


func test_the_maker_opens_building_mode():
	Progress.place(Placeables.MAKER, MAKER_AT)
	main.free()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	mode = main.build_mode
	player = main.player
	base = main.get_node("BaseBuilder")
	player.global_position = MAKER_AT + Vector2(0, 12)
	await wait_physics_frames(3)
	assert_eq(player.in_reach.prompt(), "Make decorations")
	await _tap_key(KEY_E)
	assert_true(mode.visible)
	assert_eq(mode.kind, "bench")


func test_only_in_the_base():
	main.free()
	main = load("res://scenes/main.tscn").instantiate()
	main.region = "forest"
	add_child(main)
	await wait_physics_frames(2)
	await _tap_key(KEY_B)
	assert_false(main.build_mode.visible)
	assert_false(main.get_node("UI/TouchControls").can_build())


## The map and building mode never open on top of each other.
func test_not_while_the_map_is_open():
	main.world_map.open()
	await wait_process_frames(3)
	await _tap_key(KEY_B)
	assert_false(mode.visible)
