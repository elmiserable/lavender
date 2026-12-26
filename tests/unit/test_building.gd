extends GutTest
## Checks what you can place in the base, what it costs and where it fits.

const World := preload("res://scripts/world.gd")
const SAVE := "user://test_building.json"
## A free spot in the clearing, and one that is forest until it's a village.
const FREE := Vector2(320, 200)
const VILLAGE := Vector2(152, 240)


func before_each():
	Progress.save_file = ""
	Progress.start_over()
	Progress.region = Regions.BASE


func after_each():
	Progress.save_file = ""
	Progress.start_over()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func _rich() -> void:
	Progress.people.assign(["forest"])
	for r in Progress.RESOURCES:
		Progress.bag[r] = 500


func _maker(at := FREE) -> Placed:
	_rich()
	return Progress.place(Placeables.MAKER, at)


func _rules() -> Placement:
	return Placement.new(RegionLayout.make_grid(Regions.BASE, Progress.paving), Progress.land, Progress.placed)


func _write(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _load(text: String) -> void:
	_write(text)
	Progress.save_file = SAVE
	Progress.load_game()
	Progress.save_file = ""


# --- costs and what comes first ---

func test_costs():
	var cost := func(kind: String) -> Dictionary: return Placeables.get_def(kind)["cost"]
	assert_eq(cost.call("decoration_maker"), {"wood": 9})
	assert_eq(cost.call("paving"), {})
	assert_eq(cost.call("fence"), {"wood": 1})
	assert_eq(cost.call("bench"), {"wood": 2})
	assert_eq(cost.call("lantern"), {"wood": 1, "metal": 1})
	assert_eq(cost.call("statue"), {"stone": 6})
	assert_eq(BaseLand.SIZES[1]["cost"], {"wood": 12, "stone": 12})
	assert_eq(BaseLand.SIZES[2]["cost"], {"stone": 18, "clay": 12, "metal": 12})


func test_the_decoration_maker_needs_its_person_and_wood():
	Progress.bag["wood"] = 50
	assert_eq(Progress.locked(Placeables.MAKER), "First find the person in the Forest")
	assert_null(Progress.place(Placeables.MAKER, FREE))
	Progress.people.assign(["forest"])
	Progress.bag["wood"] = 4
	assert_eq(Progress.locked(Placeables.MAKER), "Needs 5 wood more")
	Progress.bag["wood"] = 10
	assert_false(Progress.is_open("lake"))
	assert_not_null(Progress.place(Placeables.MAKER, FREE))
	assert_eq(Progress.bag["wood"], 1)
	assert_true(Progress.is_open("lake"), "and it opens the next place")
	assert_eq(Progress.locked(Placeables.MAKER), "Already built")


func test_decorations_need_the_maker_and_give_everything_back():
	Progress.bag.merge({"wood": 40, "metal": 1, "stone": 6}, true)
	for kind in ["paving", "fence", "bench", "lantern", "statue"]:
		assert_eq(Progress.locked(kind), "First build the decoration maker", kind)
	_maker()
	var before := Progress.bag.duplicate()
	for kind in ["fence", "bench", "lantern", "statue"]:
		var thing := Progress.place(kind, Vector2(400, 200))
		assert_not_null(thing, kind)
		assert_ne(Progress.bag, before, kind)
		assert_true(Progress.remove(thing))
		assert_eq(Progress.bag, before, "%s gives back all it cost" % kind)
		assert_false(Progress.remove(thing), "only once")


func test_a_building_can_be_moved_but_not_removed():
	var maker := _maker()
	assert_false(Progress.remove(maker))
	Progress.move(maker, Vector2(400, 200))
	assert_eq(maker.at, Vector2(400, 200))


func test_clearing_forest_twice():
	_rich()
	assert_eq(Progress.land_locked(), "First build the decoration maker")
	assert_false(Progress.clear_forest())
	_maker()
	assert_false(Progress.is_open("hills"))
	assert_true(Progress.clear_forest())
	assert_true(Progress.is_open("hills"), "a village opens the hills")
	assert_eq(Progress.bag["stone"], 488)
	Progress.bag["clay"] = 2
	assert_eq(Progress.land_locked(), "Needs 10 clay more")
	Progress.bag["clay"] = 12
	assert_true(Progress.clear_forest())
	assert_false(Progress.clear_forest(), "that is all the land")
	assert_eq(Progress.next_step(), {})


func test_a_removed_ruin_can_be_put_back():
	assert_eq(Progress.locked("ruin7"), "None left")
	var ruin: Placed = Progress.placed.filter(func(p): return p.kind == "ruin7")[0]
	assert_true(Progress.remove(ruin))
	assert_eq(Progress.locked("ruin7"), "")
	assert_not_null(Progress.place("ruin7", FREE))
	assert_eq(Progress.locked("ruin7"), "None left")


func test_the_base_fills_up():
	_maker()
	while Progress.placed.size() < Progress.MAX_PLACED:
		Progress.placed.append(Placed.create("fence", FREE))
	assert_eq(Progress.locked("bench"), "The base is full")
	assert_eq(Progress.locked("paving"), "")


# --- saving ---

func test_everything_is_saved():
	Progress.save_file = SAVE
	_maker()
	Progress.place("bench", Vector2(408, 200))
	Progress.clear_forest()
	Progress.pave(Vector2i(16, 9), true)
	Progress.pave(Vector2i(17, 9), true)
	Progress.pave(Vector2i(17, 9), false)
	await wait_process_frames(2)
	var bag := Progress.bag.duplicate()
	var many := Progress.placed.size()
	Progress.save_file = ""
	Progress.start_over()
	Progress.save_file = SAVE
	Progress.load_game()
	assert_eq(Progress.bag, bag)
	assert_eq(Progress.people, ["forest"] as Array[String])
	assert_eq(Progress.land, 1)
	assert_eq(Progress.opened, ["lake", "hills"] as Array[String])
	assert_eq(Progress.placed.size(), many)
	assert_eq(Progress.placed[-1].kind, "bench")
	assert_eq(Progress.placed[-1].at, Vector2(408, 200))
	assert_eq(Progress.paving, {Vector2i(16, 9): true}, "laid and lifted again is no change")


func test_old_houses_come_back_as_resources():
	_load('{"version": 2, "bag": {"wood": 1, "stone": 2, "clay": 0, "metal": 3}, "people": ["forest", "lake"], "built": ["house_wood", "house_stone"]}')
	assert_eq(Progress.bag, {"wood": 16, "stone": 14, "clay": 6, "metal": 3})
	assert_eq(Progress.people, ["forest", "lake"] as Array[String])
	assert_true(Progress.is_open("lake"))
	assert_true(Progress.is_open("hills"), "places stay open")
	assert_eq(Progress.land, 0)
	assert_eq(Progress.placed.size(), BaseLand.RUINS.size(), "only ruins stand there")


func test_all_three_houses_come_back():
	_load('{"version": 2, "bag": {}, "people": ["forest", "lake", "hills"], "built": ["house_wood", "house_stone", "house_big"]}')
	assert_eq(Progress.bag, {"wood": 24, "stone": 30, "clay": 12, "metal": 6})


## Progress from before there were people isn't lost.
func test_a_save_from_before_there_were_people():
	_load('{"version": 1, "bag": {"wood": 2, "stone": 4}, "missions": {"forest": 9, "lake": 3}, "built": ["house_wood"]}')
	assert_eq(Progress.people, ["forest"] as Array[String])
	assert_eq(Progress.bag, {"wood": 11, "stone": 4, "clay": 0, "metal": 0})
	assert_true(Progress.is_open("lake"))


func test_a_broken_save_does_no_harm():
	for text in ["{oops", "[]", '{"bag": 3, "people": 7, "built": "x", "placed": 4, "paving": {}, "land": "big", "opened": 1}']:
		_load(text)
		assert_eq(Progress.bag, {"wood": 0, "stone": 0, "clay": 0, "metal": 0})
		assert_eq(Progress.placed.size(), BaseLand.RUINS.size())
	_load('{"version": 3, "bag": {"wood": -5, "stone": [1]}, "people": ["moon", 4, "lake", "lake"], "opened": ["moon", "lake"], "land": 99,'
		+ '"placed": [["castle", 320, 200], ["bench", 320, 200], ["bench", 320, 200], ["bench", -900, 1e12], ["bench", "a", null],'
		+ '["decoration_maker", 400, 200], ["decoration_maker", 440, 280], ["paving", 320, 240], "bench", ["bench", 322.4, 239]],'
		+ '"paving": [[16, 9, 1], [1], "x"]}')
	assert_eq(Progress.people, ["lake"] as Array[String])
	assert_eq(Progress.opened, ["lake"] as Array[String])
	assert_eq(Progress.land, 2)
	assert_eq(Progress.placed.map(func(p): return [p.kind, p.at]),
		[["bench", Vector2(320, 200)], ["decoration_maker", Vector2(400, 200)], ["bench", Vector2(320, 240)]])
	assert_eq(Progress.paving, {Vector2i(16, 9): true})


# --- the land ---

func test_the_land_grows_and_the_forest_steps_back():
	var g := RegionLayout.make_grid(Regions.BASE)
	var before := []
	for land in 3:
		var trees := BaseLand.plan_trees(g, land)
		assert_eq(trees, BaseLand.plan_trees(g, land), "always the same")
		for t in trees:
			assert_false(BaseLand.area_px(land).has_point(t["pos"]))
			if land > 0:
				assert_true(before.has(t), "no tree turns up somewhere new")
		assert_true(land == 0 or trees.size() < before.size())
		before = trees
		if land > 0:
			assert_true(BaseLand.SIZES[land]["area"].encloses(BaseLand.SIZES[land - 1]["area"]))
	var water := func(land: int) -> int:
		var n := 0
		var a: Rect2i = BaseLand.SIZES[land]["area"]
		for y in range(a.position.y, a.end.y):
			for x in range(a.position.x, a.end.x):
				n += int(g[y][x] == World.Tile.WATER)
		return n
	assert_eq(water.call(0), 0, "no lake in the clearing")
	assert_gt(water.call(1), 10, "the village reaches the lake")


func test_every_ruin_has_its_place():
	for land in 3:
		Progress.land = land
		var rules := _rules()
		for p: Placed in Progress.placed:
			if BaseLand.area_px(land).has_point(p.at):
				assert_eq(rules.problem(p.kind, p.at, p), "", "%s at %s, size %d" % [p.kind, p.at, land])


# --- what fits ---

func test_what_fits_where():
	_maker(Vector2(400, 200))
	Progress.land = 1
	var rules := _rules()
	assert_eq(rules.problem("bench", FREE), "")
	assert_eq(rules.problem("bench", Vector2(400, 192)), "Something is in the way")
	assert_eq(rules.problem("bench", Vector2(360, 214)), "The map table stands here")
	assert_eq(rules.problem("bench", Vector2(360, 248)), "You arrive here")
	assert_eq(rules.problem("bench", Vector2(80, 80)), "Still forest")
	assert_eq(rules.problem("bench", Vector2(544, 330)), "That's in the water")
	assert_eq(rules.problem("paving", Vector2(544, 330)), "That's in the water")
	assert_eq(rules.problem("paving", Vector2(80, 80)), "Still forest")
	assert_eq(rules.problem("paving", Vector2(400, 192)), "", "paving goes under everything")
	assert_eq(rules.problem("bench", Vector2(400, 208)), "That blocks a door")


func test_moving_something_a_little():
	var maker := _maker()
	assert_eq(_rules().problem(maker.kind, FREE + Vector2(8, 0), maker), "", "it isn't in its own way")
	assert_eq(_rules().problem("bench", FREE), "Something is in the way")


## A door can also be shut off bit by bit, far from it.
func test_the_last_fence_around_a_door_is_refused():
	Progress.placed.clear()
	_maker(Vector2(272, 176))
	var ring := []
	for x in range(14, 21):
		ring.append(Vector2(x, 12))
	for y in range(11, 8, -1):
		ring.append(Vector2(20, y))
	for x in range(20, 13, -1):
		ring.append(Vector2(x, 8))
	for y in range(9, 12):
		ring.append(Vector2(14, y))
	var refused := []
	for at in ring:
		at = at * 16.0 + Vector2(8, 8)
		var why := _rules().problem("fence", at)
		if why == "":
			assert_not_null(Progress.place("fence", at))
		else:
			refused.append([at, why])
	assert_eq(refused.size(), 1, str(refused))
	assert_eq(refused[0], [Vector2(232, 184), "That blocks a door"])


func test_a_building_cannot_go_into_a_closed_yard():
	_maker(Vector2(440, 280))
	for x in range(280, 393, 16):
		Progress.place("fence", Placeables.snap("fence", Vector2(x, 112)))
		Progress.place("fence", Placeables.snap("fence", Vector2(x, 192)))
	for y in range(128, 192, 16):
		Progress.place("fence", Placeables.snap("fence", Vector2(280, y)))
		Progress.place("fence", Placeables.snap("fence", Vector2(392, y)))
	var maker: Placed = Progress.placed.filter(func(p): return p.kind == Placeables.MAKER)[0]
	assert_eq(_rules().problem(maker.kind, Vector2(336, 168), maker), "The door can't be reached")
	assert_eq(_rules().problem("bench", Vector2(336, 160)), "", "a bench there is fine")


func test_free_ground_near_a_point():
	_maker()
	var rules := _rules()
	var at := rules.free_spot(FREE + Vector2(0, -10))
	assert_gt(at.y, FREE.y, "in front of the wall, not in it")
	assert_lt(at.distance_to(FREE), 60.0)
	assert_eq(rules.free_spot(Vector2(400, 240)).distance_to(Vector2(400, 240)) < 9.0, true, "free ground stays")


# --- in the world ---

var main: Node2D
var base: BaseBuilder


func _enter() -> void:
	main = add_child_autofree(load("res://scenes/main.tscn").instantiate())
	base = main.get_node("BaseBuilder")
	await wait_physics_frames(2)


func test_the_base_starts_as_a_ruin():
	await _enter()
	assert_eq(base.nodes.size(), BaseLand.RUINS.size())
	assert_eq(get_tree().get_nodes_in_group("townspeople").size(), 0)
	assert_eq(main.tile_at(Vector2i(22, 15)), World.Tile.STONE, "old paving where you arrive")
	assert_true(base.rules().can_walk_to(main.player.position))


func test_a_building_goes_up_around_nobody():
	await _enter()
	_rich()
	main.player.global_position = Vector2(320, 190)
	assert_eq(base.place(Placeables.MAKER, Vector2(322, 203)), "")
	var thing: Placed = Progress.placed[-1]
	assert_eq(thing.at, Vector2(320, 200), "on half a tile")
	assert_eq(base.nodes[thing][0].position, thing.at)
	base.free_player()
	assert_true(base.rules().can_walk_to(main.player.global_position), "he isn't inside the walls")
	assert_lt(main.player.global_position.distance_to(Vector2(320, 190)), 40.0)
	assert_eq(base.place(Placeables.MAKER, Vector2(400, 280)), "Already built")
	assert_eq(base.move(thing, Vector2(408, 272)), "")
	assert_eq(base.nodes[thing][0].position, Vector2(408, 272))
	assert_eq(base.thing_at(Vector2(408, 240)), thing)
	assert_null(base.thing_at(Vector2(320, 180)))


func test_fences_join_up_and_come_apart():
	await _enter()
	_maker(Vector2(400, 280))
	for x in [280, 296, 312]:
		assert_eq(base.place("fence", Vector2(x, 184)), "")
	assert_eq(base.place("fence", Vector2(312, 200)), "")
	var kinds := func() -> Array:
		var out := []
		for t: Placed in base.nodes:
			if t.kind == "fence":
				for n in base.nodes[t]:
					out.append(n.kind)
		out.sort()
		return out
	assert_eq(kinds.call(), ["fence_h", "fence_h", "fence_post", "fence_post", "fence_post", "fence_post", "fence_v"])
	assert_true(base.remove(base.thing_at(Vector2(297, 180))))
	assert_eq(kinds.call(), ["fence_post", "fence_post", "fence_post", "fence_v"])


func test_paving_comes_and_goes():
	await _enter()
	var cell := Vector2i(18, 8)
	var was: int = main.tile_at(cell)
	var paved := was == World.Tile.STONE
	assert_true(base.pave(cell, not paved))
	assert_ne(main.tile_at(cell), was)
	assert_false(base.pave(cell, not paved), "nothing left to do")
	for y in range(cell.y - 1, cell.y + 3):
		for x in range(cell.x - 1, cell.x + 3):
			var c := Vector2i(x, y)
			var atlas: Vector2i = main.path_layer.get_cell_atlas_coords(c)
			var source: int = main.path_layer.get_cell_source_id(c)
			var other := TileMapLayer.new()
			other.tile_set = main.path_layer.tile_set
			DualGrid.paint(other, main.grid, World.Tile.STONE)
			assert_eq([source, atlas], [other.get_cell_source_id(c), other.get_cell_atlas_coords(c)], "as if painted whole")
			other.free()
	assert_true(base.pave(cell, paved))
	assert_eq(Progress.paving, {}, "back to how it was")


func test_plants_make_way_and_come_back():
	await _enter()
	var plants: Array = main.entities.get_children().filter(func(n): return n is Prop and n.sprite.visible \
		and PropLibrary.get_def(n.kind).get("plant", false) and base.rules().area.grow(-24).has_point(n.position) \
		and base.rules().problem("statue", Placeables.snap("statue", n.position)) == "")
	assert_gt(plants.size(), 5)
	var plant: Prop = plants[0]
	_maker(Vector2(-500, -500))
	var cell := Vector2i((plant.position / 16.0).floor())
	base.pave(cell, true)
	assert_false(plant.sprite.visible)
	base.pave(cell, false)
	assert_true(plant.sprite.visible)


func test_the_forest_is_a_wall_until_it_is_cleared():
	await _enter()
	_maker(Vector2(400, 200))
	var player: Player = main.player
	player.global_position = Vector2(216, 208)
	Input.action_press("move_left")
	await wait_physics_frames(40)
	assert_gt(player.global_position.x, 208.0, "no way through")
	var trees: int = base._trees.size()
	assert_eq(base.clear_forest(), "")
	assert_lt(base._trees.size(), trees)
	await wait_physics_frames(40)
	Input.action_release("move_left")
	assert_lt(player.global_position.x, 200.0, "now there is")


func test_the_whole_base_stands_there_again_after_a_trip():
	_maker(Vector2(400, 200))
	Progress.place("bench", FREE)
	Progress.clear_forest()
	Progress.pave(Vector2i(16, 17), true)
	await _enter()
	assert_eq(base.nodes.size(), Progress.placed.size())
	assert_eq(main.tile_at(Vector2i(16, 17)), World.Tile.STONE)
	assert_eq(get_tree().get_nodes_in_group("townspeople").size(), 1)
