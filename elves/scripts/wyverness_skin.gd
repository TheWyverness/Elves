extends "res://scripts/character_skin.gd"
## The heroes' own bodies: Wyverness's, worn by her and by succubus minions, and
## Elsavier's (male), worn by him and by incubi. Each model brings its hair,
## horns, wings and clips. Walking, attacks and posing come from
## character_skin.gd; this adds the colours, the wing beats, the ducking flight
## pose and a limp body.

const MODEL := "res://assets/characters/wyverness.glb"
const MALE_MODEL := "res://assets/characters/incubus.glb"
## Red marks the paint that takes the tint: armour and wings. Skin, hair and
## horns are left out. Hers also holds, in green, a quarter of the brightening
## each part needs, as her armour is painted much darker than her wings.
const DYE := "res://assets/characters/wyverness_dye.png"
const MALE_DYE := "res://assets/characters/incubus_dye.png"
const MALE_GAIN := 1.25  # his reds are painted darker; this matches hers
const TINT := preload("res://scripts/wyverness_tint.gdshader")
const FLAP_SPEED := 16.0
const FLAP_ANGLE := 0.6
const FOLDED := 0.3  # how far the wings close on a fallen body
## The duck used in flight, as degrees each bone turns forward (or back, if
## negative) on top of a clip. Each turn carries on to the bones further along.
const DUCK := {
	"spine": 35.0,  # the hips, and with them the whole body, lean forward
	"spine.002": 15.0,  # the back curls
	"spine.004": -30.0,  # the head stays up to look ahead
	"thigh.L": -110.0, "thigh.R": -110.0,  # knees drawn up in front
	"shin.L": 115.0, "shin.R": 115.0,  # feet tucked underneath
	"foot.L": 10.0, "foot.R": 10.0,
}
const DUCK_DROP := 0.15  # how far the hips sink
## These stay ducked while a slash or flinch plays above them.
const DUCK_HELD := ["spine", "thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R"]

var _skeleton: Skeleton3D
var _wing_bones: Array[Dictionary] = []
var _flap_time := 0.0
var _limbs: Array[Dictionary] = []  # leg bones carried by the ragdoll


static func has_model(of_male := false) -> bool:
	if of_male:
		return ResourceLoader.exists(MALE_MODEL) and ResourceLoader.exists(MALE_DYE)
	return ResourceLoader.exists(MODEL) and ResourceLoader.exists(DYE)


func _ready() -> void:
	var body: Node3D = load(_model_path()).instantiate()
	body.rotation.y = PI  # glTF faces +Z, the game faces -Z
	add_child(body)
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		_colour(mesh)

	for side: String in ["L", "R"]:
		var bone := _skeleton.find_bone(_bone_name("shoulder.%s.001" % side))
		if bone < 0:  # a body without wings
			continue
		var parent := _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(bone))
		_wing_bones.append({
			"bone": bone,
			"parent": parent.basis.get_rotation_quaternion(),
			"rest": _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion(),
			"way": -1.0 if side == "L" else 1.0,
		})

	_player = body.find_children("*", "AnimationPlayer", true, false)[0]
	_add_duck_clips()
	_player.play("Idle")


## The models have no ducking clip, so copies of their standing, slashing and
## flinching clips are bent into one. The imported clips are shared by everyone
## wearing the model, so they are left alone.
func _add_duck_clips() -> void:
	var library := AnimationLibrary.new()
	var idle := _ducked(_player.get_animation("Idle"))
	library.add_animation("Idle", idle)
	_fly_clips["Idle"] = "duck/Idle"
	for clip_name: String in ["Sword_Attack", "Hit_Chest"]:
		var clip := _ducked(_player.get_animation(clip_name))
		_hold(clip, idle)
		library.add_animation(clip_name, clip)
		_fly_clips[clip_name] = "duck/" + clip_name
	_player.add_animation_library("duck", library)


func _ducked(source: Animation) -> Animation:
	var clip: Animation = source.duplicate(true)
	var root := _player.get_node(_player.root_node)
	var path := String(root.get_path_to(_skeleton))
	for blender_name: String in DUCK:
		var bone := _skeleton.find_bone(_bone_name(blender_name))
		var track_path := NodePath("%s:%s" % [path, _skeleton.get_bone_name(bone)])
		var track := clip.find_track(track_path, Animation.TYPE_ROTATION_3D)
		if track < 0:
			track = clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, track_path)
			clip.rotation_track_insert_key(track, 0.0,
					_skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
		# About the model's left-to-right axis, whichever way the bone itself lies.
		var turn := Quaternion(Vector3.RIGHT, deg_to_rad(DUCK[blender_name]))
		var above := _skeleton.get_bone_parent(bone)
		var parent := Quaternion.IDENTITY if above < 0 \
				else _skeleton.get_bone_global_rest(above).basis.get_rotation_quaternion()
		for key in clip.track_get_key_count(track):
			var posed_at: Quaternion = clip.track_get_key_value(track, key)
			clip.track_set_key_value(track, key, parent.inverse() * turn * parent * posed_at)

	var hips := _skeleton.find_bone(_bone_name("spine"))
	var lift := clip.find_track(NodePath("%s:%s" % [path, _skeleton.get_bone_name(hips)]),
			Animation.TYPE_POSITION_3D)
	if lift >= 0:
		for key in clip.track_get_key_count(lift):
			var at: Vector3 = clip.track_get_key_value(lift, key)
			clip.track_set_key_value(lift, key, at + Vector3.DOWN * DUCK_DROP)
	return clip


## Swaps the clip's hip and leg movement for the still pose at the start of from.
func _hold(clip: Animation, from: Animation) -> void:
	for blender_name: String in DUCK_HELD:
		var bone := ":" + _bone_name(blender_name)
		for track in clip.get_track_count():
			if not String(clip.track_get_path(track)).ends_with(bone):
				continue
			var type := clip.track_get_type(track)
			var held := from.find_track(clip.track_get_path(track), type)
			var value: Variant = from.track_get_key_value(held, 0)
			for key in clip.track_get_key_count(track):
				clip.track_set_key_value(track, key, value)


## Godot may replace the dots of Blender's bone names when importing.
func _bone_name(blender_name: String) -> String:
	if _skeleton.find_bone(blender_name) >= 0:
		return blender_name
	return blender_name.replace(".", "_")


func _model_path() -> String:
	return MALE_MODEL if male else MODEL


func _colour(mesh: MeshInstance3D) -> void:
	_tint(mesh, load(MALE_DYE if male else DYE), not male, MALE_GAIN if male else 1.0)


func _tint(mesh: MeshInstance3D, dye: Texture2D, gain_in_mask: bool, gain: float) -> void:
	for i in mesh.mesh.get_surface_count():
		var painted := mesh.mesh.surface_get_material(i) as BaseMaterial3D
		var material := ShaderMaterial.new()
		material.shader = TINT
		material.set_shader_parameter("albedo", painted.albedo_texture)
		material.set_shader_parameter("tint", tint)
		material.set_shader_parameter("solid", solid)
		material.set_shader_parameter("dye_mask", dye)
		material.set_shader_parameter("gain_in_mask", gain_in_mask)
		material.set_shader_parameter("gain", gain)
		mesh.set_surface_override_material(i, material)


func _process(delta: float) -> void:
	if not _limbs.is_empty():
		_follow_ragdoll()
		return
	super(delta)
	if delta <= 0.0 or posed:
		return
	_flap_time = _flap_time + delta if flying else 0.0
	_set_wings(sin(_flap_time * FLAP_SPEED) * FLAP_ANGLE)


## Turns both wings about her upright axis, mirrored.
func _set_wings(angle: float) -> void:
	for wing in _wing_bones:
		var turn := Quaternion(Vector3.UP, angle * wing.way)
		var parent: Quaternion = wing.parent
		_skeleton.set_bone_pose_rotation(wing.bone,
				parent.inverse() * turn * parent * wing.rest)


## Stops the clips and ties the legs to the ragdoll's pieces. hips and knees are
## the model's joint nodes, left then right in the game's view (-X first); they
## are moved to where her joints are now.
func go_limp(hips: Array[Node3D], knees: Array[Node3D]) -> void:
	freeze()
	_set_wings(FOLDED)
	# Turned half round, her own left leg is on the game's -X side.
	var sides := ["L", "R"]
	for i in 2:
		_limbs.append(_tie("thigh.%s" % sides[i], hips[i]))
	for i in 2:
		_limbs.append(_tie("shin.%s" % sides[i], knees[i]))


func _tie(blender_name: String, joint: Node3D) -> Dictionary:
	var bone := _skeleton.find_bone(_bone_name(blender_name))
	var at := _skeleton.global_transform * _skeleton.get_bone_global_pose(bone)
	joint.global_position = at.origin
	return {
		"bone": bone,
		"joint": joint,
		"from": joint.global_basis.orthonormalized(),
		"basis": at.basis.orthonormalized(),
	}


## Each leg bone turns as far as its ragdoll piece has turned since she fell.
## Thighs come first in the list, so that each shin builds on its thigh.
func _follow_ragdoll() -> void:
	var space := _skeleton.get_global_transform_interpolated().basis.orthonormalized()
	for limb in _limbs:
		var joint: Node3D = limb.joint
		if not is_instance_valid(joint):
			continue
		var now := joint.get_global_transform_interpolated().basis.orthonormalized()
		var turned: Basis = now * (limb.from as Basis).inverse() * (limb.basis as Basis)
		var parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(limb.bone))
		var local := parent.basis.orthonormalized().inverse() * space.inverse() * turned
		_skeleton.set_bone_pose_rotation(limb.bone,
				local.orthonormalized().get_rotation_quaternion())
