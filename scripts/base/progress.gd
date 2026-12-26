extends Node
## Everything the player has achieved: resources, people, and what stands in
## the base. It outlives the trips between places and is saved the moment it
## changes, so nothing is ever lost, also when a browser tab is closed.
## Available everywhere as the "Progress" autoload.
##
## It knows what things cost and what comes first. Whether something fits
## where you want it is up to Placement.

signal changed
## The person in a place was just freed.
signal person_found(region: String)

const VERSION := 3
const SAVE_FILE := "user://progress.json"
## What a mission took in version 1 saves, which had no people yet. Whoever
## had finished one keeps it as the person found there.
const OLD_MISSIONS := {"forest": 9, "lake": 5, "hills": 8}
## The houses of saves up to version 2 are gone. You get back what they cost,
## and the places they opened stay open.
const OLD_HOUSES := {
	"house_wood": {"opened": "lake", "cost": {"wood": 9}},
	"house_stone": {"opened": "hills", "cost": {"wood": 6, "stone": 12, "clay": 6}},
	"house_big": {"opened": "", "cost": {"wood": 9, "stone": 18, "clay": 6, "metal": 6}},
}
const RESOURCES := ["wood", "stone", "clay", "metal"]
## More than this could get slow on a phone.
const MAX_PLACED := 250

## The place you're in. Not saved: a new session starts in the base.
var region := Regions.BASE
var bag := {"wood": 0, "stone": 0, "clay": 0, "metal": 0}
## The people who joined you, by the place they were found in.
var people: Array[String] = []
## Everything that stands in the base, ruins too.
var placed: Array[Placed] = []
## How much land is open (see BaseLand.SIZES).
var land := 0
## Paving you laid (true) or lifted (false), by cell.
var paving := {}
## Places on the map that were closed at first and no longer are.
var opened: Array[String] = []
## Where it is saved ("" = nowhere). Off in runs without a screen (tests).
var save_file := SAVE_FILE if DisplayServer.get_name() != "headless" else ""
var _save_soon := false


func _ready() -> void:
	_reset()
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
	return Regions.get_def(id).get("needs", "") == "" or id in opened


func _open_places(needs: String) -> void:
	for id in Regions.ORDER:
		if Regions.get_def(id).get("needs", "") == needs and id not in opened:
			opened.append(id)


## What you don't have yet out of `cost`.
func lacks(cost: Dictionary) -> Dictionary:
	var missing := {}
	for r in cost:
		if cost[r] > bag.get(r, 0):
			missing[r] = cost[r] - bag.get(r, 0)
	return missing


func _pay(cost: Dictionary, share := 1) -> void:
	for r in cost:
		bag[r] = bag.get(r, 0) - cost[r] * share


func count(kind: String) -> int:
	return placed.reduce(func(n: int, p: Placed) -> int: return n + int(p.kind == kind), 0)


func has_built(kind: String) -> bool:
	return count(kind) > 0


## Why you can't place one of these now, in a few words ("" = you can).
func locked(kind: String) -> String:
	var def := Placeables.get_def(kind)
	if def.has("person") and not has_found(def["person"]):
		return "First find the person in the %s" % Regions.get_def(def["person"])["name"]
	if def.has("needs") and not has_built(def["needs"]):
		return "First build the %s" % str(Placeables.get_def(def["needs"])["name"]).to_lower()
	if def.get("building", false) and has_built(kind):
		return "Already built"
	if def.get("ruin", false) and count(kind) >= BaseLand.ruin_count(kind):
		return "None left"
	var missing := lacks(def["cost"])
	if not missing.is_empty():
		return "Needs %s more" % Placeables.list_text(missing)
	if placed.size() >= MAX_PLACED and kind != Placeables.PAVING and not def.get("building", false):
		return "The base is full"
	return ""


## Pays for a thing and puts it in the base (null = you can't).
func place(kind: String, at: Vector2) -> Placed:
	if kind == Placeables.PAVING or not Placeables.DATA.has(kind) or locked(kind) != "":
		return null
	_pay(Placeables.get_def(kind)["cost"])
	var p := Placed.create(kind, at)
	placed.append(p)
	_open_places(kind)
	_touch()
	return p


func move(thing: Placed, at: Vector2) -> void:
	thing.at = at
	_touch()


## Takes a decoration or a ruin away and gives back all it cost.
func remove(thing: Placed) -> bool:
	if thing not in placed or Placeables.is_building(thing.kind):
		return false
	placed.erase(thing)
	_pay(Placeables.get_def(thing.kind)["cost"], -1)
	_touch()
	return true


func pave(cell: Vector2i, on: bool) -> void:
	if on == BaseLand.is_old_paving(cell):
		paving.erase(cell)
	else:
		paving[cell] = on
	_touch()


## Why more forest can't be cleared now ("" = it can).
func land_locked() -> String:
	if land >= BaseLand.SIZES.size() - 1:
		return "All the land is open"
	if not has_built(Placeables.MAKER):
		return "First build the decoration maker"
	var missing := lacks(BaseLand.SIZES[land + 1]["cost"])
	return "" if missing.is_empty() else "Needs %s more" % Placeables.list_text(missing)


## Pays for the next size of land.
func clear_forest() -> bool:
	if land_locked() != "":
		return false
	land += 1
	_pay(BaseLand.SIZES[land]["cost"])
	_open_places(BaseLand.SIZES[land]["id"])
	_touch()
	return true


## What to work toward next: {id, goal, cost, person}. Empty = all done.
func next_step() -> Dictionary:
	if not has_built(Placeables.MAKER):
		var def := Placeables.get_def(Placeables.MAKER)
		return {"id": Placeables.MAKER, "goal": "build the decoration maker", "cost": def["cost"], "person": def["person"]}
	if land < BaseLand.SIZES.size() - 1:
		var next: Dictionary = BaseLand.SIZES[land + 1]
		return {"id": next["id"], "goal": "clear forest for a %s" % str(next["name"]).to_lower(), "cost": next["cost"], "person": ""}
	return {}


## The open place that has the most of what the next step still needs ("" = nothing needed).
func next_trip() -> String:
	var step := next_step()
	if step.is_empty():
		return ""
	if step["person"] != "" and not has_found(step["person"]):
		return step["person"]
	var missing := lacks(step["cost"])
	var best := ""
	var most := 0
	for id in Regions.ORDER:
		var has := missing.keys().filter(func(r: String) -> bool: return r in Regions.gives(id)).size()
		if is_open(id) and has > most:
			most = has
			best = id
	return best


func start_over() -> void:
	_reset()
	_touch()


func _reset() -> void:
	bag = {"wood": 0, "stone": 0, "clay": 0, "metal": 0}
	people.clear()
	opened.clear()
	paving = {}
	land = 0
	placed.clear()
	for r in BaseLand.RUINS:
		placed.append(Placed.create(r[0], r[1]))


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
	f.store_string(JSON.stringify({"version": VERSION, "bag": bag, "people": people,
		"opened": opened, "land": land,
		"placed": placed.map(func(p: Placed) -> Array: return [p.kind, p.at.x, p.at.y]),
		"paving": paving.keys().map(func(c: Vector2i) -> Array: return [c.x, c.y, int(paving[c])])}))


## Reads the save. Anything missing, broken or unknown is simply left out.
func load_game() -> void:
	if save_file == "" or not FileAccess.file_exists(save_file):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_file)) != OK or not json.data is Dictionary:
		push_warning("The save could not be read, starting fresh")
		return
	var data: Dictionary = json.data
	_reset()
	var saved_bag = data.get("bag")
	if saved_bag is Dictionary:
		for r in RESOURCES:
			bag[r] = maxi(0, _number(saved_bag.get(r)))
	for id in _list(data.get("people", _people_of_old_save(data))):
		if id is String and Regions.has_person(id) and id not in people:
			people.append(id)
	for id in _list(data.get("opened")):
		if id is String and Regions.DATA.has(id) and id not in opened:
			opened.append(id)
	land = clampi(_number(data.get("land")), 0, BaseLand.SIZES.size() - 1)
	if data.get("placed") is Array:
		_load_placed(data["placed"])
	for c in _list(data.get("paving")):
		if c is Array and c.size() == 3:
			paving[Vector2i(_number(c[0]), _number(c[1]))] = _number(c[2]) == 1
	if _number(data.get("version")) < 3:
		_give_back_houses(_list(data.get("built")))
	changed.emit()


func _load_placed(list: Array) -> void:
	placed.clear()
	var land_ever := BaseLand.area_px(BaseLand.SIZES.size() - 1)
	var seen := {}
	for p in list:
		if not (p is Array and p.size() == 3 and p[0] is String and Placeables.DATA.has(p[0])) \
				or p[0] == Placeables.PAVING or placed.size() > MAX_PLACED:
			continue
		var at := Placeables.snap(p[0], Vector2(_number(p[1]), _number(p[2])))
		var many := BaseLand.ruin_count(p[0]) if Placeables.is_ruin(p[0]) else 1 if Placeables.is_building(p[0]) else MAX_PLACED
		if not land_ever.has_point(at) or seen.has(at) or count(p[0]) >= many:
			continue
		seen[at] = true
		placed.append(Placed.create(p[0], at))


func _give_back_houses(built: Array) -> void:
	for house in OLD_HOUSES:
		if house in built:
			_pay(OLD_HOUSES[house]["cost"], -1)
			var place_opened: String = OLD_HOUSES[house]["opened"]
			if place_opened != "" and place_opened not in opened:
				opened.append(place_opened)


static func _number(value: Variant) -> int:
	return int(value) if value is float or value is int else 0


static func _list(value: Variant) -> Array:
	return value if value is Array else []


func _people_of_old_save(data: Dictionary) -> Array:
	var missions = data.get("missions")
	if not missions is Dictionary:
		return []
	return OLD_MISSIONS.keys().filter(func(id: String) -> bool:
		return _number(missions.get(id)) >= OLD_MISSIONS[id])
