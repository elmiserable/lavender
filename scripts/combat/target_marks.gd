class_name TargetMarks
extends RefCounted
## The little marks drawn over anything you can hit: stars while stunned and
## a health bar while hurt. Call these from the target's own _draw().


## Little stars circling `head` (in the drawing node's own space).
static func stun_stars(on: CanvasItem, head: Vector2) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for i in 3:
		var a := t * 5.0 + TAU * i / 3.0
		var p := head + Vector2(cos(a) * 7.0, sin(a) * 2.5)
		on.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(1.0, 0.9, 0.45))
		on.draw_rect(Rect2(p - Vector2(0, 2), Vector2(1, 1)), Color(1.0, 0.95, 0.7))


## A small health bar centred on `top`. `filled` goes from 0 to 1.
static func health_bar(on: CanvasItem, top: Vector2, filled: float) -> void:
	var w := 16.0
	var pos := top - Vector2(w / 2.0, 0)
	on.draw_rect(Rect2(pos - Vector2(1, 1), Vector2(w + 2, 4)), Color(0.13, 0.09, 0.18, 0.9))
	on.draw_rect(Rect2(pos, Vector2(w * filled, 2)), Color(0.85, 0.35, 0.4))
