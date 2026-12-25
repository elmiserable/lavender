extends GutTest
## Checks the map layout and the things placed on it.

const World = preload("res://scripts/world.gd")


func test_map_has_requested_size():
	var grid = World.generate_map(30, 20, 1)
	assert_eq(grid.size(), 20)
	assert_eq(grid[0].size(), 30)


func test_edges_are_water():
	var grid = World.generate_map(30, 20, 1)
	for x in 30:
		assert_eq(grid[0][x], World.Tile.WATER)
		assert_eq(grid[19][x], World.Tile.WATER)


func test_no_farm_field():
	var grid = World.generate_map(48, 32, 1)
	for row in grid:
		assert_false(row.has(World.Tile.DIRT), "farming was removed")


func test_same_seed_gives_same_map():
	assert_eq(World.generate_map(30, 20, 7), World.generate_map(30, 20, 7))


func test_props_are_placed_and_repeatable():
	var grid = World.generate_map(48, 32, 1)
	var a = World.plan_props(grid, 1)
	var b = World.plan_props(grid, 1)
	assert_gt(a.size(), 50, "the map is dressed with objects")
	assert_eq(a, b, "same seed, same layout")
	var kinds := {}
	for p in a:
		assert_true(PropLibrary.has(p["kind"]), "%s is a known object" % p["kind"])
		kinds[p["kind"]] = true
	for k in ["house", "lamp", "bush", "rock"]:
		assert_true(kinds.has(k), "has a %s" % k)


func test_no_solid_object_stands_in_water():
	var grid = World.generate_map(48, 32, 1)
	for p in World.plan_props(grid, 1):
		var cell := Vector2i(p["pos"] / World.TILE_SIZE)
		assert_ne(grid[cell.y][cell.x], World.Tile.WATER, "%s at %s" % [p["kind"], cell])


func test_spawn_area_is_clear():
	var grid = World.generate_map(48, 32, 1)
	var spawn := World.spawn_cell(48, 32)
	for p in World.plan_props(grid, 1):
		var def: Dictionary = PropLibrary.get_def(p["kind"])
		if def.has("solid") or def.has("solid_rect"):
			var cell := Vector2i(p["pos"] / World.TILE_SIZE)
			assert_gt((cell - spawn).length(), 1.5, "%s too close to the start" % p["kind"])


func test_main_scene_loads_and_player_starts_on_land():
	var main = autofree(load("res://scenes/main.tscn").instantiate())
	main.region = Regions.PRACTICE
	add_child(main)
	var cell = main.ground.local_to_map(main.get_node("Entities/Player").position)
	assert_ne(main.tile_at(cell), World.Tile.WATER)
	assert_gt(main.get_node("Entities").get_child_count(), 50)
