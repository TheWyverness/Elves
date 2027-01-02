extends "res://scripts/abilities/ability.gd"
## Strikes the enemy nearest the middle of the aim, then leaps to others close
## by, weaker each time. A block or parry ends the chain.

const Combat := preload("res://scripts/combat.gd")
const Effects := preload("res://scripts/ability_effects.gd")

@export var damage := 18.0
@export var falloff := 0.7     # damage kept at each leap
@export var max_targets := 4
@export var reach := 13.0
@export var arc_degrees := 40.0
@export var jump_range := 6.0
@export var max_height_gap := 8.0


func is_held() -> bool:
	return true


func show_preview(preview: Node3D, caster: Node3D, yaw: float, _aim_point: Vector3) -> void:
	preview.show_area(caster, yaw, reach, deg_to_rad(arc_degrees), colour,
			_first(caster, yaw) != null)


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance < reach


func use(caster: Node3D, _aim_point: Vector3) -> void:
	var from := Combat.muzzle(caster)
	var target := _first(caster, caster.facing_yaw)
	if target == null:  # fizzles into the air
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, caster.facing_yaw)
		Effects.bolt(caster, from, from + ahead * 4.0, colour)
		return
	var momentum: bool = caster.has_momentum()
	var amount: float = damage * caster.ability_power
	var source: Node3D = caster
	var struck: Array[Node3D] = []
	while target and struck.size() < max_targets:
		var to := target.global_position + Vector3.UP
		Effects.bolt(caster, from, to, colour)
		struck.append(target)
		var back := source.global_position - target.global_position
		var result: Combat.Result = target.take_hit(amount, caster, back, false, knockback,
				false, momentum, Combat.Blow.BLAST, true)
		if result != Combat.Result.HIT:
			return
		source = target
		from = to
		amount *= falloff
		target = _next(caster, to, struck)


## The enemy in range and in sight who is closest to where the caster faces.
func _first(caster: Node3D, yaw: float) -> Node3D:
	var facing := Vector2(0, -1).rotated(-yaw)
	var best: Node3D = null
	var best_angle := INF
	for target in Combat.targets_in_arc(caster, yaw, reach, deg_to_rad(arc_degrees),
			max_height_gap, true):
		var offset := target.global_position - caster.global_position
		var angle := absf(facing.angle_to(Vector2(offset.x, offset.z)))
		if angle < best_angle:
			best = target
			best_angle = angle
	return best


## The nearest enemy not yet struck that the bolt can leap to from here.
func _next(caster: Node3D, from: Vector3, struck: Array[Node3D]) -> Node3D:
	var best: Node3D = null
	var best_distance := jump_range
	var space := caster.get_world_3d().direct_space_state
	for target: Node3D in caster.get_tree().get_nodes_in_group("hittable"):
		if target.team == caster.team or target in struck or Combat.hidden(target, caster.team):
			continue
		var to := target.global_position + Vector3.UP
		var distance := from.distance_to(to)
		if distance > best_distance:
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty():
			continue
		best = target
		best_distance = distance
	return best
