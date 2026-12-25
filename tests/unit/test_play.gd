extends GutTest
## Plays the real game with real key presses, controller events and touches,
## and checks that the physics answers to each of them the same way.

const START := Vector2(200, 330)

var main: Node2D
var player: Player


func before_each():
	main = load("res://scenes/main.tscn").instantiate()
	main.region = Regions.PRACTICE
	add_child(main)
	player = main.player
	for g in ["targets", "loose"]:
		for n in get_tree().get_nodes_in_group(g):
			n.free()
	await wait_physics_frames(2)


func after_each():
	_send_key(KEY_D, false)
	_send_stick(JOY_AXIS_LEFT_X, 0.0)
	await wait_physics_frames(2)
	main.free()
	GameInput.aim_mode = GameInput.AimMode.MOUSE
	Engine.time_scale = 1.0


func _send_key(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	Input.parse_input_event(e)


func _send_stick(axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)


func _send_button(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


## An open spot of grass with room to the right.
func _open_spot() -> Vector2:
	for y in range(100, 500, 16):
		for x in range(100, 800, 16):
			var ok := true
			for i in 8:
				var q := PhysicsShapeQueryParameters2D.new()
				var r := RectangleShape2D.new()
				r.size = Vector2(16, 40)
				q.shape = r
				q.transform = Transform2D(0.0, Vector2(x + i * 16, y))
				q.collision_mask = Layers.SOLID | Layers.WATER_EDGE
				q.exclude = [player.get_rid()]
				if not main.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty():
					ok = false
					break
			if ok:
				return Vector2(x, y)
	fail_test("no open spot on the map")
	return START


func _crate_beside_player() -> LooseBody:
	player.global_position = _open_spot()
	player.facing = Vector2.RIGHT
	var c: LooseBody = main.add_object("crate", player.global_position + Vector2(18, 2))
	await wait_physics_frames(3)
	return c


func _assert_walks_into_it(c: LooseBody, how: String) -> void:
	var crate_from := c.global_position.x
	var from := player.global_position.x
	await wait_physics_frames(70)
	assert_gt(c.global_position.x, crate_from + 10.0, "%s: the crate moved" % how)
	assert_gt(player.global_position.x, from + 12.0, "%s: and he wasn't stuck" % how)
	assert_gt(c.global_position.x, player.global_position.x, "%s: he's still behind it" % how)


func test_push_a_crate_with_the_keyboard():
	var c := await _crate_beside_player()
	_send_key(KEY_D, true)
	await _assert_walks_into_it(c, "keyboard")


func test_push_a_crate_with_a_controller():
	var c := await _crate_beside_player()
	_send_stick(JOY_AXIS_LEFT_X, 1.0)
	await _assert_walks_into_it(c, "controller")


func test_push_a_crate_by_touch():
	var c := await _crate_beside_player()
	var tc := _touch()
	tc.touch_down(1, Vector2(100, 200))
	tc.touch_drag(1, Vector2(170, 200))
	await _assert_walks_into_it(c, "touch")
	tc.touch_up(1)


func _touch() -> Control:
	var tc: Control = load("res://scripts/touch_controls.gd").new()
	main.add_child(tc)
	tc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tc.size = Vector2(640, 360)
	tc.visible = true
	return tc


## The slam in front of a crate, from each device's own button.
func test_slam_throws_things_back_on_every_device():
	for how in ["keyboard", "controller", "touch"]:
		var c := await _crate_beside_player()
		c.health = 99.0
		var from := c.global_position.x
		match how:
			"keyboard":
				_send_key(KEY_F, true)
				await wait_physics_frames(2)
				_send_key(KEY_F, false)
			"controller":
				_send_button(JOY_BUTTON_B, true)
				await wait_physics_frames(2)
				_send_button(JOY_BUTTON_B, false)
			"touch":
				var tc := _touch()
				tc.touch_down(2, tc.slot_center("aoe"))
				tc.touch_up(2)
		await wait_physics_frames(50)
		assert_gt(c.global_position.x, from + 8.0, how)
		assert_lt(c.health, 99.0, how)
		c.free()
		await wait_physics_frames(60)


## Fire stance beside a campfire: the bolt lights the grass where it lands,
## and the burning grass is itself a source.
func test_fire_bolt_sets_grass_alight():
	seed(3)
	player.global_position = _open_spot()
	var fire := Campfire.new()
	fire.position = player.global_position + Vector2(0, -26)
	main.entities.add_child(fire)
	player.facing = Vector2.RIGHT
	GameInput.aim_mode = GameInput.AimMode.STICK
	await wait_physics_frames(3)
	player.get_node("Combat").set_stance(Elements.FIRE)
	assert_true(player.get_node("Combat").attack())
	await wait_physics_frames(60)
	assert_gt(main.field.burning.size() + main.field.scorch.size(), 0)


## Water on the campfire puts it out; it's back before long.
func test_water_bolt_puts_out_the_campfire():
	player.global_position = _open_spot()
	var fire := Campfire.new()
	fire.position = player.global_position + Vector2(50, 2)
	main.entities.add_child(fire)
	await wait_physics_frames(3)
	var p := Projectile.create(Elements.WATER, player.global_position + Vector2(0, -14), Vector2.RIGHT)
	p.height = 14.0
	main.entities.add_child(p)
	await wait_physics_frames(40)
	assert_false(fire.is_lit())


## The speed readout comes and goes from each device's own button.
func test_speed_readout_on_every_device():
	var readout: SpeedReadout = main.get_node("UI/SpeedReadout")
	var tc := _touch()
	for how in ["keyboard", "controller", "touch"]:
		for on in [true, false]:
			for down in [true, false]:
				match how:
					"keyboard":
						_send_key(KEY_F3, down)
					"controller":
						_send_button(JOY_BUTTON_BACK, down)
					"touch":
						if down:
							tc.touch_down(3, tc.speed_center())
						else:
							tc.touch_up(3)
				await wait_process_frames(3)
			assert_eq(readout.visible, on, how)


func test_speed_readout_does_the_sums():
	var readout: SpeedReadout = main.get_node("UI/SpeedReadout")
	for i in 24:
		readout.add_frame(20.0)
	readout.add_frame(40.0)
	assert_eq(readout.lines[0], "48 frames per second")
	assert_eq(readout.lines[1], "Frame 20.8 ms, slowest 40.0 ms")
