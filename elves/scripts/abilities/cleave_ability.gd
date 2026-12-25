extends "res://scripts/abilities/ability.gd"
## A wide, heavy melee sweep.

const Combat := preload("res://scripts/combat.gd")
const Effects := preload("res://scripts/ability_effects.gd")

@export var damage := 26.0
@export var reach := 3.8
@export var arc_degrees := 180.0


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance < reach


func use(caster: Node3D, _aim_point: Vector3) -> void:
	var arc := deg_to_rad(arc_degrees)
	Effects.fan(caster, reach, arc, colour)
	for target in Combat.targets_in_arc(caster, caster.facing_yaw, reach, arc):
		var from: Vector3 = caster.global_position - target.global_position
		target.take_hit(damage, caster, from, false, knockback)
		if caster.is_stunned():
			return  # parried
