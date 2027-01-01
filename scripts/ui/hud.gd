extends Control
## A small panel in the top-left corner: the four stances (which one you're
## in, and which elements are close by), plus a one-line reminder of the
## controls for the device you're using.

const HINTS := {
	GameInput.AimMode.KEYS: "Stance 1-4 / Q E   Light J   Heavy K   AoE F   Dash Space   Walk C",
	GameInput.AimMode.MOUSE: "Stance 1-4 / wheel   Light: left click   Heavy: right click   AoE: F",
	GameInput.AimMode.STICK: "Stance: D-pad / LB RB   Light: X   Heavy: Y   AoE: B   Dash: A",
	GameInput.AimMode.TOUCH: "Stance: right-edge buttons. LIGHT / HEAVY: tap or drag to aim.",
}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var player := get_tree().get_first_node_in_group("player")
	var combat: Node = player.get_node("Combat") if player and player.has_node("Combat") else null
	var font := ThemeDB.fallback_font
	# One chip per stance: the current one is outlined, a bright dot means
	# its element is close by.
	var x := 6.0
	for i in Elements.ORDER.size():
		var e: String = Elements.ORDER[i]
		var c: Color = Elements.stats(e)["color"]
		var current: bool = combat != null and combat.stance == e
		var near: bool = combat != null and combat.in_reach.get(e, false)
		var label := "%d %s" % [i + 1, Elements.NAMES[e]]
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 16.0
		var r := Rect2(x, 5, w, 13)
		draw_rect(r, Color(0.13, 0.09, 0.18, 0.75 if current else 0.45))
		if current:
			draw_rect(r, Color(c, 1.0), false, 1.0)
		draw_circle(Vector2(x + 6, 11.5), 2.5, c if near else Color(c, 0.25))
		draw_string(font, Vector2(x + 11, 15), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
			Color(1, 1, 1, 1.0 if current else 0.6))
		x += w + 3.0
	var status := ""
	if combat:
		var e: String = combat.stance
		if e == Elements.EARTH:
			status = "Earth works anywhere. Heavy: " + ("throws the boulder" if combat.boulder_near()
				else "no boulder near, throws a small rock")
		elif combat.has_source():
			status = "%s ready (light attack only so far)" % Elements.NAMES[e]
		else:
			status = "No %s close by: attacks fizzle" % Elements.NAMES[e].to_lower()
	_shadow_text(font, Vector2(8, 30), status, 9, Color.WHITE)
	_shadow_text(font, Vector2(8, 41), HINTS[GameInput.aim_mode], 8, Color(1, 1, 1, 0.7))
	if get_tree().get_first_node_in_group("base_builder") and GameInput.aim_mode != GameInput.AimMode.TOUCH:
		_shadow_text(font, Vector2(8, 52), "Build: %s" % GameInput.build_button(), 8, Color(1, 1, 1, 0.7))


func _shadow_text(font: Font, pos: Vector2, text: String, fs: int, c: Color) -> void:
	draw_string(font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.07, 0.15, 0.8))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
