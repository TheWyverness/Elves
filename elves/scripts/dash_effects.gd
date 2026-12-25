extends Node3D
## Wind streaks and dust left behind by a dash. Removes itself when done.

const LIFETIME := 0.35

var direction := Vector3.FORWARD
var on_ground := true


func _ready() -> void:
	# These are animated every frame, so physics smoothing would fight them.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var side := direction.cross(Vector3.UP)

	for i in 7:
		var box := BoxMesh.new()
		box.size = Vector3(0.035, 0.035, randf_range(1.0, 2.2))
		var at := side * randf_range(-0.7, 0.7) \
				+ Vector3.UP * randf_range(0.3, 1.8) \
				+ direction * randf_range(0.0, 2.5)
		var streak := _puff(box, Color(0.9, 0.95, 1.0, 0.7), at)
		streak.basis = Basis.looking_at(direction)

	if on_ground:
		for i in 10:
			var ball := SphereMesh.new()
			ball.radius = 0.14
			ball.height = 0.28
			var at := side * randf_range(-0.4, 0.4) + Vector3.UP * 0.1 \
					+ direction * randf_range(-0.3, 1.0)
			var dust := _puff(ball, Color(0.65, 0.55, 0.4, 0.6), at)
			var drift := at - direction * 0.8 + Vector3.UP * randf_range(0.2, 0.7)
			var tween := create_tween().set_parallel()
			tween.tween_property(dust, "position", drift, LIFETIME)
			tween.tween_property(dust, "scale", Vector3.ONE * 2.0, LIFETIME)

	get_tree().create_timer(LIFETIME).timeout.connect(queue_free)


func _puff(mesh: Mesh, colour: Color, at: Vector3) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = at
	add_child(instance)
	create_tween().tween_property(material, "albedo_color:a", 0.0, LIFETIME)
	return instance
