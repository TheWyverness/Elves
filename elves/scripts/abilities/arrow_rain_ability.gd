extends "res://scripts/abilities/ability.gd"
## A volley that falls on a chosen spot after a short warning. Cover does not
## stop it, and parrying it does not stun the archer.

const Arena := preload("res://scripts/arena.gd")
const Effects := preload("res://scripts/ability_effects.gd")
const Zone := preload("res://scripts/abilities/damage_zone.gd")
const Combat := preload("res://scripts/combat.gd")
const Sound := preload("res://scripts/sound.gd")

@export var damage := 8.0  # per volley
@export var volleys := 3
@export var delay := 0.6   # warning before the first volley
@export var interval := 0.45
@export var radius := 3.5
@export var max_range := 18.0
@export var slow_time := 0.0  # on each unblocked volley


## What one volley looks and sounds like.
func volley_effects(caster: Node3D, at: Vector3) -> void:
	Effects.rain(caster, at, radius, colour)
	Sound.play("shot")


func blow() -> Combat.Blow:
	return Combat.Blow.PIERCE


func is_held() -> bool:
	return true


func show_preview(preview: Node3D, caster: Node3D, _yaw: float, aim_point: Vector3) -> void:
	var at := _spot(caster, aim_point)
	var found := caster.get_tree().get_nodes_in_group("hittable").any(func(t: Node3D) -> bool:
		return t.team != caster.team and not Combat.hidden(t, caster.team) \
				and Zone.in_circle(t, at, radius))
	preview.show_spot(at, radius, colour, found)


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance > 3.0 and distance < max_range


func use(caster: Node3D, aim_point: Vector3) -> void:
	var zone := Zone.new()
	zone.ability = self
	zone.caster = caster
	zone.at = _spot(caster, aim_point)
	zone.momentum = caster.has_momentum()
	zone.ticks = volleys
	zone.wait = delay
	zone.interval = interval
	Effects.ring_at(caster, zone.at, radius, colour)
	caster.get_parent().add_child(zone)


## The point on the ground under the aim, no further than the range.
func _spot(caster: Node3D, aim_point: Vector3) -> Vector3:
	var offset := Vector2(aim_point.x - caster.global_position.x,
			aim_point.z - caster.global_position.z).limit_length(max_range)
	var x := caster.global_position.x + offset.x
	var z := caster.global_position.z + offset.y
	return Vector3(x, Arena.height_at(x, z), z)
