class_name Interactable
extends Node2D
## Something you can walk up to and use: the map table, a building spot.
## While you're close, its prompt shows and the use button (E, A or USE)
## calls use().

signal used

## How close you have to be, in world pixels.
@export var reach := 30.0
## Where the prompt floats, above its position.
@export var prompt_height := 30.0
## What the prompt says. Set `describe` instead if the text changes.
var label := ""
var describe := Callable()
## Whether it can be used right now. If not, the prompt still says why, but
## the button keeps its normal job. Always usable if not set.
var usable := Callable()


static func create(text: String, at: Vector2, how_high := 30.0, how_close := 30.0) -> Interactable:
	var i := Interactable.new()
	i.label = text
	i.position = at
	i.prompt_height = how_high
	i.reach = how_close
	return i


func _ready() -> void:
	add_to_group("interactables")


func prompt() -> String:
	return describe.call() if describe.is_valid() else label


func can_use() -> bool:
	return usable.call() if usable.is_valid() else true


func use() -> void:
	used.emit()


## The closest one in reach of `pos` (null = none).
static func nearest(tree: SceneTree, pos: Vector2) -> Interactable:
	var best: Interactable = null
	var best_d := INF
	for i: Interactable in tree.get_nodes_in_group("interactables"):
		var d := pos.distance_to(i.global_position)
		if d <= i.reach and d < best_d:
			best_d = d
			best = i
	return best
