extends RefCounted
## Things shared by everything that can attack or be hit.

enum Result { HIT, BLOCKED, PARRIED }
## What kind of blow landed. Decides how a beaten minion falls.
enum Blow { SLASH, PIERCE, CLEAVE, BLAST, SLAM }

## Damage multiplier for a hit delivered just after a dash or while falling
## from a jump or flight.
const MOMENTUM_MULTIPLIER := 1.2

const DamageNumber := preload("res://scripts/damage_number.gd")
const Replicator := preload("res://scripts/net/replicator.gd")

const ORANGE := Color(1.0, 0.65, 0.15)  # a hit
const BLUE := Color(0.4, 0.65, 1.0)     # a block
const WHITE := Color(0.1, 1.0, 0.85)    # a parry (no longer white)
const YELLOW := Color(1.0, 0.9, 0.3)    # stuns and warnings
const CRIT := Color(1.0, 0.3, 0.2)      # a critical hit
const COMBO := Color(0.85, 0.45, 1.0)   # a hit with momentum behind it


## The damage an unblocked hit does. Only basic attacks (can_crit) roll the
## attacker's critical chance.
## Returns [damage, whether it was critical].
static func roll_damage(damage: float, attacker: Node3D, can_crit: bool,
		momentum := false) -> Array:
	if momentum:
		damage *= MOMENTUM_MULTIPLIER
	var focus: Variant = attacker.get("focus_left") if attacker else null
	if focus != null and focus > 0.0:
		damage *= 1.0 + attacker.focus_bonus
	var stats: Variant = attacker.get("stats") if attacker else null
	if can_crit and stats != null and randf() < stats.crit_chance:
		return [damage * stats.crit_damage, true]
	return [damage, false]


## Floating text in the world.
static func popup(parent: Node, at: Vector3, text: String, colour: Color) -> void:
	var label := DamageNumber.new()
	label.text = text
	label.colour = colour
	label.position = at + Vector3(randf_range(-0.3, 0.3), 2.3, 0)
	parent.add_child(label)
	Replicator.record(["popup", at, text, colour])


## Whether stealth keeps this one from being seen, and so sought, by that side.
static func hidden(target: Node3D, side: int) -> bool:
	return target.get("stealthed") == true and target.team != side


## Where a fighter's arrows and spells start.
static func muzzle(fighter: Node3D) -> Vector3:
	return fighter.global_position + Vector3.UP * fighter.body_height * 0.75


## Everyone on the other side a melee attack reaches: in range, inside the arc and not behind cover.
## seen_only leaves out those in stealth, for aiming and previews. Blows do not.
static func targets_in_arc(attacker: Node3D, yaw: float, reach: float, arc: float,
		max_height_gap := 2.0, seen_only := false) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var facing := Vector2(0, -1).rotated(-yaw)
	var space := attacker.get_world_3d().direct_space_state
	for target: Node3D in attacker.get_tree().get_nodes_in_group("hittable"):
		if target.team == attacker.team:
			continue  # oneself or a friend
		if seen_only and hidden(target, attacker.team):
			continue
		var offset := target.global_position - attacker.global_position
		var flat := Vector2(offset.x, offset.z)
		if flat.length() - target.body_radius > reach:
			continue
		if absf(offset.y) > max_height_gap:
			continue
		if arc < TAU and absf(facing.angle_to(flat)) > arc / 2.0:
			continue
		var query := PhysicsRayQueryParameters3D.create(
				attacker.global_position + Vector3.UP, target.global_position + Vector3.UP, 1)
		if not space.intersect_ray(query).is_empty():
			continue
		found.append(target)
	return found


## The nearest enemy body that something of this radius would touch between two
## points. Shots pass through friends.
static func first_target(context: Node3D, from: Vector3, to: Vector3, radius: float,
		shooter: Node3D) -> Node3D:
	var nearest: Node3D = null
	var nearest_distance := INF
	for target: Node3D in context.get_tree().get_nodes_in_group("hittable"):
		if target.team == shooter.team:
			continue
		# The body is a capsule: compare the flight path with its centre line.
		var body_radius: float = target.body_radius
		var body_height: float = target.body_height
		var bottom := target.global_position + Vector3.UP * body_radius
		var top := target.global_position + Vector3.UP * (body_height - body_radius)
		var closest := Geometry3D.get_closest_points_between_segments(from, to, bottom, top)
		if closest[0].distance_to(closest[1]) > body_radius + radius:
			continue
		var distance := from.distance_to(closest[0])
		if distance < nearest_distance:
			nearest = target
			nearest_distance = distance
	return nearest
