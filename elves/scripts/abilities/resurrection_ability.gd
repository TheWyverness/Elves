extends "res://scripts/abilities/ability.gd"
## Raises the caster's fallen minions inside a chosen circle, at full health.
## The circle is judged by where their bodies lie, not where they were beaten.

const Arena := preload("res://scripts/arena.gd")
const Effects := preload("res://scripts/ability_effects.gd")

@export var radius := 5.0
@export var max_range := 18.0


func is_held() -> bool:
	return true


func show_preview(preview: Node3D, caster: Node3D, _yaw: float, aim_point: Vector3) -> void:
	var at := _spot(caster, aim_point)
	preview.show_spot(at, radius, colour, not _fallen(caster, at).is_empty())


func can_use(caster: Node3D, aim_point: Vector3) -> bool:
	return not _fallen(caster, _spot(caster, aim_point)).is_empty()


func use(caster: Node3D, aim_point: Vector3) -> void:
	var at := _spot(caster, aim_point)
	Effects.ring_at(caster, at, radius, colour, true)
	for minion: Node3D in _fallen(caster, at):
		minion.revive()
		Effects.ring_at(caster, minion.position, 1.2, colour, true)


## The caster's side's minions whose bodies lie in the circle.
func _fallen(caster: Node3D, at: Vector3) -> Array:
	return caster.get_tree().get_nodes_in_group("fallen_minions").filter(
			func(minion: Node3D) -> bool:
				var offset: Vector3 = minion.body_position() - at
				return minion.team == caster.team \
						and Vector2(offset.x, offset.z).length() <= radius)


## The point on the ground under the aim, no further than the range.
func _spot(caster: Node3D, aim_point: Vector3) -> Vector3:
	var offset := Vector2(aim_point.x - caster.global_position.x,
			aim_point.z - caster.global_position.z).limit_length(max_range)
	var x := caster.global_position.x + offset.x
	var z := caster.global_position.z + offset.y
	return Vector3(x, Arena.height_at(x, z), z)
