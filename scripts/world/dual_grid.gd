class_name DualGrid
extends RefCounted
## "Dual grid" auto-tiling. The map says what each cell is (water, soil...).
## A second tile layer is drawn shifted by half a tile, so each drawn tile
## sits on the corner where four map cells meet and picks one of 16 pictures
## based on which of those four cells match. Result: smooth, rounded edges
## from only 16 drawn tiles per terrain, and the map logic stays simple.
##
## Picture layout (see tools/art/tiles.py): a 4x5 atlas, index =
## TL + 2*TR + 4*BL + 8*BR, and the last row holds extra "fully inside" tiles.

const TILE := 16
const FULL_VARIANTS := [Vector2i(3, 3), Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4)]


## Builds a TileSet from one of the 4x5 overlay pictures.
static func make_tile_set(texture: Texture2D) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	var src := TileSetAtlasSource.new()
	src.texture = texture
	src.texture_region_size = Vector2i(TILE, TILE)
	for y in 5:
		for x in 4:
			src.create_tile(Vector2i(x, y))
	ts.add_source(src, 0)
	return ts


## Which picture (atlas coords) to use for a corner, given the 4 cells
## around it. tl/tr/bl/br are true when that cell is this terrain.
static func corner_tile(tl: bool, tr: bool, bl: bool, br: bool, variant_hash := 0) -> Vector2i:
	var idx := int(tl) + 2 * int(tr) + 4 * int(bl) + 8 * int(br)
	if idx == 15:
		return FULL_VARIANTS[posmod(variant_hash, FULL_VARIANTS.size())]
	return Vector2i(idx % 4, idx / 4)


## Paints a whole terrain. grid[y][x] holds cell types; `kind` is the type
## this layer draws. The layer must be positioned at (-TILE/2, -TILE/2).
static func paint(layer: TileMapLayer, grid: Array, kind: int) -> void:
	layer.clear()
	var h := grid.size()
	var w: int = grid[0].size()
	for y in h + 1:
		for x in w + 1:
			_paint_corner(layer, grid, kind, x, y, w, h)


## Repaints only the four corners of one cell that changed.
static func paint_around(layer: TileMapLayer, grid: Array, kind: int, cell: Vector2i) -> void:
	for y in [cell.y, cell.y + 1]:
		for x in [cell.x, cell.x + 1]:
			_paint_corner(layer, grid, kind, x, y, grid[0].size(), grid.size())


static func _paint_corner(layer: TileMapLayer, grid: Array, kind: int, x: int, y: int, w: int, h: int) -> void:
	var tl := _is(grid, x - 1, y - 1, kind, w, h)
	var tr := _is(grid, x, y - 1, kind, w, h)
	var bl := _is(grid, x - 1, y, kind, w, h)
	var br := _is(grid, x, y, kind, w, h)
	if not (tl or tr or bl or br):
		layer.erase_cell(Vector2i(x, y))
		return
	var vh := (x * 7 + y * 13 + (x * y) % 5) % 9
	layer.set_cell(Vector2i(x, y), 0, corner_tile(tl, tr, bl, br, vh))


static func _is(grid: Array, x: int, y: int, kind: int, w: int, h: int) -> bool:
	# Outside the map counts as the same as the nearest edge cell.
	x = clampi(x, 0, w - 1)
	y = clampi(y, 0, h - 1)
	return grid[y][x] == kind
