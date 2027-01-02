extends "res://scripts/abilities/ability.gd"
## A shockwave all around the caster. Jumping or flying avoids it.

const Combat := preload("res://scripts/combat.gd")
const Effects := preload("res://scripts/ability_effects.gd")

@export var damage := 20.0
@export var radius := 4.5
@export var stun_time := 0.7
## Lets a hovering caster still slam the ground below.
@export var max_height_gap := 3.0


func is_held() -> bool:
	return true


func show_preview(preview: Node3D, caster: Node3D, yaw: float, _aim_point: Vector3) -> void:
	var found := Combat.targets_in_arc(caster, yaw, radius, TAU, max_height_gap, true)
	# A guest does not know who is in the air, so she counts everyone in range.
	var lands := found.any(func(target: Node3D) -> bool:
		return caster.puppet or not (target.has_method("is_airborne") and target.is_airborne()))
	preview.show_area(caster, yaw, radius, TAU, colour, lands)


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance < radius


func use(caster: Node3D, _aim_point: Vector3) -> void:
	Effects.ring(caster, radius, colour)
	var momentum: bool = caster.has_momentum()
	for target in Combat.targets_in_arc(caster, caster.facing_yaw, radius, TAU, max_height_gap):
		if target.has_method("is_airborne") and target.is_airborne():
			continue
		var from: Vector3 = caster.global_position - target.global_position
		var result: Combat.Result = target.take_hit(damage * caster.ability_power, caster, from, false, knockback,
				false, momentum, Combat.Blow.SLAM)
		if result == Combat.Result.HIT:
			target.stun(stun_time)
		if caster.is_stunned():
			return  # parried
