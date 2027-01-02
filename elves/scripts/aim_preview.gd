extends Node3D
## What is shown while an ability is held: a spell's path and reticle, or the
## area a melee attack covers. The looks are in the aim_*.gdshader files.
## Textures: game-icons.net (CC BY 3.0), Kenney (CC0). See assets/vfx/CREDITS.txt.

const Combat := preload("res://scripts/combat.gd")

const AREA := preload("res://scripts/aim_area.gdshader")
const PATH := preload("res://scripts/aim_path.gdshader")
const SIGIL := preload("res://scripts/aim_sigil.gdshader")
const SEAL := preload("res://assets/vfx/aim/sigil.png")
const RUNES := preload("res://assets/vfx/aim/rune_band.png")
const HALO := preload("res://assets/vfx/aim/ring_streaks.png")
## By ability name. One without its own emblem gets the knot.
const EMBLEMS := {
	"firebolt": preload("res://assets/vfx/aim/emblem_firebolt.png"),
	"frost_lance": preload("res://assets/vfx/aim/emblem_frost_lance.png"),
	"cleave": preload("res://assets/vfx/aim/emblem_cleave.png"),
	"ground_slam": preload("res://assets/vfx/aim/emblem_ground_slam.png"),
	"arrow_rain": preload("res://assets/vfx/aim/emblem_arrow_rain.png"),
	"inferno": preload("res://assets/vfx/aim/emblem_inferno.png"),
	"shield_bash": preload("res://assets/vfx/aim/emblem_shield_bash.png"),
	"chain_lightning": preload("res://assets/vfx/aim/emblem_chain_lightning.png"),
	"resurrection": preload("res://assets/vfx/aim/emblem_resurrection.png"),
	"multi_shot": preload("res://assets/vfx/aim/emblem_multi_shot.png"),
	"fireball": preload("res://assets/vfx/aim/emblem_fireball.png"),
	"blizzard": preload("res://assets/vfx/aim/emblem_blizzard.png"),
	"magic_missile": preload("res://assets/vfx/aim/emblem_magic_missile.png"),
	"lightning": preload("res://assets/vfx/aim/emblem_lightning.png"),
	"war_cry": preload("res://assets/vfx/aim/emblem_war_cry.png"),
	"ember_aura": preload("res://assets/vfx/aim/emblem_ember_aura.png"),
}
const PLAIN_EMBLEM := preload("res://assets/vfx/aim/emblem_ward.png")

var _path: MeshInstance3D
var _reticle: MeshInstance3D
var _area: MeshInstance3D
var _path_material := _material(PATH)
var _reticle_material := _material(SIGIL)
var _area_material := _material(AREA)


func _ready() -> void:
	top_level = true  # placed in world space, not relative to the player
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 32
	tube.cap_top = false
	tube.cap_bottom = false
	_path = _add(tube, _path_material)

	_reticle_material.set_shader_parameter("sigil", SEAL)
	_reticle_material.set_shader_parameter("halo", HALO)
	_reticle = _add(QuadMesh.new(), _reticle_material)

	_area_material.set_shader_parameter("sigil", SEAL)
	_area_material.set_shader_parameter("runes", RUNES)
	_area = _add(PlaneMesh.new(), _area_material)
	set_ability("")
	visible = false


## Picks the emblem for the ability about to be shown.
func set_ability(display_name: String) -> void:
	var emblem: Texture2D = EMBLEMS.get(display_name.to_snake_case(), PLAIN_EMBLEM)
	_reticle_material.set_shader_parameter("emblem", emblem)
	_area_material.set_shader_parameter("emblem", emblem)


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
	if target and Combat.hidden(target, caster.team):
		target = null
	if target and not spell.get("pierces"):
		to = from + direction * from.distance_to(target.global_position + Vector3.UP)

	# Brighter when the shot would land on someone.
	var strength := 1.0 if target else 0.82
	for material: ShaderMaterial in [_path_material, _reticle_material]:
		material.set_shader_parameter("tint", spell.colour)
		material.set_shader_parameter("strength", strength)

	# Cylinders are built along Y, so turn Y to face down the path.
	var turn := Basis(Quaternion(Vector3.UP, direction))
	var width: float = spell.radius
	var length := maxf(from.distance_to(to), 0.01)
	_path_material.set_shader_parameter("path_length", length)
	_path.global_transform = Transform3D(
			turn * Basis.from_scale(Vector3(width, length, width)), from + direction * length / 2.0)
	(_reticle.mesh as QuadMesh).size = Vector2.ONE * (width + 0.3) * 2.8
	_reticle.global_position = to
	_path.visible = true
	_reticle.visible = true
	_area.visible = false
	visible = true


## A fan around the caster's feet. An arc of TAU is a full circle.
func show_area(caster: Node3D, yaw: float, reach: float, arc: float, colour: Color,
		has_target: bool) -> void:
	# The emblem sits out in front, clear of the caster's body.
	_show_ground(Transform3D(Basis(Vector3.UP, yaw), caster.global_position + Vector3.UP * 0.1),
			reach, arc, reach * 0.56, colour, has_target)


## A circle on the ground away from the caster.
func show_spot(at: Vector3, radius: float, colour: Color, has_target: bool) -> void:
	_show_ground(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.15),
			radius, TAU, 0.0, colour, has_target)


func _show_ground(where: Transform3D, reach: float, arc: float, ahead: float, colour: Color,
		has_target: bool) -> void:
	var size := clampf(reach * 0.45, 0.9, 2.2)
	if arc < PI:  # keep it within a narrow fan
		size = minf(size, ahead * sin(arc / 2.0) * 1.5)
	(_area.mesh as PlaneMesh).size = Vector2.ONE * (reach * 2.0 + 0.2)
	var values := {"tint": colour, "strength": 1.0 if has_target else 0.82, "reach": reach,
			"arc": arc, "emblem_ahead": ahead, "emblem_size": size}
	for key: String in values:
		_area_material.set_shader_parameter(key, values[key])
	_area.global_transform = where
	_path.visible = false
	_reticle.visible = false
	_area.visible = true
	visible = true


static func _material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _add(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
