extends Node2D
## Builds the world: lays out the map (grass, pond, path), paints the tile
## layers, then places trees, the house, rocks and so on.
##
## Layer order, back to front:
##   Ground  - grass, plus invisible walls on water cells
##   Water / Soil / Path - auto-tiled overlays with rounded edges (DualGrid)
##   Entities - everything that stands up (player, trees, house), sorted by
##              y so lower things draw in front
##   Clouds  - drifting cloud shadows (only seen by the shade map, see SunLight)
##
## Systems it sets up: SunLight (daylight and shadows), WaterFx (rings and
## reflections), Meadow (grass that moves), ElementField (fire and water on
## the ground), Debris (flying bits), Ambience (background sound).
##
## Which place it builds is `region` (see Regions): the base, one of the places
## you travel to (land and objects come from RegionLayout), or the practice
## ground, laid out below.
##
## In the practice ground, south-west of the start there's a combat test area: training dummies, a
## small pond (water), a campfire (fire), boulders (earth) and a patch of
## wind (air). A few simple Hush enemies drift around there too.
## See plan_test_area().

enum Tile { GRASS, DIRT, WATER, STONE }

## Asks to go to another place (sent once the picture has gone dark).
signal left(region: String)

const TILE_SIZE := 16
## The place to build ("" = where Progress says you are).
@export var region := ""
## Size and layout of the practice ground.
@export var map_width := 48
@export var map_height := 32
@export var map_seed := 1

@onready var ground: TileMapLayer = $Ground
@onready var water_layer: TileMapLayer = $Water
@onready var soil_layer: TileMapLayer = $Soil
@onready var path_layer: TileMapLayer = $Path
@onready var entities: Node2D = $Entities
@onready var player: Node2D = $Entities/Player
@onready var camera: CameraRig = $Camera
@onready var clouds: ColorRect = $Clouds
@onready var goals: GoalPanel = $UI/Goals
@onready var world_map: WorldMap = $UI/WorldMap
@onready var build_mode: BuildMode = $UI/BuildMode
@onready var curtain: ColorRect = $UI/Curtain

var grid: Array = []
var sunlight: SunLight
var water_fx: WaterFx
var meadow: Meadow
var field: ElementField
var debris: Debris


func _ready() -> void:
	add_to_group("world")
	camera.add_to_group("camera")
	if region == "":
		region = Progress.region
	Progress.region = region
	var practice := region == Regions.PRACTICE
	if practice:
		grid = generate_map(map_width, map_height, map_seed)
	else:
		grid = RegionLayout.make_grid(region, Progress.paving)
		map_width = grid[0].size()
		map_height = grid.size()
	ground.tile_set = build_ground_tile_set()
	water_layer.tile_set = DualGrid.make_tile_set(load("res://art/water.png"))
	soil_layer.tile_set = DualGrid.make_tile_set(Look.texture("earth"))
	path_layer.tile_set = DualGrid.make_tile_set(Look.texture("path"))
	paint(grid)
	_start_systems()
	for p in plan_props(grid, map_seed) if practice else RegionLayout.plan(region):
		add_child_for_plan(p)
	for p in plan_tall_grass(grid, map_seed) if practice else RegionLayout.plan_tall_grass(region, grid):
		var g := add_object("grass_tall", p["pos"])
		g.sprite.frame = p["look"]
		g.sprite.flip_h = p["flip"]
	if practice:
		for p in plan_test_area(map_width, map_height):
			add_child_for_plan(p)
	var start: Vector2i = spawn_cell(map_width, map_height) if practice else Regions.get_def(region)["start"]
	player.position = map_to_world(start)
	_add_map(player.position)
	if region == Regions.BASE:
		var base := BaseBuilder.new()
		base.name = "BaseBuilder"
		add_child(base)
		base.setup(self)
		build_mode.builder = base
	world_map.travel_asked.connect(travel)
	var size := Vector2i(map_width, map_height) * TILE_SIZE
	clouds.position = Vector2.ZERO
	clouds.size = Vector2(size)
	camera.target = player
	camera.set_bounds(Rect2i(Vector2i.ZERO, size))
	camera.snap_to_target()
	if player.has_signal("dashed"):
		player.dashed.connect(_on_player_dashed)
	var combat := player.get_node_or_null("Combat")
	if combat and combat.has_signal("attacked"):
		combat.attacked.connect(_on_player_attacked)
	player.visual.stepped.connect(_on_player_stepped)
	_arrive()


## The way to other places: a table with the world map in the base, and
## elsewhere a post that takes you straight home.
func _add_map(start: Vector2) -> void:
	var at_base := region == Regions.BASE
	var at := Placement.table_at() if at_base else start + Vector2(26, -6)
	add_object("map_table" if at_base else "map_post", at)
	var spot := Interactable.create("Open the map" if at_base else "Go home", at,
		32.0 if at_base else 38.0, 34.0 if at_base else 26.0)
	spot.name = "MapSpot"
	spot.used.connect(world_map.open if at_base else travel.bind(Regions.BASE))
	entities.add_child(spot)


## Lifts the curtain and says where you are.
func _arrive() -> void:
	curtain.visible = true
	curtain.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(curtain, "modulate:a", 0.0, FADE)
	tw.tween_callback(curtain.hide)
	var note := "Someone here can be freed" if Regions.has_person(region) and not Progress.has_found(region) else ""
	goals.announce(Regions.get_def(region)["name"], note)


const FADE := 0.35
var _leaving := false


## Goes to another place: the picture goes dark, then the new place is built.
func travel(to: String) -> void:
	if _leaving or to == region or not Progress.is_open(to):
		return
	_leaving = true
	get_tree().paused = true
	$UI/TouchControls.release_all()
	Sound.play("whoosh", -6.0)
	curtain.visible = true
	curtain.modulate.a = 0.0
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(curtain, "modulate:a", 1.0, FADE)
	await tw.finished
	Progress.region = to
	Engine.time_scale = 1.0
	get_tree().paused = false
	left.emit(to)
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file("res://scenes/main.tscn")


## Changes what one cell is, and how it looks.
func set_tile(cell: Vector2i, tile: Tile) -> void:
	grid[cell.y][cell.x] = tile
	DualGrid.paint_around(path_layer, grid, Tile.STONE, cell)


func _on_player_dashed() -> void:
	camera.kick(player.facing, 6.0)
	camera.add_trauma(0.2)


## The camera leans into each attack, so hits feel like they carry weight.
func _on_player_attacked(_element: String, direction: Vector2) -> void:
	camera.kick(direction, 4.0)


## Footsteps: a sound that fits the ground, and a ring if it's at the water.
func _on_player_stepped() -> void:
	var at := player.global_position
	var sound := "step_grass"
	if field.wetness(at) > ElementField.DAMP:
		sound = "step_wet"
		Debris.burst(get_tree(), Debris.WATER, at, 2, 1.0, Vector2.ZERO, 0.4)
	elif tile_at(Vector2i((at / TILE_SIZE).floor())) == Tile.STONE:
		sound = "step_stone"
	Sound.play(sound, -15.0, 0.15)


func _start_systems() -> void:
	var size := Vector2i(map_width, map_height) * TILE_SIZE
	entities.visibility_layer |= Look.LAYER_SHADE
	visibility_layer |= Look.LAYER_SHADE
	clouds.visibility_layer = Look.LAYER_SHADE
	for layer in [ground, water_layer, soil_layer, path_layer]:
		layer.light_mask = Look.LIT_GROUND
	sunlight = SunLight.new()
	var place := Regions.get_def(region)
	sunlight.sky = place.get("sky", sunlight.sky)
	sunlight.sun = place.get("sun", sunlight.sun)
	add_child(sunlight)
	water_fx = WaterFx.new()
	add_child(water_fx)
	water_fx.setup(water_layer, load("res://art/water.png"), size)
	meadow = Meadow.new()
	add_child(meadow)
	debris = Debris.new()
	add_child(debris)
	field = ElementField.new()
	add_child(field)
	field.setup(self, size, Tile.GRASS, entities)
	add_child(Ambience.new())


## Puts one object on the map: something you can push (see LooseBody), a big
## source of a resource (see ResourceSource) or a fixed one (see PropLibrary).
func add_object(kind: String, at: Vector2) -> Node2D:
	var node: Node2D
	if kind == "rock":
		node = Boulder.new()  # big rocks lying around can be thrown
	elif LooseBody.KINDS.has(kind):
		node = LooseBody.create(kind)
	elif ResourceSource.KINDS.has(kind):
		node = ResourceSource.create(kind)
	else:
		node = Prop.create(kind)
		if PropLibrary.get_def(kind).get("plant", false):
			meadow.add_plant(node.sprite, at)
	node.position = at
	entities.add_child(node)
	return node


static func spawn_cell(w: int, h: int) -> Vector2i:
	return Vector2i(w / 2 - 3, h / 2 + 2)


## The combat test area, in cells. Empty on maps too small to hold it.
static func test_area(w: int, h: int) -> Rect2i:
	if w < 40 or h < 28:
		return Rect2i()
	return Rect2i(2, h / 2 + 2, 20, 12)


## What goes in the combat test area: [{kind, pos}] (pos in world pixels).
## A wind zone also has "size". Kinds: dummy, campfire, boulder, crate, barrel, wind,
## hush (which also has "body", its shape).
static func plan_test_area(w: int, h: int) -> Array:
	var area := test_area(w, h)
	if area.size == Vector2i.ZERO:
		return []
	var o := area.position  # top-left cell of the area
	var at := func(cx: int, cy: int) -> Vector2:
		return Vector2(o + Vector2i(cx, cy)) * TILE_SIZE + Vector2(TILE_SIZE / 2.0, TILE_SIZE - 2.0)
	var out := []
	for c in [Vector2i(9, 3), Vector2i(12, 3), Vector2i(10, 6)]:
		out.append({"kind": "dummy", "pos": at.call(c.x, c.y)})
	out.append({"kind": "campfire", "pos": at.call(13, 1)})
	for c in [Vector2i(17, 3), Vector2i(18, 5), Vector2i(17, 7)]:
		out.append({"kind": "boulder", "pos": at.call(c.x, c.y)})
	# Things to shove, smash and burn.
	for c in [Vector2i(14, 5), Vector2i(15, 7), Vector2i(8, 9)]:
		out.append({"kind": "crate", "pos": at.call(c.x, c.y)})
	for c in [Vector2i(16, 6), Vector2i(7, 9)]:
		out.append({"kind": "barrel", "pos": at.call(c.x, c.y)})
	var hush_cells := [Vector2i(15, 5), Vector2i(7, 7), Vector2i(3, 8), Vector2i(12, 10), Vector2i(18, 9)]
	for i in hush_cells.size():
		var c: Vector2i = hush_cells[i]
		out.append({"kind": "hush", "pos": at.call(c.x, c.y), "body": i % HushEnemy.BODIES})
	out.append({"kind": "wind", "pos": Vector2(o + Vector2i(9, 7)) * TILE_SIZE,
		"size": Vector2(7, 3) * TILE_SIZE})
	return out


## The small pond of the test area: centre and radius, in cells.
static func test_pond(w: int, h: int) -> Array:
	var area := test_area(w, h)
	return [Vector2(area.position) + Vector2(3.5, 2.5), 2.4]


## The last Hush around the special one is gone: the person is free.
func _on_guard_defeated() -> void:
	if get_tree().get_nodes_in_group("guards").is_empty():
		for special: HushEnemy in get_tree().get_nodes_in_group("special_hush"):
			special.release()


## The lavender dust falls away and the person it had taken over stands there.
func _on_person_freed(hush: HushEnemy, look: int) -> void:
	var p := Townsperson.create(look)
	p.position = hush.position
	entities.add_child.call_deferred(p)
	Glow.flash(entities, hush.position + Vector2(0, -12), HushEnemy.INNER_LIGHT, 90.0, 1.4, 0.9)
	Progress.find_person()


func add_child_for_plan(p: Dictionary) -> void:
	match p["kind"]:
		"dummy":
			var d := TrainingDummy.new()
			d.position = p["pos"]
			entities.add_child(d)
		"campfire":
			var f := Campfire.new()
			f.position = p["pos"]
			entities.add_child(f)
		"boulder":
			add_object("rock", p["pos"])
		"hush":
			var e := HushEnemy.new()
			e.body = p["body"]
			e.position = p["pos"]
			if p.get("guard", false):
				if Progress.has_found(region):
					e.free()
					return
				e.roam_radius = 16.0
				e.add_to_group("guards")
				e.defeated.connect(_on_guard_defeated)
			entities.add_child(e)
		"person":
			if Progress.has_found(region):
				return
			var e := HushEnemy.new()
			e.make_special()
			e.position = p["pos"]
			e.defeated.connect(_on_person_freed.bind(e, p["look"]))
			entities.add_child(e)
		"wind":
			var z := WindZone.new()
			z.position = p["pos"]
			z.area = Rect2(Vector2.ZERO, p["size"])
			add_child(z)
		_:
			add_object(p["kind"], p["pos"])


## Grass in 8 looks, plus a copy of grass that blocks movement (used under
## water, which is drawn on top by its own layer).
static func build_ground_tile_set() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, Layers.WATER_EDGE)
	ts.set_physics_layer_collision_mask(0, 0)
	for source_id in 2:
		var src := TileSetAtlasSource.new()
		src.texture = Look.texture("grass")
		src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
		var count := 8 if source_id == 0 else 1
		for i in count:
			src.create_tile(Vector2i(i, 0))
		ts.add_source(src, source_id)
		if source_id == 1:
			var data := src.get_tile_data(Vector2i(0, 0), 0)
			var h := TILE_SIZE / 2.0
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]))
	return ts


## Decides which tile goes where. Returns rows of Tile values: grid[y][x].
## Kept separate from drawing so tests can check the layout.
static func generate_map(w: int, h: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var g := []
	for y in h:
		var row := []
		for x in w:
			row.append(Tile.GRASS)
		g.append(row)
	# Water around the edge so you can't walk off the map.
	for y in h:
		for x in w:
			if x == 0 or y == 0 or x == w - 1 or y == h - 1:
				g[y][x] = Tile.WATER
	# A pond in the top-left area.
	var pond := Vector2(w * 0.22, h * 0.3)
	var radius: float = min(w, h) * 0.15
	for y in h:
		for x in w:
			var wobble := rng.randf_range(-0.8, 0.8)
			if Vector2(x, y).distance_to(pond) < radius + wobble:
				g[y][x] = Tile.WATER
	# The small pond in the combat test area.
	if test_area(w, h).size != Vector2i.ZERO:
		var tp := test_pond(w, h)
		for y in h:
			for x in w:
				if Vector2(x, y).distance_to(tp[0]) < tp[1] + rng.randf_range(-0.3, 0.3):
					g[y][x] = Tile.WATER
	# A stone path across the middle, with a branch up to the house door.
	var path_y := h / 2
	for x in range(1, w - 1):
		g[path_y][x] = Tile.STONE
	var door := house_cell(w, h)
	for y in range(door.y + 1, path_y):
		g[y][door.x] = Tile.STONE
		g[y][door.x - 1] = Tile.STONE
	return g


## The cell just in front of the house door.
static func house_cell(w: int, h: int) -> Vector2i:
	return Vector2i(int(w * 0.46), h / 2 - 3)


## Where every object goes. Returns [{kind, pos}] with pos in world pixels.
## Same seed = same layout, so it can be tested.
static func plan_props(g: Array, seed_value: int) -> Array:
	var h := g.size()
	var w: int = g[0].size()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 3
	var out := []
	var taken := {}  # cells that already hold something solid

	var reserve := func(c: Vector2i, r: int) -> void:
		for yy in range(c.y - r, c.y + r + 1):
			for xx in range(c.x - r, c.x + r + 1):
				taken[Vector2i(xx, yy)] = true
	var center := func(c: Vector2i) -> Vector2:
		return Vector2(c) * TILE_SIZE + Vector2(TILE_SIZE, TILE_SIZE) / 2.0

	# House, facing the path, with a few crates and barrels beside it.
	var door := house_cell(w, h)
	var house_pos := Vector2(door.x * TILE_SIZE, (door.y + 1) * TILE_SIZE - 2)
	out.append({"kind": "house", "pos": house_pos})
	for yy in range(door.y - 6, door.y + 2):
		for xx in range(door.x - 4, door.x + 4):
			taken[Vector2i(xx, yy)] = true
	out.append({"kind": "crate", "pos": house_pos + Vector2(58, -2)})
	out.append({"kind": "barrel", "pos": house_pos + Vector2(70, -6)})
	out.append({"kind": "barrel", "pos": house_pos + Vector2(-58, -3)})

	# Lamps along the north side of the path.
	var path_y := h / 2
	for x in range(5, w - 4, 9):
		var c := Vector2i(x, path_y - 1)
		if g[c.y][c.x] == Tile.GRASS and not taken.has(c):
			out.append({"kind": "lamp", "pos": center.call(c) + Vector2(0, 6)})
			reserve.call(c, 0)

	# Keep the start area, the combat test area and the path edges clear.
	reserve.call(spawn_cell(w, h), 2)
	var arena := test_area(w, h)
	for yy in range(arena.position.y - 1, arena.end.y + 1):
		for xx in range(arena.position.x - 1, arena.end.x + 1):
			taken[Vector2i(xx, yy)] = true
	for x in w:
		for dy in [-1, 0, 1]:
			taken[Vector2i(x, path_y + dy)] = true

	# Woods along the map edges, then a light scatter across open grass.
	var trees := ["tree_oak", "tree_oak2", "tree_pine", "tree_pine"]
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			if g[y][x] != Tile.GRASS or taken.has(c) or _near_water(g, x, y):
				continue
			var edge: int = min(min(x, y), min(w - 1 - x, h - 1 - y))
			var jitter := Vector2(rng.randf_range(-4, 4), rng.randf_range(-3, 3))
			var pos: Vector2 = center.call(c) + jitter
			var roll := rng.randf()
			if edge <= 3 and roll < 0.5:
				out.append({"kind": trees[rng.randi() % trees.size()], "pos": pos + Vector2(0, 6)})
				reserve.call(c, 1)
			elif roll < 0.035:
				out.append({"kind": trees[rng.randi() % 2], "pos": pos + Vector2(0, 6)})
				reserve.call(c, 1)
			elif roll < 0.06:
				out.append({"kind": ["bush", "bush_berry"][rng.randi() % 2], "pos": pos})
				reserve.call(c, 0)
			elif roll < 0.08:
				out.append({"kind": ["rock", "rock_small", "stump"][rng.randi() % 3], "pos": pos})
				reserve.call(c, 0)
			elif roll < 0.15:
				out.append({"kind": "flowers%d" % (rng.randi() % 4), "pos": pos})
			elif roll < 0.27:
				out.append({"kind": "tuft", "pos": pos})
	return out


## Patches of knee-high grass: [{pos, look, flip}]. They follow a soft noise,
## so there are meadows and clearings, and keep off paths, banks and the
## spots where you start or where the house and the campfire stand.
static func plan_tall_grass(g: Array, seed_value: int) -> Array:
	var h := g.size()
	var w: int = g[0].size()
	var door := house_cell(w, h)
	var clear := [Rect2i(door.x - 4, door.y - 6, 8, 8), Rect2i(spawn_cell(w, h) - Vector2i(1, 1), Vector2i(3, 3))]
	var arena := test_area(w, h)
	if arena.size != Vector2i.ZERO:
		clear.append(Rect2i(arena.position + Vector2i(12, 0), Vector2i(3, 3)))
	clear.append(Rect2i(0, h / 2 - 1, w, 3))
	return scatter_tall_grass(g, seed_value, clear)


## Tall grass anywhere on grass except in the `clear` areas (Rect2i, cells).
static func scatter_tall_grass(g: Array, seed_value: int, clear: Array) -> Array:
	var h := g.size()
	var w: int = g[0].size()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 104729 + 11
	var phase := Vector2(rng.randf() * TAU, rng.randf() * TAU)
	var out := []
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			if g[y][x] != Tile.GRASS or _near_water(g, x, y):
				continue
			if clear.any(func(r: Rect2i) -> bool: return r.has_point(c)):
				continue
			var lush := sin(x * 0.55 + phase.x) + sin(y * 0.7 + phase.y) + sin((x + y) * 0.31 + phase.x * 2.0) \
				+ sin((x - y) * 0.43 + phase.y * 2.0) * 0.7
			if lush < 0.9:
				continue
			for i in (4 if lush > 1.5 else 2):
				out.append({
					"pos": Vector2(x + rng.randf(), y + (i + rng.randf()) / 4.0) * TILE_SIZE,
					"look": rng.randi() % 4, "flip": rng.randf() < 0.5})
	return out


static func _near_water(g: Array, x: int, y: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var yy := y + dy
			var xx := x + dx
			if yy >= 0 and yy < g.size() and xx >= 0 and xx < g[0].size():
				if g[yy][xx] == Tile.WATER:
					return true
	return false


func paint(g: Array) -> void:
	ground.clear()
	for y in g.size():
		for x in g[y].size():
			var c := Vector2i(x, y)
			if g[y][x] == Tile.WATER:
				ground.set_cell(c, 1, Vector2i(0, 0))
			else:
				ground.set_cell(c, 0, Vector2i(_grass_variant(x, y), 0))
	DualGrid.paint(water_layer, g, Tile.WATER)
	DualGrid.paint(soil_layer, g, Tile.DIRT)
	DualGrid.paint(path_layer, g, Tile.STONE)


static func _grass_variant(x: int, y: int) -> int:
	# Mostly plain grass, sometimes a variant with more detail.
	var n := (x * 73856093) ^ (y * 19349663)
	return posmod(n, 8)


## What kind of tile a cell is (Tile.GRASS etc).
func tile_at(cell: Vector2i) -> int:
	if cell.y < 0 or cell.y >= grid.size() or cell.x < 0 or cell.x >= grid[0].size():
		return Tile.WATER
	return grid[cell.y][cell.x]


## The closest water to `pos` within `reach` world pixels (the nearest
## point of a water cell), or Vector2.INF if there is none.
func nearest_water(pos: Vector2, reach: float) -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	var c0 := Vector2i((pos - Vector2.ONE * reach) / TILE_SIZE)
	var c1 := Vector2i((pos + Vector2.ONE * reach) / TILE_SIZE)
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			if tile_at(Vector2i(x, y)) != Tile.WATER:
				continue
			var cell_rect := Rect2(Vector2(x, y) * TILE_SIZE, Vector2.ONE * TILE_SIZE)
			var p := pos.clamp(cell_rect.position, cell_rect.end)
			var d := pos.distance_to(p)
			if d <= reach and d < best_d:
				best_d = d
				best = p
	return best


## True on dry ground inside the map (where a thrown boulder can rest).
func is_open_ground(pos: Vector2) -> bool:
	var cell := Vector2i((pos / TILE_SIZE).floor())
	return tile_at(cell) != Tile.WATER


func map_to_world(cell: Vector2i) -> Vector2:
	return ground.map_to_local(cell)
