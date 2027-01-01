class_name Placed
extends RefCounted
## One thing standing in the base: what it is (see Placeables) and where its
## feet are, in world pixels.

var kind := ""
var at := Vector2.ZERO


static func create(what: String, where: Vector2) -> Placed:
	var p := Placed.new()
	p.kind = what
	p.at = where
	return p
