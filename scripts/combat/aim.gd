class_name Aim
extends RefCounted
## Aiming helpers.
## Light aim assist: if a target sits close to where you're aiming, the aim
## bends toward it. Used for the controller stick and touch, never the mouse.


## Returns `dir` bent toward the best target within `max_angle_deg` of it
## and within `max_range` of `origin`. Targets need hit_center().
static func assist(origin: Vector2, dir: Vector2, targets: Array,
		max_angle_deg := 15.0, max_range := 160.0) -> Vector2:
	if dir == Vector2.ZERO:
		return dir
	dir = dir.normalized()
	var best := dir
	var best_score := INF
	for t in targets:
		if not is_instance_valid(t):
			continue
		var to: Vector2 = t.hit_center() - origin
		var dist := to.length()
		if dist < 1.0 or dist > max_range:
			continue
		var angle := absf(rad_to_deg(dir.angle_to(to)))
		if angle > max_angle_deg:
			continue
		# Prefer targets close to the aim line, then closer ones.
		var score := angle + dist * 0.05
		if score < best_score:
			best_score = score
			best = to.normalized()
	return best


## True if `point` is inside a cone from `origin` facing `dir`.
static func in_cone(origin: Vector2, dir: Vector2, point: Vector2, reach: float,
		arc_deg: float, extra := 0.0) -> bool:
	var to := point - origin
	var dist := to.length()
	if dist > reach + extra:
		return false
	if dist <= extra:
		return true
	return absf(rad_to_deg(dir.angle_to(to))) <= arc_deg * 0.5
