extends Node3D
## What is shown while an ability is held: a spell's path and reticle, or the
## area a melee attack covers.

const Combat := preload("res://scripts/combat.gd")

var _path: MeshInstance3D
var _reticle: MeshInstance3D
var _area: MeshInstance3D
var _area_shape := Vector2.ZERO  # reach and arc the area mesh was built for
var _area_material: StandardMaterial3D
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

	_area = _add(ArrayMesh.new())
	_area_material = _material.duplicate()
	_area_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_area_material.no_depth_test = true  # or the hills would hide part of it
	_area.material_override = _area_material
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
	_path.visible = true
	_reticle.visible = true
	_area.visible = false
	visible = true


## A flat slice around the caster's feet. An arc of TAU is a full circle.
func show_area(caster: Node3D, yaw: float, reach: float, arc: float, colour: Color,
		has_target: bool) -> void:
	if _area_shape != Vector2(reach, arc):
		_area_shape = Vector2(reach, arc)
		_area.mesh = _slice(reach, arc)
	# Brighter when the attack would land on someone.
	_area_material.albedo_color = Color(colour, 0.45 if has_target else 0.22)
	_area.global_transform = Transform3D(
			Basis(Vector3.UP, yaw), caster.global_position + Vector3.UP * 0.1)
	_path.visible = false
	_reticle.visible = false
	_area.visible = true
	visible = true


## A circle on the ground away from the caster.
func show_spot(at: Vector3, radius: float, colour: Color, has_target: bool) -> void:
	if _area_shape != Vector2(radius, TAU):
		_area_shape = Vector2(radius, TAU)
		_area.mesh = _slice(radius, TAU)
	_area_material.albedo_color = Color(colour, 0.45 if has_target else 0.22)
	_area.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.15)
	_path.visible = false
	_reticle.visible = false
	_area.visible = true
	visible = true


func _slice(reach: float, arc: float) -> ArrayMesh:
	const STEPS := 48
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS:
		var from := lerpf(-arc / 2.0, arc / 2.0, float(i) / STEPS)
		var to := lerpf(-arc / 2.0, arc / 2.0, float(i + 1) / STEPS)
		surface.add_vertex(Vector3.ZERO)
		surface.add_vertex(Vector3.FORWARD.rotated(Vector3.UP, from) * reach)
		surface.add_vertex(Vector3.FORWARD.rotated(Vector3.UP, to) * reach)
	return surface.commit()


func _add(mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
