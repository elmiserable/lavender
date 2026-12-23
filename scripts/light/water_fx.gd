class_name WaterFx
extends Node2D
## Keeps track of the map's water for the shaders: where it is (for
## reflections) and the rings spreading on it.
##   WaterFx.ring(get_tree(), position, strength)

const MAX_RINGS := 12
const RING_TIME := 1.25

var _material: ShaderMaterial
var _rings: Array[Vector4] = []


func _ready() -> void:
	add_to_group("water_fx")


## `layer` is the painted water; `size` the map size in pixels.
func setup(layer: TileMapLayer, atlas: Texture2D, size: Vector2i) -> void:
	_material = layer.material
	RenderingServer.global_shader_parameter_set("water_map",
		ImageTexture.create_from_image(water_picture(layer, atlas.get_image(), size)))


## One pixel per art pixel, white where there's open water (not the banks).
static func water_picture(layer: TileMapLayer, atlas: Image, size: Vector2i) -> Image:
	if atlas.is_compressed():
		atlas.decompress()
	var mask := Image.create(atlas.get_width(), atlas.get_height(), false, Image.FORMAT_R8)
	for y in atlas.get_height():
		for x in atlas.get_width():
			var c := atlas.get_pixel(x, y)
			if c.a > 0.5 and c.b - c.r > 0.12 and c.r < 0.45:
				mask.set_pixel(x, y, Color.WHITE)
	var out := Image.create(size.x, size.y, false, Image.FORMAT_R8)
	var tile := DualGrid.TILE
	for cell in layer.get_used_cells():
		var from := layer.get_cell_atlas_coords(cell) * tile
		out.blit_rect(mask, Rect2i(from, Vector2i(tile, tile)), cell * tile + Vector2i(layer.position))
	return out


## Starts a ring on the water at `at` (does nothing on dry land).
static func ring(tree: SceneTree, at: Vector2, strength := 1.0) -> void:
	if tree:
		tree.call_group("water_fx", "add_ring", at, strength)


func add_ring(at: Vector2, strength := 1.0) -> void:
	if _rings.size() >= MAX_RINGS:
		_rings.pop_front()
	_rings.append(Vector4(at.x, at.y, 0.0, strength))


func ring_count() -> int:
	return _rings.size()


func _process(delta: float) -> void:
	if _rings.is_empty() or _material == null:
		return
	for i in range(_rings.size() - 1, -1, -1):
		_rings[i].z += delta
		if _rings[i].z >= RING_TIME:
			_rings.remove_at(i)
	var padded := PackedVector4Array(_rings)
	padded.resize(MAX_RINGS)
	_material.set_shader_parameter("rings", padded)
	_material.set_shader_parameter("ring_count", _rings.size())
