extends "res://scripts/fighter.gd"
## The computer opponent. It follows the same stamina and cooldown rules as the
## player. The constants below are the easiest way to change how hard it is.

const Fighter := preload("res://scripts/fighter.gd")

const BLADE_WINDUP := 0.45          # slow enough to read and parry
const BLOCK_ARROW_CHANCE := 0.3
const DODGE_ARROW_CHANCE := 0.3
const BLOCK_BLADE_CHANCE := 0.3
const AIM_ERROR := 0.6              # metres of random miss
const LEAD := 0.6                   # how much it allows for your movement
const EXTRA_SHOT_DELAY := Vector2(0.2, 0.8)
const ABILITY_DELAY := Vector2(2.5, 4.5)
const FLIGHT_CHANCE := 0.35
const SWITCH_MARGIN := 3.0         # how much nearer another enemy must be
const HEAL_BELOW := 0.5            # of max HP, when she spends a Healing Charge
const HEAL_GAP := 6.0              # seconds at least between two of them
const MARCH_PACE := 0.6            # of full speed, on patrol
const STEALTH_CHANCE := 0.5        # an Elf holds a dash on into stealth
const STEALTH_TIME := Vector2(1.5, 3.5)  # seconds she means to stay unseen
const STEALTH_RESERVE := 20.0      # stamina beyond the dash, to make it worth it
const PROWL_GAP := Vector2(4.0, 8.0)  # between chances to slip away unprompted

var target: Fighter  # the nearest enemy still standing
var home := Vector3.ZERO  # where she waits while unaware
var marching := false     # on patrol: walks after "home" as it moves

var _idle_goal := Vector3.ZERO
var _idle_left := 0.0

var _strafe := 1.0
var _strafe_left := 1.0
var _rushing := false
var _mood_left := 3.0
var _use_blade := false
var _shot_wait := 1.0
var _ability_wait := 2.0
var _flight_wait := 5.0
var _fly_left := 0.0
var _heal_wait := 0.0
var _stealth_left := 0.0  # how much longer she holds on to stealth
var _prowl_wait := 3.0
var _searching := false   # her target slipped into stealth
var _last_seen := Vector3.ZERO
var _block_left := 0.0
var _block_delay := -1.0
var _seen := {}             # arrows and spells already reacted to
var _saw_swing := false
var _locked_aim := Vector3.ZERO  # for abilities that fix their aim


func _ready() -> void:
	super()
	weapons.blade_windup = BLADE_WINDUP
	var pool := Caster.ai_pool()
	pool.shuffle()
	for i in 3:
		caster.slots.append(pool[i])


func _think(delta: float) -> void:
	if unaware:
		_idle(delta)
		return
	_pick_target()
	_heal_wait -= delta
	if _heal_wait <= 0.0 and healing_charges > 0 and health <= stats.max_health * HEAL_BELOW:
		use_healing_charge()
		_heal_wait = HEAL_GAP
	if target == null:
		_search()
		_react(delta, INF)  # arrows can still come out of nowhere
		return
	var offset := target.global_position - global_position
	var distance := Vector2(offset.x, offset.z).length()
	var sees := _can_see()
	var forward := Vector3(offset.x, 0.0, offset.z).normalized()

	# Melee swings and spells commit her to a direction, so you can step round.
	var committed := weapons.is_swinging() or (
			caster.winding_up != null and not caster.winding_up.is_aimed())
	if not committed:
		facing_yaw = atan2(-offset.x, -offset.z)

	_move_around(delta, distance, forward, sees)
	_react(delta, distance)
	_fly(delta)
	_prowl(delta, sees and not committed and caster.winding_up == null)

	# Blade up close, bow at range, with a gap so she does not keep swapping.
	if distance < 4.5:
		_use_blade = true
	elif distance > 6.5:
		_use_blade = false
	if weapons.using_blade != _use_blade and not weapons.is_swinging():
		weapons.swap()

	aim_point = _predict(Weapons.ARROW_SPEED)
	if caster.winding_up:
		if caster.winding_up.is_aimed():
			aim_point = _predict(caster.winding_up.speed)
		elif caster.winding_up.locks_aim:
			aim_point = _locked_aim
		return

	_ability_wait -= delta
	if _ability_wait <= 0.0 and sees and not weapons.is_swinging() and not wants_block:
		_start_ability(distance)

	_shot_wait -= delta
	if not sees or caster.winding_up:
		return
	if weapons.using_blade:
		wants_attack = distance - target.body_radius < Weapons.BLADE_RANGE - 0.2 \
				and absf(offset.y) < Weapons.BLADE_MAX_HEIGHT_GAP
	elif _shot_wait <= 0.0:
		wants_attack = true
		_shot_wait = Weapons.BOW_INTERVAL + randf_range(EXTRA_SHOT_DELAY.x, EXTRA_SHOT_DELAY.y)


func _move_around(delta: float, distance: float, forward: Vector3, sees: bool) -> void:
	_strafe_left -= delta
	if _strafe_left <= 0.0:
		_strafe_left = randf_range(0.7, 2.2)
		_strafe = -_strafe
	_mood_left -= delta
	if _mood_left <= 0.0:
		_mood_left = randf_range(2.5, 5.0)
		_rushing = randf() < 0.4

	var approach := 0.0
	if not sees or distance > 16.0:
		approach = 1.0
	elif _rushing or distance < 6.0:
		approach = 1.0 if distance > 2.2 else 0.0
	elif distance < 10.0:
		approach = -0.6
	var side := forward.cross(Vector3.UP) * _strafe
	var wish := (forward * approach + side * 0.7).normalized()
	move_direction = _steer(wish)


## Until something alerts her, ambles about near home, or keeps her place in a
## patrol.
func _idle(delta: float) -> void:
	if marching:
		var ahead := home - global_position
		ahead.y = 0.0
		if ahead.length() > 0.3:
			facing_yaw = atan2(-ahead.x, -ahead.z)
			move_direction = _steer(ahead.normalized()) * minf(ahead.length(), 1.0) * MARCH_PACE
		return
	_idle_left -= delta
	if _idle_left <= 0.0:
		_idle_left = randf_range(2.0, 5.0)
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(0.0, 3.5)
		_idle_goal = home + Vector3(offset.x, 0.0, offset.y)
	var to := _idle_goal - global_position
	to.y = 0.0
	if to.length() > 0.5:
		facing_yaw = atan2(-to.x, -to.z)
		move_direction = _steer(to.normalized()) * 0.3


func _pick_target() -> void:
	if target and (target.down or target.is_hidden_from(team)):
		if not target.down:
			_searching = true
			_last_seen = target.global_position
		target = null
	var best := INF
	if target:
		best = global_position.distance_to(target.global_position) - SWITCH_MARGIN
	for other: Node3D in get_tree().get_nodes_in_group("hittable"):
		# The player's minions leave a camp alone until it has noticed her.
		if other is Fighter and other.team != team and not other.unaware \
				and not other.is_hidden_from(team):
			var distance := global_position.distance_to(other.global_position)
			if distance < best:
				target = other
				best = distance
	if target:
		_searching = false


## Her target has vanished: she makes for where it was last seen.
func _search() -> void:
	if not _searching:
		return
	var to := _last_seen - global_position
	to.y = 0.0
	if to.length() > 1.5:
		facing_yaw = atan2(-to.x, -to.z)
		move_direction = _steer(to.normalized())


func _holds_stealth(delta: float) -> bool:
	_stealth_left = maxf(_stealth_left - delta, 0.0)
	return _stealth_left > 0.0


## Decides whether the dash she is about to make carries on into stealth.
func _plan_stealth() -> bool:
	if not is_elf() or stealthed or dash_cooldown_left > 0.0 \
			or stamina < DASH_COST + STEALTH_RESERVE or randf() >= STEALTH_CHANCE:
		return false
	_stealth_left = randf_range(STEALTH_TIME.x, STEALTH_TIME.y)
	return true


## Now and then an Elf hero dashes into stealth with nothing to dodge.
func _prowl(delta: float, free: bool) -> void:
	_prowl_wait -= delta
	if _prowl_wait > 0.0 or not free:
		return
	_prowl_wait = randf_range(PROWL_GAP.x, PROWL_GAP.y)
	if _plan_stealth():
		wants_dash = true


## Turns away from walls, crates and trees just ahead.
func _steer(wish: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.8
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4]:
		var way := wish.rotated(Vector3.UP, turn * _strafe)
		var to := from + way * 1.4
		var query := PhysicsRayQueryParameters3D.create(from, to, 1)
		var hit := space.intersect_ray(query)
		# Gentle slopes are fine to walk up.
		var blocked: bool = not hit.is_empty() and hit.normal.y < 0.6
		if not blocked and Vector2(to.x, to.z).length() < Arena.play_radius:
			return way
	return -wish


## Dodging, blocking and parrying.
func _react(delta: float, distance: float) -> void:
	for shot: Node3D in get_tree().get_nodes_in_group("projectiles"):
		var id := shot.get_instance_id()
		if shot.shooter.team == team or _seen.has(id):
			continue
		var to_me := global_position + Vector3.UP - shot.global_position
		var along: float = to_me.dot(shot.direction)
		var time_left: float = along / shot.speed
		if along < 0.0 or time_left > 0.4 or (to_me - shot.direction * along).length() > 1.0:
			continue
		_seen[id] = true
		var roll := randf()
		if roll < DODGE_ARROW_CHANCE:
			move_direction = shot.direction.cross(Vector3.UP).normalized() * _strafe
			wants_dash = true
			_plan_stealth()
		elif roll < DODGE_ARROW_CHANCE + BLOCK_ARROW_CHANCE:
			# A random delay means she only sometimes gets the parry.
			_block_delay = maxf(time_left - randf_range(0.03, 0.3), 0.0)
			_block_left = 0.35

	var swinging := target != null and target.weapons.is_swinging()
	if swinging and not _saw_swing and distance < 3.6 and randf() < BLOCK_BLADE_CHANCE:
		_block_delay = 0.0
		_block_left = 0.4
	_saw_swing = swinging

	if _block_delay >= 0.0:
		_block_delay -= delta
	elif _block_left > 0.0:
		_block_left -= delta
		wants_block = true


func _fly(delta: float) -> void:
	_flight_wait -= delta
	if _flight_wait <= 0.0:
		_flight_wait = randf_range(5.0, 9.0)
		if is_on_floor() and stamina > 45.0 and randf() < FLIGHT_CHANCE:
			wants_jump = true
			_fly_left = randf_range(0.6, 1.8)
	if _fly_left > 0.0:
		_fly_left -= delta
		jump_held = true


func _start_ability(distance: float) -> void:
	var options := caster.slots.filter(func(a) -> bool:
		return caster.is_ready(a) and a.is_useful(self, distance))
	if options.is_empty():
		_ability_wait = 0.5
		return
	weapons.cancel()
	_locked_aim = target.global_position + Vector3.UP
	caster.begin_windup(options.pick_random())
	_ability_wait = randf_range(ABILITY_DELAY.x, ABILITY_DELAY.y)


## Where to aim so a shot of this speed meets the target.
func _predict(speed: float) -> Vector3:
	var chest := target.global_position + Vector3.UP
	var travel := global_position.distance_to(target.global_position) / speed
	var lead := Vector3(target.velocity.x, 0.0, target.velocity.z) * travel * LEAD
	# Drifting error, so shots vary without jittering every frame.
	var time := Time.get_ticks_msec() / 1000.0
	return chest + lead + Vector3(sin(time * 2.3), sin(time * 3.1) * 0.5, cos(time * 1.7)) * AIM_ERROR


func _can_see() -> bool:
	var query := PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * 1.35, target.global_position + Vector3.UP, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
