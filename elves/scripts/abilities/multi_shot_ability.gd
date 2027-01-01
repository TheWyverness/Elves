extends "res://scripts/abilities/ability.gd"
## A fan of arrows loosed together. Up close several can strike the same target.

const Arrow := preload("res://scripts/arrow.gd")
const Combat := preload("res://scripts/combat.gd")

@export var damage := 7.0  # per arrow
@export var arrows := 5
@export var spread_degrees := 30.0
@export var speed := 30.0
@export var max_range := 25.0


func is_held() -> bool:
	return true


func show_preview(preview: Node3D, caster: Node3D, yaw: float, _aim_point: Vector3) -> void:
	var arc := deg_to_rad(spread_degrees)
	var found := Combat.targets_in_arc(caster, yaw, max_range, arc)
	preview.show_area(caster, yaw, max_range, arc, colour, not found.is_empty())


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance > 2.5 and distance < 14.0


func use(caster: Node3D, aim_point: Vector3) -> void:
	var from := Combat.muzzle(caster)
	var ahead := from.direction_to(aim_point)
	var momentum: bool = caster.has_momentum()
	var half := deg_to_rad(spread_degrees) / 2.0
	for i in arrows:
		var arrow := Arrow.new()
		arrow.shooter = caster
		arrow.momentum = momentum
		arrow.damage = damage * caster.ability_power
		arrow.speed = speed
		arrow.max_range = max_range
		arrow.push = knockback
		arrow.direction = ahead.rotated(Vector3.UP, lerpf(-half, half, i / maxf(arrows - 1, 1.0)))
		arrow.position = from
		caster.get_parent().add_child(arrow)
