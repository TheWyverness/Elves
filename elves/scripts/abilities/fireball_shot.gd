extends "res://scripts/arrow.gd"
## A Fireball in flight. A parry of a direct hit sends it back like any shot.

const Effects := preload("res://scripts/ability_effects.gd")
const Sound := preload("res://scripts/sound.gd")

var blast_radius := 3.5


func _finish(struck: Node3D) -> void:
	# Pulled back a little, so that a wall it hit does not hide everyone from it.
	var at := global_position - direction * 0.2
	Effects.blast(self, at, blast_radius, colour)
	Sound.play("inferno")
	var space := get_world_3d().direct_space_state
	for target: Node3D in get_tree().get_nodes_in_group("hittable"):
		if target == struck or target.team == shooter.team:
			continue  # the one it struck has had the hit already
		var feet := target.global_position
		var nearest := Vector3(feet.x, clampf(at.y, feet.y, feet.y + target.body_height), feet.z)
		if at.distance_to(nearest) - target.body_radius > blast_radius:
			continue
		var middle: Vector3 = feet + Vector3.UP * target.body_height * 0.6
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at, middle, 1)).is_empty():
			continue
		target.take_hit(damage, shooter, at - feet, false, push, false, momentum,
				Combat.Blow.BLAST, true)
	queue_free()
