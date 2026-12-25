extends RefCounted
## Short-lived shapes that show where an ability struck.

const LIFETIME := 0.35


## A flat slice in front of the caster.
static func fan(caster: Node3D, reach: float, arc: float, colour: Color) -> void:
	const STEPS := 24
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS:
		var from := lerpf(-arc / 2.0, arc / 2.0, float(i) / STEPS)
		var to := lerpf(-arc / 2.0, arc / 2.0, float(i + 1) / STEPS)
		surface.add_vertex(Vector3.ZERO)
		surface.add_vertex(Vector3.FORWARD.rotated(Vector3.UP, from) * reach)
		surface.add_vertex(Vector3.FORWARD.rotated(Vector3.UP, to) * reach)
	var effect := _spawn(caster, surface.commit(), colour, 1.0)
	effect.rotation.y = caster.facing_yaw


## A ring that spreads out from the caster to the given radius.
static func ring(caster: Node3D, radius: float, colour: Color) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.3
	torus.outer_radius = radius
	var effect := _spawn(caster, torus, colour, 0.3)
	effect.scale = Vector3(0.1, 1.0, 0.1)
	effect.create_tween().tween_property(effect, "scale", Vector3.ONE, LIFETIME * 0.6)


static func _spawn(caster: Node3D, mesh: Mesh, colour: Color, lift: float) -> MeshInstance3D:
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
	instance.position = caster.position + Vector3.UP * lift
	caster.get_parent().add_child(instance)

	var tween := instance.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, LIFETIME)
	tween.tween_callback(instance.queue_free)
	return instance
