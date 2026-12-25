extends Node3D
## Third-person camera behind the right shoulder, turned with the mouse.

const PIVOT_HEIGHT := 2.0
const SHOULDER_OFFSET := 0.8
const DISTANCE := 4.5
const FIELD_OF_VIEW := 65.0
const MOUSE_SENSITIVITY := 0.0025
const MIN_PITCH := deg_to_rad(-70.0)
const MAX_PITCH := deg_to_rad(60.0)

var target: Node3D
var yaw := 0.0
var pitch := deg_to_rad(-8.0)

var _arm: SpringArm3D
var _camera: Camera3D


func _ready() -> void:
	# This node follows the player every rendered frame, so it must not be
	# interpolated a second time by the engine.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	# The spring arm pulls the camera in when a wall or hill is in the way.
	_arm = SpringArm3D.new()
	_arm.position.x = SHOULDER_OFFSET
	_arm.spring_length = DISTANCE
	_arm.collision_mask = 1  # world only, not characters
	var probe := SphereShape3D.new()
	probe.radius = 0.2
	_arm.shape = probe
	add_child(_arm)

	_camera = Camera3D.new()
	_camera.fov = FIELD_OF_VIEW
	_arm.add_child(_camera)
	_camera.make_current()

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_follow()


func _unhandled_input(event: InputEvent) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and captured:
		# screen_relative ignores window scaling, so aim feels the same at any size.
		yaw = wrapf(yaw - event.screen_relative.x * MOUSE_SENSITIVITY, -PI, PI)
		pitch = clampf(pitch - event.screen_relative.y * MOUSE_SENSITIVITY, MIN_PITCH, MAX_PITCH)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif (event is InputEventMouseButton and event.pressed and not captured
			and event.button_index == MOUSE_BUTTON_LEFT):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## The point in the world under the crosshair.
func aim_point(exclude: RID, from_depth: Vector3, reach: float) -> Vector3:
	var origin := _camera.global_position
	var forward := -_camera.global_basis.z
	# Start level with the character, so nothing behind her catches the ray.
	var start := origin + forward * maxf((from_depth - origin).dot(forward), 0.0)
	var query := PhysicsRayQueryParameters3D.create(start, start + forward * reach, 1 | 2, [exclude])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return start + forward * reach
	return hit.position


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	if target == null:
		return
	global_position = target.get_global_transform_interpolated().origin + Vector3.UP * PIVOT_HEIGHT
	rotation = Vector3(pitch, yaw, 0.0)
