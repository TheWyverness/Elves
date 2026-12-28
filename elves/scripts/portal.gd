extends Node3D
## The red portal of an exploration level: a turning ring with a tall beam, so
## that it can be found through the haze. Set next_level before adding it.

const RED := Color(1.0, 0.08, 0.05)

var next_level := 2

var _ring: MeshInstance3D


func _ready() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 1.15
	torus.outer_radius = 1.4
	_ring = _add(torus, 1.0, 1.55)
	_ring.rotation.x = PI / 2.0  # stood upright

	var pane := CylinderMesh.new()
	pane.top_radius = 1.15
	pane.bottom_radius = 1.15
	pane.height = 0.05
	_add(pane, 0.55, 1.55).rotation.x = PI / 2.0

	var beam := CylinderMesh.new()
	beam.top_radius = 0.18
	beam.bottom_radius = 0.18
	beam.height = 40.0
	_add(beam, 0.35, 23.0)

	var light := OmniLight3D.new()
	light.light_color = RED
	light.light_energy = 3.0
	light.omni_range = 11.0
	light.position.y = 2.0
	add_child(light)

	var label := Label3D.new()
	label.text = "Level %d" % next_level
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 64
	label.outline_size = 16
	label.pixel_size = 0.006
	label.modulate = Color(1.0, 0.5, 0.45)
	label.position.y = 3.4
	add_child(label)


func _process(delta: float) -> void:
	_ring.rotate_object_local(Vector3.UP, delta * 1.5)


func _add(mesh: Mesh, alpha: float, height: float) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(RED, alpha)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_fog = true
	if alpha < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position.y = height
	add_child(instance)
	return instance
