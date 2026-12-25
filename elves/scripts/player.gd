extends CharacterBody3D
## The player's movement. Jump, flight, dash and stamina arrive in step 2.

const CharacterModel := preload("res://scripts/character_model.gd")
const Arena := preload("res://scripts/arena.gd")

const RUN_SPEED := 7.0
const GRAVITY := 135.0
const RADIUS := 0.4
const HEIGHT := 1.8

var camera_rig: Node3D

var _model: Node3D


func _ready() -> void:
	collision_layer = 2  # characters
	collision_mask = 1   # world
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


func _physics_process(delta: float) -> void:
	var yaw: float = camera_rig.yaw if camera_rig else 0.0
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)

	velocity.x = direction.x * RUN_SPEED
	velocity.z = direction.z * RUN_SPEED
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	move_and_slide()
	_stay_inside_arena()

	# The character always faces where the camera aims.
	_model.rotation.y = yaw


func _stay_inside_arena() -> void:
	var flat := Vector2(position.x, position.z)
	var limit := Arena.RADIUS - RADIUS
	if flat.length() > limit:
		flat = flat.limit_length(limit)
		position.x = flat.x
		position.z = flat.y
