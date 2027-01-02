extends GutTest
## Checks the player's movement rules.

var player


func before_each():
	player = autofree(load("res://scenes/player.tscn").instantiate())
	add_child(player)


func test_stands_still_without_input():
	assert_eq(player.compute_velocity(Vector2.ZERO), Vector2.ZERO)


func test_runs_by_default():
	var v = player.compute_velocity(Vector2.RIGHT)
	assert_almost_eq(v.length(), player.run_speed, 0.01)
	assert_gt(player.run_speed, 100.0, "clearly quicker than the old walk of 70")


func test_diagonal_is_not_faster():
	var v = player.compute_velocity(Vector2(1, 1))
	assert_almost_eq(v.length(), player.run_speed, 0.01)


func test_dash_is_faster_than_running():
	player.try_dash(Vector2.LEFT)
	var v = player.compute_velocity(Vector2.LEFT)
	assert_gt(v.length(), player.run_speed * 2)
	assert_lt(v.x, 0.0, "dashes the way you were pushing")


func test_dash_ends_after_dash_time():
	player.try_dash(Vector2.UP)
	player.tick(player.dash_time + 0.01)
	assert_false(player.is_dashing())


func test_cannot_dash_again_during_cooldown():
	assert_true(player.try_dash(Vector2.UP))
	player.tick(player.dash_time + 0.01)
	assert_false(player.try_dash(Vector2.UP), "still cooling down")
	player.tick(player.dash_cooldown)
	assert_true(player.try_dash(Vector2.UP), "cooldown over")


func test_turns_through_eight_directions():
	assert_eq(PlayerVisual.sector_of(PlayerVisual.angle_of(Vector2.DOWN), 2), 0)
	assert_eq(PlayerVisual.sector_of(PlayerVisual.angle_of(Vector2(1, 1)), 0), 1)
	assert_eq(PlayerVisual.sector_of(PlayerVisual.angle_of(Vector2.RIGHT), 0), 2)
	assert_eq(PlayerVisual.sector_of(PlayerVisual.angle_of(Vector2.LEFT), 0), -2)
	assert_eq(absi(PlayerVisual.sector_of(PlayerVisual.angle_of(Vector2.UP), 0)), 4)


func test_direction_does_not_flicker_on_the_edge():
	assert_eq(PlayerVisual.sector_of(24.0, 0), 0, "just past halfway keeps the old one")
	assert_eq(PlayerVisual.sector_of(24.0, 1), 1)


func test_gets_up_to_speed_and_stops_quickly():
	var frames := 0
	while player.velocity.length() < player.run_speed and frames < 60:
		player.velocity = player.next_velocity(Vector2.RIGHT, 1.0 / 60.0)
		frames += 1
	assert_between(frames, 2, 8, "eases in, but fast")
	frames = 0
	while player.velocity != Vector2.ZERO and frames < 60:
		player.velocity = player.next_velocity(Vector2.ZERO, 1.0 / 60.0)
		frames += 1
	assert_between(frames, 2, 8, "eases out, but fast")


func test_attack_step_leaves_no_leftover_slide():
	player.lunge(Vector2.RIGHT, 6.0)
	player.velocity = player.next_velocity(Vector2.ZERO, 0.016)
	assert_gt(player.velocity.x, 0.0)
	player.tick(1.0)
	assert_eq(player.next_velocity(Vector2.ZERO, 0.016), Vector2.ZERO)


func test_moves_slowly_mid_strike():
	player.velocity = Vector2.RIGHT * player.run_speed
	player.play_pose("strike_a", Vector2.RIGHT, 0.2)
	for i in 10:
		player.velocity = player.next_velocity(Vector2.RIGHT, 0.016)
	assert_lt(player.velocity.length(), player.run_speed * 0.5)


func _animate(speed: float, moving: bool, dashing := false) -> String:
	player.visual.animate(0.016, Vector2.RIGHT * speed, moving, Vector2.RIGHT, dashing)
	return player.visual.anim


func test_picks_the_animation_for_the_speed():
	assert_eq(_animate(0.0, false), "idle")
	assert_eq(_animate(30.0, true), "walk", "stick tilted a little")
	assert_eq(_animate(player.run_speed * Player.WALK_SHARE, true), "stride", "holding walk")
	assert_eq(_animate(player.run_speed, true), "run")
	for i in 12:
		_animate(0.0, false)
	assert_eq(player.visual.anim, "idle", "legs come together, then he stands")
	player.try_dash(Vector2.RIGHT)
	assert_eq(_animate(300.0, true, true), "dash")
	assert_eq(_animate(100.0, false), "skid")


func test_stopping_from_a_run_puts_the_feet_down():
	for i in 5:
		_animate(player.run_speed, true)
	assert_eq(_animate(60.0, false), "stride", "no running on the spot while he slows down")


func test_running_steps_are_quick_but_not_a_blur():
	var steps_per_second: float = 2.0 * player.run_speed / PlayerFrames.RUN_CYCLE
	assert_between(steps_per_second, 3.5, 5.5)


func test_frame_table_matches_the_sheet():
	var total := 0
	for name in PlayerFrames.ANIMS:
		assert_eq(PlayerFrames.ANIMS[name]["first"], total, name)
		total += PlayerFrames.ANIMS[name]["times"].size()
	assert_eq(total, PlayerFrames.COLS)
	assert_eq(PlayerFrames.HANDS.size(), PlayerFrames.ROWS)
	var size: Vector2 = player.visual.texture.get_size()
	assert_eq(size, Vector2(PlayerFrames.SIZE) * Vector2(PlayerFrames.COLS, PlayerFrames.ROWS))
	for pose in PlayerVisual.POSES:
		assert_has(PlayerFrames.ANIMS, pose)


func test_walk_key_exists():
	assert_true(InputMap.has_action("walk"))
