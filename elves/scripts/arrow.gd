extends Node3D
## Anything that flies: arrows, prism shards and spells. Stops at the ground, cover or the
## first target. A parry sends it back at whoever fired it.

const Combat := preload("res://scripts/combat.gd")

const STUCK_TIME := 1.5
const REFLECT_SPEED_MULTIPLIER := 1.3
const PRISM_COLOUR := Color(0.75, 0.45, 1.0)

static var _last_id := 0

var net_id := 0           # names this shot to guests
var visual_only := false  # a guest's copy: drawn, but never hits anything
var shooter: Node3D
var damage := 0.0
var speed := 38.0
var max_range := 0.0
var radius := 0.12
var slow_time := 0.0
var push := 0.3
var is_spell := false
var magic := false        # a prism's shard: an arrow in all but looks
var can_crit := false     # basic attacks only, and stays so when reflected
var momentum := false     # set when loosed; a parry takes it away
var colour := Color.WHITE
var direction := Vector3.FORWARD

var _travelled := 0.0


func _ready() -> void:
	add_to_group("projectiles")
	if visual_only:
		set_physics_process(false)
	_last_id += 1
	net_id = _last_id
	_point_along_path()
	if is_spell:
		# A glowing head with a tail.
		_add_box(Vector3.ONE * radius * 1.4, colour, Vector3.ZERO)
		_add_box(Vector3(radius * 0.7, radius * 0.7, 0.9), colour.lightened(0.4), Vector3(0, 0, 0.5))
	elif magic:
		# A glowing crystal shard trailing two colours of light.
		_add_box(Vector3(0.11, 0.11, 0.28), PRISM_COLOUR.lightened(0.5), Vector3(0, 0, -0.3))
		_add_box(Vector3(0.05, 0.05, 0.5), PRISM_COLOUR, Vector3(0, 0, 0.06))
		_add_box(Vector3(0.03, 0.03, 0.3), Color(0.4, 0.9, 1.0), Vector3(0, 0, 0.42))
	else:
		_add_box(Vector3(0.04, 0.04, 0.8), Color(0.75, 0.6, 0.35), Vector3.ZERO)
		_add_box(Vector3(0.09, 0.09, 0.14), Color(0.85, 0.88, 0.92), Vector3(0, 0, -0.42))
		_add_box(Vector3(0.16, 0.02, 0.18), Color(0.9, 0.9, 0.95), Vector3(0, 0, 0.36))
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	var step := minf(speed * delta, max_range - _travelled)
	var from := global_position
	var to := from + direction * step

	# The ground and cover shorten this step...
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(query)
	if not wall.is_empty():
		to = wall.position

	# ...then look for a target along what is left of it.
	var target := Combat.first_target(self, from, to, radius, shooter)
	if target:
		_hit(target)
		return

	global_position = to
	_travelled += step
	if not wall.is_empty() and not is_spell:
		set_physics_process(false)  # stick where it landed
		get_tree().create_timer(STUCK_TIME).timeout.connect(queue_free)
	elif not wall.is_empty() or _travelled >= max_range:
		queue_free()


## Moves a guest's copy to where the host has it.
func show_at(at: Vector3, heading: Vector3) -> void:
	position = at
	if heading != direction:
		direction = heading
		_point_along_path()  # it was parried back


func _hit(target: Node3D) -> void:
	var result: Combat.Result = target.take_hit(damage, shooter, -direction, true, push, can_crit,
			momentum, Combat.Blow.BLAST if is_spell else Combat.Blow.PIERCE)
	if result == Combat.Result.PARRIED:
		direction = global_position.direction_to(shooter.global_position + Vector3.UP)
		shooter = target
		momentum = false
		speed *= REFLECT_SPEED_MULTIPLIER
		_travelled = 0.0
		_point_along_path()
		reset_physics_interpolation()
		return
	if result == Combat.Result.HIT and slow_time > 0.0:
		target.slow(slow_time)
	queue_free()


func _point_along_path() -> void:
	var up := Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP
	basis = Basis.looking_at(direction, up)


func _add_box(size: Vector3, box_colour: Color, at: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = box_colour
	if is_spell or magic:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
