extends GutTest
## Checks the player's movement rules.

var player


func before_each():
	player = autofree(load("res://scenes/player.tscn").instantiate())
	add_child(player)


func test_stands_still_without_input():
	assert_eq(player.compute_velocity(Vector2.ZERO), Vector2.ZERO)


func test_walks_at_walk_speed():
	var v = player.compute_velocity(Vector2.RIGHT)
	assert_almost_eq(v.length(), player.walk_speed, 0.01)


func test_diagonal_is_not_faster():
	var v = player.compute_velocity(Vector2(1, 1))
	assert_almost_eq(v.length(), player.walk_speed, 0.01)


func test_dash_is_faster_than_walking():
	player.try_dash(Vector2.LEFT)
	var v = player.compute_velocity(Vector2.LEFT)
	assert_gt(v.length(), player.walk_speed * 2)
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


func test_facing_rows():
	assert_eq(player.facing_row(Vector2.DOWN), player.Facing.DOWN)
	assert_eq(player.facing_row(Vector2.UP), player.Facing.UP)
	assert_eq(player.facing_row(Vector2.LEFT), player.Facing.SIDE)
	assert_eq(player.facing_row(Vector2(0.5, 0.6)), player.Facing.DOWN, "mostly down")
