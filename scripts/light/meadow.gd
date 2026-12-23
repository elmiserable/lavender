class_name Meadow
extends Node2D
## Everything about grass that moves: it parts around whoever walks through
## it, lies flat for a moment under a gust or a blast, and burns away and
## grows back. The bending itself happens in shaders/foliage.gdshader; this
## tells the shader who is pushing where.

const MAX_PUSHERS := 16
## How far a walker parts the grass, in pixels.
const WALKER_REACH := 13.0
const CELL := ElementField.CELL
## Grass is switched on and off in blocks this big, so the hundreds of clumps
## outside the picture cost nothing.
const BLOCK := 128.0

## Pushes that fade: {"at", "reach", "power", "left", "time"}.
var _blasts: Array[Dictionary] = []
## Field cell -> the plants rooted in it.
var _plants := {}
## Block -> its clumps, and the blocks showing now.
var _blocks := {}
var _shown := Rect2i()


func _ready() -> void:
	add_to_group("meadow")


func add_plant(plant: Sprite2D, at: Vector2) -> void:
	var c := Vector2i((at / CELL).floor())
	if not _plants.has(c):
		_plants[c] = []
	_plants[c].append(plant)
	var b := Vector2i((at / BLOCK).floor())
	if not _blocks.has(b):
		_blocks[b] = []
	var whole: CanvasItem = plant.get_parent()  # the object the picture belongs to
	_blocks[b].append(whole)
	whole.visible = _shown.has_point(b)


## Shows the grass in `area` (world pixels) and hides the rest.
func show_area(area: Rect2) -> void:
	var first := Vector2i((area.position / BLOCK).floor())
	var last := Vector2i((area.end / BLOCK).floor())
	var now := Rect2i(first, last - first + Vector2i.ONE)
	if now == _shown:
		return
	var before := _shown
	_shown = now
	for b: Vector2i in _blocks:
		var on := now.has_point(b)
		if on != before.has_point(b):
			for whole: CanvasItem in _blocks[b]:
				whole.visible = on


func has_plants(cell: Vector2i) -> bool:
	return _plants.has(cell)


## Bends the grass away from `at` for a moment.
static func push(tree: SceneTree, at: Vector2, reach: float, power := 1.0, seconds := 0.6) -> void:
	if tree:
		tree.call_group("meadow", "add_blast", at, reach, power, seconds)


func add_blast(at: Vector2, reach: float, power: float, seconds: float) -> void:
	_blasts.append({"at": at, "reach": reach, "power": power, "left": seconds, "time": seconds})
	if _blasts.size() > 8:
		_blasts.pop_front()


func burn(cell: Vector2i) -> void:
	for p in _plants.get(cell, []):
		_grow(p, 0.0, 0.8)


func regrow(cell: Vector2i) -> void:
	for p in _plants.get(cell, []):
		_grow(p, 1.0, 3.0)


func _grow(plant: Sprite2D, to: float, seconds: float) -> void:
	var from: float = plant.get_meta("grown", 1.0)
	plant.set_meta("grown", to)
	var tw := plant.create_tween()
	tw.tween_method(func(v: float) -> void: plant.self_modulate.g = v,
		from, to, seconds)


func _process(delta: float) -> void:
	var list := PackedVector4Array()
	for i in range(_blasts.size() - 1, -1, -1):
		var b := _blasts[i]
		b["left"] -= delta
		if b["left"] <= 0.0:
			_blasts.remove_at(i)
			continue
		var k: float = b["left"] / b["time"]
		# Snaps down, then springs back up past upright and settles.
		var power: float = b["power"] * k * absf(cos((1.0 - k) * 7.0))
		list.append(Vector4(b["at"].x, b["at"].y, b["reach"], power))
	var view := _visible_area()
	show_area(view)
	for n in get_tree().get_nodes_in_group("grass_pushers"):
		if list.size() >= MAX_PUSHERS:
			break
		if view.has_point(n.global_position):
			list.append(Vector4(n.global_position.x, n.global_position.y, WALKER_REACH, 0.7))
	var m := Look.foliage()
	m.set_shader_parameter("pusher_count", list.size())
	list.resize(MAX_PUSHERS)
	m.set_shader_parameter("pushers", list)


func _visible_area() -> Rect2:
	return (get_viewport().canvas_transform.affine_inverse() * get_viewport().get_visible_rect()).grow(20.0)
