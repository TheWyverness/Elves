extends "res://scripts/abilities/ability.gd"
## A broad, instant torrent of lightning in a straight line. It passes through
## everyone in its way; cover and the ground stop it. Parrying it does not stun.

const Combat := preload("res://scripts/combat.gd")
const Effects := preload("res://scripts/ability_effects.gd")

@export var damage := 24.0
@export var max_range := 22.0
@export var radius := 1.3  # half its width

var pierces := true  # the aim preview runs through bodies


func is_held() -> bool:
	return true


func show_preview(preview: Node3D, caster: Node3D, _yaw: float, aim_point: Vector3) -> void:
	preview.show_path(caster, self, aim_point)


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance < max_range - 4.0


func use(caster: Node3D, aim_point: Vector3) -> void:
	var from := Combat.muzzle(caster)
	var ahead := from.direction_to(aim_point)
	var to := from + ahead * max_range
	var space := caster.get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	if not wall.is_empty():
		to = wall.position
	Effects.surge(caster, from, to, radius, colour)
	var momentum: bool = caster.has_momentum()
	for target: Node3D in caster.get_tree().get_nodes_in_group("hittable"):
		if target.team == caster.team:
			continue
		var offset := target.global_position - caster.global_position
		if Vector2(offset.x, offset.z).dot(Vector2(ahead.x, ahead.z)) < 0.0:
			continue  # behind the caster
		var feet := target.global_position
		var closest := Geometry3D.get_closest_points_between_segments(from, to,
				feet + Vector3.UP * target.body_radius,
				feet + Vector3.UP * (target.body_height - target.body_radius))
		if closest[0].distance_to(closest[1]) > target.body_radius + radius:
			continue
		var middle: Vector3 = feet + Vector3.UP * target.body_height * 0.6
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, middle, 1)).is_empty():
			continue  # behind cover
		target.take_hit(damage * caster.ability_power, caster, -offset, false, knockback, false,
				momentum, Combat.Blow.BLAST, true)
