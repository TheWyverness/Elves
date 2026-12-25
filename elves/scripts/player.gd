extends "res://scripts/fighter.gd"
## The player: movement, stamina and controls.

const Arena := preload("res://scripts/arena.gd")
const DashEffects := preload("res://scripts/dash_effects.gd")
const AimPreview := preload("res://scripts/aim_preview.gd")

const RUN_SPEED := 7.0
const GRAVITY := 135.0

const STAMINA_REGEN := 7.0  # per second
const BLOCK_SPEED_MULTIPLIER := 0.4
const CASTING_SPEED_MULTIPLIER := 0.6
const ABILITY_KEYS: Array[String] = ["ability_1", "ability_2", "ability_3"]

const JUMP_COST := 10.0
const JUMP_SPEED := 26.0

const FLIGHT_DRAIN := 16.0  # stamina per second
const FLIGHT_SPEED_MULTIPLIER := 1.4

const DASH_COST := 25.0
const DASH_COOLDOWN := 1.5
const DASH_SPEED := 28.0
const DASH_DURATION := 0.18

## Sent when an action fails for lack of stamina.
signal out_of_stamina

var camera_rig: Node3D
var dash_cooldown_left := 0.0

var _in_jump := false      # from take-off until landing
var _can_hover := false    # Space has been held since take-off
var _flying := false
var _dash_time_left := 0.0
var _dash_direction := Vector3.ZERO
var _attack_locked := false  # ignores the click that recaptures the mouse
var _aiming_slot := -1       # which spell is being held, or -1
var _preview: AimPreview


func _ready() -> void:
	armour_colour = Color(0.15, 0.35, 0.85)  # blue is the player
	super()
	floor_snap_length = 0.5  # stay glued to the ground when running downhill
	floor_max_angle = deg_to_rad(50.0)
	# Q, E and R to start with: Firebolt, Frost lance and Cleave.
	caster.slots = [Caster.ALL[0], Caster.ALL[1], Caster.ALL[2]]
	_preview = AimPreview.new()
	add_child(_preview)


func _physics_process(delta: float) -> void:
	var yaw: float = camera_rig.yaw if camera_rig else 0.0
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)

	_update_status(delta)
	dash_cooldown_left = maxf(dash_cooldown_left - delta, 0.0)
	if _in_jump and is_on_floor() and velocity.y <= 0.0:
		_in_jump = false
		_flying = false

	if is_stunned():
		# No control, though gravity still applies.
		direction = Vector3.ZERO
		_flying = false
		_can_hover = false
		_dash_time_left = 0.0
		guard.update(delta, false)
	else:
		# A stunned fighter cannot turn; otherwise face where the camera aims.
		facing_yaw = yaw
		guard.update(delta, Input.is_action_pressed("block"))
		_handle_jump()
		_handle_flight(delta)
		_handle_dash(direction, yaw)

	var aim := Vector3.ZERO
	if camera_rig:
		aim = camera_rig.aim_point(get_rid(), global_position, Weapons.BOW_RANGE)
	_handle_abilities(delta, aim)
	_move(direction, delta)

	if not _in_jump:
		stamina = minf(stamina + STAMINA_REGEN * delta, MAX_STAMINA)

	_model.flying = _flying
	_handle_weapons(delta, aim)
	_update_model()


func is_airborne() -> bool:
	return not is_on_floor()


func _handle_abilities(delta: float, aim: Vector3) -> void:
	caster.tick(delta, self, aim)
	_preview.visible = false

	# Keys 1, 2 and 3 are temporary, for trying every ability.
	for slot in ABILITY_KEYS.size():
		if Input.is_action_just_pressed("cycle_%d" % (slot + 1)):
			_aiming_slot = -1
			caster.cycle(slot)

	# Stuns and the shield cancel a held spell.
	if is_stunned() or guard.raised:
		_aiming_slot = -1
		return

	for slot in ABILITY_KEYS.size():
		if not Input.is_action_just_pressed(ABILITY_KEYS[slot]):
			continue
		var ability := caster.slots[slot]
		if not caster.is_ready(ability):
			continue
		weapons.cancel()
		if ability.is_aimed():
			_aiming_slot = slot
		else:
			_aiming_slot = -1
			caster.cast(self, ability, aim)

	if _aiming_slot < 0:
		return
	var held := caster.slots[_aiming_slot]
	if Input.is_action_pressed(ABILITY_KEYS[_aiming_slot]):
		_preview.show_path(self, held, aim)
	else:
		_aiming_slot = -1
		caster.cast(self, held, aim)


func _handle_weapons(delta: float, aim: Vector3) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		_attack_locked = true
	elif not Input.is_action_pressed("attack"):
		_attack_locked = false
	if Input.is_action_just_pressed("swap") and not is_stunned():
		weapons.swap()

	var attacking := Input.is_action_pressed("attack") and not _attack_locked
	# The shield and attacks cannot be used together.
	if guard.raised:
		weapons.cancel()
	attacking = attacking and not guard.raised and not is_stunned() and _aiming_slot < 0
	weapons.tick(delta, attacking, facing_yaw, aim)


func _handle_jump() -> void:
	if not Input.is_action_just_pressed("jump") or not is_on_floor():
		return
	if not _spend_stamina(JUMP_COST):
		return
	velocity.y = JUMP_SPEED
	_in_jump = true
	_can_hover = true


## Holding Space from take-off turns the top of the jump into a hover.
func _handle_flight(delta: float) -> void:
	if not Input.is_action_pressed("jump"):
		_can_hover = false
		_flying = false
	elif _can_hover and velocity.y <= 0.0 and stamina > 0.0:
		_can_hover = false
		_flying = true
		velocity.y = 0.0

	if _flying:
		stamina = maxf(stamina - FLIGHT_DRAIN * delta, 0.0)
		if stamina == 0.0:
			_flying = false


func _handle_dash(direction: Vector3, yaw: float) -> void:
	if not Input.is_action_just_pressed("dash"):
		return
	# A right click while the mouse is free should do nothing.
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		return
	if dash_cooldown_left > 0.0 or not _spend_stamina(DASH_COST):
		return
	# With no movement key held, dash forwards.
	_dash_direction = direction.normalized() if direction != Vector3.ZERO \
			else Vector3.FORWARD.rotated(Vector3.UP, yaw)
	_dash_time_left = DASH_DURATION
	dash_cooldown_left = DASH_COOLDOWN

	var effects := DashEffects.new()
	effects.direction = _dash_direction
	effects.on_ground = is_on_floor()
	effects.position = position
	get_parent().add_child(effects)


func _move(direction: Vector3, delta: float) -> void:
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
		if _aiming_slot >= 0:
			speed *= CASTING_SPEED_MULTIPLIER
		if slow_left > 0.0:
			speed *= SLOW_MULTIPLIER
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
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


## Takes the cost if there is enough stamina, and says whether it did.
func _spend_stamina(cost: float) -> bool:
	if stamina < cost:
		out_of_stamina.emit()
		return false
	stamina -= cost
	return true


func _stay_inside_arena() -> void:
	var flat := Vector2(position.x, position.z)
	var limit := Arena.RADIUS - body_radius
	if flat.length() > limit:
		flat = flat.limit_length(limit)
		position.x = flat.x
		position.z = flat.y
