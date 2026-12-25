extends RefCounted
## Sparks thrown off by a hit.

const LIFETIME := 0.3


static func sparks(parent: Node, at: Vector3, colour: Color) -> void:
	var holder := Node3D.new()
	holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	holder.position = at
	parent.add_child(holder)

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.07, 0.07, 0.07)
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var tween := holder.create_tween().set_parallel()
	for i in 14:
		var spark := MeshInstance3D.new()
		spark.mesh = mesh
		spark.material_override = material
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(spark)
		var way := Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1))
		tween.tween_property(spark, "position", way.normalized() * randf_range(0.5, 1.3), LIFETIME) \
				.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(spark, "scale", Vector3.ZERO, LIFETIME).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(holder.queue_free)
