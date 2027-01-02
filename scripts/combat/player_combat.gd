class_name PlayerCombat
extends Node2D
## The player's attacks. Lives as a child of the player.
##
## Stances: you are always in one of the four element stances (earth,
## water, fire, air) and switch between them. Three attack buttons (light,
## AoE, heavy) use the stance's moves (see Elements.move_for).
## Earth works anywhere: a spray of dry dirt in a cone that stuns (light), a
## ground slam that stuns (AoE), and
## throwing a nearby boulder, or a small rock if none is near (heavy).
## Water, fire and air only work if their source is close by (see
## Elements.find_source), otherwise they fizzle; so far they only have a
## light attack.
##
## Combos: pressing light again soon after a light attack chains it, up
## to three steps. Earth's heavy without a boulder (ripping a rock out of
## the ground) chains the same way. Steps 1 and 2 are the normal attack (the visual
## sweeps from one side, then the other); step 3 is a bigger finisher.
## Waiting too long, or using another attack, starts over at step 1.
##
## Aiming:
##   mouse      - toward the mouse pointer, no assist
##   controller - right stick, with light aim assist; if the stick is
##                resting, the way you're walking/facing
##   touch      - drag on the attack button; a quick tap aims at the way you
##                face. Both get light aim assist
##   keys only  - the way you're facing, with light aim assist

signal attacked(element: String, direction: Vector2)
signal stance_changed(element: String)
signal fizzled(element: String)

## How far above the feet attacks start (roughly the hands).
const BODY_OFFSET := Vector2(0, -14)
## How far above the ground the middle of a lifted rock starts.
const ROCK_OFFSET := Vector2(0, -8)
const ASSIST_STICK := 15.0
const ASSIST_TOUCH := 22.0
const ASSIST_RANGE := 160.0
## The same for things to gather: only what is close.
const ASSIST_GATHER := 90.0
const FIZZLE_COOLDOWN := 0.25
## The heavy attack is thrown "toward the enemy", so it gets a stronger
## pull toward targets, with every device.
const ASSIST_HEAVY := 25.0
## Light combo: how many steps, how long after an attack's cooldown you
## still have to press again to continue, and how early a press during the
## cooldown is remembered (so mashing doesn't drop inputs).
const COMBO_STEPS := 3
const COMBO_WINDOW := 0.45
const COMBO_BUFFER := 0.2
## The finisher (step 3): multipliers on the light attack's numbers, and
## the extra pause after it before you can attack again.
const FINISHER := {"damage": 2.0, "range": 1.35, "arc": 1.3, "step": 1.6, "radius": 1.5}
const FINISHER_RECOVERY := 0.2
## Longest he is committed to a strike (slowed down, can't turn).
const STRIKE_TIME := 0.2

var aim_dir := Vector2.DOWN
var stance := Elements.EARTH
## Source of the current stance's element: {"found", "source", "point"}.
var available := {"found": false, "source": null, "point": Vector2.ZERO}
## Which of the four elements have a source in reach right now.
var in_reach := {}
var cooldown_left := 0.0

var _highlighted: Node2D
## The enemy the current heavy throw is aimed at (null = just the aim line).
var _heavy_target: Node2D
## Last combo step done (0 = none), the move being chained, and time left
## to continue it.
var combo_step := 0
var combo_move := ""
var combo_left := 0.0
## A combo press made a moment too early, done as soon as possible.
var _buffered_slot := ""


func _ready() -> void:
	z_index = 5
	z_as_relative = false
	material = Look.plain()


func _physics_process(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)
	combo_left = maxf(0.0, combo_left - delta)
	if combo_left <= 0.0:
		combo_step = 0
	_read_stance_input()
	refresh_available()
	aim_dir = compute_aim()
	var slot := ""
	if Input.is_action_just_pressed("attack"):
		slot = Elements.LIGHT
	elif Input.is_action_just_pressed("attack_heavy"):
		slot = Elements.HEAVY
	elif Input.is_action_just_pressed("attack_aoe"):
		slot = Elements.AOE
	var touch_slot := GameInput.take_touch_attack()
	if touch_slot != "":
		slot = touch_slot
		if GameInput.touch_aim != Vector2.ZERO:
			aim_dir = assisted(GameInput.touch_aim, ASSIST_TOUCH)
	if slot == "" and _buffered_slot != "" and cooldown_left <= 0.0:
		slot = _buffered_slot
	if slot != "":
		_buffered_slot = ""
		attack(slot)
	queue_redraw()


func _read_stance_input() -> void:
	for i in Elements.ORDER.size():
		if Input.is_action_just_pressed("stance_%d" % i):
			set_stance(Elements.ORDER[i])
	var busy: bool = get_parent().get("used_something") == true  # E opened something
	if Input.is_action_just_pressed("stance_next") and not busy:
		cycle_stance(1)
	if Input.is_action_just_pressed("stance_prev"):
		cycle_stance(-1)
	var touched := GameInput.take_touch_stance()
	if touched >= 0:
		set_stance(Elements.ORDER[touched])


func set_stance(element: String) -> void:
	if element == stance or element not in Elements.ORDER:
		return
	stance = element
	if is_inside_tree():
		refresh_available()
		Fx.burst(get_parent().get_parent(), origin(), Elements.stats(stance)["color"], 10.0)
	stance_changed.emit(stance)


## Steps to the next (1) or previous (-1) stance, wrapping around.
func cycle_stance(step: int) -> void:
	var i := Elements.ORDER.find(stance)
	set_stance(Elements.ORDER[posmod(i + step, Elements.ORDER.size())])


func origin() -> Vector2:
	return get_parent().global_position + BODY_OFFSET


## The stance's element (kept for the UI).
func current_element() -> String:
	return stance


## True if the stance's attacks work here.
func has_source() -> bool:
	return available["found"] or not Elements.needs_source(stance)


## True if a boulder is in reach to throw (earth's heavy attack).
func boulder_near() -> bool:
	return stance == Elements.EARTH and is_instance_valid(available["source"]) and available["source"] is Boulder


## Looks around for element sources.
func refresh_available() -> void:
	var tree := get_tree()
	var world := tree.get_first_node_in_group("world")
	var water := Callable()
	if world and world.has_method("nearest_water"):
		water = world.nearest_water
	var pos: Vector2 = get_parent().global_position
	var boulders := tree.get_nodes_in_group("boulders")
	var fires := tree.get_nodes_in_group("fire_sources")
	var winds := tree.get_nodes_in_group("wind_zones")
	for e in Elements.ORDER:
		var found := Elements.find_source(e, pos, boulders, fires, winds, water)
		in_reach[e] = found["found"] or not Elements.needs_source(e)
		if e == stance:
			available = found
	var src = available["source"]
	var boulder: Node2D = src if src is Boulder else null
	if boulder != _highlighted:
		if is_instance_valid(_highlighted):
			_highlighted.set_highlight(false)
		_highlighted = boulder
		if boulder:
			boulder.set_highlight(true)


## Aim direction for the device in use.
func compute_aim() -> Vector2:
	var facing: Vector2 = get_parent().facing if "facing" in get_parent() else Vector2.DOWN
	match GameInput.aim_mode:
		GameInput.AimMode.MOUSE:
			var to := get_global_mouse_position() - origin()
			return to.normalized() if to.length() > 2.0 else aim_dir
		GameInput.AimMode.STICK:
			var stick := GameInput.stick_aim()
			return assisted(stick if stick != Vector2.ZERO else facing, ASSIST_STICK)
		GameInput.AimMode.TOUCH:
			var t := GameInput.touch_aim
			return assisted(t if t != Vector2.ZERO else facing, ASSIST_TOUCH)
	return assisted(facing, ASSIST_STICK)


## `dir` bent toward an enemy close to it or, if there is none, toward
## something the current stance can gather.
func assisted(dir: Vector2, angle: float) -> Vector2:
	if Aim.best_target(origin(), dir, get_tree().get_nodes_in_group("targets"), angle, ASSIST_RANGE):
		return Aim.assist(origin(), dir, get_tree().get_nodes_in_group("targets"), angle, ASSIST_RANGE)
	var useful := get_tree().get_nodes_in_group("gather").filter(func(g: Node) -> bool: return g.needs() == stance)
	return Aim.assist(origin(), dir, useful, angle, ASSIST_GATHER)


## The move a slot would use right now ("" if the stance has none yet).
func move_for(slot: String) -> String:
	return Elements.move_for(stance, slot, boulder_near())


## Uses the stance's attack for `slot` (light, aoe or heavy) in aim_dir.
## Returns false (and does nothing but a little fizzle) if the stance's
## source isn't close by or it has no such attack yet, or while cooling down.
func attack(slot := Elements.LIGHT) -> bool:
	if cooldown_left > 0.0:
		if combo_step > 0 and cooldown_left <= COMBO_BUFFER and _combo_move(slot, move_for(slot)):
			_buffered_slot = slot
		return false
	var move := move_for(slot)
	var chains := _combo_move(slot, move)
	if not chains or move != combo_move:
		reset_combo()
	if move == "" or not has_source():
		reset_combo()
		cooldown_left = FIZZLE_COOLDOWN
		if is_inside_tree():
			Fx.spawn(get_parent().get_parent(), Fx.Kind.FIZZLE, origin() + aim_dir * 10.0,
				Elements.stats(stance)["color"], 0.4)
		_sound("fizzle")
		fizzled.emit(stance)
		return false
	_heavy_target = null
	if slot == Elements.HEAVY:
		_heavy_target = Aim.best_target(origin(), aim_dir, get_tree().get_nodes_in_group("targets"),
			ASSIST_HEAVY, ASSIST_RANGE + 40.0)
		if _heavy_target:
			aim_dir = (_heavy_target.hit_center() - origin()).normalized()
	if not chains:
		return _use(move)
	var step := combo_step + 1 if combo_step > 0 and combo_step < COMBO_STEPS else 1
	var ok := _use(move, step)
	combo_step = step
	combo_move = move
	if step == COMBO_STEPS:
		cooldown_left += FINISHER_RECOVERY
		combo_left = 0.0
		combo_step = 0
	else:
		combo_left = cooldown_left + COMBO_WINDOW
	last_combo_step = step
	return ok


## The step number of the last combo attack (1-3), for tests and the UI.
var last_combo_step := 0


## True for attacks that chain into a 3-step combo.
static func _combo_move(slot: String, move: String) -> bool:
	return move != "" and (slot == Elements.LIGHT or move == Elements.EARTH_PEBBLE)


func reset_combo() -> void:
	combo_step = 0
	combo_move = ""
	combo_left = 0.0
	_buffered_slot = ""


## Numbers for a light combo step: step 3 is the finisher.
static func combo_stats(s: Dictionary, step: int) -> Dictionary:
	if step < COMBO_STEPS:
		return s
	var out := s.duplicate()
	for k in FINISHER:
		if out.has(k):
			out[k] = out[k] * FINISHER[k]
	return out


## Does a move. step > 0 means a light combo step (3 = finisher).
func _use(move: String, step := 0) -> bool:
	var element := Elements.element_of(move)
	var s := combo_stats(Elements.stats(move), step)
	cooldown_left = s["cooldown"]
	# Combo steps 1 and 2 sweep their visual from alternate sides.
	var fx_turn := 0.0
	if step == 1:
		fx_turn = -0.25
	elif step == 2:
		fx_turn = 0.25
	# A martial arts pose and the swish of the move.
	if get_parent().has_method("play_pose"):
		get_parent().play_pose(pose_for(move, step), aim_dir, pose_time(move),
			Elements.stats(stance)["color"])
	_sound("boom" if s["kind"] == "slam" else "whoosh")
	# Every attack is a small step forward (the slam steps along the aim too).
	if get_parent().has_method("lunge"):
		get_parent().lunge(aim_dir, s.get("step", 0.0))
	if step == COMBO_STEPS and is_inside_tree():
		get_tree().call_group("camera", "add_trauma", 0.2)
		get_tree().call_group("camera", "kick", aim_dir, 3.0)
	var dir := aim_dir.normalized()
	var start := origin()
	var fx_parent := get_parent().get_parent()
	var targets := get_tree().get_nodes_in_group("targets")
	match s["kind"]:
		"gust":
			Fx.gust(fx_parent, start, dir.rotated(fx_turn), s["range"], s["arc"], s["color"])
			hit_cone(start, dir, s, element, targets)
			_stir(element, dir, s)
		"dirt":
			Fx.dirt(fx_parent, get_parent().global_position + Vector2(0, -3), dir.rotated(fx_turn),
				s["range"], s["arc"], s["color"])
			hit_cone(start, dir, s, element, targets)
			_stir(element, dir, s)
		"slam":
			var feet: Vector2 = get_parent().global_position
			Fx.shockwave(fx_parent, feet, s["range"], s["color"])
			Fx.burst(fx_parent, feet, s["color"], 14.0)
			get_tree().call_group("camera", "add_trauma", 0.35)
			slam_at(feet, s, targets)
			Forces.blast(get_tree(), element, feet, s["range"], s["damage"])
			Debris.burst(get_tree(), Debris.EARTH, feet, 14, 2.0, Vector2.ZERO, 1.3)
			Haptics.pulse(0.9, 0.22)
		"bolt":
			var p: Projectile
			if move == Elements.EARTH:
				p = _boulder_projectile(start, dir, s)
				_throw_boulder(p)
			elif move == Elements.EARTH_PEBBLE:
				p = _ripped_rock(start, dir, s, step)
			else:
				Fx.pull(fx_parent, available["point"] + ROCK_OFFSET * 0.5, start, s["color"])
				p = Projectile.create(move, start, dir)
				p.damage = s["damage"]
				p.push = s["step"]
				p.radius = s["radius"]
				p.height = -BODY_OFFSET.y
				p.strong = step == COMBO_STEPS
				_draw_from_water(element)
			fx_parent.add_child(p)
	if "facing" in get_parent():
		get_parent().facing = dir
	attacked.emit(element, dir)
	return true


## What the attack does to loose things, grass and fires in its cone.
func _stir(element: String, dir: Vector2, s: Dictionary) -> void:
	Forces.cone(get_tree(), element, origin(), get_parent().global_position, dir, s["range"], s["arc"],
		s["damage"])


## The water a bolt is made of leaves a ring where it's lifted out.
func _draw_from_water(element: String) -> void:
	if element == Elements.WATER:
		WaterFx.ring(get_tree(), available["point"], 1.0)
		Debris.burst(get_tree(), Debris.WATER, available["point"], 5, 2.0)


## Which pose the character strikes for a move: alternating strikes for
## the light combo, a double palm for its finisher, a fist to the ground for
## the slam, and both arms raised for lifting and throwing rocks by mind.
static func pose_for(move: String, step := 0) -> String:
	if move == Elements.EARTH_SLAM:
		return "slam"
	if move == Elements.EARTH or move == Elements.EARTH_PEBBLE:
		return "raise"
	if step == COMBO_STEPS:
		return "burst"
	return "strike_b" if step == 2 else "strike_a"


## How long he is committed to the pose of a move.
static func pose_time(move: String) -> float:
	return minf(STRIKE_TIME, Elements.stats(move)["cooldown"])


func _sound(name: String) -> void:
	if is_inside_tree() and get_tree().root.has_node("Sound"):
		get_tree().root.get_node("Sound").play(name)


## Hits every target inside the cone. Returns how many were hit.
func hit_cone(start: Vector2, dir: Vector2, s: Dictionary, element: String, targets: Array) -> int:
	var count := 0
	for t in targets:
		if Aim.in_cone(start, dir, t.hit_center(), s["range"], s["arc"], t.hit_radius):
			t.take_hit(s["damage"], dir * s["step"], element)
			if s.has("stun") and t.has_method("stun"):
				t.stun(s["stun"])
			count += 1
	if count > 0 and is_inside_tree():
		Fx.impact(get_tree(), s["damage"], dir, element)
	return count


## Earth's slam: damages, pushes away and stuns everything standing within
## range of `center`. Returns how many were hit.
func slam_at(center: Vector2, s: Dictionary, targets: Array) -> int:
	var count := 0
	for t in targets:
		var feet: Vector2 = t.global_position
		var d := feet.distance_to(center)
		if d <= s["range"] + t.hit_radius:
			var away := (feet - center).normalized() if d > 1.0 else Vector2.DOWN
			t.take_hit(s["damage"], away * s["step"], Elements.EARTH)
			if t.has_method("stun"):
				t.stun(s["stun"])
			count += 1
	if count > 0 and is_inside_tree():
		Fx.impact(get_tree(), s["damage"], Vector2.ZERO, Elements.EARTH)
	return count


## The boulder lifts off from where it lies and flies from there toward
## the enemy (or toward where you aim if no enemy is close to the aim).
func _boulder_projectile(start: Vector2, dir: Vector2, s: Dictionary) -> Projectile:
	var b: Node2D = available["source"]
	var from: Vector2 = b.global_position + ROCK_OFFSET if is_instance_valid(b) else start
	var goal: Vector2 = _heavy_target.hit_center() if _heavy_target else start + dir * s["range"] * 0.8
	var fly := goal - from
	if fly.length() < 4.0:
		fly = dir
	var p := Projectile.create(Elements.EARTH, from, fly.normalized())
	p.lift_time = 0.12
	return p


## Earth's heavy without a boulder: a rock tears out of the ground beside
## you (front-left, then front-right, then a big one straight in front
## for the third combo step), hangs for a moment, and flies at the enemy.
func _ripped_rock(start: Vector2, dir: Vector2, s: Dictionary, step: int) -> Projectile:
	var feet: Vector2 = get_parent().global_position
	var side := dir.orthogonal() * 10.0
	var spot := feet + dir * 8.0 + (side if step != 2 else -side)
	if step == COMBO_STEPS:
		spot = feet + dir * 16.0
	var fx_parent := get_parent().get_parent()
	Fx.hole(fx_parent, spot, s["color"], step == COMBO_STEPS)
	Debris.burst(get_tree(), Debris.EARTH, spot, 9 if step < COMBO_STEPS else 16, 2.0)
	Meadow.push(get_tree(), spot, 16.0, 1.0, 0.5)
	var from := spot + ROCK_OFFSET * 0.5
	var goal: Vector2 = _heavy_target.hit_center() if _heavy_target else start + dir * s["range"] * 0.8
	var fly := goal - from
	if fly.length() < 4.0:
		fly = dir
	var p := Projectile.create(Elements.EARTH_PEBBLE, from, fly.normalized())
	p.damage = s["damage"]
	p.push = s["step"]
	p.radius = s["radius"]
	p.lift_time = 0.14
	if step == COMBO_STEPS:
		p.set_rock_texture(preload("res://art/rock.png"))
	return p


## The boulder leaves the ground and flies; where it lands a new one lies.
func _throw_boulder(p: Projectile) -> void:
	var b: Node2D = available["source"]
	var world := get_tree().get_first_node_in_group("world")
	if world and world.has_method("is_open_ground"):
		p.can_land = world.is_open_ground
	if is_instance_valid(b):
		var holder := b.get_parent()
		b.remove_from_group("boulders")
		b.queue_free()
		p.landed.connect(func(at: Vector2) -> void:
			if is_instance_valid(holder):
				var nb := Boulder.new()
				nb.position = holder.to_local(at)
				holder.add_child(nb))
	_highlighted = null
	available = {"found": false, "source": null, "point": origin()}


func _draw() -> void:
	# Aim marker in the stance's colour; faint when its element isn't near.
	var c: Color = Elements.stats(stance)["color"]
	# A little further out when aiming up, to clear his head.
	var base := to_local(origin()) + aim_dir * 21.0 + Vector2(0, minf(aim_dir.y, 0.0) * 6.0)
	var side := aim_dir.orthogonal() * 3.0
	var tip := base + aim_dir * 4.0
	var a := 0.9 if cooldown_left <= 0.0 and has_source() else 0.35
	var ink := Color(0.13, 0.09, 0.18, a * 0.7)
	for o in [Vector2(1, 0), Vector2(0, 1)]:
		draw_line(base + side + o, tip + o, ink, 1.5)
		draw_line(base - side + o, tip + o, ink, 1.5)
	draw_line(base + side, tip, Color(c, a), 1.5)
	draw_line(base - side, tip, Color(c, a), 1.5)
	# Light combo: small pips under the player for the steps done so far.
	if combo_step > 0:
		var feet := to_local(get_parent().global_position) + Vector2(-6, 5)
		for i in COMBO_STEPS:
			var filled := i < combo_step
			var r := Rect2(feet + Vector2(i * 4, 0), Vector2(3, 3))
			draw_rect(r.grow(1), Color(0.13, 0.09, 0.18, 0.8))
			draw_rect(r, Color(1.0, 0.95, 0.8) if filled else Color(0.4, 0.35, 0.45))
