extends CharacterBody3D
## The rules every duellist follows: moving, jumping, flying, dashing, stamina,
## health, the shield and stuns. The numbers that differ between heroes are in
## stats. The player and the AI only differ in _think(),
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
const Stats := preload("res://scripts/stats.gd")
const Effects := preload("res://scripts/ability_effects.gd")

const BLOCK_SPEED_MULTIPLIER := 0.4
const SLOW_MULTIPLIER := 0.5
const CASTING_SPEED_MULTIPLIER := 0.6
const GRAVITY := 135.0

const JUMP_COST := 10.0
const JUMP_SPEED := 26.0
const DASH_COST := 25.0
const DASH_DURATION := 0.26
const DASH_DAMAGE := 6.0       # to an enemy she dashes into; can be blocked or parried
const DASH_STICK_TIME := 0.6   # how long a landed dash keeps the two of them close
const DASH_HIT_MARGIN := 0.6   # extra width each side of the path that still catches an enemy

const PARRY_STUN := 0.7
const HEALING_FRACTION := 0.25  # of max HP, restored by one Healing Charge
const GUARD_BREAK_STUN := 1.0
const KNOCKBACK_TIME := 0.12
const DASH_MOMENTUM_TIME := 0.35  # after a dash ends
const LANDING_GRACE := 0.1        # after touching down from a fall

# Who she is in this match.
var team := 0          # fighters on the same team cannot hurt each other
var index := 0         # place in the match's list, the same on every computer
var peer := -1         # which computer steers her: 0 host, 1+ guest, -1 AI
var puppet := false    # on a guest: only shows what the host says

var is_minion := false
var ability_power := 1.0   # multiplies what her abilities do; less for minions
var solid_armour := false  # armour painted in a flat colour (minion tiers)
var body_radius := 0.4
var body_height := 1.8
var armour_colour := Color.GRAY
var stats := Stats.compute()  # replace before adding her to the scene
var health := 0.0
var stamina := 0.0
var stun_left := 0.0
var slow_left := 0.0
var focus_left := 0.0   # a War cry still on her
var focus_bonus := 0.0  # the extra damage it gives, as a fraction
var _focus_pulse := 0.0
var dash_cooldown_left := 0.0
var facing_yaw := 0.0
var controls_enabled := true
var fight_over := false
var down := false      # out of the fight
var stealthed := false  # unseen by enemies (Elves only)
var viewer_team := 0    # this computer's side, which decides how stealth looks
var dormant := false   # not in the world yet (a later wave)
var unaware := false   # has not noticed the player yet (exploration)
var healing_locked := false  # between waves of a defense
var healing_charges := 0      # left for this battle, waves included
var max_healing_charges := 0
var last_blow := {}    # the unblocked hit she took most recently
var contact := {}      # how the latest hit met her, for the effects
var killer: Node3D     # who dealt the last hit, once she has no health left
var hero_kills := 0    # enemy heroes she dealt the last hit to, this match
var minion_kills := 0  # enemy minions, likewise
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
var _stealth_armed := false  # a dash has begun that can carry on into stealth
var _stick_left := 0.0
var _stuck_to: Node3D  # who her last dash landed on
var _knock_left := 0.0
var _knock_velocity := Vector3.ZERO
var _dash_momentum_left := 0.0
var _fall_momentum_left := 0.0
var _goal := Vector3.ZERO  # puppet: where the host last put her


func _ready() -> void:
	var hero: Dictionary = Stats.HEROES[stats.hero]
	body_radius *= hero.radius
	body_height *= hero.height
	add_to_group("hittable")
	collision_layer = 2  # characters
	collision_mask = 1 | 2
	floor_snap_length = 0.5  # stay glued to the ground when running downhill
	floor_max_angle = deg_to_rad(50.0)

	health = stats.max_health
	max_healing_charges = Stats.whole_charges(stats.healing_charges)
	healing_charges = max_healing_charges
	stamina = stats.max_stamina
	guard.max_charges = Stats.whole_charges(stats.block_charges)
	guard.charges = guard.max_charges
	guard.parry_window = stats.parry_window

	var shape := CapsuleShape3D.new()
	shape.radius = body_radius
	shape.height = body_height
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = body_height / 2.0
	add_child(collider)

	_build_model()
	_goal = position

	weapons = Weapons.new()
	weapons.wielder = self
	weapons.model = _model
	weapons.damage_multiplier = stats.attack_damage
	weapons.cooldown_multiplier = stats.attack_cooldown
	add_child(weapons)


func _build_model() -> void:
	_model = CharacterModel.new()
	_model.hero = stats.hero
	_model.ranged = stats.ranged
	_model.armour_colour = armour_colour
	_model.solid_armour = solid_armour
	add_child(_model)
	_model.rotation.y = facing_yaw


## On a guest: the host says she has loosed a basic shot.
func show_shot() -> void:
	_model.shoot()


## Puts a fallen fighter back on her feet as fresh as at the start. The caller
## has already given her a whole model again.
func restore() -> void:
	down = false
	fight_over = false
	health = stats.max_health
	stamina = stats.max_stamina
	guard.charges = guard.max_charges
	stun_left = 0.0
	slow_left = 0.0
	focus_left = 0.0
	dash_cooldown_left = 0.0
	velocity = Vector3.ZERO
	last_blow = {}
	_dash_time_left = 0.0
	_dash_momentum_left = 0.0
	_fall_momentum_left = 0.0
	_stick_left = 0.0
	_knock_left = 0.0
	_in_jump = false
	_flying = false
	_stealth_armed = false
	_set_stealth(false)
	add_to_group("hittable")
	collision_layer = 2
	reset_physics_interpolation()
	set_physics_process(true)


## Replaced by the player and the AI.
func _think(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if puppet:
		_move_puppet(delta)
		return
	stun_left = maxf(stun_left - delta, 0.0)
	slow_left = maxf(slow_left - delta, 0.0)
	_update_focus(delta)
	dash_cooldown_left = maxf(dash_cooldown_left - delta, 0.0)
	_dash_momentum_left = maxf(_dash_momentum_left - delta, 0.0)
	_fall_momentum_left = maxf(_fall_momentum_left - delta, 0.0)
	_stick_left = maxf(_stick_left - delta, 0.0)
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
	_update_stealth(delta)
	# Coming down from a jump or a flight, not just running off a slope.
	if _in_jump and not _flying and not is_on_floor() and velocity.y < 0.0:
		_fall_momentum_left = LANDING_GRACE

	if not _in_jump and not stealthed:
		stamina = minf(stamina + stats.stamina_regen * delta, stats.max_stamina)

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
	_can_hover = not is_elf()  # Elves cannot fly; they have stealth instead
	# Each hero has a voice of their own; red fighters speak a little lower.
	Sound.play("grunt" if stats.hero == "elsavier" else "yip",
			1.0 if armour_colour.b > armour_colour.r else 0.94)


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
	stamina = maxf(stamina - stats.flight_cost * delta, 0.0)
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
	_stick_left = 0.0
	_dash_momentum_left = DASH_DURATION + DASH_MOMENTUM_TIME
	_stealth_armed = is_elf()
	dash_cooldown_left = stats.dash_cooldown
	Sound.play("dash")

	var effects := DashEffects.new()
	effects.direction = _dash_direction
	effects.on_ground = is_on_floor()
	effects.position = position
	get_parent().add_child(effects)
	Replicator.record(["dash", position, _dash_direction, effects.on_ground])


func is_elf() -> bool:
	return stats.hero == "huntress"


## Whether the dash button is still down. The player and the AI replace this.
func _holds_stealth(_delta: float) -> bool:
	return false


## A dash held on turns into stealth once the dash is over. Only letting go or
## running out of stamina ends it: attacks, hits, stuns and blocking do not. It
## drains stamina at the flight cost, which Elves have no other use for.
func _update_stealth(delta: float) -> void:
	if not is_elf():
		return
	if not _holds_stealth(delta) or fight_over or not controls_enabled:
		_stealth_armed = false
		_set_stealth(false)
		return
	if not stealthed:
		if not _stealth_armed or _dash_time_left > 0.0:
			return
		_stealth_armed = false
		_set_stealth(stamina > 0.0)
	if stealthed:
		stamina = maxf(stamina - stats.flight_cost * delta, 0.0)
		if stamina == 0.0:
			_set_stealth(false)


## Enemies see nothing of her; her own side sees her shaded.
func _set_stealth(on: bool) -> void:
	if stealthed == on:
		return
	stealthed = on
	_model.set_stealth(on, on and team != viewer_team)


func is_hidden_from(side: int) -> bool:
	return stealthed and team != side


## How far this fighter can go this way before bumping into that character. INF
## if the other is not in the way, which includes being above or below.
## margin catches a character who is beside the path rather than in it. A dash
## then stops level with them; a head-on stop is still at body contact.
func _room_to(other: Node3D, direction: Vector3, margin := 0.0) -> float:
	var offset := other.global_position - global_position
	if offset.y >= body_height or -offset.y >= other.body_height:
		return INF
	var flat := Vector2(offset.x, offset.z)
	var along := flat.dot(Vector2(direction.x, direction.z))
	if along <= 0.0:
		return INF  # behind her, or moving away
	var reach: float = body_radius + other.body_radius
	var side_squared := flat.length_squared() - along * along
	if side_squared >= (reach + margin) * (reach + margin):
		return INF  # clear of the path
	if side_squared >= reach * reach:
		return along  # a graze: only the wider dash hitbox reaches
	return maxf(along - sqrt(reach * reach - side_squared), 0.0)


## The dash ran into someone. She stops there, and an enemy takes a small hit.
## Only an unblocked one slows the target so that the dasher can stay on her.
func _dash_into(other: Node3D) -> void:
	_dash_time_left = 0.0
	_dash_momentum_left = DASH_MOMENTUM_TIME
	if other.team == team:
		return
	# No knockback, or the hit would throw her out of reach.
	var result: Combat.Result = other.take_hit(DASH_DAMAGE, self,
			global_position - other.global_position, false, 0.0, false, false,
			Combat.Blow.PIERCE)
	if result == Combat.Result.HIT:
		_stuck_to = other
		_stick_left = DASH_STICK_TIME
		other.slow(DASH_STICK_TIME)


func _move(delta: float) -> void:
	var dashing := _dash_time_left > 0.0
	var falling := false
	var resume_vertical := velocity.y
	var bumped: Node3D = null

	if dashing:
		# The last tick is shortened so the dash lasts exactly DASH_DURATION.
		var speed: float = stats.dash_distance / DASH_DURATION * minf(_dash_time_left / delta, 1.0)
		var step := speed * delta
		for other: Node3D in get_tree().get_nodes_in_group("hittable"):
			if other == self:
				continue
			# Only enemies get the wider hitbox, so team mates do not snag a dash.
			var margin := DASH_HIT_MARGIN if other.team != team else 0.0
			var room := _room_to(other, _dash_direction, margin)
			if room < step:
				step = room
				bumped = other
		velocity = _dash_direction * (step / delta)  # flat: height is held in the air
		_dash_time_left -= delta
	else:
		var speed: float = stats.flight_speed if _flying else stats.move_speed
		if guard.raised:
			speed *= BLOCK_SPEED_MULTIPLIER
		if is_casting():
			speed *= CASTING_SPEED_MULTIPLIER
		if slow_left > 0.0:
			speed *= SLOW_MULTIPLIER
		# After a landed dash, running at her target stops against the body
		# instead of sliding off round the side. Strafing and backing off are free.
		if _stick_left > 0.0 and is_instance_valid(_stuck_to) and move_direction != Vector3.ZERO \
				and not Combat.hidden(_stuck_to, team):
			var towards := _stuck_to.global_position - global_position
			towards.y = 0.0
			if move_direction.normalized().dot(towards.normalized()) > 0.5:
				speed = minf(speed, _room_to(_stuck_to, move_direction.normalized()) / delta)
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
		if bumped:
			_dash_into(bumped)
	elif falling and not is_on_floor():
		velocity.y -= GRAVITY * delta * 0.5
	_stay_inside_arena()


func _stay_inside_arena() -> void:
	var flat := Vector2(position.x, position.z)
	var limit := Arena.play_radius - body_radius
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


## Whether an attack made now has a dash, a fall or stealth behind it.
func has_momentum() -> bool:
	return stealthed or _dash_momentum_left > 0.0 or _fall_momentum_left > 0.0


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


## Strengthens all her damage for a while. Does not stack.
func empower(duration: float, bonus: float) -> void:
	if down:
		return
	focus_bonus = maxf(bonus, focus_bonus) if focus_left > 0.0 else bonus
	focus_left = maxf(focus_left, duration)
	_focus_pulse = 0.0
	if not stealthed:
		_say("Empowered", Combat.YELLOW, 0.4)


## Sparks round her while a War cry lasts.
func _update_focus(delta: float) -> void:
	if focus_left <= 0.0 or down:
		return
	focus_left -= delta
	_focus_pulse -= delta
	if _focus_pulse <= 0.0:
		_focus_pulse = 0.6
		if not stealthed:
			Effects.motes(self, position, body_radius + 0.25, Color(1.0, 0.75, 0.2))


## Spends one Healing Charge, if it would do any good.
func use_healing_charge() -> void:
	if down or fight_over:
		return
	if healing_locked:
		_say("No healing between waves", Combat.YELLOW)
	elif healing_charges <= 0:
		_say("No healing charges", Combat.YELLOW)
	elif health >= stats.max_health:
		_say("Full health", Combat.YELLOW)  # and keeps the charge
	else:
		healing_charges -= 1
		health = minf(health + stats.max_health * HEALING_FRACTION, stats.max_health)
		if not stealthed:  # the words would give her away
			_say("Healed", Color(0.4, 1.0, 0.5))
		Sound.play("mend")


## A Healing Rune gives back a spent charge, never more than the maximum.
## Says whether there was one to give back.
func restore_healing_charge() -> bool:
	if healing_charges >= max_healing_charges:
		return false
	healing_charges += 1
	_say("Healing Charge restored", Color(0.4, 1.0, 0.5))
	Sound.play("mend")
	return true


## from_direction points from this fighter towards where the hit came from.
## push is how far an unblocked hit knocks her back.
func take_hit(damage: float, attacker: Node3D, from_direction: Vector3,
		projectile: bool, push: float, can_crit := false, momentum := false,
		blow := Combat.Blow.SLASH, remote := false) -> Combat.Result:
	if fight_over:
		return Combat.Result.HIT
	var away := -Vector3(from_direction.x, 0.0, from_direction.z).normalized()
	# "remote" covers spells and arrow rain, which no body or blade delivers.
	contact = {"melee": not projectile and not remote, "heavy": false, "away": away,
			"by": attacker.get("index") if attacker else -1}
	if guard.raised and _is_in_front(from_direction):
		if guard.can_parry():
			_say("Parry", Combat.WHITE)
			if projectile:
				_say("Reflected", Combat.WHITE, 0.4)
			elif not remote and attacker.has_method("stun"):
				attacker.stun(PARRY_STUN)
			struck.emit(Combat.Result.PARRIED)
			return Combat.Result.PARRIED

		if guard.spend_charge():
			_say("Guard broken", Combat.YELLOW)
			stun(GUARD_BREAK_STUN, false)
		else:
			_say("Blocked", Combat.BLUE)
		struck.emit(Combat.Result.BLOCKED)
		return Combat.Result.BLOCKED

	var rolled := Combat.roll_damage(damage, attacker, can_crit, momentum)
	health = maxf(health - rolled[0], 0.0)
	if rolled[1]:
		_say("%d!" % roundi(rolled[0]), Combat.CRIT)
	else:
		_say(str(roundi(rolled[0])), Combat.ORANGE)
	_knock_velocity = away * (push / KNOCKBACK_TIME)
	_knock_left = KNOCKBACK_TIME
	last_blow = {"kind": blow, "away": away, "momentum": momentum}
	if momentum:
		_say("Combo", Combat.COMBO, 0.75)
	if push >= 1.0:
		_say("Knocked back", Combat.ORANGE, -0.4)
	contact.heavy = rolled[1] or momentum or health == 0.0 \
			or blow == Combat.Blow.CLEAVE or blow == Combat.Blow.SLAM
	var strength := 1.6 if contact.heavy else 1.0
	jolt(away, strength)
	Replicator.record(["jolt", index, away, strength])
	struck.emit(Combat.Result.HIT)
	if health == 0.0:
		killer = attacker
		died.emit()
	return Combat.Result.HIT


## Stops the fighting but lets her fall to the ground.
func end_fight() -> void:
	fight_over = true
	_set_stealth(false)
	stun_left = 0.0
	_knock_left = 0.0
	guard.lower()
	caster.cancel()
	weapons.cancel()


## Out of the fight: goes down, and attacks now pass her by.
func fall() -> void:
	if down:
		return
	down = true
	end_fight()
	remove_from_group("hittable")
	collision_layer = 0
	_collapse()


## How she goes down. Heroes kneel; minions replace this.
func _collapse() -> void:
	kneel()


## Takes her out of the world, or brings her into it. She still counts as
## standing, so her side is not beaten while anyone is waiting to arrive.
func set_dormant(value: bool) -> void:
	dormant = value
	visible = not value
	collision_layer = 0 if value else 2
	if value:
		remove_from_group("hittable")
	else:
		add_to_group("hittable")
		reset_physics_interpolation()
	set_physics_process(not value)


func jolt(away := Vector3.ZERO, strength := 1.0) -> void:
	_model.jolt(away, strength)


func flash() -> void:
	_model.flash()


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
	_model.dashing = _dash_time_left > 0.0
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
			_model.trail_shown(), cooldowns, guard.charges, guard.recharge, healing_charges,
			_dash_time_left > 0.0, stealthed]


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
	guard.charges = state[14]
	guard.recharge = state[15]
	healing_charges = state[16]
	_model.dashing = state[17]
	_set_stealth(state[18])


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
