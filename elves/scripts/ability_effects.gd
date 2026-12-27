extends RefCounted
## Short-lived shapes that show where an ability struck.

const Replicator := preload("res://scripts/net/replicator.gd")

const LIFETIME := 0.35


## A flat slice in front of the caster.
static func fan(caster: Node3D, reach: float, arc: float, colour: Color) -> void:
	show_fan(caster.get_parent(), caster.position, caster.facing_yaw, reach, arc, colour)
	Replicator.record(["fan", caster.position, caster.facing_yaw, reach, arc, colour])


## A ring that spreads out from the caster to the given radius.
static func ring(caster: Node3D, radius: float, colour: Color) -> void:
	show_ring(caster.get_parent(), caster.position, radius, colour)
	Replicator.record(["ring", caster.position, radius, colour])


## A ring at any spot on the ground, such as where arrows are about to land.
static func ring_at(context: Node3D, at: Vector3, radius: float, colour: Color) -> void:
	show_ring(context.get_parent(), at, radius, colour)
	Replicator.record(["ring", at, radius, colour])


## A volley of streaks falling inside a circle.
static func rain(context: Node3D, at: Vector3, radius: float, colour: Color) -> void:
	show_rain(context.get_parent(), at, radius, colour)
	Replicator.record(["rain", at, radius, colour])


## A jagged line of lightning between two points.
static func bolt(context: Node3D, from: Vector3, to: Vector3, colour: Color) -> void:
	show_bolt(context.get_parent(), from, to, colour)
	Replicator.record(["bolt", from, to, colour])


static func show_rain(parent: Node, at: Vector3, radius: float, colour: Color) -> void:
	for i in 18:
		var box := BoxMesh.new()
		box.size = Vector3(0.05, 1.0, 0.05)
		var spot := Vector2.from_angle(randf() * TAU) * radius * sqrt(randf())
		var arrow := _spawn(parent, at + Vector3(spot.x, randf_range(3.0, 6.0), spot.y), box, colour)
		arrow.create_tween().tween_property(arrow, "position:y", at.y + 0.5, LIFETIME * 0.7)


static func show_bolt(parent: Node, from: Vector3, to: Vector3, colour: Color) -> void:
	const PIECES := 6
	var last := from
	for i in PIECES:
		var next := from.lerp(to, float(i + 1) / PIECES)
		if i < PIECES - 1:
			next += Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
		var box := BoxMesh.new()
		box.size = Vector3(0.09, 0.09, maxf(last.distance_to(next), 0.01))
		var piece := _spawn(parent, (last + next) / 2.0, box, colour)
		if last.distance_to(next) > 0.01:
			var up := Vector3.RIGHT if absf(last.direction_to(next).y) > 0.99 else Vector3.UP
			piece.basis = Basis.looking_at(last.direction_to(next), up)
		last = next


static func show_fan(parent: Node, at: Vector3, yaw: float, reach: float, arc: float,
		colour: Color) -> void:
	const STEPS := 24
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS:
		var from := lerpf(-arc / 2.0, arc / 2.0, float(i) / STEPS)
		var to := lerpf(-arc / 2.0, arc / 2.0, float(i + 1) / STEPS)
		surface.add_vertex(Vector3.ZERO)
		surface.add_vertex(Vector3.FORWARD.rotated(Vector3.UP, from) * reach)
		surface.add_vertex(Vector3.FORWARD.rotated(Vector3.UP, to) * reach)
	var effect := _spawn(parent, at + Vector3.UP, surface.commit(), colour)
	effect.rotation.y = yaw


static func show_ring(parent: Node, at: Vector3, radius: float, colour: Color) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.3
	torus.outer_radius = radius
	var effect := _spawn(parent, at + Vector3.UP * 0.3, torus, colour)
	effect.scale = Vector3(0.1, 1.0, 0.1)
	effect.create_tween().tween_property(effect, "scale", Vector3.ONE, LIFETIME * 0.6)


static func _spawn(parent: Node, at: Vector3, mesh: Mesh, colour: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(colour, 0.6)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	instance.position = at
	parent.add_child(instance)

	var tween := instance.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, LIFETIME)
	tween.tween_callback(instance.queue_free)
	return instance
