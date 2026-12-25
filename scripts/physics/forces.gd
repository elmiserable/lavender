class_name Forces
extends RefCounted
## What an attack does to the world around it, apart from hurting enemies:
## shoves loose things, breaks crates, shakes trees, flattens grass, and
## feeds, spreads or puts out fires.
##
## How each element behaves is in POWER; attacks call cone() or blast().

## shove: speed given to loose things. hop: how much it throws them up.
## grass: how flat it presses the grass.
const POWER := {
	Elements.EARTH: {"shove": 70.0, "hop": 50.0, "grass": 0.7},
	Elements.WATER: {"shove": 75.0, "hop": 0.0, "grass": 0.6},
	Elements.FIRE: {"shove": 45.0, "hop": 0.0, "grass": 0.4},
	Elements.AIR: {"shove": 210.0, "hop": 60.0, "grass": 1.3},
}


## An attack fanning out from `start` (hand height) along `dir`; `feet` is
## where the attacker stands.
static func cone(tree: SceneTree, element: String, start: Vector2, feet: Vector2, dir: Vector2,
		reach: float, arc: float, damage: float) -> void:
	if tree == null:
		return
	var p: Dictionary = POWER[element]
	for b in tree.get_nodes_in_group("loose"):
		if Aim.in_cone(start, dir, b.hit_center(), reach, arc, 8.0):
			var near := 1.0 - 0.5 * clampf(b.hit_center().distance_to(start) / reach, 0.0, 1.0)
			b.shove(dir * p["shove"] * near, p["hop"] * near)
			b.hurt(damage, dir, element)
	for s: ResourceSource in tree.get_nodes_in_group("sources"):
		if Aim.in_cone(start, dir, s.hit_center(), reach, arc, s.hit_radius):
			s.work(element, damage, dir)
	for t in tree.get_nodes_in_group("rustlers"):
		if Aim.in_cone(feet, dir, t.global_position, reach, arc, 8.0):
			t.rustle(dir, p["grass"])
	for i in 3:
		var d := reach * (0.35 + i * 0.3)
		Meadow.push(tree, feet + dir * d, reach * (0.3 + i * 0.1), p["grass"], 0.5 + i * 0.1)
	var field := ElementField.of(tree)
	if field:
		match element:
			Elements.AIR:
				field.fan(feet, dir, reach, arc)
			Elements.EARTH:
				field.smother(feet + dir * reach * 0.5, reach * 0.55)


## An attack going off all around `center`.
static func blast(tree: SceneTree, element: String, center: Vector2, reach: float,
		damage: float) -> void:
	if tree == null:
		return
	var p: Dictionary = POWER[element]
	for b in tree.get_nodes_in_group("loose"):
		var away: Vector2 = b.global_position - center
		if away.length() <= reach + 8.0:
			var near := 1.0 - 0.5 * clampf(away.length() / reach, 0.0, 1.0)
			b.shove(away.normalized() * p["shove"] * 1.6 * near, p["hop"] * 2.4 * near)
			b.hurt(damage, away.normalized(), element)
	for s: ResourceSource in tree.get_nodes_in_group("sources"):
		var away: Vector2 = s.global_position - center
		if away.length() <= reach + s.hit_radius:
			s.work(element, damage, away.normalized())
	for t in tree.get_nodes_in_group("rustlers"):
		var away: Vector2 = t.global_position - center
		if away.length() <= reach + 24.0:
			t.rustle(away.normalized(), 1.0)
	Meadow.push(tree, center, reach * 1.3, 1.2, 0.8)
	var field := ElementField.of(tree)
	if field and element == Elements.EARTH:
		field.smother(center, reach)


## Something of `element` came down at `at` on the ground (a bolt at the end
## of its flight). `strong` = a finisher.
static func land(tree: SceneTree, element: String, at: Vector2, strong := false) -> void:
	if tree == null:
		return
	var world := tree.get_first_node_in_group("world")
	var in_water: bool = world != null and world.has_method("is_open_ground") and not world.is_open_ground(at)
	if in_water:
		WaterFx.ring(tree, at, 1.0)
		Debris.burst(tree, Debris.STEAM if element == Elements.FIRE else Debris.WATER, at, 8, 1.0)
		Sound.play_at("steam" if element == Elements.FIRE else "splash", at)
		return
	var field := ElementField.of(tree)
	match element:
		Elements.WATER:
			Debris.burst(tree, Debris.WATER, at, 14 if strong else 9, 3.0)
			if field:
				field.splash(at, 2.2 if strong else 1.2)
			for f in tree.get_nodes_in_group("fire_sources"):
				if f.has_method("soak") and f.global_position.distance_to(at) < 16.0:
					f.soak()
		Elements.FIRE:
			Debris.burst(tree, Debris.EMBERS, at, 6, 4.0)
			if field:
				field.ignite(at, 5 if strong else 3)
			for b in tree.get_nodes_in_group("loose") + tree.get_nodes_in_group("cold_fires"):
				if b.global_position.distance_to(at) < 14.0:
					b.ignite()
		Elements.EARTH:
			Debris.burst(tree, Debris.EARTH, at, 7, 2.0)
	Meadow.push(tree, at, 20.0, 0.8, 0.5)
