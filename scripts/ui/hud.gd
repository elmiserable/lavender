extends Control
## A small panel in the top-left corner: which element your attack would
## use right now, plus a one-line reminder of the controls for the device
## you're using.

const HINTS := {
	GameInput.AimMode.KEYS: "Move: WASD   Aim: mouse   Attack: click / J   Dash: Space",
	GameInput.AimMode.MOUSE: "Move: WASD   Aim: mouse   Attack: left click   Dash: Space",
	GameInput.AimMode.STICK: "Move: left stick   Aim: right stick   Attack: RT / X   Dash: A",
	GameInput.AimMode.TOUCH: "Tap ATTACK, or drag from it to aim and let go",
}

var _element := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var player := get_tree().get_first_node_in_group("player")
	var element := Elements.TOOL
	if player and player.has_node("Combat"):
		element = player.get_node("Combat").current_element()
	var font := ThemeDB.fallback_font
	var ec: Color = Elements.stats(element)["color"]
	var text := "Attack: %s" % Elements.NAMES[element]
	if element == Elements.TOOL:
		text += "  (no element nearby)"
	draw_rect(Rect2(6, 6, 8, 8), Color(0.13, 0.09, 0.18, 0.8))
	draw_rect(Rect2(7, 7, 6, 6), ec)
	_shadow_text(font, Vector2(18, 14), text, 10, Color.WHITE)
	_shadow_text(font, Vector2(8, 26), HINTS[GameInput.aim_mode], 8, Color(1, 1, 1, 0.7))


func _shadow_text(font: Font, pos: Vector2, text: String, fs: int, c: Color) -> void:
	draw_string(font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.07, 0.15, 0.8))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
