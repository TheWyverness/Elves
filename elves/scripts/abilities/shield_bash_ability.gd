extends "res://scripts/abilities/ability.gd"
## A short, hard shove with the shield that stuns and throws enemies back.

const Combat := preload("res://scripts/combat.gd")
const Effects := preload("res://scripts/ability_effects.gd")

@export var damage := 12.0
@export var reach := 2.4
@export var arc_degrees := 100.0
@export var stun_time := 0.9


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
	var momentum: bool = caster.has_momentum()
	for target in Combat.targets_in_arc(caster, caster.facing_yaw, reach, arc):
		var from: Vector3 = caster.global_position - target.global_position
		var result: Combat.Result = target.take_hit(damage * caster.ability_power, caster, from, false, knockback,
				false, momentum, Combat.Blow.SLAM)
		if result == Combat.Result.HIT:
			target.stun(stun_time)
		if caster.is_stunned():
			return  # parried
