extends Node2D
## Builds the farm map: grass, a tilled field, a stone path, and water
## that the player can't walk through.

enum Tile { GRASS, DIRT, WATER, STONE }

const TILE_SIZE := 16
@export var map_width := 48
@export var map_height := 32
@export var map_seed := 1

@onready var ground: TileMapLayer = $Ground
@onready var player: Node2D = $Player


func _ready() -> void:
	ground.tile_set = build_tile_set()
	var grid := generate_map(map_width, map_height, map_seed)
	paint(grid)
	player.position = map_to_world(Vector2i(map_width / 2, map_height / 2 + 2))
	# Stop the camera from showing the empty space outside the map.
	var cam: Camera2D = player.get_node("Camera2D")
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = map_width * TILE_SIZE
	cam.limit_bottom = map_height * TILE_SIZE


## Turns the 16x16 pictures in art/tiles.png into tiles. Water gets a
## collision box so the player bumps into it.
static func build_tile_set() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_physics_layer()
	var src := TileSetAtlasSource.new()
	src.texture = load("res://art/tiles.png")
	src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	for i in Tile.size():
		src.create_tile(Vector2i(i, 0))
	ts.add_source(src, 0)
	var water := src.get_tile_data(Vector2i(Tile.WATER, 0), 0)
	var h := TILE_SIZE / 2.0
	water.add_collision_polygon(0)
	water.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]))
	return ts


## Decides which tile goes where. Returns rows of Tile values: grid[y][x].
## Kept separate from drawing so tests can check the layout.
static func generate_map(w: int, h: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var grid := []
	for y in h:
		var row := []
		for x in w:
			row.append(Tile.GRASS)
		grid.append(row)
	# Water around the edge so you can't walk off the map.
	for y in h:
		for x in w:
			if x == 0 or y == 0 or x == w - 1 or y == h - 1:
				grid[y][x] = Tile.WATER
	# A pond in the top-left area.
	var pond := Vector2(w * 0.25, h * 0.3)
	var radius: float = min(w, h) * 0.15
	for y in h:
		for x in w:
			var wobble := rng.randf_range(-0.8, 0.8)
			if Vector2(x, y).distance_to(pond) < radius + wobble:
				grid[y][x] = Tile.WATER
	# A tilled field to the right.
	for y in range(int(h * 0.55), int(h * 0.8)):
		for x in range(int(w * 0.6), int(w * 0.85)):
			grid[y][x] = Tile.DIRT
	# A stone path across the middle.
	var path_y := h / 2
	for x in range(1, w - 1):
		grid[path_y][x] = Tile.STONE
	return grid


func paint(grid: Array) -> void:
	ground.clear()
	for y in grid.size():
		for x in grid[y].size():
			ground.set_cell(Vector2i(x, y), 0, Vector2i(grid[y][x], 0))


func map_to_world(cell: Vector2i) -> Vector2:
	return ground.map_to_local(cell)
