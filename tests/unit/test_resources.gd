extends GutTest
## Checks the rule for gathering: every resource gives in to its own element
## and to nothing else.

const PILES := {"logs": "air", "stones": "earth", "clay_lumps": "water", "ore_lumps": "fire"}
const SOURCES := {"dead_tree": "air", "rock_face": "earth", "clay_bank": "water", "ore_vein": "fire"}
const GIVES := {"air": "wood", "earth": "stone", "water": "clay", "fire": "metal"}

var home: Node2D


func before_each():
	Progress.save_file = ""
	Progress.start_over()
	home = Node2D.new()
	add_child_autofree(home)


func after_each():
	Progress.start_over()


func _pile(kind: String, at := Vector2.ZERO) -> LooseBody:
	var b := LooseBody.create(kind)
	b.position = at
	home.add_child(b)
	return b


func _source(kind: String, at := Vector2.ZERO) -> ResourceSource:
	var s := ResourceSource.create(kind)
	s.position = at
	home.add_child(s)
	return s


## What the blobs lying around are worth, by resource.
func _dropped() -> Dictionary:
	await wait_process_frames(2)
	var out := {}
	for d: ResourceDrop in get_tree().get_nodes_in_group("drops"):
		if home.is_ancestor_of(d):
			if d.worth > 0:
				out[d.resource] = out.get(d.resource, 0) + d.worth
			d.free()
	return out


func test_piles_give_only_to_their_element():
	for kind in PILES:
		var b := _pile(kind)
		assert_eq(b.needs(), PILES[kind])
		var before := b.health
		for e in Elements.ORDER:
			if e != PILES[kind]:
				assert_false(b.hurt(99.0, Vector2.RIGHT, e), "%s, %s" % [kind, e])
		assert_eq(b.health, before, "%s: the wrong element leaves no mark" % kind)
		assert_true(b.hurt(99.0, Vector2.RIGHT, PILES[kind]), kind)
		assert_eq(await _dropped(), {GIVES[PILES[kind]]: 3}, kind)


func test_sources_give_only_to_their_element_and_only_once():
	for kind in SOURCES:
		var s := _source(kind)
		assert_eq(s.needs(), SOURCES[kind])
		for e in Elements.ORDER:
			if e != SOURCES[kind]:
				assert_false(s.work(e, 99.0), "%s, %s" % [kind, e])
		assert_eq(s.stage(), 0, "%s: the wrong element leaves no mark" % kind)
		assert_true(s.work(SOURCES[kind], 99.0), kind)
		assert_false(s.work(SOURCES[kind], 99.0), "%s: done is done" % kind)
		assert_eq(await _dropped(), {GIVES[SOURCES[kind]]: 6}, kind)


## Three ordinary hits, and each one shows.
func test_a_source_takes_three_hits():
	var hits := {"dead_tree": Elements.AIR, "rock_face": Elements.EARTH_SLAM,
		"clay_bank": Elements.WATER, "ore_vein": Elements.FIRE}
	for kind in hits:
		var s := _source(kind)
		var damage: float = Elements.stats(hits[kind])["damage"]
		for i in 2:
			assert_false(s.work(SOURCES[kind], damage))
			assert_eq(s.stage(), i + 1, kind)
		assert_true(s.work(SOURCES[kind], damage), kind)
	await _dropped()


func test_the_wrong_element_shakes_the_sign():
	var b := _pile("logs")
	b.hurt(5.0, Vector2.RIGHT, Elements.EARTH)
	assert_true(b.need_sign.is_shaking())
	var s := _source("ore_vein")
	s.work(Elements.WATER, 5.0)
	assert_true(s.need_sign.is_shaking())


func test_burnt_logs_are_lost():
	var b := _pile("logs")
	b.ignite()
	b.burn_left = 0.01
	await wait_physics_frames(3)
	assert_false(is_instance_valid(b))
	assert_eq(await _dropped(), {})


func test_crates_still_break_with_anything():
	assert_true(_pile("crate").hurt(99.0, Vector2.RIGHT, Elements.WATER))
	assert_true(_pile("crate").hurt(99.0))


func test_gusts_and_slams_reach_sources():
	var tree := _source("dead_tree", Vector2(40, 0))
	var rock := _source("rock_face", Vector2(40, 20))
	Forces.cone(get_tree(), Elements.AIR, Vector2(0, -14), Vector2.ZERO, Vector2.RIGHT, 72.0, 70.0, 1.0)
	assert_eq(tree.stage(), 1)
	assert_eq(rock.stage(), 0)
	Forces.blast(get_tree(), Elements.EARTH, Vector2(0, 10), 40.0, 2.0)
	assert_eq(tree.stage(), 1)
	assert_eq(rock.stage(), 1)


func test_bolts_work_piles_and_sources():
	for kind in ["clay_bank", "ore_vein", "clay_lumps", "ore_lumps", "rock_face"]:
		var thing: Node2D = _source(kind, Vector2(60, 4)) if SOURCES.has(kind) else _pile(kind, Vector2(60, 4))
		await wait_physics_frames(2)
		var p := Projectile.create(Elements.EARTH_PEBBLE if thing.needs() == "earth" else thing.needs(),
			Vector2(0, -8), Vector2.RIGHT)
		p.height = 8.0
		p.damage = 99.0
		home.add_child(p)
		await wait_physics_frames(40)
		assert_eq(await _dropped(), {GIVES[PILES.get(kind, SOURCES.get(kind))]: 3 if PILES.has(kind) else 6}, kind)
		if is_instance_valid(thing):
			thing.free()


## The aim bends toward what this stance can gather, but enemies go first.
func test_aim_assist_finds_what_you_can_gather():
	var player := Node2D.new()
	home.add_child(player)
	var combat := PlayerCombat.new()
	player.add_child(combat)
	var clay := _source("clay_bank", Vector2(60, 10))
	var straight := Vector2.RIGHT
	assert_eq(combat.assisted(straight, 20.0), straight, "earth stance: nothing to gather here")
	combat.stance = Elements.WATER
	var to_clay := (clay.hit_center() - combat.origin()).normalized()
	assert_almost_eq(combat.assisted(straight, 20.0), to_clay, Vector2(0.01, 0.01))
	var foe := TrainingDummy.new()
	foe.position = Vector2(80, 0)
	home.add_child(foe)
	var to_foe: Vector2 = (foe.hit_center() - combat.origin()).normalized()
	assert_almost_eq(combat.assisted(straight, 20.0), to_foe, Vector2(0.01, 0.01), "enemies first")


# --- in the real game, from each device ---

func _press(how: String, tc: Control) -> void:
	for down in [true, false]:
		match how:
			"keyboard":
				var e := InputEventKey.new()
				e.physical_keycode = KEY_J
				e.keycode = KEY_J
				e.pressed = down
				Input.parse_input_event(e)
			"controller":
				var e := InputEventJoypadButton.new()
				e.button_index = JOY_BUTTON_X
				e.pressed = down
				Input.parse_input_event(e)
			"touch":
				if down:
					tc.touch_down(2, tc.slot_center("light"))
				else:
					tc.touch_up(2)
		await wait_physics_frames(2)


## Walk up to each big source, face it, and use nothing but the light attack.
func test_gather_everything_with_every_device():
	var places := {"dead_tree": "forest", "rock_face": "hills", "clay_bank": "lake", "ore_vein": "hills"}
	var devices := ["keyboard", "controller", "touch"]
	for kind in places:
		Progress.start_over()
		var main: Node2D = load("res://scenes/main.tscn").instantiate()
		main.region = places[kind]
		add_child(main)
		var tc: Control = main.get_node("UI/TouchControls")
		tc.visible = true
		var player: Player = main.player
		var combat: PlayerCombat = player.get_node("Combat")
		for t in get_tree().get_nodes_in_group("targets"):
			t.free()
		var all := get_tree().get_nodes_in_group("sources").filter(func(s): return s.kind == kind)
		assert_gte(all.size(), 2, kind)
		for i in 3:
			var how: String = devices[i]
			var s: ResourceSource = all[i] if i < all.size() else null
			if s == null:  # only two rock faces: bring another
				s = ResourceSource.create(kind)
				s.position = player.global_position + Vector2(0, 24)
				main.entities.add_child(s)
			GameInput.aim_mode = {"keyboard": GameInput.AimMode.KEYS, "controller": GameInput.AimMode.STICK,
				"touch": GameInput.AimMode.TOUCH}[how]
			combat.set_stance(s.needs())
			var spot := await _spot_beside(s, player, combat)
			assert_ne(spot, Vector2.INF, "%s: you can stand beside it with its element in reach" % kind)
			for n in 14:
				if is_instance_valid(s) and s.is_in_group("gather"):
					if not combat.has_source():  # a step too far: walk back
						player.global_position = spot
						await wait_physics_frames(2)
					player.facing = (s.hit_center() - combat.origin()).normalized()
					await _press(how, tc)
					await wait_physics_frames(26)
			assert_false(is_instance_valid(s) and s.is_in_group("gather"), "%s gathered by %s" % [kind, how])
			await wait_physics_frames(130)
			var got: Dictionary = ResourceSource.KINDS[kind]["gives"]
			for r in got:
				assert_gte(Progress.bag[r], got[r] * (i + 1), "%s flew into the bag, by %s" % [r, how])
			assert_eq(get_tree().get_nodes_in_group("drops").size(), 0, "nothing stays behind")
		main.free()
	GameInput.aim_mode = GameInput.AimMode.MOUSE


## Somewhere to stand next to `s` where the stance's element is in reach.
func _spot_beside(s: ResourceSource, player: Player, combat: PlayerCombat) -> Vector2:
	for d: float in [30.0, 38.0, 46.0]:
		for a in 12:
			var at: Vector2 = s.global_position + Vector2.from_angle(TAU * a / 12.0) * d
			var q := PhysicsPointQueryParameters2D.new()
			q.position = at
			q.collision_mask = Layers.SOLID | Layers.WATER_EDGE
			if not player.get_world_2d().direct_space_state.intersect_point(q, 1).is_empty():
				continue
			player.global_position = at
			await wait_physics_frames(2)
			combat.refresh_available()
			if combat.has_source():
				return at
	return Vector2.INF


func test_the_fires_in_the_hills_come_back():
	var fires := RegionLayout.plan("hills").filter(func(p): return p["kind"] == "campfire")
	assert_eq(fires.size(), 2)
	var fire := Campfire.new()
	add_child_autofree(fire)
	fire.soak()
	assert_false(fire.is_lit())
	fire._process(Campfire.RELIGHT_TIME + 0.1)
	assert_true(fire.is_lit(), "you can never run out of fire")


func test_a_boulder_smashes_right_through():
	for kind in ["stones", "rock_face"]:
		var thing: Node2D = _source(kind, Vector2(60, 4)) if SOURCES.has(kind) else _pile(kind, Vector2(60, 4))
		await wait_physics_frames(2)
		var p := Projectile.create(Elements.EARTH, Vector2(0, -8), Vector2.RIGHT)
		p.height = 8.0
		p.damage = 99.0
		home.add_child(p)
		var farthest := 0.0
		for i in 60:
			await wait_physics_frames(1)
			if is_instance_valid(p):
				farthest = maxf(farthest, p.position.x)
		assert_gt(farthest, 90.0, kind)
		if is_instance_valid(thing):
			thing.free()
		await _dropped()


# --- the blobs that fly to you ---

func _hero(at: Vector2) -> Node2D:
	var p := Node2D.new()
	p.position = at
	p.add_to_group("player")
	home.add_child(p)
	return p


func _blobs() -> Array:
	return get_tree().get_nodes_in_group("drops").filter(func(d: Node) -> bool: return home.is_ancestor_of(d))


func test_blobs_pop_out_land_and_then_fly_to_you():
	_hero(Vector2(60, 0))
	ResourceDrop.scatter(home, Vector2.ZERO, "clay", 3)
	await wait_physics_frames(2)
	assert_eq(_blobs().size(), 6, "one blob and one crumb for each piece")
	await wait_physics_frames(18)
	assert_eq(Progress.bag["clay"], 0, "they pop out first")
	assert_false(_blobs().any(func(d: ResourceDrop) -> bool: return d.is_flying()))
	await wait_physics_frames(130)
	assert_eq(Progress.bag["clay"], 3, "crumbs count for nothing")
	assert_eq(_blobs().size(), 0)


## However far you run, nothing is left behind.
func test_blobs_catch_you_even_when_you_run():
	var hero := _hero(Vector2(300, 0))
	ResourceDrop.scatter(home, Vector2.ZERO, "wood", 6)
	for i in 170:
		hero.position.x += 3.0
		await wait_physics_frames(1)
	assert_eq(Progress.bag["wood"], 6)
	assert_eq(_blobs().size(), 0)


func test_blobs_wait_while_nobody_is_there():
	ResourceDrop.scatter(home, Vector2.ZERO, "stone", 2)
	await wait_physics_frames(80)
	assert_eq(_blobs().size(), 4)


func test_every_catch_sounds_a_step_higher():
	ResourceDrop.end_streak()
	var heard: Array[float] = []
	for i in 12:
		heard.append(ResourceDrop.next_pitch())
	for i in range(1, 8):
		assert_gt(heard[i], heard[i - 1])
	assert_lt(heard[11], 3.0, "it stops climbing before it gets shrill")
	ResourceDrop.end_streak()
	assert_eq(ResourceDrop.next_pitch(), heard[0], "a new batch starts low again")


func test_the_blobs_are_heard():
	for s in ["blob_pop", "blob_land", "blob_catch"]:
		assert_true(Sound.SOUNDS.has(s), s)
	_hero(Vector2(40, 0))
	ResourceDrop.scatter(home, Vector2.ZERO, "metal", 1)
	assert_eq(Sound.last_played, "blob_pop")
	await wait_physics_frames(110)
	assert_eq(Sound.last_played, "blob_catch")
