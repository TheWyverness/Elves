extends "res://scripts/abilities/ability.gd"
## A rallying shout: the caster and allies close by do more damage for a while.

const Effects := preload("res://scripts/ability_effects.gd")

@export var radius := 8.0
@export var duration := 6.0
@export var bonus := 0.25


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance < 16.0


func use(caster: Node3D, _aim_point: Vector3) -> void:
	Effects.ring(caster, radius, colour, true)
	for ally: Node3D in caster.get_tree().get_nodes_in_group("hittable"):
		if ally.team == caster.team and ally.has_method("empower") \
				and ally.global_position.distance_to(caster.global_position) <= radius:
			ally.empower(duration, bonus * caster.ability_power)
