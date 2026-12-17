class_name EarthSpike
extends Node2D
## Earth's light attack: a stone spike bursting out of the ground. Hits
## whatever stands on that spot the moment it appears, then crumbles away.

const FRAMES := [0, 1, 2, 2, 2, 2, 3, 3]
const FPS := 22.0

var sprite: Sprite2D
var _t := 0.0


func _init() -> void:
	name = "EarthSpike"
	sprite = Sprite2D.new()
	sprite.texture = preload("res://art/earth_spike.png")
	sprite.hframes = 4
	sprite.centered = false
	sprite.offset = -Vector2(8, 21)
	add_child(sprite)


## Damages every target whose feet are within `s.radius` of `pos`.
## Returns how many were hit.
static func hit_at(pos: Vector2, dir: Vector2, s: Dictionary, targets: Array) -> int:
	var count := 0
	for t in targets:
		var feet: Vector2 = t.global_position
		if feet.distance_to(pos) <= s["radius"] + t.hit_radius:
			t.take_hit(s["damage"], (dir + Vector2(0, -0.3)).normalized() * s["push"], Elements.EARTH)
			count += 1
	return count


func _process(delta: float) -> void:
	_t += delta
	var i := int(_t * FPS)
	if i >= FRAMES.size():
		queue_free()
		return
	sprite.frame = FRAMES[i]
	sprite.modulate.a = 1.0 if i < FRAMES.size() - 1 else 0.6
