extends "res://scripts/wyverness_skin.gd"
## The Elven Huntress of the Elven Isles: a hero, and the isles' bow minion. Her
## model shares Wyverness's bone names and clips but has no wings. It carries its
## own bow in her left hand, and shooting raises it over whatever else the body
## is doing, so she can loose on the run, in the air or mid-flinch.

const HUNTRESS := "res://assets/characters/huntress.glb"
const HUNTRESS_DYE := "res://assets/characters/huntress_dye.png"
const CLOTH_GAIN := 1.3  # her cloth is painted a dark olive

var _bow: MeshInstance3D
var _draw: BowDraw


static func available() -> bool:
	return ResourceLoader.exists(HUNTRESS) and ResourceLoader.exists(HUNTRESS_DYE)


func _ready() -> void:
	super()
	_draw = BowDraw.new()
	_draw.clip = _player.get_animation("Bow_Draw")
	_skeleton.add_child(_draw)


func show_bow(shown: bool) -> void:
	_bow.visible = shown
	if not shown:
		_draw.stop()


func shoot() -> void:
	if not posed and _bow.visible:
		_draw.start()


func freeze() -> void:
	super()
	_draw.stop()


func kneel() -> void:
	_draw.stop()
	super()


func bow() -> void:
	_draw.stop()
	super()


func _model_path() -> String:
	return HUNTRESS


func _colour(mesh: MeshInstance3D) -> void:
	if mesh.name == "Bow":  # wood and string keep their own colours
		_bow = mesh
		return
	_tint(mesh, load(HUNTRESS_DYE), false, CLOTH_GAIN)


## Blends the arms into the shooting stance and out again, after the clips have
## posed the body. The string follows the drawing hand until it is let go.
class BowDraw extends SkeletonModifier3D:
	const RAISE := 0.05    # seconds to bring the bow up
	const RELEASE := 0.1   # the string leaves her fingers
	const LOWER := 0.45    # she starts to lower it
	const DONE := 0.65
	## Shoulders first, then down each arm.
	const ARMS := ["shoulder.L", "upper_arm.L", "forearm.L", "hand.L",
			"shoulder.R", "upper_arm.R", "forearm.R", "hand.R"]

	var clip: Animation  # one pose: the arms at full draw
	var _time := DONE

	func start() -> void:
		# A shot while the bow is still up does not drop it first.
		_time = minf(_time, RAISE * _weight())

	func stop() -> void:
		_time = DONE

	func _weight() -> float:
		if _time >= DONE:
			return 0.0
		return minf(_time / RAISE, 1.0) if _time < LOWER else (DONE - _time) / (DONE - LOWER)

	func _process_modification_with_delta(delta: float) -> void:
		var skeleton := get_skeleton()
		var string_bone := skeleton.find_bone("bowstring")
		skeleton.set_bone_pose_position(string_bone, skeleton.get_bone_rest(string_bone).origin)
		if _time >= DONE:
			return
		_time += delta
		var weight := clampf(_weight(), 0.0, 1.0)
		for bone_name: String in ARMS:
			var bone := skeleton.find_bone(bone_name)
			var wanted := _pose(bone_name)
			# The stance aims ahead however far the chest leans or turns.
			if bone_name.begins_with("shoulder"):
				var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone))
				wanted = above.basis.get_rotation_quaternion().inverse() * wanted
			skeleton.set_bone_pose_rotation(bone,
					skeleton.get_bone_pose_rotation(bone).slerp(wanted, weight))
		if _time < RELEASE:
			var hand := skeleton.get_bone_global_pose(skeleton.find_bone("hand.L"))
			var drawing := skeleton.get_bone_global_pose(skeleton.find_bone("hand.R"))
			skeleton.set_bone_pose_position(string_bone, hand.affine_inverse() * drawing.origin)

	## The import drops tracks that stay at rest, which here is no turn at all.
	func _pose(bone_name: String) -> Quaternion:
		for track in clip.get_track_count():
			if String(clip.track_get_path(track)).ends_with(":" + bone_name) \
					and clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				return clip.track_get_key_value(track, 0)
		return Quaternion.IDENTITY
