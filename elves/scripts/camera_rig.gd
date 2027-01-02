extends Node3D
## Third-person camera behind the right shoulder, turned with the mouse.
##
## The camera hangs on a leash: she can move about inside a small circle
## without it following, and drags it along once she reaches the edge. The
## offset is kept relative to the view, so turning the mouse swings round her
## without sliding her across the screen.

const PIVOT_HEIGHT := 1.5
const SHOULDER_OFFSET := 0.8
const DISTANCE := 3.2
const FIELD_OF_VIEW := 65.0
# Radians per pixel of mouse travel. Turning left and right is slower than up and down.
const YAW_SENSITIVITY := 0.0022
const PITCH_SENSITIVITY := 0.0025
const MIN_PITCH := deg_to_rad(-70.0)
const MAX_PITCH := deg_to_rad(60.0)
const LEASH_RADIUS := 1.0   # how far she moves before the camera follows
# Less room to the right, so that she never steps in front of the crosshair.
const LEASH_RIGHT := 0.4
const WALL_MARGIN := 0.25

var target: Node3D
var yaw := 0.0
var pitch := deg_to_rad(-8.0)

var _arm: SpringArm3D
var _camera: Camera3D
var _shake := 0.0
var _kick := 0.0  # a brief zoom-in on impact, 0 to 1
var _watching := false
var _lag := Vector3.ZERO      # her offset from the camera's anchor, in view space
var _last_at := Vector3.ZERO  # where she was last frame
var _tracking := false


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
	if _watching:
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and captured:
		# screen_relative ignores window scaling, so aim feels the same at any size.
		yaw = wrapf(yaw - event.screen_relative.x * YAW_SENSITIVITY, -PI, PI)
		pitch = clampf(pitch - event.screen_relative.y * PITCH_SENSITIVITY, MIN_PITCH, MAX_PITCH)
	elif (event is InputEventMouseButton and event.pressed and not captured
			and event.button_index == MOUSE_BUTTON_LEFT):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## The point in the world under the crosshair.
func aim_point(exclude: Array[RID], from_depth: Vector3, reach: float) -> Vector3:
	var origin := _camera.global_position
	var forward := -_camera.global_basis.z
	# Start level with the character, so nothing behind her catches the ray.
	var start := origin + forward * maxf((from_depth - origin).dot(forward), 0.0)
	var query := PhysicsRayQueryParameters3D.create(start, start + forward * reach, 1 | 2, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return start + forward * reach
	return hit.position


func _process(delta: float) -> void:
	_shake = maxf(_shake - delta * 5.0, 0.0)
	_camera.h_offset = randf_range(-1, 1) * _shake * 0.08
	_camera.v_offset = randf_range(-1, 1) * _shake * 0.08
	_kick = maxf(_kick - delta * 7.0, 0.0)
	# Zooming leaves the crosshair on the same spot, so aim is not disturbed.
	_camera.fov = FIELD_OF_VIEW - _kick * 4.0
	if not _watching:
		_follow()


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func kick(strength: float) -> void:
	_kick = maxf(_kick, strength)


## Swings round to view both duellists from the side.
func watch(winner: Node3D, loser: Node3D) -> void:
	_watching = true
	var middle := (winner.global_position + loser.global_position) / 2.0 + Vector3.UP
	var between := loser.global_position - winner.global_position
	var apart := Vector2(between.x, between.z).length()
	var side := Vector3(-between.z, 0.0, between.x).normalized()
	var reach := apart * 0.75 + 4.0
	var space := get_world_3d().direct_space_state

	# Use whichever side has a clear view, climbing higher if neither does.
	var spot := Vector3.ZERO
	for attempt in 6:
		var way := side if attempt % 2 == 0 else -side
		spot = middle + way * reach + Vector3.UP * (1.0 + apart * 0.12 + 2.5 * (attempt / 2))
		var query := PhysicsRayQueryParameters3D.create(middle, spot, 1)
		if space.intersect_ray(query).is_empty():
			break

	var goal := Transform3D(Basis.looking_at(middle - spot), spot)
	var start := _camera.global_transform
	# Take the camera off the spring arm, which would otherwise keep moving it.
	_camera.reparent(self)
	_camera.top_level = true
	_camera.global_transform = start
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		_camera.global_transform = start.interpolate_with(goal, t),
		0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE)


func _follow() -> void:
	if target == null:
		return
	var at := target.get_global_transform_interpolated().origin
	if _tracking:
		var moved := at - _last_at
		moved.y = 0.0  # jumps and flight are followed at once
		_lag = (_lag + moved.rotated(Vector3.UP, -yaw)).limit_length(LEASH_RADIUS)
		_lag.x = minf(_lag.x, LEASH_RIGHT)
	_last_at = at
	_tracking = true

	var head := at + Vector3.UP * PIVOT_HEIGHT
	var pivot := head - _lag.rotated(Vector3.UP, yaw)
	# Never leave the anchor on the far side of a wall or inside a hill.
	var query := PhysicsRayQueryParameters3D.create(head, pivot, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		pivot = head.move_toward(hit.position,
				maxf(head.distance_to(hit.position) - WALL_MARGIN, 0.0))
		_lag = (head - pivot).rotated(Vector3.UP, -yaw)
	global_position = pivot
	rotation = Vector3(pitch, yaw, 0.0)
