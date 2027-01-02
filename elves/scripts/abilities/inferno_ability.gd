extends "res://scripts/abilities/ability.gd"
## A short cone of fire that follows the caster's aim and burns everyone in it
## several times over. A stun, a fall or raising the shield puts it out.

const Combat := preload("res://scripts/combat.gd")
const Flames := preload("res://scripts/abilities/flames.gd")

@export var damage := 8.0  # per burn
@export var burns := 3
@export var interval := 0.5
@export var reach := 5.0
@export var arc_degrees := 60.0


func is_held() -> bool:
	return true


func show_preview(preview: Node3D, caster: Node3D, yaw: float, _aim_point: Vector3) -> void:
	var arc := deg_to_rad(arc_degrees)
	var found := Combat.targets_in_arc(caster, yaw, reach, arc, 2.0, true)
	preview.show_area(caster, yaw, reach, arc, colour, not found.is_empty())


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance < reach - 0.5


func use(caster: Node3D, _aim_point: Vector3) -> void:
	var flames := Flames.new()
	flames.ability = self
	flames.caster = caster
	flames.momentum = caster.has_momentum()
	caster.get_parent().add_child(flames)
