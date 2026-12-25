extends Node3D
## A straight-flying arrow. Stops at the ground, cover or the first target.
## A parry sends it back at whoever fired it.

const Combat := preload("res://scripts/combat.gd")

const SPEED := 38.0
const RADIUS := 0.12
const STUCK_TIME := 1.5
const REFLECT_SPEED_MULTIPLIER := 1.3

var shooter: Node3D
var damage := 0.0
var max_range := 0.0
var direction := Vector3.FORWARD

var _travelled := 0.0
var _speed := SPEED


func _ready() -> void:
	_point_along_path()
	_add_box(Vector3(0.04, 0.04, 0.8), Color(0.75, 0.6, 0.35), Vector3.ZERO)
	_add_box(Vector3(0.09, 0.09, 0.14), Color(0.85, 0.88, 0.92), Vector3(0, 0, -0.42))
	_add_box(Vector3(0.16, 0.02, 0.18), Color(0.9, 0.9, 0.95), Vector3(0, 0, 0.36))
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	var step := minf(_speed * delta, max_range - _travelled)
	var from := global_position
	var to := from + direction * step

	# The ground and cover shorten this step...
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(query)
	if not wall.is_empty():
		to = wall.position

	# ...then look for a target along what is left of it.
	var target := _first_target(from, to)
	if target:
		var result: Combat.Result = target.take_hit(damage, shooter, -direction, true)
		if result == Combat.Result.PARRIED:
			_reflect(target)
		else:
			queue_free()
		return

	global_position = to
	_travelled += step
	if not wall.is_empty():
		set_physics_process(false)  # stick where it landed
		get_tree().create_timer(STUCK_TIME).timeout.connect(queue_free)
	elif _travelled >= max_range:
		queue_free()


func _reflect(parrier: Node3D) -> void:
	direction = global_position.direction_to(shooter.global_position + Vector3.UP)
	shooter = parrier
	_speed *= REFLECT_SPEED_MULTIPLIER
	_travelled = 0.0
	_point_along_path()
	reset_physics_interpolation()


func _point_along_path() -> void:
	var up := Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP
	basis = Basis.looking_at(direction, up)


func _first_target(from: Vector3, to: Vector3) -> Node3D:
	var nearest: Node3D = null
	var nearest_distance := INF
	for target: Node3D in get_tree().get_nodes_in_group("hittable"):
		if target == shooter:
			continue
		# The body is a capsule: compare the flight path with its centre line.
		var radius: float = target.body_radius
		var height: float = target.body_height
		var bottom := target.global_position + Vector3.UP * radius
		var top := target.global_position + Vector3.UP * (height - radius)
		var closest := Geometry3D.get_closest_points_between_segments(from, to, bottom, top)
		if closest[0].distance_to(closest[1]) > radius + RADIUS:
			continue
		var distance := from.distance_to(closest[0])
		if distance < nearest_distance:
			nearest = target
			nearest_distance = distance
	return nearest


func _add_box(size: Vector3, colour: Color, at: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
