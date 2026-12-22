class_name HandStreaks
extends Node2D
## Streaks in the element's colour that trail the player's hands during a
## strike, with a spark on each hand while the strike is held.

## Seconds a streak takes to fade.
const FADE := 0.16

var _color := Color.TRANSPARENT
var _held := false
var _hands := [Vector2.ZERO, Vector2.ZERO]
## Lines still fading: {"from", "to" (world positions), "age"}.
var _lines: Array[Dictionary] = []


## A new strike in `color` (transparent = no streaks).
func begin(color: Color) -> void:
	_color = color


## Tells where the hands are now, from the feet. `active` = mid-strike.
func follow(left: Vector2, right: Vector2, active: bool) -> void:
	var now := [left, right]
	_held = active and _color.a > 0.0
	for i in 2:
		if _held and _hands[i].distance_to(now[i]) > 3.0:
			_lines.append({"from": to_global(_hands[i]), "to": to_global(now[i]), "age": 0.0})
		_hands[i] = now[i]


func _process(delta: float) -> void:
	if _lines.is_empty() and not _held:
		if visible:
			visible = false
		return
	visible = true
	for l in _lines:
		l["age"] += delta
	_lines = _lines.filter(func(l: Dictionary) -> bool: return l["age"] < FADE)
	queue_redraw()


func _draw() -> void:
	for l in _lines:
		var left: float = 1.0 - l["age"] / FADE
		var from := to_local(l["from"])
		var to := to_local(l["to"])
		# Whole-pixel squares, thin at the tail, so it sits in the pixel art.
		var n := int(from.distance_to(to)) + 1
		for i in n:
			var t := float(i) / n
			if t < 1.0 - left * 1.2:
				continue
			var size := 1.0 if t < 0.5 else 2.0
			draw_rect(Rect2(from.lerp(to, t).floor(), Vector2(size, size)),
				Color(_color.lightened(0.3 * t), left * (0.35 + 0.6 * t)))
	if _held:
		for h in _hands:
			var at: Vector2 = h.floor()
			draw_rect(Rect2(at - Vector2(2, 0), Vector2(4, 1)), Color(_color, 0.55))
			draw_rect(Rect2(at - Vector2(0, 2), Vector2(1, 4)), Color(_color, 0.55))
			draw_rect(Rect2(at, Vector2(1, 1)), _color.lightened(0.6))
