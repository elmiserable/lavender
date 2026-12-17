class_name PlayerCombat
extends Node2D
## The player's attacks. Lives as a child of the player.
##
## Stances: you are always in one of the four element stances (earth,
## water, fire, air) and switch between them. The attack button uses the
## stance's element, but only if its source is close by (see
## Elements.find_source); otherwise it fizzles and does nothing. The tool
## hit is a separate button that always works.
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
const BODY_OFFSET := Vector2(0, -8)
const ASSIST_STICK := 15.0
const ASSIST_TOUCH := 22.0
const ASSIST_RANGE := 160.0
const FIZZLE_COOLDOWN := 0.25

var aim_dir := Vector2.DOWN
var stance := Elements.EARTH
## Source of the current stance's element: {"found", "source", "point"}.
var available := {"found": false, "source": null, "point": Vector2.ZERO}
## Which of the four elements have a source in reach right now.
var in_reach := {}
var cooldown_left := 0.0

var _highlighted: Node2D


func _ready() -> void:
	z_index = 5
	z_as_relative = false


func _physics_process(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)
	_read_stance_input()
	refresh_available()
	aim_dir = compute_aim()
	var wants := Input.is_action_just_pressed("attack")
	var wants_tool := Input.is_action_just_pressed("tool_hit") or GameInput.take_touch_tool()
	if GameInput.take_touch_attack():
		wants = true
		if GameInput.touch_aim != Vector2.ZERO:
			aim_dir = _assisted(GameInput.touch_aim, ASSIST_TOUCH)
	if wants:
		attack()
	elif wants_tool:
		tool_hit()
	queue_redraw()


func _read_stance_input() -> void:
	for i in Elements.ORDER.size():
		if Input.is_action_just_pressed("stance_%d" % i):
			set_stance(Elements.ORDER[i])
	if Input.is_action_just_pressed("stance_next"):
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


func has_source() -> bool:
	return available["found"]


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
		in_reach[e] = found["found"]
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
			return _assisted(stick if stick != Vector2.ZERO else facing, ASSIST_STICK)
		GameInput.AimMode.TOUCH:
			var t := GameInput.touch_aim
			return _assisted(t if t != Vector2.ZERO else facing, ASSIST_TOUCH)
	return _assisted(facing, ASSIST_STICK)


func _assisted(dir: Vector2, angle: float) -> Vector2:
	return Aim.assist(origin(), dir, get_tree().get_nodes_in_group("targets"), angle, ASSIST_RANGE)


## Uses the stance's element in aim_dir. Returns false (and does nothing
## but a little fizzle) if its source isn't close by, or while cooling down.
func attack() -> bool:
	if cooldown_left > 0.0:
		return false
	if not available["found"]:
		cooldown_left = FIZZLE_COOLDOWN
		if is_inside_tree():
			Fx.spawn(get_parent().get_parent(), Fx.Kind.FIZZLE, origin() + aim_dir * 10.0,
				Elements.stats(stance)["color"], 0.4)
		fizzled.emit(stance)
		return false
	return _use(stance)


## The weak tool hit. Works anywhere, in any stance.
func tool_hit() -> bool:
	if cooldown_left > 0.0:
		return false
	return _use(Elements.TOOL)


func _use(element: String) -> bool:
	var s := Elements.stats(element)
	cooldown_left = s["cooldown"]
	var dir := aim_dir.normalized()
	var start := origin()
	var fx_parent := get_parent().get_parent()
	var targets := get_tree().get_nodes_in_group("targets")
	match s["kind"]:
		"swing":
			Fx.swing(fx_parent, start, dir, s["range"], s["arc"], s["color"])
			hit_cone(start, dir, s, element, targets)
		"gust":
			Fx.gust(fx_parent, start, dir, s["range"], s["arc"], s["color"])
			hit_cone(start, dir, s, element, targets)
		"bolt":
			Fx.pull(fx_parent, available["point"] + BODY_OFFSET * 0.5, start, s["color"])
			var p := Projectile.create(element, start, dir)
			if element == Elements.EARTH:
				_throw_boulder(p)
			fx_parent.add_child(p)
	if "facing" in get_parent():
		get_parent().facing = dir
	attacked.emit(element, dir)
	return true


## Hits every target inside the cone. Returns how many were hit.
func hit_cone(start: Vector2, dir: Vector2, s: Dictionary, element: String, targets: Array) -> int:
	var count := 0
	for t in targets:
		if Aim.in_cone(start, dir, t.hit_center(), s["range"], s["arc"], t.hit_radius):
			t.take_hit(s["damage"], dir * s["push"], element)
			count += 1
	return count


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
	var base := to_local(origin()) + aim_dir * 16.0
	var side := aim_dir.orthogonal() * 3.0
	var tip := base + aim_dir * 4.0
	var a := 0.9 if cooldown_left <= 0.0 and available["found"] else 0.35
	var ink := Color(0.13, 0.09, 0.18, a * 0.7)
	for o in [Vector2(1, 0), Vector2(0, 1)]:
		draw_line(base + side + o, tip + o, ink, 1.5)
		draw_line(base - side + o, tip + o, ink, 1.5)
	draw_line(base + side, tip, Color(c, a), 1.5)
	draw_line(base - side, tip, Color(c, a), 1.5)
