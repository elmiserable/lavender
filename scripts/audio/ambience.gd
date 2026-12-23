class_name Ambience
extends Node
## The sound of the place itself: wind that swells with the gusts you see in
## the grass, and water lapping when you're near it.

var _wind: AudioStreamPlayer
var _water: AudioStreamPlayer
var _t := 0.0
var _near_water := 0.0
var _check_in := 0.0


func _ready() -> void:
	_wind = Sound.loop(self, "wind_loop", -26.0)
	_water = Sound.loop(self, "water_loop", -60.0)


func _process(delta: float) -> void:
	_t += delta
	_check_in -= delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	if _check_in <= 0.0:
		_check_in = 0.25
		var world := get_tree().get_first_node_in_group("world")
		var w: Vector2 = world.nearest_water(player.global_position, 90.0) if world else Vector2.INF
		_near_water = 0.0 if w == Vector2.INF else 1.0 - w.distance_to(player.global_position) / 90.0
	var gust := sin(player.global_position.x * 0.022 - _t * 0.9) * 0.5 + 0.5
	_wind.volume_db = lerpf(_wind.volume_db, linear_to_db(0.05 + 0.09 * gust * gust), minf(1.0, delta * 2.0))
	_water.volume_db = lerpf(_water.volume_db, linear_to_db(0.001 + 0.22 * _near_water), minf(1.0, delta * 3.0))
