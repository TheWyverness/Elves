extends "res://scripts/fighter.gd"
## Temporary practice opponent: stands still and attacks on a steady beat.
## The real AI replaces her in step 6.

const ATTACK_EVERY := 2.0
const NOTICE_RANGE := 14.0
const BLADE_DISTANCE := 3.2

var target: Node3D

var _wait := ATTACK_EVERY


func _ready() -> void:
	armour_colour = Color(0.8, 0.15, 0.15)  # red is the opponent
	super()
	weapons.blade_windup = 0.35  # slow enough to read and parry


func _physics_process(delta: float) -> void:
	_update_status(delta)
	var offset := target.global_position - global_position
	var distance := offset.length()
	var alert := not is_stunned() and distance < NOTICE_RANGE and _can_see()
	var attacking := false

	if alert:
		# She commits to a swing, so stepping around her works.
		if not weapons.is_swinging():
			facing_yaw = atan2(-offset.x, -offset.z)
			var wants_blade := distance < BLADE_DISTANCE
			if weapons.using_blade != wants_blade:
				weapons.swap()
		_wait = maxf(_wait - delta, 0.0)
		attacking = _wait == 0.0
	else:
		_wait = ATTACK_EVERY / 2.0

	var aim := target.global_position + Vector3.UP
	if weapons.tick(delta, attacking, facing_yaw, aim):
		_wait = ATTACK_EVERY
	_update_model()


func _can_see() -> bool:
	var query := PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * 1.35, target.global_position + Vector3.UP, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
