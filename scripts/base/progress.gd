extends Node
## Everything the player has achieved: resources, people, buildings. It
## outlives the trips between places and is saved the moment it changes, so
## nothing is ever lost, also when a browser tab is closed.
## Available everywhere as the "Progress" autoload.

signal changed
## The person in a place was just freed.
signal person_found(region: String)

const VERSION := 2
const SAVE_FILE := "user://progress.json"
## What a mission took in version 1 saves, which had no people yet. Whoever
## had finished one keeps it as the person found there.
const OLD_MISSIONS := {"forest": 9, "lake": 5, "hills": 8}
const RESOURCES := ["wood", "stone", "clay", "metal"]

## The place you're in. Not saved: a new session starts in the base.
var region := Regions.BASE
var bag := {"wood": 0, "stone": 0, "clay": 0, "metal": 0}
## The people who joined you, by the place they were found in.
var people: Array[String] = []
var built: Array[String] = []
## Where it is saved ("" = nowhere). Off in runs without a screen (tests).
var save_file := SAVE_FILE if DisplayServer.get_name() != "headless" else ""
var _save_soon := false


func _ready() -> void:
	load_game()


func add_resource(resource: String, amount: int) -> void:
	bag[resource] = bag.get(resource, 0) + amount
	_touch()


## The person in the place you're in was freed and joins you.
func find_person() -> void:
	if not Regions.has_person(region) or has_found(region):
		return
	people.append(region)
	person_found.emit(region)
	_touch()


func has_found(id: String) -> bool:
	return id in people


func is_open(id: String) -> bool:
	var needs: String = Regions.get_def(id).get("needs", "")
	return needs == "" or needs in built


func can_afford(building: String) -> bool:
	var cost: Dictionary = Buildings.DATA[building]["cost"]
	return cost.keys().all(func(r: String) -> bool: return bag.get(r, 0) >= cost[r])


func can_build(building: String) -> bool:
	return building not in built and has_found(Buildings.DATA[building]["person"]) and can_afford(building)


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
	bag = {"wood": 0, "stone": 0, "clay": 0, "metal": 0}
	people.clear()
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
		"people": people, "built": built}))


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
	var saved_built = data.get("built")
	if saved_built is Array:
		for b in saved_built:
			if Buildings.DATA.has(b) and b not in built:
				built.append(b)
	var saved_people = data.get("people", _people_of_old_save(data))
	if saved_people is Array:
		for id in saved_people:
			if id is String and Regions.has_person(id) and id not in people:
				people.append(id)
	changed.emit()


func _people_of_old_save(data: Dictionary) -> Array:
	var missions = data.get("missions")
	if not missions is Dictionary:
		return []
	return OLD_MISSIONS.keys().filter(func(id: String) -> bool:
		return int(missions.get(id, 0)) >= OLD_MISSIONS[id])
