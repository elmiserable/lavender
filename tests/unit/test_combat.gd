extends GutTest
## Checks the combat rules: which element you get where, aiming, hits,
## thrown boulders, the training dummy, and the touch attack button.

const World = preload("res://scripts/world.gd")
const Touch = preload("res://scripts/touch_controls.gd")


class FakeTarget:
	extends Node2D
	var hit_radius := 7.0
	var hits := []

	func hit_center() -> Vector2:
		return global_position

	func take_hit(damage: float, push: Vector2, element: String) -> void:
		hits.append([damage, push, element])


class FakeWind:
	var rect := Rect2(0, 0, 50, 50)

	func contains(p: Vector2) -> bool:
		return rect.has_point(p)


func _node_at(pos: Vector2) -> Node2D:
	var n: Node2D = autofree(Node2D.new())
	n.position = pos
	return n


func _no_water(_p: Vector2, _r: float) -> Vector2:
	return Vector2.INF


func _water_at_100(p: Vector2, r: float) -> Vector2:
	var w := Vector2(100, 0)
	return w if p.distance_to(w) <= r else Vector2.INF


# --- Where each element can be used ---

func _found(e: String, pos: Vector2, boulders := [], fires := [], winds := [], water := Callable()) -> bool:
	if not water.is_valid():
		water = _no_water
	return Elements.find_source(e, pos, boulders, fires, winds, water)["found"]


func test_nothing_nearby_means_no_element():
	for e in Elements.ORDER:
		assert_false(_found(e, Vector2.ZERO), e)


func test_earth_needs_a_boulder_nearby():
	var b := _node_at(Vector2(30, 0))
	assert_true(_found(Elements.EARTH, Vector2.ZERO, [b]))
	assert_false(_found(Elements.FIRE, Vector2.ZERO, [b]), "a boulder is no fire")
	b.position = Vector2(200, 0)
	assert_false(_found(Elements.EARTH, Vector2.ZERO, [b]))


func test_fire_and_water_need_to_be_close():
	var f := _node_at(Vector2(40, 0))
	assert_true(_found(Elements.FIRE, Vector2.ZERO, [], [f]))
	assert_true(_found(Elements.WATER, Vector2(80, 0), [], [], [], _water_at_100))
	assert_false(_found(Elements.WATER, Vector2.ZERO, [], [], [], _water_at_100))


func test_air_only_inside_wind():
	var wind := FakeWind.new()
	assert_true(_found(Elements.AIR, Vector2(10, 10), [], [], [wind]))
	assert_false(_found(Elements.AIR, Vector2(80, 80), [], [], [wind]))


func test_closest_boulder_is_used():
	var far := _node_at(Vector2(40, 0))
	var near := _node_at(Vector2(-10, 0))
	var got := Elements.find_source(Elements.EARTH, Vector2.ZERO, [far, near], [], [], _no_water)
	assert_eq(got["source"], near)


# --- Aiming ---

func test_aim_assist_bends_toward_nearby_target():
	var t: FakeTarget = autofree(FakeTarget.new())
	t.position = Vector2(100, 15)  # about 8.5 degrees off
	var aim := Aim.assist(Vector2.ZERO, Vector2.RIGHT, [t], 15.0, 160.0)
	assert_almost_eq(aim.angle(), Vector2(100, 15).angle(), 0.001)


func test_aim_assist_leaves_aim_alone_when_target_is_off_to_the_side():
	var t: FakeTarget = autofree(FakeTarget.new())
	t.position = Vector2(100, 60)  # about 31 degrees off
	assert_eq(Aim.assist(Vector2.ZERO, Vector2.RIGHT, [t], 15.0, 160.0), Vector2.RIGHT)
	t.position = Vector2(300, 5)  # too far
	assert_eq(Aim.assist(Vector2.ZERO, Vector2.RIGHT, [t], 15.0, 160.0), Vector2.RIGHT)


func test_cone_check():
	assert_true(Aim.in_cone(Vector2.ZERO, Vector2.RIGHT, Vector2(15, 3), 22.0, 110.0))
	assert_false(Aim.in_cone(Vector2.ZERO, Vector2.RIGHT, Vector2(-15, 0), 22.0, 110.0), "behind")
	assert_false(Aim.in_cone(Vector2.ZERO, Vector2.RIGHT, Vector2(60, 0), 22.0, 110.0), "too far")


# --- Hitting things ---

func _player_with_combat() -> Node2D:
	var p: Node2D = autofree(load("res://scenes/player.tscn").instantiate())
	add_child(p)
	return p


func test_cone_attack_only_hits_in_front():
	var player := _player_with_combat()
	var combat: PlayerCombat = player.get_node("Combat")
	var front: FakeTarget = autofree(FakeTarget.new())
	front.position = combat.origin() + Vector2(14, 0)
	var back: FakeTarget = autofree(FakeTarget.new())
	back.position = combat.origin() + Vector2(-20, 0)
	var s := Elements.stats(Elements.AIR)
	var n := combat.hit_cone(combat.origin(), Vector2.RIGHT, s, Elements.AIR, [front, back])
	assert_eq(n, 1)
	assert_eq(front.hits.size(), 1)
	assert_eq(back.hits.size(), 0)
	assert_eq(front.hits[0][2], Elements.AIR)


# --- Earth's three attacks ---

func _earth_player() -> PlayerCombat:
	var player := _player_with_combat()
	player.position = Vector2(500, 500)
	var combat: PlayerCombat = player.get_node("Combat")
	combat.set_stance(Elements.EARTH)
	combat.refresh_available()
	combat.aim_dir = Vector2.RIGHT
	return combat


func test_earth_works_anywhere():
	var combat := _earth_player()
	assert_true(combat.has_source(), "no boulder needed for earth")
	for slot in Elements.SLOTS:
		combat.cooldown_left = 0.0
		assert_true(combat.attack(slot), slot)


func test_earth_moves_per_button():
	assert_eq(Elements.move_for(Elements.EARTH, Elements.LIGHT), Elements.EARTH_DIRT)
	assert_eq(Elements.move_for(Elements.EARTH, Elements.AOE), Elements.EARTH_SLAM)
	assert_eq(Elements.move_for(Elements.EARTH, Elements.HEAVY, true), Elements.EARTH, "boulder")
	assert_eq(Elements.move_for(Elements.EARTH, Elements.HEAVY, false), Elements.EARTH_PEBBLE)
	assert_eq(Elements.move_for(Elements.WATER, Elements.HEAVY), "", "water has no heavy yet")


func test_dirt_cone_stuns_for_a_second_in_front_only():
	var combat := _earth_player()
	var o := combat.origin()
	var front: TrainingDummy = autofree(TrainingDummy.new())
	front.position = o + Vector2(30, 12)
	var side: TrainingDummy = autofree(TrainingDummy.new())
	side.position = o + Vector2(0, 40)
	var far: TrainingDummy = autofree(TrainingDummy.new())
	far.position = o + Vector2(90, 12)
	for d in [front, side, far]:
		add_child(d)
	var n := combat.hit_cone(o, Vector2.RIGHT, Elements.stats(Elements.EARTH_DIRT), Elements.EARTH,
		[front, side, far])
	assert_eq(n, 1)
	assert_true(front.is_stunned())
	assert_almost_eq(front.stunned_left, 1.0, 0.01, "one second")
	assert_false(side.is_stunned() or far.is_stunned())


func test_slam_hits_all_around_and_stuns():
	var combat := _earth_player()
	var center := Vector2(500, 500)
	var d1: TrainingDummy = autofree(TrainingDummy.new())
	d1.position = center + Vector2(25, 0)
	var d2: TrainingDummy = autofree(TrainingDummy.new())
	d2.position = center + Vector2(-10, -20)
	var d3: TrainingDummy = autofree(TrainingDummy.new())
	d3.position = center + Vector2(120, 0)
	for d in [d1, d2, d3]:
		add_child(d)
	var n := combat.slam_at(center, Elements.stats(Elements.EARTH_SLAM), [d1, d2, d3])
	assert_eq(n, 2, "both near dummies, not the far one")
	assert_true(d1.is_stunned() and d2.is_stunned())
	assert_false(d3.is_stunned())
	assert_lt(d1.health, d1.max_health)
	d1._process(Elements.stats(Elements.EARTH_SLAM)["stun"] + 0.1)
	assert_false(d1.is_stunned(), "the stun wears off")


func test_heavy_throws_boulder_or_small_rock():
	var combat := _earth_player()
	assert_false(combat.boulder_near())
	assert_eq(combat.move_for(Elements.HEAVY), Elements.EARTH_PEBBLE, "no boulder: small rock")
	var b := Boulder.new()
	b.position = combat.get_parent().position + Vector2(20, 0)
	add_child_autofree(b)
	combat.refresh_available()
	assert_true(combat.boulder_near())
	assert_eq(combat.move_for(Elements.HEAVY), Elements.EARTH, "boulder in reach: throw it")


func test_boulder_flies_from_where_it_lies():
	var combat := _earth_player()
	var player: Node2D = combat.get_parent()
	var b := Boulder.new()
	b.position = player.position + Vector2(0, 30)
	add_child_autofree(b)
	var d: TrainingDummy = autofree(TrainingDummy.new())
	d.position = player.position + Vector2(100, 0)
	add_child(d)
	combat.refresh_available()
	combat.aim_dir = Vector2.RIGHT
	assert_true(combat.attack(Elements.HEAVY))
	var proj: Projectile = null
	for n in player.get_parent().get_children():
		if n is Projectile:
			proj = n
	assert_not_null(proj)
	assert_lt(proj.position.distance_to(b.position + PlayerCombat.ROCK_OFFSET), 1.0,
		"starts at the boulder, not at the player")
	var to_dummy := (d.hit_center() - proj.position).normalized()
	assert_almost_eq(proj.velocity.normalized().angle_to(to_dummy), 0.0, 0.01, "flies at the dummy")
	proj.step(0.05, [])
	assert_lt(proj.traveled, 0.01, "lifts off before flying")
	proj.queue_free()


func test_heavy_bends_toward_the_enemy():
	var combat := _earth_player()
	var d: TrainingDummy = autofree(TrainingDummy.new())
	d.position = combat.get_parent().position + Vector2(100, 40)  # ~20 degrees off
	add_child(d)
	combat.aim_dir = Vector2.RIGHT
	combat.attack(Elements.HEAVY)
	assert_almost_eq(combat.aim_dir.angle(), (d.hit_center() - combat.origin()).angle(), 0.01)


func test_other_stances_have_no_heavy_or_aoe_yet():
	var combat := _earth_player()
	var fire: Campfire = autofree(Campfire.new())
	fire.position = combat.get_parent().position + Vector2(20, 0)
	add_child(fire)
	combat.set_stance(Elements.FIRE)
	watch_signals(combat)
	assert_false(combat.attack(Elements.HEAVY))
	combat.cooldown_left = 0.0
	assert_false(combat.attack(Elements.AOE))
	combat.cooldown_left = 0.0
	assert_true(combat.attack(Elements.LIGHT))


# --- Light attack combo ---

func _ready_again(combat: PlayerCombat) -> void:
	# Let the cooldown run out (but stay inside the combo window).
	var t := combat.cooldown_left
	combat._physics_process(0.0)  # no-op tick keeps state
	combat.cooldown_left = 0.0
	combat.combo_left = maxf(0.0, combat.combo_left - t)


func test_light_chains_three_steps_then_starts_over():
	var combat := _earth_player()
	var steps := []
	for i in 4:
		assert_true(combat.attack(Elements.LIGHT))
		steps.append(combat.last_combo_step)
		_ready_again(combat)
	assert_eq(steps, [1, 2, 3, 1])


func test_combo_resets_if_you_wait():
	var combat := _earth_player()
	combat.attack(Elements.LIGHT)
	combat.cooldown_left = 0.0
	combat.combo_left = 0.0  # waited too long
	combat.combo_step = 0
	combat.attack(Elements.LIGHT)
	assert_eq(combat.last_combo_step, 1)


func test_other_attacks_break_the_combo():
	var combat := _earth_player()
	combat.attack(Elements.LIGHT)
	_ready_again(combat)
	combat.attack(Elements.AOE)
	_ready_again(combat)
	combat.attack(Elements.LIGHT)
	assert_eq(combat.last_combo_step, 1)


func test_finisher_is_stronger():
	var base := Elements.stats(Elements.EARTH_DIRT)
	var fin := PlayerCombat.combo_stats(base, 3)
	assert_gt(fin["damage"], base["damage"])
	assert_gt(fin["range"], base["range"])
	assert_eq(PlayerCombat.combo_stats(base, 2), base, "steps 1 and 2 are normal")


func test_pressing_light_slightly_early_is_remembered():
	var combat := _earth_player()
	combat.attack(Elements.LIGHT)
	combat.cooldown_left = 0.1
	assert_false(combat.attack(Elements.LIGHT), "still cooling down")
	assert_eq(combat._buffered_slot, Elements.LIGHT, "but the press is kept")


func test_rock_heavy_chains_three_steps_but_boulder_throw_does_not():
	var combat := _earth_player()
	var steps := []
	for i in 4:
		assert_true(combat.attack(Elements.HEAVY))
		steps.append(combat.last_combo_step)
		_ready_again(combat)
	assert_eq(steps, [1, 2, 3, 1], "ripped rocks chain")
	var b := Boulder.new()
	b.position = combat.get_parent().position + Vector2(20, 0)
	add_child_autofree(b)
	combat.reset_combo()
	combat.refresh_available()
	combat.last_combo_step = 0
	combat.attack(Elements.HEAVY)
	assert_eq(combat.last_combo_step, 0, "throwing a boulder is not a combo")


func test_light_and_heavy_combos_dont_mix():
	var combat := _earth_player()
	combat.attack(Elements.LIGHT)
	_ready_again(combat)
	combat.attack(Elements.HEAVY)
	assert_eq(combat.last_combo_step, 1, "switching to heavy starts its own combo")


func test_ripped_rock_comes_out_of_the_ground_and_flies_at_the_enemy():
	var combat := _earth_player()
	var player: Node2D = combat.get_parent()
	var d: TrainingDummy = autofree(TrainingDummy.new())
	d.position = player.position + Vector2(90, 30)
	add_child(d)
	combat.aim_dir = Vector2.RIGHT
	assert_true(combat.attack(Elements.HEAVY))
	var proj: Projectile = null
	for n in player.get_parent().get_children():
		if n is Projectile:
			proj = n
	assert_not_null(proj)
	assert_gt(proj.position.distance_to(combat.origin()), 4.0, "starts beside you, not in your hands")
	var to_dummy := (d.hit_center() - proj.position).normalized()
	assert_almost_eq(proj.velocity.normalized().angle_to(to_dummy), 0.0, 0.01, "flies at the dummy")
	assert_gt(proj.lift_time, 0.0, "rises out of the ground first")
	proj.queue_free()


# --- Magical martial arts: step in, knock back the same amount ---

func test_attack_steps_forward_and_knocks_back_the_same_amount():
	var combat := _earth_player()
	var player: Node2D = combat.get_parent()
	var t: FakeTarget = autofree(FakeTarget.new())
	t.position = combat.origin() + Vector2(25, 0)
	add_child(t)
	t.add_to_group("targets")
	combat.aim_dir = Vector2.RIGHT
	assert_true(combat.attack(Elements.LIGHT))
	assert_true(player.is_lunging(), "steps forward")
	var v: Vector2 = player.compute_velocity(Vector2.ZERO)
	var step_dist := v.length() * Elements.STEP_TIME
	assert_almost_eq(step_dist, Elements.stats(Elements.EARTH_DIRT)["step"], 0.01)
	assert_gt(v.x, 0.0, "toward the aim")
	assert_eq(t.hits.size(), 1)
	assert_almost_eq(t.hits[0][1].length(), step_dist, 0.01, "pushed back exactly as far")
	assert_gt(t.hits[0][1].x, 0.0, "away from you")


func test_lunge_ends_after_step_time():
	var player := _player_with_combat()
	player.lunge(Vector2.UP, 6.0)
	player.tick(Elements.STEP_TIME + 0.01)
	assert_false(player.is_lunging())
	assert_eq(player.compute_velocity(Vector2.ZERO), Vector2.ZERO)


func test_every_attack_has_a_step():
	for m in Elements.STATS:
		assert_gt(Elements.stats(m).get("step", 0.0), 0.0, m)


# --- Feedback: poses, sounds, reactions ---

func test_attacks_strike_martial_arts_poses():
	var combat := _earth_player()
	var player: Node2D = combat.get_parent()
	combat.attack(Elements.LIGHT)
	assert_eq(player.current_pose(), "strike_a")
	_ready_again(combat)
	combat.attack(Elements.LIGHT)
	assert_eq(player.current_pose(), "strike_b", "the other hand")
	_ready_again(combat)
	combat.attack(Elements.LIGHT)
	assert_eq(player.current_pose(), "burst", "finisher: both palms")
	_ready_again(combat)
	combat.attack(Elements.HEAVY)
	assert_eq(player.current_pose(), "raise", "lifting a rock by mind")
	_ready_again(combat)
	combat.attack(Elements.AOE)
	assert_eq(player.current_pose(), "slam")


func test_pose_shows_on_the_sprite_then_ends():
	var player := _player_with_combat()
	player.play_pose("raise", Vector2.RIGHT, 0.2)
	var visual: PlayerVisual = player.visual
	visual.animate(0.01, Vector2.ZERO, false, player.facing, false)
	assert_eq(visual.frame_coords.x, PlayerFrames.ANIMS["raise"]["first"])
	assert_eq(player.current_pose(), "raise")
	for i in 60:
		visual.animate(0.016, Vector2.ZERO, false, player.facing, false)
	assert_eq(player.current_pose(), "")
	assert_eq(visual.anim, "guard", "keeps his guard up for a moment")
	for i in 120:
		visual.animate(0.016, Vector2.ZERO, false, player.facing, false)
	assert_eq(visual.anim, "idle", "then relaxes")


func test_hits_and_moves_make_sounds():
	var combat := _earth_player()
	var d: TrainingDummy = autofree(TrainingDummy.new())
	d.position = combat.origin() + Vector2(25, 12)
	add_child(d)
	Sound.last_played = ""
	combat.attack(Elements.LIGHT)
	assert_eq(Sound.last_played, "hit_earth", "the hit is heard (after the whoosh)")
	combat.set_stance(Elements.FIRE)
	combat.cooldown_left = 0.0
	combat.attack(Elements.LIGHT)
	assert_eq(Sound.last_played, "fizzle", "no fire nearby")
	for s in Sound.SOUNDS:
		assert_not_null(Sound.SOUNDS[s], s)


func test_hush_reels_when_hit():
	var e: HushEnemy = autofree(HushEnemy.new())
	add_child(e)
	e.rest_left = 0.0
	e.take_hit(2.0, Vector2(6, 0), Elements.EARTH)
	assert_eq(e.squash, 1.0)
	assert_gte(e.rest_left, HushEnemy.STAGGER, "stops drifting for a moment")
	e._process(0.05)
	assert_ne(e.sprite.scale, Vector2.ONE, "squashed")
	assert_gt(e.sprite.rotation, 0.0, "leans away from the blow")
	for i in 30:
		e._process(0.05)
	assert_almost_eq(e.sprite.scale.x, 1.0, 0.001, "settles back")


# --- Hit-stop never leaves the game in slow motion ---

func _with_hitstop(body: Callable) -> void:
	var was: bool = Fx.hitstop_enabled
	Fx.hitstop_enabled = true
	Fx._next_allowed = 0
	body.call()
	Engine.time_scale = 1.0
	Fx.hitstop_enabled = was


func test_hitstop_ends_by_the_real_clock():
	_with_hitstop(func() -> void:
		assert_true(Fx.hitstop(0.06, 1000))
		assert_eq(Engine.time_scale, Fx.HITSTOP_SCALE)
		Fx.update_hitstop(1030)
		assert_eq(Engine.time_scale, Fx.HITSTOP_SCALE, "still frozen")
		Fx.update_hitstop(1061)
		assert_eq(Engine.time_scale, 1.0, "normal speed again"))


func test_rapid_hits_dont_chain_into_slow_motion():
	_with_hitstop(func() -> void:
		var now := 5000
		var frozen_ms := 0
		# A hit lands every 20 ms for 2 seconds (like many water bolts).
		for i in 100:
			Fx.hitstop(0.06, now)
			Fx.update_hitstop(now)
			if Engine.time_scale < 1.0:
				frozen_ms += 20
			now += 20
		assert_lt(frozen_ms, 900, "frozen well under half the time (was %d ms)" % frozen_ms)
		Fx.update_hitstop(now + 1000)
		assert_eq(Engine.time_scale, 1.0))


func test_stance_without_its_element_fizzles():
	var player := _player_with_combat()
	var combat: PlayerCombat = player.get_node("Combat")
	combat.set_stance(Elements.FIRE)
	combat.refresh_available()
	watch_signals(combat)
	assert_false(combat.attack(), "no fire nearby, no effect")
	assert_signal_emitted(combat, "fizzled")
	assert_signal_not_emitted(combat, "attacked")


func test_stance_works_with_its_element_but_not_another():
	var player := _player_with_combat()
	var combat: PlayerCombat = player.get_node("Combat")
	var fire: Campfire = autofree(Campfire.new())
	fire.position = player.position + Vector2(20, 0)
	add_child(fire)
	combat.set_stance(Elements.WATER)
	combat.refresh_available()
	assert_false(combat.has_source(), "a fire doesn't help the water stance")
	assert_true(combat.in_reach[Elements.FIRE], "but the fire is noticed")
	combat.set_stance(Elements.FIRE)
	assert_true(combat.has_source())
	assert_true(combat.attack())


func test_switching_stances():
	var player := _player_with_combat()
	var combat: PlayerCombat = player.get_node("Combat")
	combat.set_stance(Elements.EARTH)
	combat.cycle_stance(1)
	assert_eq(combat.stance, Elements.WATER)
	combat.cycle_stance(-2)
	assert_eq(combat.stance, Elements.AIR, "wraps around")
	combat.set_stance("nonsense")
	assert_eq(combat.stance, Elements.AIR, "only the four elements are stances")


func test_projectile_hits_target_in_its_path():
	var t: FakeTarget = autofree(FakeTarget.new())
	t.position = Vector2(60, 0)
	var p: Projectile = autofree(Projectile.create(Elements.FIRE, Vector2.ZERO, Vector2.RIGHT))
	for i in 60:
		p.step(1.0 / 60.0, [t])
	assert_eq(t.hits.size(), 1, "hit once, then stopped")
	assert_eq(t.hits[0][2], Elements.FIRE)
	assert_true(p.done)


func test_projectile_stops_at_its_range():
	var p: Projectile = autofree(Projectile.create(Elements.WATER, Vector2.ZERO, Vector2.UP))
	for i in 120:
		p.step(1.0 / 60.0, [])
	assert_true(p.done)
	assert_lt(p.traveled, Elements.stats(Elements.WATER)["range"] + 10.0)


func test_thrown_boulder_lands_on_dry_ground():
	var p: Projectile = autofree(Projectile.create(Elements.EARTH, Vector2.ZERO, Vector2.RIGHT))
	p.can_land = func(pos: Vector2) -> bool: return pos.x < 100.0  # water past x=100
	watch_signals(p)
	for i in 120:
		p.step(1.0 / 60.0, [])
	assert_signal_emitted(p, "landed")
	var at: Vector2 = get_signal_parameters(p, "landed")[0]
	assert_lt(at.x, 100.0, "pulled back out of the water")


func test_dummy_takes_damage_and_heals():
	var d: TrainingDummy = autofree(TrainingDummy.new())
	add_child(d)
	d.take_hit(4.0, Vector2.RIGHT * 50.0, Elements.FIRE)
	assert_eq(d.health, d.max_health - 4.0)
	d._process(d.heal_delay + 0.1)
	assert_eq(d.health, d.max_health, "back to full when left alone")


# --- The test area on the map ---

func test_test_area_has_every_source():
	var kinds := {}
	for p in World.plan_test_area(48, 32):
		kinds[p["kind"]] = kinds.get(p["kind"], 0) + 1
	assert_eq(kinds.get("dummy", 0), 3)
	assert_gt(kinds.get("boulder", 0), 0)
	assert_eq(kinds.get("campfire", 0), 1)
	assert_eq(kinds.get("wind", 0), 1)
	var grid = World.generate_map(48, 32, 1)
	var pond: Vector2 = World.test_pond(48, 32)[0]
	assert_eq(grid[int(pond.y)][int(pond.x)], World.Tile.WATER, "the test pond exists")


func test_wind_patch_is_away_from_water_so_air_works_there():
	var main = autofree(load("res://scenes/main.tscn").instantiate())
	main.region = Regions.PRACTICE
	add_child(main)
	var wind: WindZone = get_tree().get_first_node_in_group("wind_zones")
	assert_not_null(wind)
	var r := Rect2(wind.global_position + wind.area.position, wind.area.size).grow(-4)
	for pos in [r.position, r.end, r.get_center(), Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
		assert_eq(main.nearest_water(pos, Elements.stats(Elements.WATER)["reach"]), Vector2.INF,
			"no water in reach at %s" % pos)


func test_world_finds_the_pond():
	var main = autofree(load("res://scenes/main.tscn").instantiate())
	main.region = Regions.PRACTICE
	add_child(main)
	var pond: Vector2 = World.test_pond(48, 32)[0]
	var beside := (pond + Vector2(3.5, 0)) * World.TILE_SIZE
	assert_ne(main.nearest_water(beside, 40.0), Vector2.INF)
	assert_false(main.is_open_ground(pond * World.TILE_SIZE + Vector2(8, 8)))
	var targets := get_tree().get_nodes_in_group("targets")
	assert_eq(targets.filter(func(t): return t is TrainingDummy).size(), 3, "three dummies")
	assert_eq(targets.filter(func(t): return t is HushEnemy).size(), 5, "five Hush enemies")


# --- Controls ---

func test_attack_and_aim_actions_exist():
	for a in ["attack", "attack_heavy", "attack_aoe", "aim_left", "aim_right", "aim_up", "aim_down",
			"stance_next", "stance_prev", "stance_0", "stance_1", "stance_2", "stance_3"]:
		assert_true(InputMap.has_action(a), a)


func test_touch_tap_and_drag_attack():
	var tc: Control = autofree(Touch.new())
	add_child(tc)
	tc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tc.size = Vector2(640, 360)
	tc.visible = true
	var c: Vector2 = tc.attack_center()
	tc.touch_down(3, c)
	tc.touch_up(3)
	assert_eq(GameInput.take_touch_attack(), "light", "tap attacks")
	assert_eq(GameInput.touch_aim, Vector2.ZERO, "tap uses facing + assist")
	tc.touch_down(4, c)
	tc.touch_drag(4, c + Vector2(0, -40))
	assert_almost_eq(GameInput.touch_aim.y, -1.0, 0.01, "dragging up aims up")
	tc.touch_up(4)
	assert_eq(GameInput.take_touch_attack(), "light")
	assert_eq(GameInput.take_touch_attack(), "", "only once")
	tc.touch_down(7, tc.slot_center("heavy"))
	tc.touch_drag(7, tc.slot_center("heavy") + Vector2(30, 0))
	tc.touch_up(7)
	assert_eq(GameInput.take_touch_attack(), "heavy")
	assert_almost_eq(GameInput.touch_aim.x, 0.0, 0.01, "aim is cleared after letting go")
	tc.touch_down(8, tc.slot_center("aoe"))
	tc.touch_up(8)
	assert_eq(GameInput.take_touch_attack(), "aoe")


func test_touch_stance_buttons():
	var tc: Control = autofree(Touch.new())
	add_child(tc)
	tc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tc.size = Vector2(640, 360)
	tc.visible = true
	tc.touch_down(5, tc.stance_center(2))
	tc.touch_up(5)
	assert_eq(GameInput.take_touch_stance(), 2, "third button = fire")
	assert_eq(GameInput.take_touch_attack(), "", "picking a stance doesn't attack")


func test_touch_buttons_dont_overlap():
	var tc: Control = autofree(Touch.new())
	add_child(tc)
	tc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tc.size = Vector2(640, 360)
	var circles := [[tc.slot_center("light"), Touch.ATTACK_RADIUS],
		[tc.slot_center("heavy"), Touch.SMALL_ATTACK_RADIUS],
		[tc.slot_center("aoe"), Touch.SMALL_ATTACK_RADIUS],
		[tc.dash_center(), Touch.DASH_RADIUS]]
	for i in 4:
		circles.append([tc.stance_center(i), Touch.STANCE_RADIUS])
	for i in circles.size():
		var a = circles[i]
		assert_true(Rect2(Vector2.ZERO, tc.size).grow(-2).has_point(a[0]), "button %d on screen" % i)
		for j in range(i + 1, circles.size()):
			var b = circles[j]
			assert_gt(a[0].distance_to(b[0]), a[1] + b[1] + 2.0, "buttons %d and %d apart" % [i, j])


func test_aim_mode_follows_last_device():
	var old = GameInput.aim_mode
	var mm := InputEventMouseMotion.new()
	GameInput.update_aim_mode(mm)
	assert_eq(GameInput.aim_mode, GameInput.AimMode.MOUSE)
	var jm := InputEventJoypadMotion.new()
	jm.axis = JOY_AXIS_RIGHT_X
	jm.axis_value = 0.9
	GameInput.update_aim_mode(jm)
	assert_eq(GameInput.aim_mode, GameInput.AimMode.STICK)
	var st := InputEventScreenTouch.new()
	GameInput.update_aim_mode(st)
	assert_eq(GameInput.aim_mode, GameInput.AimMode.TOUCH)
	GameInput.aim_mode = old


func test_every_strike_pose_ends_before_the_next_attack():
	for m in Elements.STATS:
		var pose := PlayerCombat.pose_for(m)
		assert_lte(PlayerCombat.pose_time(m), Elements.stats(m)["cooldown"], m)
		assert_gt(PlayerCombat.pose_time(m), PlayerFrames.ANIMS[pose]["times"][0], m + " shows the hit")


func test_light_combo_is_quick():
	var three: float = 3.0 * Elements.stats(Elements.EARTH_DIRT)["cooldown"] + PlayerCombat.FINISHER_RECOVERY
	assert_lt(three, 1.35, "was 1.6 seconds")
