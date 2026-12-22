extends GutTest
## Checks the simple Hush enemies: they wander near home, never attack, stay
## out of the player's way, take hits, and fall apart.

const World = preload("res://scripts/world.gd")


func _enemy(pos := Vector2.ZERO) -> HushEnemy:
	var e: HushEnemy = autofree(HushEnemy.new())
	e.position = pos
	add_child(e)
	e.set_physics_process(false)  # tests move it by hand
	return e


func test_wanders_but_stays_near_home():
	seed(5)
	var e := _enemy(Vector2(200, 200))
	var farthest := 0.0
	for i in 60 * 60:
		e.position += e.steer(1.0 / 60.0) / 60.0
		farthest = maxf(farthest, e.position.distance_to(Vector2(200, 200)))
	assert_gt(farthest, 15.0, "it moves around")
	assert_lt(farthest, e.roam_radius + 10.0, "but not away")


func test_stun_holds_it_still_and_wears_off():
	var e := _enemy()
	e.rest_left = 0.0
	e.goal = Vector2(40, 0)
	e.move_left = 5.0
	e.stun(0.5)
	assert_eq(e.steer(0.4), Vector2.ZERO)
	e.steer(0.2)
	assert_false(e.is_stunned())
	assert_ne(e.steer(0.01), Vector2.ZERO)


func test_never_blocks_the_player():
	assert_eq(_enemy().collision_layer, 0)


func test_hit_pushes_it_and_costs_health():
	var e := _enemy()
	e.set_physics_process(true)
	e.rest_left = 99.0
	var start := e.position
	e.take_hit(3.0, Vector2(6, 0), Elements.WATER)
	assert_eq(e.health, e.max_health - 3.0)
	await wait_physics_frames(20)
	assert_almost_eq(e.position.x - start.x, 6.0, 1.0, "knocked back by exactly the push distance")


func test_falls_apart_once_at_zero_health():
	var e := _enemy()
	watch_signals(e)
	e.take_hit(99.0, Vector2.ZERO, Elements.EARTH)
	e.take_hit(99.0, Vector2.ZERO, Elements.EARTH)
	assert_signal_emit_count(e, "defeated", 1)
	assert_false(e.is_in_group("targets"), "no longer aimed at")
	await wait_seconds(0.6)
	assert_true(not is_instance_valid(e) or e.is_queued_for_deletion(), "gone")


func test_shape_keeps_changing():
	var e := _enemy()
	var before := e.sprite.frame
	e._show_new_frame()
	assert_ne(e.sprite.frame, before)


func test_starts_on_land_in_every_shape():
	var grid = World.generate_map(48, 32, 1)
	var shapes := {}
	for p in World.plan_test_area(48, 32):
		if p["kind"] == "hush":
			shapes[p["body"]] = true
			var cell := Vector2i(p["pos"] / World.TILE_SIZE)
			assert_ne(grid[cell.y][cell.x], World.Tile.WATER)
	assert_eq(shapes.size(), HushEnemy.BODIES)
