extends CPUParticles2D
## Floating specks around the camera: pollen by day, fireflies at night.

const DAY := Color(1.0, 0.95, 1.0, 0.7)
const NIGHT := Color(1.0, 0.92, 0.45, 1.0)


func _ready() -> void:
	add_to_group("night_lights")


func set_darkness(d: float) -> void:
	modulate = DAY.lerp(NIGHT, d)
	# Fireflies are brighter than the dark around them.
	self_modulate = Color(1, 1, 1) * (1.0 + d * 1.5)
