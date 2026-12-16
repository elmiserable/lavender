extends GutTest
## Checks the reusable systems: auto-tiling, camera, day/night, objects.


func test_dual_grid_picks_edge_tiles():
	assert_eq(DualGrid.corner_tile(true, false, false, false), Vector2i(1, 0), "only top-left inside")
	assert_eq(DualGrid.corner_tile(false, false, true, true), Vector2i(0, 3), "bottom half inside")
	var full := DualGrid.corner_tile(true, true, true, true, 2)
	assert_true(full in DualGrid.FULL_VARIANTS, "fully inside uses a fill variant")


func test_dual_grid_paints_only_near_terrain():
	var layer: TileMapLayer = autofree(TileMapLayer.new())
	add_child(layer)
	layer.tile_set = DualGrid.make_tile_set(load("res://art/water.png"))
	var grid := [[0, 0, 0], [0, 2, 0], [0, 0, 0]]
	DualGrid.paint(layer, grid, 2)
	assert_eq(layer.get_used_cells().size(), 4, "one water cell touches four corners")


func test_camera_follows_and_shakes():
	var target: Node2D = autofree(Node2D.new())
	add_child(target)
	var cam: CameraRig = autofree(CameraRig.new())
	cam.target = target
	add_child(cam)
	target.position = Vector2(100, 0)
	for i in 60:
		cam._physics_process(1.0 / 60.0)
	assert_gt(cam.global_position.x, 80.0, "caught up with the target")
	cam.add_trauma(1.0)
	cam._physics_process(1.0 / 60.0)
	assert_gt(cam.trauma, 0.5)
	for i in 120:
		cam._physics_process(1.0 / 60.0)
	assert_eq(cam.trauma, 0.0, "shake wears off")


func test_camera_zoom_is_whole_number():
	var cam: CameraRig = autofree(CameraRig.new())
	cam.zoom_level = 3
	assert_eq(cam.zoom, Vector2(3, 3))


func test_night_is_darker_than_noon():
	assert_lt(DayNight.darkness_at(12.0), 0.05)
	assert_gt(DayNight.darkness_at(1.0), 0.6)
	var dusk := DayNight.darkness_at(19.5)
	assert_true(dusk > 0.05 and dusk < 0.9, "dusk is in between")


func test_props_build_with_collision_and_lights():
	var house: Prop = autofree(Prop.create("house"))
	assert_not_null(house.get_node_or_null("Body"), "house blocks movement")
	assert_true(house.is_in_group("night_lights"))
	var flowers: Prop = autofree(Prop.create("flowers0"))
	assert_null(flowers.get_node_or_null("Body"), "you can walk over flowers")
	assert_lt(flowers.z_index, 0, "flat things never cover the player")
