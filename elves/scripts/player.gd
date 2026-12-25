extends CharacterBody3D
## The player: movement, stamina and the controls for her weapons.

const CharacterModel := preload("res://scripts/character_model.gd")
const Arena := preload("res://scripts/arena.gd")
const DashEffects := preload("res://scripts/dash_effects.gd")
const Weapons := preload("res://scripts/weapons.gd")

const RUN_SPEED := 7.0
const GRAVITY := 135.0
const RADIUS := 0.4
const HEIGHT := 1.8

const MAX_HEALTH := 100.0
const MAX_STAMINA := 100.0
const STAMINA_REGEN := 7.0  # per second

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
var health := MAX_HEALTH
var stamina := MAX_STAMINA
var dash_cooldown_left := 0.0
var weapons: Weapons

var _model: Node3D
var _in_jump := false      # from take-off until landing
var _can_hover := false    # Space has been held since take-off
var _flying := false
var _dash_time_left := 0.0
var _dash_direction := Vector3.ZERO
var _attack_locked := false  # ignores the click that recaptures the mouse


func _ready() -> void:
	collision_layer = 2  # characters
	collision_mask = 1 | 2  # world and characters
	floor_snap_length = 0.5  # stay glued to the ground when running downhill
	floor_max_angle = deg_to_rad(50.0)

	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = HEIGHT / 2.0
	add_child(collider)

	_model = CharacterModel.new()
	_model.armour_colour = Color(0.15, 0.35, 0.85)  # blue is the player
	add_child(_model)

	weapons = Weapons.new()
	weapons.wielder = self
	weapons.model = _model
	add_child(weapons)


func _physics_process(delta: float) -> void:
	var yaw: float = camera_rig.yaw if camera_rig else 0.0
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)

	dash_cooldown_left = maxf(dash_cooldown_left - delta, 0.0)
	if _in_jump and is_on_floor() and velocity.y <= 0.0:
		_in_jump = false
		_flying = false

	_handle_jump()
	_handle_flight(delta)
	_handle_dash(direction, yaw)
	_move(direction, delta)

	if not _in_jump:
		stamina = minf(stamina + STAMINA_REGEN * delta, MAX_STAMINA)

	# The character always faces where the camera aims.
	_model.rotation.y = yaw
	_model.flying = _flying
	_handle_weapons(delta, yaw)


func _handle_weapons(delta: float, yaw: float) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		_attack_locked = true
	elif not Input.is_action_pressed("attack"):
		_attack_locked = false
	if Input.is_action_just_pressed("swap"):
		weapons.swap()

	var attacking := Input.is_action_pressed("attack") and not _attack_locked
	var aim := Vector3.ZERO
	if camera_rig:
		aim = camera_rig.aim_point(get_rid(), global_position, Weapons.BOW_RANGE)
	weapons.tick(delta, attacking, yaw, aim)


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
	var limit := Arena.RADIUS - RADIUS
	if flat.length() > limit:
		flat = flat.limit_length(limit)
		position.x = flat.x
		position.z = flat.y
