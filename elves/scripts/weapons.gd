extends Node
## Blade and bow for any character. The owner calls tick() every physics frame.

const Combat := preload("res://scripts/combat.gd")

const Arrow := preload("res://scripts/arrow.gd")

const SWAP_TIME := 0.25

const BLADE_DAMAGE := 11.0
const BLADE_INTERVAL := 0.55
const BLADE_RANGE := 2.8
const BLADE_ARC := deg_to_rad(132.0)
const BLADE_LIVE := 0.18
const BLADE_MAX_HEIGHT_GAP := 2.0

const BOW_DAMAGE := 9.0
const BOW_INTERVAL := 0.7
const BOW_RANGE := 40.0

var wielder: CharacterBody3D
var model: Node3D
var blade_windup := 0.12  # the AI will use 0.35 so it can be read
var using_blade := true

var _cooldown := 0.0
var _swap_left := 0.0
var _swing_time := -1.0  # below zero means no swing in progress
var _already_hit: Array[Node3D] = []


func swap() -> void:
	if _swap_left > 0.0:
		return
	using_blade = not using_blade
	_swap_left = SWAP_TIME
	_swing_time = -1.0
	model.show_weapon(using_blade)


func is_swinging() -> bool:
	return _swing_time >= 0.0


func cancel() -> void:
	if is_swinging():
		_swing_time = -1.0
		model.set_swing(0.0, false)


func tick(delta: float, attacking: bool, yaw: float, aim_point: Vector3) -> bool:
	_cooldown = maxf(_cooldown - delta, -delta)
	_swap_left = maxf(_swap_left - delta, 0.0)

	var started := false
	if attacking and _cooldown <= 0.0 and _swap_left == 0.0:
		started = true
		# Adding to the leftover keeps the rhythm exact while the button is held.
		if using_blade:
			_cooldown += BLADE_INTERVAL
			_swing_time = 0.0
			_already_hit.clear()
		else:
			_cooldown += BOW_INTERVAL
			_shoot(aim_point)

	if _swing_time >= 0.0:
		_update_swing(delta, yaw)
	return started


func _update_swing(delta: float, yaw: float) -> void:
	_swing_time += delta
	var half := BLADE_ARC / 2.0
	if _swing_time < blade_windup:
		model.set_swing(-half * _swing_time / blade_windup, false)
	elif _swing_time < blade_windup + BLADE_LIVE:
		var progress := (_swing_time - blade_windup) / BLADE_LIVE
		model.set_swing(lerpf(-half, half, progress), true)
		_cut(yaw)
	else:
		_swing_time = -1.0
		model.set_swing(0.0, false)


## Damages everything in front, once per swing.
func _cut(yaw: float) -> void:
	var facing := Vector2(0, -1).rotated(-yaw)
	for target: Node3D in get_tree().get_nodes_in_group("hittable"):
		if target == wielder or target in _already_hit:
			continue
		var offset := target.global_position - wielder.global_position
		var flat := Vector2(offset.x, offset.z)
		if flat.length() - target.body_radius > BLADE_RANGE:
			continue
		if absf(offset.y) > BLADE_MAX_HEIGHT_GAP:
			continue
		if absf(facing.angle_to(flat)) > BLADE_ARC / 2.0:
			continue
		if _behind_cover(target):
			continue
		_already_hit.append(target)
		var from := wielder.global_position - target.global_position
		target.take_hit(BLADE_DAMAGE, wielder, from, false)
		if not is_swinging():
			return  # parried, which stunned the wielder


func _behind_cover(target: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
			wielder.global_position + Vector3.UP, target.global_position + Vector3.UP, 1)
	return not wielder.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _shoot(aim_point: Vector3) -> void:
	var from := wielder.global_position + Vector3.UP * 1.35
	var arrow := Arrow.new()
	arrow.shooter = wielder
	arrow.damage = BOW_DAMAGE
	arrow.max_range = BOW_RANGE
	arrow.direction = from.direction_to(aim_point)
	arrow.position = from
	wielder.get_parent().add_child(arrow)
