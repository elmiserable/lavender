extends GutTest
## Checks the physical side of the world: fire and water on the ground,
## things you can push, being wet or on fire, and grass.

const WorldScript = preload("res://scripts/world.gd")
const GRASS := 1


## A field of plain grass, with a pond right of x = 200.
class FakeWorld:
	extends Node

	func tile_at(cell: Vector2i) -> int:
		return GRASS if is_open_ground(Vector2(cell) * DualGrid.TILE) else 0

	func is_open_ground(pos: Vector2) -> bool:
		return pos.x < 200.0


class FakeVictim:
	extends Node2D
	var hurt := 0.0

	func burn_hurt(damage: float) -> void:
		hurt += damage


func before_each():
	seed(7)


func _field() -> ElementField:
	var f: ElementField = autofree(ElementField.new())
	f.setup(autofree(FakeWorld.new()), Vector2i(320, 320), GRASS, null)
	return f


func _run(f: ElementField, seconds: float) -> void:
	for i in int(seconds / ElementField.TICK):
		f.tick(ElementField.TICK)


func _loose(kind: String, at := Vector2.ZERO) -> LooseBody:
	var b := LooseBody.create(kind)
	b.position = at
	add_child_autofree(b)
	return b


# --- Fire and water on the ground ---

func test_fire_spreads_a_little_and_always_dies_out():
	var f := _field()
	assert_true(f.ignite(Vector2(100, 100), 3))
	var most := 0
	for i in 200:
		f.tick(ElementField.TICK)
		most = maxi(most, f.burning.size() + f.scorch.size())
	assert_gt(most, 1, "it spread")
	assert_lt(most, 26, "but not further than its reach")
	assert_eq(f.burning.size(), 0, "and it's out")


func test_burnt_ground_recovers_and_can_burn_again():
	var f := _field()
	var at := Vector2(100, 100)
	f.ignite(at, 0)
	_run(f, 3.0)
	assert_false(f.ignite(at, 0), "nothing left to burn yet")
	_run(f, ElementField.RECOVER)
	assert_eq(f.scorch.size(), 0, "no trace left")
	assert_true(f.ignite(at, 0))


func test_water_puts_fire_out_and_wet_grass_wont_burn():
	var f := _field()
	var at := Vector2(100, 100)
	f.ignite(at, 0)
	f.splash(at)
	assert_false(f.is_burning(at))
	assert_false(f.ignite(at, 3))


func test_water_flows_outward_then_dries():
	var f := _field()
	var at := Vector2(100, 100)
	f.splash(at, 2.2)
	var before := f.wet.size()
	_run(f, 2.0)
	assert_gt(f.wet.size(), before, "it ran out sideways")
	assert_lt(f.wetness(at), 2.2)
	_run(f, 60.0)
	assert_eq(f.wet.size(), 0, "it dried")


func test_nothing_burns_or_puddles_on_the_pond():
	var f := _field()
	assert_false(f.ignite(Vector2(250, 100), 3))
	f.splash(Vector2(250, 100), 2.0)
	assert_eq(f.wet.size(), 0)


func test_earth_smothers_fire():
	var f := _field()
	f.ignite(Vector2(100, 100), 0)
	f.ignite(Vector2(150, 100), 0)
	assert_eq(f.smother(Vector2(100, 100), 20.0), 1)
	assert_true(f.is_burning(Vector2(150, 100)), "the one out of reach goes on")


func test_a_gust_drives_fire_along():
	var f := _field()
	f.ignite(Vector2(60, 100), 1)
	for i in 4:
		f.fan(Vector2(50, 100), Vector2.RIGHT, 60.0, 60.0)
	var furthest := 0.0
	for c in f.burning:
		furthest = maxf(furthest, f.center_of(c).x)
	assert_gt(furthest, 70.0)


# --- Loose things ---

func test_shoved_crate_slides_and_stops():
	var c := _loose("crate")
	await wait_physics_frames(2)
	c.shove(Vector2(150, 0))
	await wait_physics_frames(10)
	assert_gt(c.position.x, 5.0)
	await wait_physics_frames(110)
	assert_lt(c.linear_velocity.length(), 1.0, "it came to rest")
	assert_lt(c.position.x, 60.0)


func test_boulder_moves_less_than_a_crate():
	var c := _loose("crate")
	var b := Boulder.new()
	b.position = Vector2(0, 80)
	add_child_autofree(b)
	await wait_physics_frames(2)
	c.shove(Vector2(150, 0))
	b.shove(Vector2(150, 0))
	await wait_physics_frames(40)
	assert_gt(c.position.x, b.position.x * 2.0)
	assert_true(b.is_in_group("boulders"), "still there to be thrown")


func test_crates_break_but_rocks_dont():
	var c := _loose("crate")
	watch_signals(c)
	assert_false(c.hurt(2.0))
	assert_true(c.hurt(4.0))
	assert_signal_emitted(c, "broken")
	assert_false(_loose("rock").hurt(100.0))


func test_wood_burns_and_water_saves_it():
	var c := _loose("crate")
	c.ignite()
	assert_gt(c.burn_left, 0.0)
	assert_true(c.is_in_group("fire_sources"), "fire attacks work beside it")
	c.soak()
	assert_eq(c.burn_left, 0.0)
	assert_false(c.is_in_group("fire_sources"))
	c.ignite()
	assert_eq(c.burn_left, 0.0, "too wet to burn")
	var r := _loose("rock_small")
	r.ignite()
	assert_eq(r.burn_left, 0.0, "stone doesn't burn")


func test_burning_crate_falls_apart():
	var c := _loose("crate")
	watch_signals(c)
	c.ignite()
	c.burn_left = 0.05
	await wait_physics_frames(8)
	assert_true(not is_instance_valid(c) or c.is_queued_for_deletion())


func test_bolt_stops_at_a_crate_instead_of_flying_through():
	var c := _loose("crate", Vector2(40, 0))
	await wait_physics_frames(2)
	var p := Projectile.create(Elements.WATER, Vector2(0, -16), Vector2.RIGHT)
	add_child(p)
	await wait_physics_frames(30)
	assert_false(is_instance_valid(p), "it burst")
	assert_gt(c.wet_left, 0.0, "and soaked the crate")
	assert_gt(c.position.x, 40.0, "and pushed it")


# --- Being wet or on fire ---

func test_burning_hurts_for_a_while():
	var v: FakeVictim = autofree(FakeVictim.new())
	var a := Afflictions.new()
	v.add_child(a)
	a.hit_by(Elements.FIRE)
	for i in 100:
		a.advance(0.05)
	assert_false(a.is_burning())
	assert_between(v.hurt, 3.0, 4.0)


func test_wet_and_fire_cancel_out():
	var v: FakeVictim = autofree(FakeVictim.new())
	var a := Afflictions.new()
	v.add_child(a)
	a.ignite()
	a.soak()
	assert_false(a.is_burning(), "water puts it out")
	a.ignite()
	assert_false(a.is_burning(), "the first flame only dries it")
	a.ignite()
	assert_true(a.is_burning())


func test_campfire_goes_out_and_comes_back():
	var c: Campfire = Campfire.new()
	add_child_autofree(c)
	c.soak()
	assert_false(c.is_lit())
	assert_false(c.is_in_group("fire_sources"))
	c.ignite()
	assert_true(c.is_lit())
	c.soak()
	c._process(Campfire.RELIGHT_TIME + 0.1)
	assert_true(c.is_lit(), "never out for good, so fire stance always has a source")
	assert_true(c.is_in_group("fire_sources"))


# --- Grass ---

func test_tall_grass_is_repeatable_and_keeps_clear_of_the_start():
	var g: Array = WorldScript.generate_map(60, 40, 5)
	var a: Array = WorldScript.plan_tall_grass(g, 5)
	assert_eq(a, WorldScript.plan_tall_grass(g, 5))
	assert_gt(a.size(), 50)
	var start := Vector2(WorldScript.spawn_cell(60, 40)) * WorldScript.TILE_SIZE
	for p in a:
		assert_gt(p["pos"].distance_to(start), 8.0)
		var cell := Vector2i(p["pos"] / WorldScript.TILE_SIZE)
		assert_eq(g[cell.y][cell.x], WorldScript.Tile.GRASS)


func test_only_grass_in_view_is_shown():
	var m: Meadow = autofree(Meadow.new())
	var near: Prop = autofree(Prop.create("grass_tall"))
	var far: Prop = autofree(Prop.create("grass_tall"))
	m.add_plant(near.sprite, Vector2(20, 20))
	m.add_plant(far.sprite, Vector2(900, 20))
	m.show_area(Rect2(0, 0, 300, 200))
	assert_true(near.visible)
	assert_false(far.visible)
	m.show_area(Rect2(800, 0, 300, 200))
	assert_false(near.visible)
	assert_true(far.visible)


func test_burnt_grass_grows_back():
	var m := Meadow.new()
	add_child_autofree(m)
	var g := Prop.create("grass_tall")
	add_child_autofree(g)
	m.add_plant(g.sprite, Vector2(20, 20))
	m.burn(Vector2i(2, 2))
	assert_eq(g.sprite.get_meta("grown"), 0.0)
	m.regrow(Vector2i(2, 2))
	assert_eq(g.sprite.get_meta("grown"), 1.0)


# --- Keeping it smooth ---

func test_quality_steps_down_only_when_slow_for_long():
	var q: Node = autofree(load("res://scripts/light/quality.gd").new())
	q.level = 2
	for i in 50:
		q.watch(0.1, 60.0)
	assert_eq(q.level, 2)
	for i in 20:
		q.watch(0.1, 25.0)
	assert_eq(q.level, 2, "a short dip is fine")
	for i in 25:
		q.watch(0.1, 25.0)
	assert_eq(q.level, 1)
	assert_false(q.fire_shadows)
	for i in 100:
		q.watch(0.1, 25.0)
	assert_eq(q.level, 0, "and no lower than low")
	assert_false(q.reflections)
