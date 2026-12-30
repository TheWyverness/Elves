extends Node3D
## Anything that flies: arrows, prism shards and spells. Stops at the ground, cover or the
## first target. A parry sends it back at whoever fired it.

const Combat := preload("res://scripts/combat.gd")

const STUCK_TIME := 1.5
const REFLECT_SPEED_MULTIPLIER := 1.3
const Vfx := preload("res://scripts/vfx.gd")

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
		# A blazing or freezing orb shedding embers or frost.
		_add_orb(radius * 3.5, colour, Vfx.FLAME if slow_time <= 0.0 else Vfx.STAR)
	elif magic:
		_add_shard()
	else:
		Vfx.arrow(self)
		Vfx.beam(self, Vector3(0, 0, 0.3), Vector3(0, 0, 1.5), Color(1.0, 0.6, 0.0, 0.9), 0.16)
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


## A prism's shot: the crystal flying point first, with a red glow and wake.
func _add_shard() -> void:
	var shard := Vfx.crystal(self)
	shard.rotation.x = -PI / 2.0  # its point towards -Z
	shard.scale = Vector3(0.28, 0.5, 0.28)
	Vfx.sprite(self, Vector3.ZERO, Vfx.GLOW, Vfx.PRISM_RED, 0.6)
	Vfx.beam(self, Vector3(0, 0, 0.2), Vector3(0, 0, 1.4), Vfx.PRISM_RED, 0.2)
	Vfx.particles(self, Vector3.ZERO, Vfx.STAR, Vfx.PRISM_RED, 16, 0.3, 0.2, 0.6,
			Vector3.ZERO, false)


func _add_orb(size: float, orb_colour: Color, mote: Texture2D) -> void:
	Vfx.sprite(self, Vector3.ZERO, Vfx.GLOW, orb_colour, size * 1.8)
	Vfx.sprite(self, Vector3.ZERO, Vfx.TWIRL, orb_colour, size * 1.3)
	Vfx.sprite(self, Vector3.ZERO, Vfx.STAR, Color(1.0, 0.9, 0.0), size * 0.9)
	Vfx.beam(self, Vector3.ZERO, Vector3(0, 0, 1.4), orb_colour, size * 0.6)
	Vfx.particles(self, Vector3.ZERO, mote, orb_colour, 24, 0.35, size * 0.6, 0.6,
			Vector3.ZERO, false)
