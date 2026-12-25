extends CharacterBody3D
## The rules every duellist follows: moving, jumping, flying, dashing, stamina,
## health, the shield and stuns. The player and the AI only differ in _think(),
## where they say what they want to do.

signal struck(result: Combat.Result)
signal died
signal out_of_stamina

const CharacterModel := preload("res://scripts/character_model.gd")
const Weapons := preload("res://scripts/weapons.gd")
const Guard := preload("res://scripts/guard.gd")
const Combat := preload("res://scripts/combat.gd")
const Caster := preload("res://scripts/caster.gd")
const Arena := preload("res://scripts/arena.gd")
const DashEffects := preload("res://scripts/dash_effects.gd")
const Sound := preload("res://scripts/sound.gd")
const Replicator := preload("res://scripts/net/replicator.gd")

const MAX_HEALTH := 100.0
const MAX_STAMINA := 100.0
const STAMINA_REGEN := 7.0  # per second

const RUN_SPEED := 7.0
const BLOCK_SPEED_MULTIPLIER := 0.4
const SLOW_MULTIPLIER := 0.5
const CASTING_SPEED_MULTIPLIER := 0.6
const FLIGHT_SPEED_MULTIPLIER := 1.4
const GRAVITY := 135.0

const JUMP_COST := 10.0
const JUMP_SPEED := 26.0
const FLIGHT_DRAIN := 16.0  # stamina per second
const DASH_COST := 25.0
const DASH_COOLDOWN := 1.5
const DASH_SPEED := 28.0
const DASH_DURATION := 0.18

const PARRY_STAMINA := 25.0
const PARRY_STUN := 1.1
const GUARD_BREAK_STUN := 1.0
const KNOCKBACK_TIME := 0.12

# Who she is in this match.
var team := 0          # fighters on the same team cannot hurt each other
var index := 0         # place in the match's list, the same on every computer
var peer := -1         # which computer steers her: 0 host, 1+ guest, -1 AI
var puppet := false    # on a guest: only shows what the host says

var body_radius := 0.4
var body_height := 1.8
var armour_colour := Color.GRAY
var health := MAX_HEALTH
var stamina := MAX_STAMINA
var stun_left := 0.0
var slow_left := 0.0
var dash_cooldown_left := 0.0
var facing_yaw := 0.0
var controls_enabled := true
var fight_over := false
var down := false      # out of the fight, kneeling
var guard := Guard.new()
var caster := Caster.new()
var weapons: Weapons

# What the fighter wants to do this frame. Filled in by _think().
var move_direction := Vector3.ZERO
var wants_jump := false   # true only on the frame the jump starts
var jump_held := false
var wants_dash := false
var wants_block := false
var wants_attack := false
var aim_point := Vector3.ZERO

var _model: CharacterModel
var _in_jump := false      # from take-off until landing
var _can_hover := false    # jump has been held since take-off
var _flying := false
var _wingbeat_left := 0.0
var _dash_time_left := 0.0
var _dash_direction := Vector3.ZERO
var _knock_left := 0.0
var _knock_velocity := Vector3.ZERO
var _goal := Vector3.ZERO  # puppet: where the host last put her


func _ready() -> void:
	add_to_group("hittable")
	collision_layer = 2  # characters
	collision_mask = 1 | 2
	floor_snap_length = 0.5  # stay glued to the ground when running downhill
	floor_max_angle = deg_to_rad(50.0)

	var shape := CapsuleShape3D.new()
	shape.radius = body_radius
	shape.height = body_height
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = body_height / 2.0
	add_child(collider)

	_model = CharacterModel.new()
	_model.armour_colour = armour_colour
	add_child(_model)
	_model.rotation.y = facing_yaw
	_goal = position

	weapons = Weapons.new()
	weapons.wielder = self
	weapons.model = _model
	add_child(weapons)


## Replaced by the player and the AI.
func _think(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if puppet:
		_move_puppet(delta)
		return
	stun_left = maxf(stun_left - delta, 0.0)
	slow_left = maxf(slow_left - delta, 0.0)
	dash_cooldown_left = maxf(dash_cooldown_left - delta, 0.0)
	if _in_jump and is_on_floor() and velocity.y <= 0.0:
		_in_jump = false
		_flying = false

	move_direction = Vector3.ZERO
	wants_jump = false
	jump_held = false
	wants_dash = false
	wants_block = false
	wants_attack = false
	var able := controls_enabled and not is_stunned() and not fight_over
	if able:
		_think(delta)
	else:
		_flying = false
		_can_hover = false
		_dash_time_left = 0.0

	caster.tick(delta, self, aim_point)
	guard.update(delta, wants_block)
	if wants_jump:
		_jump()
	_update_flight(delta)
	if wants_dash:
		_dash()
	_move(delta)

	if not _in_jump:
		stamina = minf(stamina + STAMINA_REGEN * delta, MAX_STAMINA)

	# The shield and attacks cannot be used together.
	if guard.raised:
		weapons.cancel()
	var attacking := able and wants_attack and not guard.raised
	weapons.tick(delta, attacking, facing_yaw, aim_point)
	_update_model()


func _jump() -> void:
	if not is_on_floor() or not _spend_stamina(JUMP_COST):
		return
	velocity.y = JUMP_SPEED
	_in_jump = true
	_can_hover = true
	Sound.play("yip", 1.0 if armour_colour.b > armour_colour.r else 0.85)


## Holding jump from take-off turns the top of the jump into a hover.
func _update_flight(delta: float) -> void:
	if not jump_held:
		_can_hover = false
		_flying = false
	elif _can_hover and velocity.y <= 0.0 and stamina > 0.0:
		_can_hover = false
		_flying = true
		velocity.y = 0.0

	if not _flying:
		_wingbeat_left = 0.0
		return
	stamina = maxf(stamina - FLIGHT_DRAIN * delta, 0.0)
	if stamina == 0.0:
		_flying = false
	_wingbeat_left -= delta
	if _wingbeat_left <= 0.0:
		_wingbeat_left = 0.39  # one wing cycle
		Sound.play("wing")


func _dash() -> void:
	if dash_cooldown_left > 0.0 or not _spend_stamina(DASH_COST):
		return
	# With no direction, dash forwards.
	_dash_direction = move_direction.normalized() if move_direction != Vector3.ZERO \
			else Vector3.FORWARD.rotated(Vector3.UP, facing_yaw)
	_dash_time_left = DASH_DURATION
	dash_cooldown_left = DASH_COOLDOWN
	Sound.play("dash")

	var effects := DashEffects.new()
	effects.direction = _dash_direction
	effects.on_ground = is_on_floor()
	effects.position = position
	get_parent().add_child(effects)
	Replicator.record(["dash", position, _dash_direction, effects.on_ground])


func _move(delta: float) -> void:
	var dashing := _dash_time_left > 0.0
	var falling := false
	var resume_vertical := velocity.y

	if dashing:
		# The last tick is shortened so the dash lasts exactly DASH_DURATION.
		var speed := DASH_SPEED * minf(_dash_time_left / delta, 1.0)
		velocity = _dash_direction * speed  # flat: height is held in the air
		_dash_time_left -= delta
	else:
		var speed := RUN_SPEED * (FLIGHT_SPEED_MULTIPLIER if _flying else 1.0)
		if guard.raised:
			speed *= BLOCK_SPEED_MULTIPLIER
		if is_casting():
			speed *= CASTING_SPEED_MULTIPLIER
		if slow_left > 0.0:
			speed *= SLOW_MULTIPLIER
		velocity.x = move_direction.x * speed
		velocity.z = move_direction.z * speed
		if _knock_left > 0.0:
			var part := minf(_knock_left / delta, 1.0)
			velocity.x += _knock_velocity.x * part
			velocity.z += _knock_velocity.z * part
			_knock_left -= delta
		falling = not _flying and (_in_jump or not is_on_floor())
		if falling:
			# Half the gravity before the move and half after gives a true arc.
			velocity.y -= GRAVITY * delta * 0.5

	move_and_slide()

	if dashing:
		velocity.y = 0.0 if is_on_floor() else resume_vertical
	elif falling and not is_on_floor():
		velocity.y -= GRAVITY * delta * 0.5
	_stay_inside_arena()


func _stay_inside_arena() -> void:
	var flat := Vector2(position.x, position.z)
	var limit := Arena.RADIUS - body_radius
	if flat.length() > limit:
		flat = flat.limit_length(limit)
		position.x = flat.x
		position.z = flat.y


## Takes the cost if there is enough stamina, and says whether it did.
func _spend_stamina(cost: float) -> bool:
	if stamina < cost:
		out_of_stamina.emit()
		return false
	stamina -= cost
	return true


func is_casting() -> bool:
	return caster.winding_up != null


func is_stunned() -> bool:
	return stun_left > 0.0


func is_airborne() -> bool:
	return not is_on_floor()


func stun(duration: float, announce := true) -> void:
	if down:
		return
	stun_left = maxf(stun_left, duration)
	guard.lower()
	weapons.cancel()
	caster.cancel()
	if announce:
		_say("Stunned", Combat.YELLOW)


func slow(duration: float) -> void:
	if down:
		return
	slow_left = maxf(slow_left, duration)
	_say("Slowed", Combat.BLUE, 0.4)


func heal(amount: float) -> void:
	health = minf(health + amount, MAX_HEALTH)
	_say("Healed", Color(0.4, 1.0, 0.5))


## from_direction points from this fighter towards where the hit came from.
## push is how far an unblocked hit knocks her back.
func take_hit(damage: float, attacker: Node3D, from_direction: Vector3,
		projectile: bool, push: float) -> Combat.Result:
	if fight_over:
		return Combat.Result.HIT
	if guard.raised and _is_in_front(from_direction):
		if guard.can_parry():
			stamina = minf(stamina + PARRY_STAMINA, MAX_STAMINA)
			_say("Parry", Combat.WHITE)
			if projectile:
				_say("Reflected", Combat.WHITE, 0.4)
			elif attacker.has_method("stun"):
				attacker.stun(PARRY_STUN)
			struck.emit(Combat.Result.PARRIED)
			return Combat.Result.PARRIED

		stamina = maxf(stamina - damage, 0.0)
		if stamina == 0.0:
			_say("Guard broken", Combat.YELLOW)
			stun(GUARD_BREAK_STUN, false)
		else:
			_say("Blocked", Combat.BLUE)
		struck.emit(Combat.Result.BLOCKED)
		return Combat.Result.BLOCKED

	health = maxf(health - damage, 0.0)
	_say(str(roundi(damage)), Combat.ORANGE)
	var away := -Vector3(from_direction.x, 0.0, from_direction.z).normalized()
	_knock_velocity = away * (push / KNOCKBACK_TIME)
	_knock_left = KNOCKBACK_TIME
	if push >= 1.0:
		_say("Knocked back", Combat.ORANGE, -0.4)
	jolt()
	Replicator.record(["jolt", index])
	struck.emit(Combat.Result.HIT)
	if health == 0.0:
		died.emit()
	return Combat.Result.HIT


## Stops the fighting but lets her fall to the ground.
func end_fight() -> void:
	fight_over = true
	stun_left = 0.0
	_knock_left = 0.0
	guard.lower()
	caster.cancel()
	weapons.cancel()


## Out of the fight: kneels, and attacks now pass her by.
func fall() -> void:
	if down:
		return
	down = true
	end_fight()
	remove_from_group("hittable")
	collision_layer = 0
	kneel()


func jolt() -> void:
	_model.jolt()


func face(point: Vector3) -> void:
	var offset := point - global_position
	facing_yaw = atan2(-offset.x, -offset.z)


func kneel() -> void:
	_model.kneel()


func bow_to(other: Node3D) -> void:
	face(other.global_position)
	_model.bow()


func _update_model() -> void:
	_model.rotation.y = facing_yaw
	_model.flying = _flying
	_model.set_guard(guard.raised, guard.can_parry())
	_model.set_stunned(is_stunned())
	_model.set_casting(caster.winding_up.colour if caster.winding_up else Color.TRANSPARENT)


## Everything a guest needs to draw this fighter and her bars.
func net_state() -> Array:
	var cooldowns := []
	for ability in caster.slots:
		cooldowns.append(caster.cooldown_fraction(ability))
	return [position, facing_yaw, health, stamina, stun_left, dash_cooldown_left, _flying,
			guard.raised, guard.can_parry(), caster.winding_up.colour if caster.winding_up
			else Color.TRANSPARENT, weapons.using_blade, _model.swing_angle(),
			_model.trail_shown(), cooldowns]


func apply_state(state: Array) -> void:
	_goal = state[0]
	facing_yaw = state[1]
	health = state[2]
	stamina = state[3]
	stun_left = state[4]
	dash_cooldown_left = state[5]
	_flying = state[6]
	_model.flying = _flying
	_model.set_guard(state[7], state[8])
	_model.set_stunned(is_stunned())
	_model.set_casting(state[9])
	if weapons.using_blade != state[10]:
		weapons.using_blade = state[10]
		if not down:
			_model.show_weapon(state[10])
	_model.set_swing(state[11], state[12])
	for i in mini(caster.slots.size(), state[13].size()):
		caster.set_cooldown_fraction(caster.slots[i], state[13][i])


func _process(delta: float) -> void:
	if not puppet:
		return
	# Eases towards the host's position to hide uneven message timing.
	if position.distance_to(_goal) > 4.0:
		position = _goal
		reset_physics_interpolation()
	_model.rotation.y = _puppet_yaw(facing_yaw)


func _puppet_yaw(from_host: float) -> float:
	return from_host


## Puppets move on the physics tick so that the engine's smoothing applies.
func _move_puppet(delta: float) -> void:
	position = position.lerp(_goal, minf(delta * 30.0, 1.0))


## The shield covers the front half.
func _is_in_front(from_direction: Vector3) -> bool:
	var facing := Vector3.FORWARD.rotated(Vector3.UP, facing_yaw)
	return facing.dot(Vector3(from_direction.x, 0.0, from_direction.z)) >= 0.0


func _say(text: String, colour: Color, lift := 0.0) -> void:
	Combat.popup(get_parent(), position + Vector3.UP * lift, text, colour)
