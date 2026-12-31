extends Node3D
## Placeholder animated body (CC0, see assets/placeholder/CREDITS.txt) that
## stands in for every character. Delete that folder to get the shapes back.

const BODY := "res://assets/placeholder/Superhero_Female_FullBody.gltf"
const MALE_BODY := "res://assets/placeholder/Superhero_Male_FullBody.gltf"
const CLIPS := "res://assets/placeholder/anims.glb"
const HAIR := Color(0.12, 0.07, 0.12)
const HORN := Color(0.85, 0.8, 0.68)
const INCUBUS_HAIR := Color(0.06, 0.05, 0.07)

var male := false        # incubus body; set before adding to the scene

var tint := Color.WHITE  # team colour, or a minion's tier colour
var solid := false       # paint the armour flat instead of tinting the skin
var posed := false       # kneeling, bowing or limp: no more walking
var flying := false      # set by the model; she ducks while in flight
var dashing := false     # set by the model; a dash uses the jump animation
var airborne := false    # set by the model; off the ground, however it got there
var velocity := Vector3.ZERO  # set by the model; how the body is really moving

var _player: AnimationPlayer
var _busy := 0.0  # seconds left of an attack or flinch
var _fly_clips := {}  # clip name -> the ducking one that replaces it in flight


static func available() -> bool:
	return ResourceLoader.exists(BODY) and ResourceLoader.exists(MALE_BODY) \
			and ResourceLoader.exists(CLIPS)


func _ready() -> void:
	var body: Node3D = load(MALE_BODY if male else BODY).instantiate()
	body.rotation.y = PI  # glTF faces +Z, the game faces -Z
	add_child(body)
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]

	for mesh: MeshInstance3D in body.find_children("Super?ero_*", "MeshInstance3D", true, false):
		_dress(mesh)

	var head := BoneAttachment3D.new()
	head.bone_name = "Head"
	skeleton.add_child(head)
	var bone := skeleton.get_bone_global_rest(skeleton.find_bone("Head"))
	if male:
		_add_male_head(head, bone)
	else:
		_add_female_head(head, bone)

	# The clips share the body's skeleton, so their library plays on it as is.
	var source: Node = load(CLIPS).instantiate()
	var from: AnimationPlayer = source.find_children("*", "AnimationPlayer", true, false)[0]
	_player = AnimationPlayer.new()
	body.add_child(_player)
	var library: AnimationLibrary = from.get_animation_library("").duplicate(true)
	for clip_name in library.get_animation_list():
		var clip := library.get_animation(clip_name)
		# The clips' file has no mesh, so its bones import as plain nodes. Point
		# each track at the body's bone of the same name. Root motion is left out:
		# the game does the moving.
		for i in range(clip.get_track_count() - 1, -1, -1):
			var path := clip.track_get_path(i)
			var joint := String(path.get_name(path.get_name_count() - 1))
			if joint == "root" or skeleton.find_bone(joint) < 0:
				clip.remove_track(i)
			else:
				clip.track_set_path(i, "%s:%s" % [body.get_path_to(skeleton), joint])
	_player.add_animation_library("", library)
	source.free()
	_fly_clips["Idle"] = "Crouch_Idle"
	_player.play("Idle")


func _add_female_head(head: Node3D, bone: Transform3D) -> void:
	var cap := SphereMesh.new()
	cap.radius = 0.12
	cap.height = 0.24
	_add(head, bone, cap, HAIR, Vector3(0, 0.13, -0.035))
	var fall := CapsuleMesh.new()
	fall.radius = 0.09
	fall.height = 0.45
	_add(head, bone, fall, HAIR, Vector3(0, -0.02, -0.11))
	for side: float in [-1.0, 1.0]:
		var horn := CylinderMesh.new()
		horn.top_radius = 0.0
		horn.bottom_radius = 0.035
		horn.height = 0.2
		_add(head, bone, horn, HORN, Vector3(0.08 * side, 0.27, 0), Vector3(0, 0, -28 * side))


## Short hair and long horns swept back.
func _add_male_head(head: Node3D, bone: Transform3D) -> void:
	var cap := SphereMesh.new()
	cap.radius = 0.108
	cap.height = 0.17
	_add(head, bone, cap, INCUBUS_HAIR, Vector3(0, 0.165, -0.025))
	for side: float in [-1.0, 1.0]:
		var horn := CylinderMesh.new()
		horn.top_radius = 0.0
		horn.bottom_radius = 0.035
		horn.height = 0.3
		_add(head, bone, horn, HORN, Vector3(0.075 * side, 0.255, -0.06), Vector3(-55, 0, -22 * side))


## Paints an outfit onto the bare body: colours picked by where each point is in
## the rest pose, multiplied over the skin texture.
func _dress(mesh: MeshInstance3D) -> void:
	# He is taller and broader, so his outfit's edges sit higher and further out.
	var boots := 0.57 if male else 0.55
	var neckline := 1.51 if male else 1.42
	var sides := 0.25 if male else 0.2
	var bracer := 0.52 if male else 0.45
	var dressed := ArrayMesh.new()
	var old: ArrayMesh = mesh.mesh
	for i in old.get_surface_count():
		var arrays := old.surface_get_arrays(i)
		var colours := PackedColorArray()
		for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			var out := absf(point.x)
			var colour := Color.WHITE  # bare skin
			if point.y < boots or (out > bracer and out < bracer + 0.2):
				colour = Color(0.3, 0.26, 0.3)  # leather boots and bracers
			elif point.y < neckline and out < sides:
				colour = tint  # armour in the team colour
			colours.append(colour)
		arrays[Mesh.ARRAY_COLOR] = colours
		for extra in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arrays[extra] = null
		var flags := old.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		dressed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		var material: StandardMaterial3D = old.surface_get_material(i).duplicate()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		dressed.surface_set_material(i, material)
		if solid:
			_plate(dressed, arrays, flags)
	mesh.mesh = dressed


## Adds the armoured triangles again as a flat shell just above the skin.
func _plate(mesh: ArrayMesh, arrays: Array, flags: int) -> void:
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var covered := PackedInt32Array()
	for start in range(0, indices.size(), 3):
		var corners := indices.slice(start, start + 3)
		if Array(corners).all(func(at: int) -> bool: return colours[at] == tint):
			covered.append_array(corners)
	if covered.is_empty():
		return
	var shell := arrays.duplicate()
	shell[Mesh.ARRAY_INDEX] = covered
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shell, [], {}, flags)
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.6
	material.grow = true
	material.grow_amount = 0.006
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


## at is measured from the feet, with +Z the way the body's mesh faces.
func _add(parent: Node3D, bone: Transform3D, mesh: Mesh, colour: Color, at: Vector3,
		degrees := Vector3.ZERO) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	var turn := Basis.from_euler(degrees * PI / 180.0)
	var origin := Vector3(at.x, bone.origin.y + at.y - 0.02, bone.origin.z + at.z)
	part.transform = bone.affine_inverse() * Transform3D(turn, origin)
	parent.add_child(part)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_busy -= delta
	if posed or _busy > 0.0:
		return
	var flat := Vector3(velocity.x, 0, velocity.z)
	if dashing or (not flying and airborne):  # dashing, jumping or falling
		_player.play("Jog_Fwd", 0.15, 0.15)  # legs nearly still in the air
	elif flying:  # hovering or crossing the ground, ducked and with no steps
		_player.play(_fly_clips.get("Idle", "Idle"), 0.2)
	elif flat.length() > 0.5 and flat.length() < 40.0:
		var ahead := flat.dot(-global_basis.z.normalized()) > -0.5
		_player.play("Jog_Fwd", 0.15, flat.length() / 5.0 * (1.0 if ahead else -1.0))
	else:
		_player.play("Idle", 0.2)


## Plays a clip once, fitted into this many seconds.
func once(clip: String, seconds: float) -> void:
	if posed:
		return
	_busy = seconds
	if flying:  # attacks and flinches in the air stay ducked
		clip = _fly_clips.get(clip, clip)
	_player.stop()
	_player.play(clip, 0.05, _player.get_animation(clip).length / seconds)


func kneel() -> void:
	posed = true
	_player.play("Fixing_Kneeling", 0.4)


func bow() -> void:
	posed = true
	_player.play("Idle", 0.3)
	create_tween().tween_property(self, "rotation:x", -0.5, 0.8)


func freeze() -> void:
	posed = true
	_player.pause()
