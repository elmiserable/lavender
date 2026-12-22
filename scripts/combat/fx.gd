class_name Fx
extends Node2D
## Short-lived combat visuals drawn in code: the tool swing, the gust of
## air, the line showing power being pulled from a source, impact bursts
## floating damage numbers, and the fizzle when an element isn't near. Each one fades out and removes itself.

enum Kind { SWING, GUST, PULL, BURST, NUMBER, FIZZLE, SHOCKWAVE, DIRT, HOLE }

var kind := Kind.BURST
var color := Color.WHITE
var dir := Vector2.RIGHT
var reach := 20.0
var arc := 90.0
var to := Vector2.ZERO
var text := ""
var life := 0.25
var _t := 0.0
var _seed := 0.0


## Hit-stop: the whole game freezes for a split second when a hit lands,
## which makes blows feel heavy. Longer for harder hits. Off in headless
## runs (tests).
static var _stop_until := 0


static func hitstop(tree: SceneTree, seconds: float) -> void:
	if tree == null or DisplayServer.get_name() == "headless":
		return
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	if until <= _stop_until:
		return
	_stop_until = until
	Engine.time_scale = 0.05
	tree.create_timer(seconds, true, false, true).timeout.connect(func() -> void:
		if Time.get_ticks_msec() >= _stop_until - 5:
			Engine.time_scale = 1.0)


## A hit landed: hit-stop and a small camera nudge in the blow's direction.
static func impact(tree: SceneTree, damage: float, dir: Vector2) -> void:
	hitstop(tree, clampf(0.03 + damage * 0.01, 0.03, 0.1))
	if tree:
		tree.call_group("camera", "kick", dir, 1.5 + damage * 0.4)


static func spawn(parent: Node, fx_kind: Kind, pos: Vector2, fx_color: Color,
		fx_life := 0.25) -> Fx:
	var f := Fx.new()
	f.kind = fx_kind
	f.color = fx_color
	f.life = fx_life
	f.z_index = 6
	f._seed = randf() * 10.0
	parent.add_child(f)
	f.global_position = pos
	return f


static func swing(parent: Node, pos: Vector2, d: Vector2, r: float, a: float, c: Color) -> Fx:
	var f := spawn(parent, Kind.SWING, pos, c, 0.16)
	f.dir = d
	f.reach = r
	f.arc = a
	return f


static func gust(parent: Node, pos: Vector2, d: Vector2, r: float, a: float, c: Color) -> Fx:
	var f := spawn(parent, Kind.GUST, pos, c, 0.35)
	f.dir = d
	f.reach = r
	f.arc = a
	return f


static func pull(parent: Node, from: Vector2, target: Vector2, c: Color) -> Fx:
	var f := spawn(parent, Kind.PULL, from, c, 0.22)
	f.to = target - from
	return f


static func burst(parent: Node, pos: Vector2, c: Color, size := 8.0) -> Fx:
	var f := spawn(parent, Kind.BURST, pos, c, 0.25)
	f.reach = size
	return f


## Earth's light attack: a spray of dry dirt and dust thrown in a cone.
static func dirt(parent: Node, pos: Vector2, d: Vector2, r: float, a: float, c: Color) -> Fx:
	var f := spawn(parent, Kind.DIRT, pos, c, 0.55)
	f.dir = d
	f.reach = r
	f.arc = a
	f.z_index = 5
	return f


## The pit left where a rock was torn out of the ground.
static func hole(parent: Node, pos: Vector2, c: Color, big := false) -> Fx:
	var f := spawn(parent, Kind.HOLE, pos, c, 1.2)
	f.reach = 5.0 if big else 3.0
	f.z_index = -3
	return f


static func shockwave(parent: Node, pos: Vector2, r: float, c: Color) -> Fx:
	var f := spawn(parent, Kind.SHOCKWAVE, pos, c, 0.4)
	f.reach = r
	f.z_index = 1
	return f


static func number(parent: Node, pos: Vector2, value: float, c: Color) -> Fx:
	var f := spawn(parent, Kind.NUMBER, pos, c, 0.7)
	f.text = str(int(round(value)))
	f.z_index = 30
	return f


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var p := clampf(_t / life, 0.0, 1.0)
	var c := color
	c.a = 1.0 - p
	match kind:
		Kind.SWING:
			# A crescent sweeping across the arc.
			var a0 := dir.angle() - deg_to_rad(arc) * 0.5
			var sweep := deg_to_rad(arc) * minf(1.0, p * 2.5)
			draw_arc(Vector2.ZERO, reach, a0, a0 + sweep, 10, c, 3.0)
			draw_arc(Vector2.ZERO, reach - 4.0, a0, a0 + sweep, 10, Color(c, c.a * 0.5), 2.0)
		Kind.GUST:
			# Streaks rushing outward through the cone.
			for i in 7:
				var ang := dir.angle() + deg_to_rad(arc) * ((i / 6.0) - 0.5)
				var d := Vector2.from_angle(ang)
				var r0 := reach * (0.15 + p * 0.85) - 10.0 + sin(_seed + i * 2.3) * 5.0
				draw_line(d * maxf(4.0, r0), d * maxf(6.0, r0 + 12.0), c, 1.5)
		Kind.PULL:
			# A dotted stream from the source to the player.
			for i in 6:
				var k := fmod(i / 6.0 + p * 1.5, 1.0)
				draw_circle(to * k + Vector2(0, sin(k * PI) * -6.0), 2.0 * (1.0 - p * 0.5), c)
		Kind.BURST:
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0 + _seed)
				draw_circle(d * reach * p, 2.0 * (1.0 - p) + 0.5, c)
		Kind.SHOCKWAVE:
			# A flattened ring of dust racing outward along the ground.
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
			var r := reach * (0.2 + 0.8 * sqrt(p))
			draw_arc(Vector2.ZERO, r, 0, TAU, 32, c, 3.0 * (1.0 - p) + 1.0)
			draw_arc(Vector2.ZERO, r * 0.75, 0, TAU, 28, Color(c, c.a * 0.4), 2.0)
			for i in 10:
				var d := Vector2.from_angle(TAU * i / 10.0 + _seed)
				draw_circle(d * r, 2.5 * (1.0 - p) + 0.5, Color(c.darkened(0.2), c.a))
			draw_set_transform(Vector2.ZERO)
		Kind.DIRT:
			# Clumps and grains fly out fast, slow down and drop to the
			# ground; a pale dust cloud lingers and fades behind them.
			var ease := 1.0 - pow(1.0 - minf(1.0, p * 1.6), 3.0)
			for i in 10:
				var h := fmod(sin(_seed * 13.1 + i * 7.7) * 43758.5, 1.0)
				var h2 := fmod(sin(_seed * 5.3 + i * 3.1) * 12345.6, 1.0)
				var ang := dir.angle() + deg_to_rad(arc) * (absf(h) - 0.5)
				var dist := reach * (0.45 + absf(h2) * 0.6) * ease
				var pos := Vector2.from_angle(ang) * dist
				var r := 2.0 + reach * 0.1 * ease
				var dust := Color(c.lightened(0.2), (1.0 - p) * 0.4)
				var dr: float = roundf(r * (0.6 + absf(h2) * 0.5))
				draw_rect(Rect2((pos * 0.85).round() - Vector2(dr, dr * 0.6), Vector2(dr * 2.0, dr * 1.2)), dust)
			for i in 48:
				var h := fmod(sin(_seed * 9.7 + i * 12.9) * 43758.5, 1.0)
				var h2 := fmod(sin(_seed * 2.9 + i * 4.3) * 24634.6, 1.0)
				var ang := dir.angle() + deg_to_rad(arc) * (absf(h) - 0.5)
				var dist := reach * (0.3 + absf(h2) * 0.85) * ease
				var drop := 10.0 * p * p * (0.5 + absf(h2))  # grains fall as they fly
				var pos := Vector2.from_angle(ang) * dist + Vector2(0, drop - 4.0 * ease)
				var size := 3.0 if i % 5 == 0 else 2.0 if i % 2 == 0 else 1.0
				var grain := c.darkened(0.35 * absf(h2)) if i % 2 == 0 else c.darkened(0.55)
				draw_rect(Rect2(pos.round(), Vector2(size, size)), Color(grain, c.a))
		Kind.HOLE:
			var fade := 1.0 - maxf(0.0, p - 0.6) / 0.4
			# A small oval pit with a lighter rim of loose soil.
			var w := reach
			var rim := Color(0.62, 0.46, 0.32, fade * 0.9)
			var pit := Color(0.2, 0.12, 0.13, fade * 0.85)
			draw_rect(Rect2(-w + 1, -2, w * 2 - 2, 1), rim)
			draw_rect(Rect2(-w, -1, w * 2, 2), pit)
			draw_rect(Rect2(-w + 1, 1, w * 2 - 2, 1), pit)
			draw_rect(Rect2(-w - 1, 0, 1, 1), rim)
			draw_rect(Rect2(w, 0, 1, 1), rim)
		Kind.FIZZLE:
			# A few dull sparks that drop and fade: nothing happened.
			for i in 4:
				var d := Vector2.from_angle(_seed + i * 1.7) * (3.0 + p * 5.0)
				draw_circle(d + Vector2(0, p * 6.0), 1.2, Color(c.lerp(Color(0.5, 0.5, 0.55), 0.6), c.a * 0.8))
		Kind.NUMBER:
			var font := ThemeDB.fallback_font
			var y := -14.0 * p - 4.0
			var outline := Color(0.13, 0.09, 0.18, c.a)
			for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				draw_string(font, Vector2(-10, y) + o, text, HORIZONTAL_ALIGNMENT_CENTER, 20, 8, outline)
			draw_string(font, Vector2(-10, y), text, HORIZONTAL_ALIGNMENT_CENTER, 20, 8, c)
