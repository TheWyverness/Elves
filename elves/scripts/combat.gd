extends RefCounted
## Things shared by everything that can attack or be hit.

enum Result { HIT, BLOCKED, PARRIED }

const DamageNumber := preload("res://scripts/damage_number.gd")

const ORANGE := Color(1.0, 0.65, 0.15)  # a hit
const BLUE := Color(0.4, 0.65, 1.0)     # a block
const WHITE := Color(1.0, 1.0, 1.0)     # a parry
const YELLOW := Color(1.0, 0.9, 0.3)    # stuns and warnings


## Floating text in the world.
static func popup(parent: Node, at: Vector3, text: String, colour: Color) -> void:
	var label := DamageNumber.new()
	label.text = text
	label.colour = colour
	label.position = at + Vector3(randf_range(-0.3, 0.3), 2.3, 0)
	parent.add_child(label)
