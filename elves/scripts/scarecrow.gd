extends StaticBody3D
## Training target. Shows the damage of each hit and never dies.

signal struck(result: Combat.Result)

const Combat := preload("res://scripts/combat.gd")
const Feedback := preload("res://scripts/feedback.gd")

var team := 1
var body_radius := 0.4
var body_height := 1.9
var damage_taken := 0.0
var contact := {}  # how the latest hit met it, for the effects

var _visual: Node3D
var _wobble: Tween


func _ready() -> void:
	add_to_group("hittable")
	collision_layer = 2  # characters
	collision_mask = 0

	var shape := CapsuleShape3D.new()
	shape.radius = body_radius
	shape.height = body_height
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = body_height / 2.0
	add_child(collider)

	_visual = Node3D.new()
	add_child(_visual)
	var wood := Color(0.35, 0.23, 0.12)
	var sack := Color(0.6, 0.47, 0.27)
	var straw := Color(0.85, 0.7, 0.3)
	_box(Vector3(0.14, 1.5, 0.14), wood, Vector3(0, 0.75, 0))
	_box(Vector3(1.2, 0.1, 0.1), wood, Vector3(0, 1.3, 0))
	_box(Vector3(0.55, 0.7, 0.35), sack, Vector3(0, 1.1, 0))
	_box(Vector3(0.36, 0.34, 0.34), straw, Vector3(0, 1.65, 0))
	_box(Vector3(0.62, 0.06, 0.6), wood, Vector3(0, 1.84, 0))
	_box(Vector3(0.3, 0.2, 0.3), wood, Vector3(0, 1.95, 0))
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.18, 0.22, 0.14), straw, Vector3(0.64 * side, 1.28, 0))


func take_hit(damage: float, attacker: Node3D, from_direction: Vector3,
		projectile: bool, _push: float, can_crit := false, momentum := false,
		_blow := Combat.Blow.SLASH, remote := false) -> Combat.Result:
	var rolled := Combat.roll_damage(damage, attacker, can_crit, momentum)
	damage_taken += rolled[0]
	contact = {"melee": not projectile and not remote, "heavy": rolled[1] or momentum,
			"away": -Vector3(from_direction.x, 0.0, from_direction.z).normalized(),
			"by": attacker.get("index") if attacker else -1}
	if rolled[1]:
		Combat.popup(get_parent(), position, "%d!" % roundi(rolled[0]), Combat.CRIT)
	else:
		Combat.popup(get_parent(), position, str(roundi(rolled[0])), Combat.ORANGE)

	if momentum:
		Combat.popup(get_parent(), position + Vector3.UP * 0.75, "Combo", Combat.COMBO)

	if _wobble:
		_wobble.kill()
	# Knocked away from whoever struck it.
	var away: Vector3 = global_basis.inverse() * (contact.away as Vector3)
	_visual.rotation = Vector3(away.z, 0.0, -away.x) * (0.55 if contact.heavy else 0.4)
	_wobble = create_tween()
	_wobble.tween_property(_visual, "rotation", Vector3.ZERO, 0.5) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	struck.emit(Combat.Result.HIT)
	return Combat.Result.HIT


func flash() -> void:
	Feedback.flash(self, _visual.find_children("*", "MeshInstance3D", true, false))


# Scarecrows cannot move, so these only show that the effect landed.
func slow(_duration: float) -> void:
	Combat.popup(get_parent(), position + Vector3.UP * 0.4, "Slowed", Combat.BLUE)


func stun(_duration: float) -> void:
	Combat.popup(get_parent(), position + Vector3.UP * 0.4, "Stunned", Combat.YELLOW)


func _box(size: Vector3, colour: Color, at: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	_visual.add_child(instance)
