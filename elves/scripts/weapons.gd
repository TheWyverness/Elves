extends Node
## Blade and ranged weapon (bow or prism) for any character. The owner calls tick() every physics frame.

const Combat := preload("res://scripts/combat.gd")
const Sound := preload("res://scripts/sound.gd")
const Replicator := preload("res://scripts/net/replicator.gd")

const Arrow := preload("res://scripts/arrow.gd")

const SWAP_TIME := 0.25

# The affinity of each basic attack.
const AFFINITIES := {"blade": "Melee", "bow": "Archery", "prism": "Arcane"}

const BLADE_DAMAGE := 11.0
const BLADE_INTERVAL := 0.8
const BLADE_RANGE := 2.8
const BLADE_ARC := deg_to_rad(132.0)
const BLADE_LIVE := 0.22
const BLADE_MAX_HEIGHT_GAP := 2.0

# A prism shares the bow's numbers: it differs only in looks and sound.
const BOW_DAMAGE := 9.0
const BOW_INTERVAL := 1.0
const BOW_RANGE := 40.0
const ARROW_SPEED := 30.0
const BASIC_KNOCKBACK := 0.3   # arrows and shards
const BLADE_KNOCKBACK := 0.55  # enough to see the blade move them
# The swoosh starts this long before the blade is live, so that it leads into
# the impact instead of being buried under it.
const SWOOSH_LEAD := 0.06
const READABLE_WINDUP := 0.3   # a wind-up this long gets a warning sound

var wielder: CharacterBody3D
var model: Node3D
var blade_windup := 0.2  # the AI uses 0.45 so it can be read
var using_blade := true
var damage_multiplier := 1.0    # from the wielder's stats
var cooldown_multiplier := 1.0

var _cooldown := 0.0
var _swap_left := 0.0
var _swing_time := -1.0  # below zero means no swing in progress
var _struck := false      # this swing has already hit someone
var _swooshed := false    # this swing has made its sound
var _swing_momentum := false  # the swing was begun with momentum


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
			_cooldown += BLADE_INTERVAL * cooldown_multiplier
			_swing_time = 0.0
			_struck = false
			_swing_momentum = wielder.has_momentum()
			_swooshed = false
			if blade_windup > READABLE_WINDUP:
				Sound.play("windup")
		else:
			_cooldown += BOW_INTERVAL * cooldown_multiplier
			_shoot(aim_point)
			Sound.play("prism_shot" if wielder.stats.ranged == "prism" else "shot")

	if _swing_time >= 0.0:
		_update_swing(delta, yaw)
	return started


func _update_swing(delta: float, yaw: float) -> void:
	_swing_time += delta
	var half := BLADE_ARC / 2.0
	if not _swooshed and _swing_time >= blade_windup - SWOOSH_LEAD:
		_swooshed = true
		Sound.play("swing")
	if _swing_time < blade_windup:
		model.set_swing(-half * _swing_time / blade_windup, false)
	elif _swing_time < blade_windup + BLADE_LIVE:
		var progress := (_swing_time - blade_windup) / BLADE_LIVE
		model.set_swing(lerpf(-half, half, progress), true)
		_cut(yaw)
	else:
		_swing_time = -1.0
		model.set_swing(0.0, false)


## Damages one enemy per swing: the first the blade meets, which is the one whose
## body is closest among those in the arc. A block or parry uses the swing too.
func _cut(yaw: float) -> void:
	if _struck:
		return
	var target: Node3D = null
	var nearest := INF
	for other in Combat.targets_in_arc(wielder, yaw, BLADE_RANGE, BLADE_ARC, BLADE_MAX_HEIGHT_GAP):
		var gap: float = wielder.global_position.distance_to(other.global_position) - other.body_radius
		if gap < nearest:
			target = other
			nearest = gap
	if target == null:
		return
	_struck = true
	var from := wielder.global_position - target.global_position
	# Counts if she had momentum when she began the swing or as it lands.
	target.take_hit(BLADE_DAMAGE * damage_multiplier, wielder, from, false, BLADE_KNOCKBACK,
			true, _swing_momentum or wielder.has_momentum(), Combat.Blow.SLASH)


func _shoot(aim_point: Vector3) -> void:
	var from := Combat.muzzle(wielder)
	var arrow := Arrow.new()
	arrow.shooter = wielder
	arrow.magic = wielder.stats.ranged == "prism"
	arrow.can_crit = true  # a basic attack
	arrow.momentum = wielder.has_momentum()
	arrow.damage = BOW_DAMAGE * damage_multiplier
	arrow.speed = ARROW_SPEED
	arrow.push = BASIC_KNOCKBACK
	arrow.max_range = BOW_RANGE
	arrow.direction = from.direction_to(aim_point)
	arrow.position = from
	wielder.get_parent().add_child(arrow)
	model.shoot()
	Replicator.record(["shoot", wielder.index])
