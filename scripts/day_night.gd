class_name DayNight
extends CanvasModulate
## Time of day. Tints the whole world (warm morning, bright noon, golden
## evening, blue night) and tells lights and glowing windows how dark it is.
## Anything in the "night_lights" group gets set_darkness(0..1) every frame.

signal hour_changed(hour: int)

## Current time in hours, 0-24.
@export_range(0.0, 24.0) var time_of_day := 9.0
## How many real minutes one in-game day lasts.
@export var day_length_minutes := 10.0
@export var running := true

## Colour at each hour. Values in between blend smoothly.
const KEYS := [
	[0.0, Color(0.30, 0.32, 0.58)],
	[4.5, Color(0.32, 0.34, 0.60)],
	[6.0, Color(0.85, 0.66, 0.70)],
	[7.5, Color(1.0, 0.92, 0.84)],
	[10.0, Color(1.0, 1.0, 1.0)],
	[16.0, Color(1.0, 0.98, 0.94)],
	[18.0, Color(1.0, 0.80, 0.62)],
	[19.3, Color(0.78, 0.56, 0.68)],
	[20.5, Color(0.40, 0.40, 0.68)],
	[24.0, Color(0.30, 0.32, 0.58)],
]

var _last_hour := -1


func _ready() -> void:
	_apply()


func _process(delta: float) -> void:
	if running:
		time_of_day = fmod(time_of_day + delta * 24.0 / (day_length_minutes * 60.0), 24.0)
	_apply()


static func color_at(hour: float) -> Color:
	for i in range(KEYS.size() - 1):
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if hour >= a[0] and hour <= b[0]:
			var t: float = (hour - a[0]) / maxf(0.001, b[0] - a[0])
			return (a[1] as Color).lerp(b[1], t)
	return KEYS[0][1]


## 0 at full daylight, 1 in the middle of the night.
static func darkness_at(hour: float) -> float:
	var c := color_at(hour)
	var brightness := (c.r + c.g + c.b) / 3.0
	return clampf((0.95 - brightness) / 0.5, 0.0, 1.0)


func darkness() -> float:
	return darkness_at(time_of_day)


func _apply() -> void:
	color = color_at(time_of_day)
	var d := darkness()
	get_tree().call_group("night_lights", "set_darkness", d)
	var h := int(time_of_day)
	if h != _last_hour:
		_last_hour = h
		hour_changed.emit(h)
