extends "res://scripts/abilities/ability.gd"
## A ring of embers that travels with the caster and burns enemies inside it.

const Aura := preload("res://scripts/abilities/ember_aura.gd")

@export var damage := 5.0  # per burn
@export var burns := 6
@export var interval := 1.0
@export var radius := 3.5


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance < radius + 1.5


func use(caster: Node3D, _aim_point: Vector3) -> void:
	var aura := Aura.new()
	aura.ability = self
	aura.caster = caster
	aura.momentum = caster.has_momentum()
	caster.get_parent().add_child(aura)
