extends "res://scripts/fighter.gd"
## Temporary practice opponent: stands still and attacks on a steady beat,
## using an ability every other time. The real AI replaces her in step 6.

const ATTACK_EVERY := 2.0
const NOTICE_RANGE := 14.0
const BLADE_DISTANCE := 3.2

var target: Node3D

var _wait := ATTACK_EVERY
var _ability_next := false
var _next_slot := 0


func _ready() -> void:
	armour_colour = Color(0.8, 0.15, 0.15)  # red is the opponent
	super()
	weapons.blade_windup = 0.35  # slow enough to read and parry
	caster.slots = Caster.ALL.duplicate()  # she practises with all five


func _physics_process(delta: float) -> void:
	_update_status(delta)
	var offset := target.global_position - global_position
	var distance := offset.length()
	var alert := not is_stunned() and distance < NOTICE_RANGE and _can_see()
	var attacking := false
	var aim := target.global_position + Vector3.UP

	if alert:
		# She commits to melee, so stepping around her works.
		var committed := weapons.is_swinging() or (
				caster.winding_up != null and not caster.winding_up.is_aimed())
		if not committed:
			facing_yaw = atan2(-offset.x, -offset.z)
		if caster.winding_up == null:
			var wants_blade := distance < BLADE_DISTANCE
			if not weapons.is_swinging() and weapons.using_blade != wants_blade:
				weapons.swap()
			_wait = maxf(_wait - delta, 0.0)
			if _wait == 0.0:
				if _ability_next and not weapons.is_swinging() and _start_ability(distance):
					_wait = ATTACK_EVERY
					_ability_next = false
				else:
					attacking = true
	else:
		_wait = ATTACK_EVERY / 2.0

	caster.tick(delta, self, aim)
	if weapons.tick(delta, attacking, facing_yaw, aim):
		_wait = ATTACK_EVERY
		_ability_next = true
	_update_model()


## Takes turns through her abilities, skipping any that make no sense here.
func _start_ability(distance: float) -> bool:
	for i in caster.slots.size():
		var index := (_next_slot + i) % caster.slots.size()
		var ability := caster.slots[index]
		if caster.is_ready(ability) and ability.is_useful(self, distance):
			_next_slot = index + 1
			caster.begin_windup(ability)
			return true
	return false


func _can_see() -> bool:
	var query := PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * 1.35, target.global_position + Vector3.UP, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
