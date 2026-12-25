extends Node3D
## The path and reticle shown while a spell is held, before it is fired.

const Combat := preload("res://scripts/combat.gd")

var _path: MeshInstance3D
var _reticle: MeshInstance3D
var _material := StandardMaterial3D.new()


func _ready() -> void:
	top_level = true  # placed in world space, not relative to the player
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	_path = _add(tube)

	var torus := TorusMesh.new()
	torus.inner_radius = 0.8
	torus.outer_radius = 1.0
	_reticle = _add(torus)
	visible = false


## spell is a projectile ability.
func show_path(caster: Node3D, spell: Resource, aim_point: Vector3) -> void:
	var from := Combat.muzzle(caster)
	var direction := from.direction_to(aim_point)
	var to: Vector3 = from + direction * spell.max_range

	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var wall := caster.get_world_3d().direct_space_state.intersect_ray(query)
	if not wall.is_empty():
		to = wall.position
	var target := Combat.first_target(caster, from, to, spell.radius, caster)
	if target:
		to = from + direction * from.distance_to(target.global_position + Vector3.UP)

	# Brighter when the shot would land on someone.
	_material.albedo_color = Color(spell.colour, 0.65 if target else 0.3)

	# Cylinders and rings are built along Y, so turn Y to face down the path.
	var turn := Basis(Quaternion(Vector3.UP, direction))
	var width: float = spell.radius
	var length := maxf(from.distance_to(to), 0.01)
	_path.global_transform = Transform3D(
			turn * Basis.from_scale(Vector3(width, length, width)), from + direction * length / 2.0)
	_reticle.global_transform = Transform3D(
			turn * Basis.from_scale(Vector3.ONE * (width + 0.25)), to)
	visible = true


func _add(mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
