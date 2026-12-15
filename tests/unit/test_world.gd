extends GutTest
## Checks the map layout.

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


func test_has_a_field_to_farm():
	var grid = World.generate_map(48, 32, 1)
	var dirt := 0
	for row in grid:
		dirt += row.count(World.Tile.DIRT)
	assert_gt(dirt, 20)


func test_same_seed_gives_same_map():
	assert_eq(World.generate_map(30, 20, 7), World.generate_map(30, 20, 7))


func test_main_scene_loads_and_player_starts_on_land():
	var main = autofree(load("res://scenes/main.tscn").instantiate())
	add_child(main)
	var ground: TileMapLayer = main.get_node("Ground")
	var cell = ground.local_to_map(main.get_node("Player").position)
	assert_ne(ground.get_cell_atlas_coords(cell).x, World.Tile.WATER)
