extends RefCounted
## Sparks thrown off by a hit.

const Vfx := preload("res://scripts/vfx.gd")

const LIFETIME := 0.3


static func sparks(parent: Node, at: Vector3, colour: Color) -> void:
	Vfx.fade(Vfx.sprite(parent, at, Vfx.SPARK, colour, 1.3), LIFETIME)
	Vfx.particles(parent, at, Vfx.STAR, colour, 16, LIFETIME * 1.5, 0.22, 4.5, Vector3.DOWN * 6.0)
