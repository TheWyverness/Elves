extends "res://scripts/arrow.gd"
## A Magic missile in flight. Parried, it turns on whoever cast it.

const Arena := preload("res://scripts/arena.gd")

var quarry: Node3D
var turn_rate := 3.0


func _guide(delta: float) -> void:
	# A fallen or not yet arrived target is no longer "hittable".
	if not is_instance_valid(quarry) or not quarry.is_in_group("hittable") \
			or Combat.hidden(quarry, shooter.team):
		quarry = null
		return  # flies on straight
	var mark: Vector3 = quarry.global_position + Vector3.UP * quarry.body_height * 0.6
	var wish := global_position.direction_to(mark)
	# Rides over rising ground on the way.
	var height := global_position.y - Arena.height_at(global_position.x, global_position.z)
	if height < 0.8 and global_position.distance_to(mark) > 3.0:
		wish = (wish + Vector3.UP * 0.8).normalized()
	var angle := direction.angle_to(wish)
	if angle < 0.001:
		return
	var axis := direction.cross(wish)
	axis = axis.normalized() if axis.length() > 0.001 else Vector3.UP
	direction = direction.rotated(axis, minf(angle, turn_rate * delta)).normalized()
	_point_along_path()


func _on_reflected(fired_by: Node3D) -> void:
	quarry = fired_by
