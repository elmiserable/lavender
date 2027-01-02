extends GutTest
## Checks the reusable systems: auto-tiling, camera, objects.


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
		cam._process(1.0 / 60.0)
	assert_gt(cam.global_position.x, 80.0, "caught up with the target")
	cam.add_trauma(1.0)
	cam._physics_process(1.0 / 60.0)
	cam._process(1.0 / 60.0)
	assert_gt(cam.trauma, 0.5)
	for i in 120:
		cam._physics_process(1.0 / 60.0)
		cam._process(1.0 / 60.0)
	assert_eq(cam.trauma, 0.0, "shake wears off")


func test_camera_zoom_keeps_pixels_whole():
	var cam: CameraRig = autofree(CameraRig.new())
	add_child(cam)
	for win in [Vector2(1920, 1080), Vector2(1280, 720), Vector2(2400, 1080), Vector2(1080, 2400), Vector2(844, 390)]:
		var px: float = cam.zoom_for_tiles(CameraRig.PLAY_TILES, win) * cam.screen_scale(win)
		assert_almost_eq(px, roundf(px), 0.001, "one art pixel = whole screen pixels on %s" % win)
		var tiles_shown: float = minf(win.y, win.x * 9.0 / 16.0) / px / 16.0
		assert_between(tiles_shown, 10.0, 14.5, "about 12 tiles tall on %s" % win)
	var hd := Vector2(1920, 1080)
	assert_gt(cam.zoom_for_tiles(CameraRig.PLAY_TILES, hd), cam.zoom_for_tiles(CameraRig.BUILD_TILES, hd),
		"build mode shows more of the map")


func test_camera_leans_ahead_when_running():
	var target: Node2D = autofree(Node2D.new())
	add_child(target)
	var cam: CameraRig = autofree(CameraRig.new())
	cam.target = target
	add_child(cam)
	for i in 120:
		target.position.x += 120.0 / 60.0
		cam._physics_process(1.0 / 60.0)
		cam._process(1.0 / 60.0)
	assert_gt(cam.global_position.x - target.position.x, 8.0, "shows more of where you're going")


func test_props_build_with_collision():
	var house: Prop = autofree(Prop.create("house"))
	assert_not_null(house.get_node_or_null("Body"), "house blocks movement")
	var flowers: Prop = autofree(Prop.create("flowers0"))
	assert_null(flowers.get_node_or_null("Body"), "you can walk over flowers")
	assert_lt(flowers.z_index, 0, "flat things never cover the player")


## Phones switch between 60 and 120 pictures a second. The engine's smoothing
## takes a moment to notice, and until then the game runs at double speed.
func test_game_speed_follows_the_real_clock():
	assert_false(ProjectSettings.get_setting("application/run/delta_smoothing"))
