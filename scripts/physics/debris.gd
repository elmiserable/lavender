class_name Debris
extends Node2D
## Bits that fly: splinters, clods of earth, water drops, leaves, and puffs
## of steam and smoke. Each bit has a real position on the ground plus a
## height, so it arcs up, falls, bounces and comes to rest where it landed.
## All of them live in one node, which keeps hundreds of bits cheap.
##
##   Debris.burst(get_tree(), Debris.WOOD, position, 10)

const WOOD := "wood"
const EARTH := "earth"
const STONE := "stone"
const WATER := "water"
const LEAVES := "leaves"
const STEAM := "steam"
const SMOKE := "smoke"
const EMBERS := "embers"

## gravity: how fast it falls. bounce: speed kept after hitting the ground.
## speed / up: how hard it's thrown sideways and upward. rest: seconds it
## lies around before fading. drag: how fast the air slows it.
const KINDS := {
	WOOD: {"colors": [Color("#935c3e"), Color("#b98150"), Color("#6e4134"), Color("#dcaa6c")],
		"gravity": 260.0, "bounce": 0.45, "speed": 55.0, "up": 90.0, "rest": 4.0, "drag": 1.2,
		"size": Vector2i(2, 5)},
	EARTH: {"colors": [Color("#6a4436"), Color("#8b5d40"), Color("#4a2f30")],
		"gravity": 300.0, "bounce": 0.2, "speed": 42.0, "up": 80.0, "rest": 2.0, "drag": 1.5,
		"size": Vector2i(1, 2)},
	STONE: {"colors": [Color("#6e6c84"), Color("#9391a6"), Color("#4d4a62")],
		"gravity": 320.0, "bounce": 0.4, "speed": 50.0, "up": 80.0, "rest": 3.0, "drag": 1.2,
		"size": Vector2i(1, 3)},
	WATER: {"colors": [Color("#62afd2"), Color("#c9f0f0"), Color("#3d84b8")],
		"gravity": 280.0, "bounce": 0.0, "speed": 45.0, "up": 85.0, "rest": 0.0, "drag": 0.8,
		"size": Vector2i(1, 2)},
	LEAVES: {"colors": [Color("#41894b"), Color("#66a852"), Color("#2c6a46"), Color("#9dcc62")],
		"gravity": 22.0, "bounce": 0.0, "speed": 20.0, "up": 14.0, "rest": 1.5, "drag": 1.6,
		"size": Vector2i(1, 2)},
	STEAM: {"colors": [Color(0.93, 0.96, 1.0, 0.55), Color(0.82, 0.88, 0.95, 0.5)],
		"gravity": -26.0, "bounce": 0.0, "speed": 12.0, "up": 14.0, "rest": 0.0, "drag": 1.5,
		"size": Vector2i(3, 6), "life": 1.1},
	SMOKE: {"colors": [Color(0.24, 0.2, 0.27, 0.45), Color(0.36, 0.32, 0.38, 0.4)],
		"gravity": -22.0, "bounce": 0.0, "speed": 5.0, "up": 12.0, "rest": 0.0, "drag": 1.0,
		"size": Vector2i(2, 5), "life": 1.4},
	EMBERS: {"colors": [Color("#f2c94c"), Color("#f0a850"), Color("#ffe3a0")],
		"gravity": -18.0, "bounce": 0.0, "speed": 12.0, "up": 22.0, "rest": 0.0, "drag": 0.6,
		"size": Vector2i(1, 1), "life": 1.0},
}
const MAX_BITS := 320
const FADE := 0.4

## Each bit: {"kind", "at", "speed", "z", "up", "color", "size", "age", "life", "down"}
var _bits: Array[Dictionary] = []
## Leaves and smoke drift along with this.
var wind := Vector2(10, 3)


func _ready() -> void:
	add_to_group("debris")
	z_index = 7
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Throws `count` bits of `kind` from `at` (a spot on the ground), starting
## `height` above it. `push` adds a speed in one direction.
static func burst(tree: SceneTree, kind: String, at: Vector2, count := 8, height := 4.0,
		push := Vector2.ZERO, power := 1.0) -> void:
	if tree:
		tree.call_group("debris", "throw_bits", kind, at, count, height, push, power)


func throw_bits(kind: String, at: Vector2, count := 8, height := 4.0, push := Vector2.ZERO,
		power := 1.0) -> void:
	var k: Dictionary = KINDS[kind]
	for i in count:
		if _bits.size() >= MAX_BITS:
			_bits.pop_front()
		var out := Vector2.from_angle(randf() * TAU) * float(k["speed"]) * randf_range(0.3, 1.0) * power
		out.y *= 0.6
		var small: int = k["size"].x
		var large: int = k["size"].y
		var long := randi_range(small, large)
		_bits.append({
			"kind": kind, "at": at + out.normalized() * randf() * 3.0, "speed": out + push * randf_range(0.5, 1.0),
			"z": height * randf_range(0.5, 1.2), "up": float(k["up"]) * randf_range(0.4, 1.0) * power,
			"color": k["colors"].pick_random(), "age": 0.0, "down": -1.0,
			"size": Vector2(long, 2 if kind == WOOD else long),
			"life": float(k.get("life", 6.0)) * randf_range(0.7, 1.0), "sway": randf() * TAU,
		})


func bit_count() -> int:
	return _bits.size()


func _process(delta: float) -> void:
	if _bits.is_empty():
		return
	advance(delta)
	queue_redraw()


func advance(delta: float) -> void:
	for i in range(_bits.size() - 1, -1, -1):
		var b := _bits[i]
		var k: Dictionary = KINDS[b["kind"]]
		b["age"] += delta
		if b["down"] < 0.0:
			b["up"] -= k["gravity"] * delta
			b["z"] += b["up"] * delta
			b["speed"] *= exp(-k["drag"] * delta)
			b["at"] += b["speed"] * delta
			if b["kind"] in [LEAVES, SMOKE, STEAM, EMBERS]:
				b["at"] += wind * delta
				b["up"] *= exp(-1.2 * delta)
			if b["kind"] == LEAVES:
				b["at"].x += sin(b["age"] * 5.0 + b["sway"]) * 14.0 * delta
			if b["z"] <= 0.0 and b["up"] < 0.0:
				b["z"] = 0.0
				if b["kind"] == WATER and randf() < 0.3:
					WaterFx.ring(get_tree() if is_inside_tree() else null, b["at"], 0.4)
				if -b["up"] * k["bounce"] > 14.0:
					b["up"] = -b["up"] * k["bounce"]
					b["speed"] *= 0.6
				else:
					b["down"] = 0.0
			if b["age"] >= b["life"]:
				_bits.remove_at(i)
		else:
			b["down"] += delta
			if b["down"] >= k["rest"] + (FADE if k["rest"] > 0.0 else 0.0):
				_bits.remove_at(i)


func _draw() -> void:
	for b in _bits:
		var k: Dictionary = KINDS[b["kind"]]
		var c: Color = b["color"]
		var size: Vector2 = b["size"]
		if k.has("life"):  # smoke and steam swell and thin out
			var t: float = b["age"] / b["life"]
			c.a *= 1.0 - t
			if b["kind"] != EMBERS:
				size *= 1.0 + t * 0.8
		elif b["down"] > k["rest"]:
			c.a *= 1.0 - (b["down"] - k["rest"]) / FADE
		if b["down"] < 0.0 and b["kind"] == WOOD and int(b["age"] * 14.0 + b["sway"]) % 2 == 0:
			size = Vector2(size.y, size.x)  # tumbles
		var at: Vector2 = (b["at"] - Vector2(0, b["z"]) - size / 2.0).round()
		draw_rect(Rect2(at, size.round()), c)
