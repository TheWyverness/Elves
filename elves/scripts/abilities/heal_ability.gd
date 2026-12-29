extends "res://scripts/abilities/ability.gd"
## Restores the caster's health.

const Effects := preload("res://scripts/ability_effects.gd")

@export var amount := 22.0


func is_useful(caster: Node3D, _distance: float) -> bool:
	return caster.health <= caster.stats.max_health - amount


func use(caster: Node3D, _aim_point: Vector3) -> void:
	Effects.ring(caster, 1.2, colour, true)
	caster.heal(amount)
