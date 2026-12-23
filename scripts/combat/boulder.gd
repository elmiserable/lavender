class_name Boulder
extends LooseBody
## A boulder lying on the ground. Blocks the way (you can shove it, slowly),
## and is the source for earth's heavy attack: stand next to one and attack to
## throw it. Where it lands it lies again, ready to be thrown once more.


func _init() -> void:
	build("rock")
	name = "Boulder"


func _ready() -> void:
	super()
	add_to_group("boulders")


## Lights the boulder up a little while it's the one you'd throw.
func set_highlight(on: bool) -> void:
	sprite.modulate = Color(1.25, 1.2, 1.1) if on else Color.WHITE
