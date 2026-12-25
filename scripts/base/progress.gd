extends Node
## Everything the player has achieved: resources, missions, buildings. It
## outlives the trips between places and is saved the moment it changes, so
## nothing is ever lost, also when a browser tab is closed.
## Available everywhere as the "Progress" autoload.

signal changed
## A mission was just finished.
signal mission_done(region: String)

const VERSION := 1
const SAVE_FILE := "user://progress.json"
const RESOURCES := ["wood", "stone"]

## The place you're in. Not saved: a new session starts in the base.
var region := Regions.BASE
var bag := {"wood": 0, "stone": 0}
## How far each mission is, by place. Counting goes on over several trips.
var mission_counts := {}
var built: Array[String] = []
## Where it is saved ("" = nowhere). Off in runs without a screen (tests).
var save_file := SAVE_FILE if DisplayServer.get_name() != "headless" else ""
var _save_soon := false


func _ready() -> void:
	load_game()


func add_resource(resource: String, amount: int) -> void:
	bag[resource] = bag.get(resource, 0) + amount
	var mission := Regions.mission_of(region)
	if mission.get("kind", "") == "collect" and mission["resource"] == resource:
		_advance(amount)
	_touch()


## A Hush in the place you're in was defeated.
func add_defeat() -> void:
	if Regions.mission_of(region).get("kind", "") == "defeat":
		_advance(1)
		_touch()


func _advance(amount: int) -> void:
	var goal: int = Regions.mission_of(region)["count"]
	var before: int = mission_counts.get(region, 0)
	mission_counts[region] = mini(goal, before + amount)
	if before < goal and mission_counts[region] >= goal:
		mission_done.emit(region)


func mission_count(id: String) -> int:
	return mission_counts.get(id, 0)


func is_mission_done(id: String) -> bool:
	var mission := Regions.mission_of(id)
	return not mission.is_empty() and mission_count(id) >= mission["count"]


func is_open(id: String) -> bool:
	var needs: String = Regions.get_def(id).get("needs", "")
	return needs == "" or needs in built


func can_afford(building: String) -> bool:
	var cost: Dictionary = Buildings.DATA[building]["cost"]
	return cost.keys().all(func(r: String) -> bool: return bag.get(r, 0) >= cost[r])


func can_build(building: String) -> bool:
	return building not in built and is_mission_done(Buildings.DATA[building]["mission"]) and can_afford(building)


## Pays for a building and marks it as standing. Returns false if it can't.
func build(building: String) -> bool:
	if not can_build(building):
		return false
	var cost: Dictionary = Buildings.DATA[building]["cost"]
	for r in cost:
		bag[r] -= cost[r]
	built.append(building)
	_touch()
	return true


## The next building to work toward ("" = all stand).
func next_building() -> String:
	for b in Buildings.ORDER:
		if b not in built:
			return b
	return ""


func start_over() -> void:
	bag = {"wood": 0, "stone": 0}
	mission_counts = {}
	built.clear()
	_touch()


func _touch() -> void:
	changed.emit()
	if save_file != "" and not _save_soon:
		_save_soon = true  # several changes in one frame are saved once
		save_game.call_deferred()


func save_game() -> void:
	_save_soon = false
	if save_file == "":
		return
	var f := FileAccess.open(save_file, FileAccess.WRITE)
	if f == null:
		push_warning("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({"version": VERSION, "bag": bag,
		"missions": mission_counts, "built": built}))


## Reads the save. Anything missing, broken or unknown is simply left out.
func load_game() -> void:
	if save_file == "" or not FileAccess.file_exists(save_file):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_file)) != OK or not json.data is Dictionary:
		push_warning("The save could not be read, starting fresh")
		return
	var data: Dictionary = json.data
	var saved_bag = data.get("bag")
	if saved_bag is Dictionary:
		for r in RESOURCES:
			bag[r] = maxi(0, int(saved_bag.get(r, 0)))
	var saved_missions = data.get("missions")
	if saved_missions is Dictionary:
		for id in saved_missions:
			if not Regions.mission_of(id).is_empty():
				mission_counts[id] = clampi(int(saved_missions[id]), 0, Regions.mission_of(id)["count"])
	var saved_built = data.get("built")
	if saved_built is Array:
		for b in saved_built:
			if Buildings.DATA.has(b) and b not in built:
				built.append(b)
	changed.emit()
