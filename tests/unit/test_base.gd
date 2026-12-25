extends GutTest
## Checks the base, the world map, the people, building and saving, and walks
## the whole loop with a keyboard, a controller and touches.

const World := preload("res://scripts/world.gd")
const SAVE := "user://test_progress.json"

var main: Node2D
var player: Player


func before_each():
	Progress.save_file = ""
	Progress.start_over()
	Progress.region = Regions.BASE
	main = null


func after_each():
	for key in [KEY_E, KEY_D, KEY_ESCAPE]:
		_key(key, false)
	for b in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_DPAD_RIGHT]:
		_button(b, false)
	Input.flush_buffered_events()
	get_tree().paused = false
	if is_instance_valid(main):
		main.free()
	Progress.save_file = ""
	Progress.start_over()
	Progress.region = Regions.BASE
	GameInput.aim_mode = GameInput.AimMode.MOUSE
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func _enter(region: String) -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.region = region
	add_child(main)
	player = main.player
	await wait_physics_frames(2)


func _key(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	Input.parse_input_event(e)


func _button(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


func _tap_key(key: Key) -> void:
	_key(key, true)
	await wait_process_frames(4)
	_key(key, false)
	await wait_process_frames(4)


func _tap_button(button: JoyButton) -> void:
	_button(button, true)
	await wait_process_frames(4)
	_button(button, false)
	await wait_process_frames(4)


func _tap_at(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 5
		e.position = pos
		e.pressed = down
		get_viewport().push_input(e, true)
		await wait_process_frames(4)


# --- the places ---

func test_every_place_can_be_built_and_is_repeatable():
	for id in Regions.ORDER:
		if id == Regions.PRACTICE:
			continue
		var g := RegionLayout.make_grid(id)
		var start: Vector2i = Regions.get_def(id)["start"]
		assert_ne(g[start.y][start.x], World.Tile.WATER, "%s: you arrive on land" % id)
		for x in g[0].size():
			assert_eq(g[0][x], World.Tile.WATER)
			assert_eq(g[-1][x], World.Tile.WATER)
		var a := RegionLayout.plan(id)
		assert_eq(a, RegionLayout.plan(id), "%s: always the same" % id)
		assert_gt(a.size(), 60, "%s is dressed" % id)


func test_what_you_came_for_can_be_reached():
	for id in ["forest", "lake", "hills"]:
		var g := RegionLayout.make_grid(id)
		var walkable := {}
		for c in RegionLayout.reachable(g, Regions.get_def(id)["start"]):
			walkable[c] = true
		var counts := {}
		for p in RegionLayout.plan(id):
			var kind: String = "guard" if p.get("guard", false) else p["kind"]
			counts[kind] = counts.get(kind, 0) + 1
			if kind in RegionLayout.GATHER.values() + ["hush", "person", "guard", "campfire"]:
				assert_true(walkable.has(Vector2i((p["pos"] / World.TILE_SIZE).floor())), "%s in %s" % [kind, id])
		assert_eq(counts.get("person", 0), 1, "one person in %s" % id)
		assert_eq(counts.get("guard", 0), Regions.get_def(id)["person"]["guards"], id)
		assert_eq(counts.get("hush", 0), Regions.get_def(id)["hush"], id)
		for key in RegionLayout.GATHER:
			assert_eq(counts.get(RegionLayout.GATHER[key], 0), Regions.get_def(id).get(key, 0), "%s in %s" % [key, id])


## Everything lies right beside its own element, on every trip.
func test_resources_lie_beside_their_element():
	for id in ["forest", "lake", "hills"]:
		var g := RegionLayout.make_grid(id)
		var plan := RegionLayout.plan(id)
		var winds := plan.filter(func(p): return p["kind"] == "wind")
		var fires := plan.filter(func(p): return p["kind"] == "campfire")
		for p in plan:
			var at: Vector2 = p["pos"]
			match p["kind"]:
				"logs", "dead_tree":
					assert_true(winds.any(func(w): return Rect2(w["pos"], w["size"]).grow(-8.0).has_point(at)),
						"%s: %s stands in the wind" % [id, p["kind"]])
				"clay_lumps", "clay_bank":
					var c := Vector2i((at / World.TILE_SIZE).floor())
					assert_true(World._near_water(g, c.x, c.y) or World._near_water(g, c.x - 1, c.y)
						or World._near_water(g, c.x + 1, c.y) or World._near_water(g, c.x, c.y + 1)
						or World._near_water(g, c.x, c.y - 1), "%s: %s is at the water" % [id, p["kind"]])
				"ore_lumps", "ore_vein":
					assert_true(fires.any(func(f): return f["pos"].distance_to(at) < 52.0),
						"%s: %s is beside a fire" % [id, p["kind"]])


## What one trip to each place holds, by resource.
func _trip(id: String) -> Dictionary:
	var out := {}
	for p in RegionLayout.plan(id):
		var gives := {}
		if LooseBody.KINDS.has(p["kind"]):
			gives = LooseBody.KINDS[p["kind"]].get("gives", {})
		elif ResourceSource.KINDS.has(p["kind"]):
			gives = ResourceSource.KINDS[p["kind"]]["gives"]
		for r in gives:
			out[r] = out.get(r, 0) + gives[r]
	return out


func test_one_trip_holds_what_the_design_says():
	assert_eq(_trip("forest"), {"wood": 39})
	assert_eq(_trip("lake"), {"stone": 18, "clay": 24})
	assert_eq(_trip("hills"), {"stone": 36, "metal": 24})


## No dead ends: one thorough trip to each place pays for everything, and
## every place is open by the time it's needed.
func test_costs_can_be_met():
	assert_eq(Buildings.DATA["house_wood"]["cost"], {"wood": 9})
	assert_eq(Buildings.DATA["house_stone"]["cost"], {"wood": 6, "stone": 12, "clay": 6})
	assert_eq(Buildings.DATA["house_big"]["cost"], {"wood": 9, "stone": 18, "clay": 6, "metal": 6})
	for b in Buildings.ORDER:
		var id: String = Buildings.DATA[b]["person"]
		assert_true(Progress.is_open(id), "%s is open by the time you need it" % id)
		var trip := _trip(id)
		for r in trip:
			Progress.bag[r] += trip[r]
		Progress.people.append(id)
		assert_true(Progress.build(b), b)


func test_a_spot_names_only_what_is_missing():
	Progress.people.append("lake")
	Progress.bag.merge({"wood": 6, "stone": 5}, true)
	assert_eq(Buildings.missing_text("house_stone"), "7 stone, 6 clay")
	assert_eq(BaseBuilder.plot_text("house_stone"), "Stone house: still needs 7 stone, 6 clay")
	Progress.bag.merge({"stone": 12, "clay": 6}, true)
	assert_eq(Buildings.missing_text("house_stone"), "")


# --- progress ---

func test_building_needs_its_person_and_resources():
	Progress.bag["wood"] = 50
	assert_false(Progress.build("house_wood"), "person first")
	Progress.bag["wood"] = 0
	Progress.region = "forest"
	watch_signals(Progress)
	Progress.find_person()
	Progress.find_person()
	assert_signal_emit_count(Progress, "person_found", 1, "only once")
	assert_eq(Progress.people, ["forest"] as Array[String])
	assert_false(Progress.build("house_wood"), "resources too")
	Progress.add_resource("wood", 12)
	assert_false(Progress.is_open("lake"))
	assert_true(Progress.build("house_wood"))
	assert_eq(Progress.bag["wood"], 3)
	assert_true(Progress.is_open("lake"), "and it opens the next place")
	assert_false(Progress.build("house_wood"), "only once")


func test_saving_and_loading():
	Progress.save_file = SAVE
	Progress.region = "forest"
	Progress.find_person()
	Progress.add_resource("wood", 12)
	Progress.build("house_wood")
	await wait_process_frames(2)
	Progress.save_file = ""
	Progress.start_over()
	Progress.save_file = SAVE
	Progress.load_game()
	assert_eq(Progress.bag, {"wood": 3, "stone": 0, "clay": 0, "metal": 0})
	assert_eq(Progress.built, ["house_wood"] as Array[String])
	assert_true(Progress.has_found("forest"))


## Progress from before there were people isn't lost.
func test_an_old_save_keeps_finished_missions():
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string('{"version": 1, "bag": {"wood": 2, "stone": 4}, "missions": {"forest": 9, "lake": 3}, "built": ["house_wood"]}')
	f.close()
	Progress.save_file = SAVE
	Progress.load_game()
	assert_eq(Progress.people, ["forest"] as Array[String])
	assert_eq(Progress.built, ["house_wood"] as Array[String])
	assert_eq(Progress.bag, {"wood": 2, "stone": 4, "clay": 0, "metal": 0}, "from before clay and metal")


func test_a_broken_save_does_no_harm():
	for text in ["{oops", "[]", '{"bag": 3, "people": ["moon", 4, "lake", "lake"], "built": ["castle", "house_wood"]}']:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		Progress.save_file = SAVE
		Progress.load_game()
		Progress.save_file = ""
	assert_eq(Progress.bag, {"wood": 0, "stone": 0, "clay": 0, "metal": 0})
	assert_eq(Progress.built, ["house_wood"] as Array[String], "unknown buildings are left out")
	assert_eq(Progress.people, ["lake"] as Array[String])


# --- in the game ---

func test_the_base_starts_empty_and_a_house_goes_up():
	await _enter(Regions.BASE)
	var base: BaseBuilder = main.get_node("BaseBuilder")
	assert_eq(base.plots.size(), 3)
	player.global_position = BaseBuilder.door_of("house_wood") + Vector2(0, 12)
	await wait_physics_frames(2)
	assert_string_contains(player.in_reach.prompt(), "first find the person in the Forest")
	assert_false(player.in_reach.can_use())
	Progress.people.append("forest")
	Progress.bag["wood"] = 9
	player.global_position = BaseBuilder.door_of("house_wood") + Vector2(0, -8)
	await wait_physics_frames(2)
	assert_string_contains(player.in_reach.prompt(), "Build wooden house")
	await _tap_key(KEY_E)
	assert_eq(Progress.built, ["house_wood"] as Array[String])
	assert_eq(base.plots.size(), 2)
	assert_gt(player.global_position.y, BaseBuilder.door_of("house_wood").y, "he isn't inside the walls")
	assert_eq(main.tile_at(Vector2i(10, 15)), World.Tile.STONE, "with a path to it")


func test_breaking_logs_gives_wood():
	await _enter("forest")
	var logs: Array = get_tree().get_nodes_in_group("loose").filter(func(b): return b.kind == "logs")
	assert_eq(logs.size(), 7)
	player.global_position = logs[0].global_position + Vector2(0, 14)
	logs[0].hurt(99.0, Vector2.RIGHT, Elements.AIR)
	await wait_seconds(1.6)
	assert_eq(Progress.bag["wood"], 3)


func test_clearing_the_hush_around_someone_frees_them():
	await _enter("forest")
	var guards := get_tree().get_nodes_in_group("guards")
	assert_eq(guards.size(), 3)
	var special: HushEnemy = get_tree().get_first_node_in_group("special_hush")
	assert_false(special.is_in_group("targets"), "attacks pass the person by")
	for t in get_tree().get_nodes_in_group("targets"):
		if t is HushEnemy and t not in guards:
			t.take_hit(99.0, Vector2.ZERO, Elements.EARTH)
	assert_string_contains(GoalPanel.goal_text(), "0 / 3", "Hush elsewhere don't count")
	guards[0].take_hit(99.0, Vector2.ZERO, Elements.EARTH)
	guards[1].burn_hurt(99.0)
	assert_string_contains(GoalPanel.goal_text(), "2 / 3")
	assert_false(Progress.has_found("forest"))
	var at := special.position
	guards[2].take_hit(99.0, Vector2.ZERO, Elements.EARTH)
	await wait_process_frames(2)
	assert_true(Progress.has_found("forest"))
	var people := get_tree().get_nodes_in_group("townspeople")
	assert_eq(people.size(), 1)
	assert_almost_eq(people[0].position, at, Vector2(8, 8))
	main.free()
	await _enter("forest")
	assert_eq(get_tree().get_nodes_in_group("special_hush").size(), 0, "they are gone from there")
	assert_eq(get_tree().get_nodes_in_group("guards").size(), 0)


func test_people_wait_in_the_base():
	await _enter(Regions.BASE)
	assert_eq(get_tree().get_nodes_in_group("townspeople").size(), 0, "empty at first")
	main.free()
	Progress.people.assign(["forest", "lake"])
	Progress.built.append("house_wood")
	await _enter(Regions.BASE)
	var people := get_tree().get_nodes_in_group("townspeople")
	assert_eq(people.size(), 2)
	player.global_position = people[0].global_position + Vector2(30, 0)
	await wait_process_frames(3)
	assert_eq(people[0]._sector, 2, "turns to look at you")


## Open the table's map and travel, from each device.
func test_travel_with_every_device():
	for how in ["keyboard", "controller", "touch"]:
		await _enter(Regions.BASE)
		watch_signals(main)
		var tc: Control = main.get_node("UI/TouchControls")
		var stance_before: String = player.get_node("Combat").stance
		player.global_position = main.get_node("Entities/MapSpot").global_position + Vector2(0, 16)
		await wait_physics_frames(3)
		assert_not_null(player.in_reach, "at the table")
		match how:
			"keyboard":
				await _tap_key(KEY_E)
			"controller":
				await _tap_button(JOY_BUTTON_A)
			"touch":
				tc.visible = true
				tc.touch_down(2, tc.use_center())
				await wait_physics_frames(2)
				await wait_process_frames(3)
		assert_true(main.world_map.visible, "%s: the map is open" % how)
		assert_true(get_tree().paused, how)
		assert_false(tc.visible, "the touch buttons make way")
		assert_false(Input.is_action_pressed("interact"), "%s: nothing stays pressed" % how)
		assert_false(player.is_dashing(), "%s: it opens the map instead of dashing" % how)
		assert_eq(player.get_node("Combat").stance, stance_before, "and the stance stays")
		assert_eq(main.world_map.selected, 0, "starts on the forest")
		match how:
			"keyboard":
				await _tap_key(KEY_E)
			"controller":
				await _tap_button(JOY_BUTTON_A)
			"touch":
				await _tap_at(main.world_map.pin_at("forest"))
				await _tap_at(main.world_map.go_rect().get_center())
		assert_false(main.world_map.visible, "%s: it goes" % how)
		get_tree().paused = false  # or this wait would stand still too
		await wait_seconds(0.7)
		assert_signal_emitted_with_parameters(main, "left", ["forest"])
		assert_false(get_tree().paused, how)
		clear_signal_watcher()  # it can loop forever over a freed object
		main.free()
		Progress.region = Regions.BASE


func test_closed_places_stay_closed():
	await _enter(Regions.BASE)
	watch_signals(main)
	main.world_map.open()
	await wait_process_frames(2)
	await _tap_key(KEY_D)
	assert_eq(main.world_map.entries[main.world_map.selected], "lake")
	assert_string_contains(" ".join(WorldMap.details("lake")), "Opens when you build the wooden house")
	await _tap_key(KEY_E)
	assert_true(main.world_map.visible)
	assert_signal_not_emitted(main, "left")


## Closing with B must not also set off B's attack.
func test_closing_the_map_does_not_attack():
	await _enter(Regions.BASE)
	main.world_map.open()
	await wait_process_frames(3)
	_button(JOY_BUTTON_B, true)
	await wait_process_frames(4)
	assert_false(main.world_map.visible)
	assert_true(get_tree().paused, "waits for the button to be let go")
	_button(JOY_BUTTON_B, false)
	await wait_process_frames(4)
	assert_false(get_tree().paused)
	await wait_physics_frames(2)
	assert_eq(player.get_node("Combat").cooldown_left, 0.0)


func test_space_still_dashes_beside_the_table():
	await _enter(Regions.BASE)
	await wait_physics_frames(2)
	assert_true(player.try_dash(Vector2.DOWN))


func test_the_way_home():
	await _enter("forest")
	watch_signals(main)
	player.global_position = main.get_node("Entities/MapSpot").global_position + Vector2(0, 12)
	await wait_physics_frames(2)
	assert_eq(player.in_reach.prompt(), "Go home")
	await _tap_key(KEY_E)
	await wait_seconds(0.7)
	assert_signal_emitted_with_parameters(main, "left", [Regions.BASE])


func test_starting_over_asks_twice():
	await _enter(Regions.BASE)
	Progress.bag["wood"] = 7
	main.world_map.open()
	main.world_map.select(main.world_map.entries.size() - 1)
	main.world_map.confirm()
	assert_eq(Progress.bag["wood"], 7, "once isn't enough")
