extends "res://scripts/abilities/ability.gd"
## A spell that flies in a straight line: Firebolt and Frost lance.

const Arrow := preload("res://scripts/arrow.gd")
const Combat := preload("res://scripts/combat.gd")

@export var damage := 10.0
@export var speed := 24.0
@export var max_range := 24.0
@export var radius := 0.3
@export var slow_time := 0.0


func is_aimed() -> bool:
	return true


func show_preview(preview: Node3D, caster: Node3D, _yaw: float, aim_point: Vector3) -> void:
	preview.show_path(caster, self, aim_point)


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance > 3.2 and distance < max_range


func use(caster: Node3D, aim_point: Vector3) -> void:
	_launch(Arrow.new(), caster, aim_point)


## Sends this spell on its way. spell is an arrow.gd or one that extends it.
func _launch(spell: Arrow, caster: Node3D, aim_point: Vector3) -> void:
	var from := Combat.muzzle(caster)
	spell.shooter = caster
	spell.momentum = caster.has_momentum()
	spell.damage = damage * caster.ability_power
	spell.speed = speed
	spell.max_range = max_range
	spell.radius = radius
	spell.slow_time = slow_time
	spell.is_spell = true
	spell.push = knockback
	spell.colour = colour
	spell.direction = from.direction_to(aim_point)
	spell.position = from
	caster.get_parent().add_child(spell)
