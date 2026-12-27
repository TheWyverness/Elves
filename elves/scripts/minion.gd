extends "res://scripts/ai_fighter.gd"
## A small, weak enemy. Either melee or ranged; no abilities, blocking,
## dashing or flying. When beaten her body falls and stays where it lands.

const Ragdoll := preload("res://scripts/ragdoll.gd")

const SCALE := 0.65
const HEALTH := 22.0
const DAMAGE := 0.45    # of a hero's basic attack
const COOLDOWN := 2.5   # times a hero's
const SPEED := 4.5
## Elsavier's form: melee only, harder to kill and hits harder, but slower.
const INCUBUS := {"health": 36.0, "damage": 0.6, "cooldown": 2.9, "speed": 3.7}

var ranged := false


func _ready() -> void:
	is_minion = true
	body_radius *= SCALE
	body_height *= SCALE
	stats = stats.duplicate()
	var incubus: bool = stats.hero == "elsavier"
	stats.max_health = INCUBUS.health if incubus else HEALTH
	stats.attack_damage = INCUBUS.damage if incubus else DAMAGE
	stats.attack_cooldown = INCUBUS.cooldown if incubus else COOLDOWN
	stats.move_speed = INCUBUS.speed if incubus else SPEED
	stats.healing_charges = 0.0  # only heroes can heal
	super()
	caster.slots.clear()
	_model.scale = Vector3.ONE * SCALE
	if ranged:
		weapons.swap()
	_shot_wait = randf_range(0.5, 2.0)


## Thrown down by whatever beat her, instead of kneeling.
func _collapse() -> void:
	var ragdoll := Ragdoll.new()
	get_parent().add_child(ragdoll)
	ragdoll.take(_model, last_blow, velocity)
	set_physics_process(false)  # nothing left to steer


func _think(delta: float) -> void:
	if unaware:
		_idle(delta)
		return
	_pick_target()
	if target == null:
		return
	var offset := target.global_position - global_position
	var distance := Vector2(offset.x, offset.z).length()
	var forward := Vector3(offset.x, 0.0, offset.z).normalized()
	var sees := _can_see()
	if not weapons.is_swinging():
		facing_yaw = atan2(-offset.x, -offset.z)
	var reach := 14.0 if ranged else 2.0
	if distance > reach or not sees:
		move_direction = _steer(forward)
	elif ranged and distance < 6.0:
		move_direction = _steer(-forward)
	# Keep the pack from stacking on one spot.
	for other: Node3D in get_tree().get_nodes_in_group("hittable"):
		if other != self and other.team == team:
			var apart := global_position - other.global_position
			apart.y = 0.0
			if apart.length() < 1.2:
				move_direction = (move_direction + apart.normalized() * 0.6).limit_length(1.0)
	aim_point = _predict(Weapons.ARROW_SPEED)
	_shot_wait -= delta
	if not ranged:
		wants_attack = distance < 2.4 and absf(offset.y) < Weapons.BLADE_MAX_HEIGHT_GAP
	elif sees and _shot_wait <= 0.0:
		wants_attack = true
		_shot_wait = randf_range(1.8, 3.0)
