extends Node3D
## A beaten fighter's body: rigid pieces joined at the hips and knees, thrown
## by the blow that beat her. It only touches the world, so it blocks no one,
## stops no shots and stays where it comes to rest.

const Combat := preload("res://scripts/combat.gd")

const LAYER := 4            # bodies only; nothing else looks for this layer
const GRAVITY_SCALE := 2.5  # heavier than real, like the rest of the game
const MOMENTUM_FORCE := 1.35

# Speeds in m/s along the blow, upwards and across it (a blade's sweep), then
# spin in rad/s: tipping over backwards and twisting.
const BLOWS := {
	Combat.Blow.SLASH: {"push": 2.8, "lift": 1.5, "sweep": 2.2, "topple": 5.0, "twist": 7.0},
	Combat.Blow.PIERCE: {"push": 3.2, "lift": 0.8, "sweep": 0.0, "topple": 7.0, "twist": 0.0},
	Combat.Blow.CLEAVE: {"push": 5.0, "lift": 3.5, "sweep": 4.0, "topple": 6.0, "twist": 9.0},
	Combat.Blow.BLAST: {"push": 7.5, "lift": 4.5, "sweep": 0.0, "topple": 9.0, "twist": 0.0},
	Combat.Blow.SLAM: {"push": 3.0, "lift": 10.0, "sweep": 0.0, "topple": 8.0, "twist": 3.0},
}


var _torso: RigidBody3D


## Where the body has come to lie.
func centre() -> Vector3:
	return _torso.global_position


## Moves the model's limbs onto rigid bodies and throws them. blow is what
## fighter.gd noted about the last hit; carried is how fast she was moving.
func take(model: Node3D, blow: Dictionary, carried: Vector3) -> void:
	var facing := model.global_basis.orthonormalized()
	var size := model.global_basis.get_scale().y
	var bodies: Array[RigidBody3D] = []
	var joints_at: Array[Vector3] = []
	var pieces: Array = model.go_limp()
	for piece: Array in pieces:
		joints_at.append((piece[0] as Node3D).global_position)

	# Shins before thighs, so each thigh does not take its shin along.
	for i in range(pieces.size() - 1, -1, -1):
		var part: Node3D = pieces[i][0]
		var body := _body(pieces[i][2] * size, pieces[i][3] * size, 3.0 if i == 0 else 1.0)
		body.transform = Transform3D(facing, part.global_transform * (pieces[i][1] as Vector3))
		add_child(body)
		part.reparent(body)
		body.reset_physics_interpolation()
		bodies.push_front(body)

	# Order: upper body, thighs (1, 2), shins (3, 4).
	for side in 2:
		_hip(bodies[0], bodies[1 + side], joints_at[1 + side], facing)
		_knee(bodies[1 + side], bodies[3 + side], joints_at[3 + side], facing)

	_torso = bodies[0]
	_throw(bodies, blow, carried, facing)


func _throw(bodies: Array[RigidBody3D], blow: Dictionary, carried: Vector3, facing: Basis) -> void:
	var numbers: Dictionary = BLOWS[blow.get("kind", Combat.Blow.SLASH)]
	var away: Vector3 = blow.get("away", facing.z)
	if away.is_zero_approx():
		away = facing.z
	var force := MOMENTUM_FORCE if blow.get("momentum", false) else 1.0
	var across := Vector3.UP.cross(away)  # a blade sweeps from right to left
	var velocity: Vector3 = (away * numbers.push + across * numbers.sweep
			+ Vector3.UP * numbers.lift) * force
	velocity += Vector3(carried.x, 0.0, carried.z) * 0.5
	for i in bodies.size():
		# The legs lag behind the chest, which is what tips her over.
		bodies[i].linear_velocity = velocity * (1.0 if i == 0 else 0.7)
	bodies[0].angular_velocity = (across * numbers.topple
			+ Vector3.UP * numbers.twist * randf_range(0.8, 1.2)) * force


func _body(radius: float, height: float, mass: float) -> RigidBody3D:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var surface := PhysicsMaterial.new()
	surface.friction = 1.0
	var body := RigidBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 1  # world only
	body.mass = mass
	body.gravity_scale = GRAVITY_SCALE
	body.angular_damp = 1.5
	body.physics_material_override = surface
	body.continuous_cd = true  # fast falls must not pass through the ground
	body.add_child(collider)
	return body


## A ball joint with a limited swing. Its twist axis (x) runs down the leg.
func _hip(upper: RigidBody3D, thigh: RigidBody3D, at: Vector3, facing: Basis) -> void:
	var joint := ConeTwistJoint3D.new()
	joint.swing_span = deg_to_rad(60.0)
	joint.twist_span = deg_to_rad(20.0)
	_connect(joint, upper, thigh, Transform3D(facing * Basis(Vector3.BACK, -PI / 2.0), at))


## A hinge across the body, so the knee only bends one way.
func _knee(thigh: RigidBody3D, shin: RigidBody3D, at: Vector3, facing: Basis) -> void:
	var joint := HingeJoint3D.new()
	joint.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, 0.0)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(130.0))
	_connect(joint, thigh, shin, Transform3D(facing * Basis(Vector3.UP, PI / 2.0), at))


func _connect(joint: Joint3D, a: RigidBody3D, b: RigidBody3D, where: Transform3D) -> void:
	joint.transform = where
	add_child(joint)
	joint.node_a = joint.get_path_to(a)
	joint.node_b = joint.get_path_to(b)
