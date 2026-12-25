class_name GoalPanel
extends Control
## What you have and what to do next: resources and the current goal in the
## top right corner, the prompt over a thing you can use, and a banner when
## you arrive somewhere or finish something.

const INK := Color(0.1, 0.07, 0.15, 0.85)
const BANNER_TIME := 3.0
const ICONS := {"wood": preload("res://art/wood_icon.png"), "stone": preload("res://art/stone_icon.png"),
	"clay": preload("res://art/clay_icon.png"), "metal": preload("res://art/metal_icon.png")}

var _title := ""
var _note := ""
var _banner_left := 0.0
## How much each resource counter still bounces after a pickup.
var _bounce := {}
var _seen := {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seen = Progress.bag.duplicate()
	Progress.changed.connect(_on_changed)
	Progress.person_found.connect(_on_person_found)


## Shows a big title with a smaller line under it for a few seconds.
func announce(title: String, note := "") -> void:
	_title = title
	_note = note
	_banner_left = BANNER_TIME


func _on_changed() -> void:
	for r in Progress.RESOURCES:
		if Progress.bag[r] != _seen.get(r, 0):
			_bounce[r] = 1.0
	_seen = Progress.bag.duplicate()


func _on_person_found(_region: String) -> void:
	announce("You freed someone", "They will wait for you in your base")
	Sound.play("boom", -6.0)
	Haptics.pulse(0.5, 0.2)


## One line that says what to do next.
static func goal_text() -> String:
	if Progress.region != Regions.BASE:
		if not Regions.has_person(Progress.region):
			return ""
		if Progress.has_found(Progress.region):
			var next := Progress.next_building()
			if next != "" and Buildings.DATA[next]["person"] == Progress.region and not Progress.can_afford(next):
				return "Collect %s for the %s" % [Buildings.missing_text(next), str(Buildings.DATA[next]["name"]).to_lower()]
			return "Collect more, or go home"
		var all: int = Regions.get_def(Progress.region)["person"]["guards"]
		var tree := Engine.get_main_loop() as SceneTree
		return "Clear the Hush around the glowing one: %d / %d" % [
			all - tree.get_nodes_in_group("guards").size(), all]
	var b := Progress.next_building()
	if b == "":
		return "Everything is built"
	var def: Dictionary = Buildings.DATA[b]
	var place: String = Regions.get_def(def["person"])["name"]
	if not Progress.has_found(def["person"]):
		return "Next: use the map to go to the %s" % place
	if not Progress.can_afford(b):
		return "Next: %s for the %s" % [Buildings.missing_text(b), str(def["name"]).to_lower()]
	return "Next: build the %s" % str(def["name"]).to_lower()


func _process(delta: float) -> void:
	_banner_left = maxf(0.0, _banner_left - delta)
	for r in _bounce:
		_bounce[r] = maxf(0.0, _bounce[r] - delta * 5.0)
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var x := size.x - 44.0
	for r in ["metal", "clay", "stone", "wood"]:
		var count := str(Progress.bag[r])
		x -= font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_text(font, Vector2(x, 20.0 - 4.0 * _bounce.get(r, 0.0)), count, 12, Color.WHITE)
		x -= 27.0
		draw_texture_rect(ICONS[r], Rect2(x, 6, 24, 20), false)
		x -= 12.0
	var goal := goal_text()
	var w := font.get_string_size(goal, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	_text(font, Vector2(size.x - 44.0 - w, 38), goal, 10, Color(1.0, 0.89, 0.63))
	_draw_prompt(font)
	if _banner_left > 0.0:
		var a := clampf(minf(_banner_left / 0.6, (BANNER_TIME - _banner_left) / 0.3), 0.0, 1.0)
		_centered(font, size.y - 74.0, _title, 26, Color(1, 1, 1, a))
		_centered(font, size.y - 54.0, _note, 12, Color(1.0, 0.89, 0.63, a))


func _draw_prompt(font: Font) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not is_instance_valid(player.get("in_reach")):
		return
	var thing: Interactable = player.in_reach
	var at := get_viewport().get_canvas_transform() * (thing.global_position - Vector2(0, thing.prompt_height))
	var button := GameInput.use_button()
	var text := thing.prompt()
	if not thing.can_use():
		button = ""
	var bw := 0.0 if button == "" else font.get_string_size(button, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 8.0
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var box := Rect2(at.x - (bw + tw + 16.0) / 2.0, at.y - 20.0, bw + tw + 16.0, 20.0)
	box.position.x = clampf(box.position.x, 4.0, maxf(4.0, size.x - box.size.x - 4.0))
	box.position.y = clampf(box.position.y, 46.0, size.y - 24.0)
	draw_rect(box, INK)
	if button != "":
		draw_rect(Rect2(box.position + Vector2(4, 3), Vector2(bw, 14)), Color(1.0, 0.89, 0.63))
		draw_string(font, box.position + Vector2(8, 14), button, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
	draw_string(font, box.position + Vector2(bw + 10, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)


func _centered(font: Font, y: float, text: String, fs: int, c: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_text(font, Vector2((size.x - w) / 2.0, y), text, fs, c)


func _text(font: Font, pos: Vector2, text: String, fs: int, c: Color) -> void:
	draw_string(font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, INK.a * c.a))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
