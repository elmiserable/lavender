class_name Fx
extends Node2D
## Short-lived combat visuals drawn in code: the tool swing, the gust of
## air, the line showing power being pulled from a source, impact bursts
## floating damage numbers, and the fizzle when an element isn't near. Each one fades out and removes itself.

enum Kind { SWING, GUST, PULL, BURST, NUMBER, FIZZLE, SHOCKWAVE }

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
