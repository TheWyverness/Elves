extends "res://scripts/abilities/ability.gd"
## A wide, heavy melee sweep. The damage is shared evenly by everyone it hits.

const Combat := preload("res://scripts/combat.gd")
const Effects := preload("res://scripts/ability_effects.gd")

@export var damage := 26.0
@export var reach := 3.8
@export var arc_degrees := 180.0


func is_held() -> bool:
	return true


func show_preview(preview: Node3D, caster: Node3D, yaw: float, _aim_point: Vector3) -> void:
	var arc := deg_to_rad(arc_degrees)
	var found := Combat.targets_in_arc(caster, yaw, reach, arc, 2.0, true)
	preview.show_area(caster, yaw, reach, arc, colour, not found.is_empty())


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance < reach


func use(caster: Node3D, _aim_point: Vector3) -> void:
	var arc := deg_to_rad(arc_degrees)
	Effects.fan(caster, reach, arc, colour)
	var targets := Combat.targets_in_arc(caster, caster.facing_yaw, reach, arc)
	# Shared out before anyone is hit. A blocker still takes up her share.
	var share: float = damage * caster.ability_power / maxi(targets.size(), 1)
	var momentum: bool = caster.has_momentum()
	for target in targets:
		var from: Vector3 = caster.global_position - target.global_position
		target.take_hit(share, caster, from, false, knockback, false, momentum,
				Combat.Blow.CLEAVE)
		if caster.is_stunned():
			return  # parried
