extends Node3D
## Succubus (Wyverness) or incubus (Elsavier) with weapons and effects. Each has
## their own model. Without the art both are built from simple shapes. Models
## face -Z (Godot's forward).

const WARD := preload("res://scripts/ward.gdshader")
const WARD_RUNES := preload("res://assets/vfx/aim/rune_band.png")
const WARD_SIGIL := preload("res://assets/vfx/aim/sigil.png")
const Vfx := preload("res://scripts/vfx.gd")
const PrismOrb := preload("res://scripts/prism_orb.gd")
const CharacterSkin := preload("res://scripts/character_skin.gd")
const WyvernessSkin := preload("res://scripts/wyverness_skin.gd")
const HuntressSkin := preload("res://scripts/huntress_skin.gd")
const Feedback := preload("res://scripts/feedback.gd")

const SHADE := Color(0.01, 0.02, 0.07, 0.72)  # over an ally in stealth
const SHADE_FADE := 0.35                      # and how see-through she is

var armour_colour := Color(0.15, 0.35, 0.85)
var solid_armour := false  # a flat colour, so that pale ones do not look bare
var hero := "wyverness"  # or "elsavier" or "huntress"; set before adding to the scene
var ranged := "bow"  # or "prism"; set before adding to the scene
var flying := false  # set by the player; makes the wings beat
var dashing := false  # set by the fighter; a dash looks like a jump

var _skin: CharacterSkin  # null without the art
var _wings: Array[Node3D] = []
var _flap_time := 0.0
var _sword_pivot: Node3D
var _ranged_weapon: Node3D
var _trail: MeshInstance3D
var _shield: MeshInstance3D
var _shield_material: ShaderMaterial
var _stun_ring: MeshInstance3D
var _orb: MeshInstance3D
var _upper: Node3D  # everything above the hips
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _jolt: Tween
var _recoil: Tween
var _slash: MeshInstance3D  # the bright edge that sweeps with a swing
var _posed := false      # kneeling, bowing or limp: the legs stop walking
var _step_phase := 0.0
var _stride := 0.0       # 0 standing still, 1 in full stride
var _air := 0.0          # 0 on the ground, 1 off it
var _last_at := Vector3.ZERO
var _tracking := false
var _shaded := false
var _shade: StandardMaterial3D

const SKIN := Color(0.86, 0.64, 0.55)
const HAIR := Color(0.12, 0.07, 0.12)
const HORN := Color(0.85, 0.8, 0.68)
const LEATHER := Color(0.16, 0.13, 0.15)
const INCUBUS_SKIN := Color(0.66, 0.43, 0.36)
const INCUBUS_HAIR := Color(0.06, 0.05, 0.07)


func _ready() -> void:
	var male := hero == "elsavier"
	var armour := _material(armour_colour, 0.5)
	var skin := _material(INCUBUS_SKIN if male else SKIN)
	var hair := _material(INCUBUS_HAIR if male else HAIR)
	var horn := _material(HORN)
	var leather := _material(LEATHER)
	var bulk := 1.3 if male else 1.0  # thicker limbs

	# The upper body turns about the hips.
	_upper = Node3D.new()
	_upper.position.y = 0.9
	add_child(_upper)
	var body := Node3D.new()
	body.position.y = -0.9  # so parts below can be placed from the ground
	_upper.add_child(body)

	# Legs and boots, arms and shoulder plates, horns
	for side: float in [-1.0, 1.0]:
		var hip := _joint(self, Vector3((0.17 if male else 0.14) * side, 0.9, 0))
		var knee := _joint(hip, Vector3(0, -0.45, 0))
		_hips.append(hip)
		_knees.append(knee)
		_part(_capsule(0.12 * bulk, 0.52), leather, Vector3(0, -0.22, 0), Vector3.ZERO, hip)
		_part(_capsule(0.11 * bulk, 0.5), leather, Vector3(0, -0.22, 0), Vector3.ZERO, knee)
		_part(_box(Vector3(0.22 * bulk, 0.3, 0.3)), armour, Vector3(0, -0.3, -0.03), Vector3.ZERO, knee)
		var shoulder := 0.47 if male else 0.37
		_part(_capsule(0.085 * bulk, 0.7), leather, Vector3(shoulder * side, 1.08, 0), Vector3(0, 0, 8 * side), body)
		_part(_sphere(0.2 if male else 0.14), armour, Vector3((shoulder - 0.05) * side, 1.41, 0), Vector3.ZERO, body)
		if male:  # long horns swept back
			_part(_cone(0.08, 0.45), horn, Vector3(0.14 * side, 1.88, 0.06), Vector3(55, 0, -22 * side), body)
		else:
			_part(_cone(0.06, 0.3), horn, Vector3(0.13 * side, 1.88, 0), Vector3(20, 0, -28 * side), body)

	if male:
		# Narrow hips, a broad breastplate and short hair
		_part(_box(Vector3(0.5, 0.2, 0.34)), leather, Vector3(0, 0.9, 0), Vector3.ZERO, body)
		_part(_capsule(0.24, 0.6), armour, Vector3(0, 1.12, 0), Vector3.ZERO, body)
		_part(_box(Vector3(0.68, 0.36, 0.38)), armour, Vector3(0, 1.3, 0), Vector3.ZERO, body)
		_part(_sphere(0.18), skin, Vector3(0, 1.68, 0), Vector3.ZERO, body)
		_part(_sphere(0.19), hair, Vector3(0, 1.73, 0.04), Vector3.ZERO, body)
		_part(_box(Vector3(0.2, 0.1, 0.12)), hair, Vector3(0, 1.57, -0.11), Vector3.ZERO, body)  # beard
	else:
		_part(_box(Vector3(0.46, 0.2, 0.3)), armour, Vector3(0, 0.9, 0), Vector3.ZERO, body)
		_part(_capsule(0.23, 0.62), armour, Vector3(0, 1.2, 0), Vector3.ZERO, body)
		_part(_sphere(0.18), skin, Vector3(0, 1.66, 0), Vector3.ZERO, body)
		# Hair: a cap and a long fall down the back
		_part(_sphere(0.2), hair, Vector3(0, 1.71, 0.05), Vector3.ZERO, body)
		_part(_capsule(0.14, 0.7), hair, Vector3(0, 1.42, 0.2), Vector3(-12, 0, 0), body)

	var huntress := hero == "huntress" and HuntressSkin.available()
	var own_model := huntress or WyvernessSkin.has_model(male)
	if own_model or CharacterSkin.available():
		_wear_skin(male, own_model)

	if not own_model:  # theirs have wings already
		_add_wing(-1.0)
		_add_wing(1.0)
	_add_swing_pivot()
	if ranged == "prism":
		_add_prism()
	else:
		_add_bow()
	_add_trail()
	_add_shield()
	_add_stun_ring()
	var glow := _material(Color.WHITE)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_part(_sphere(0.22), glow, Vector3(0, 2.4, 0))
	_orb = get_child(get_child_count() - 1)
	_orb.visible = false
	show_weapon(true)


## Hides the shapes built so far (the wings and weapons come after) and puts the
## animated body in their place.
func _wear_skin(male: bool, own_model: bool) -> void:
	for shape: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		shape.visible = false
	if hero == "huntress" and HuntressSkin.available():
		_skin = HuntressSkin.new()
	else:
		_skin = WyvernessSkin.new() if own_model else CharacterSkin.new()
	_skin.tint = armour_colour
	_skin.solid = solid_armour
	_skin.male = male
	if male:  # both of his meshes are broader; this makes him 1.05 of her height
		_skin.scale = Vector3.ONE * (0.99 if own_model else 1.025)
	add_child(_skin)


func show_weapon(blade: bool) -> void:
	_sword_pivot.visible = blade
	_ranged_weapon.visible = not blade
	if _skin is HuntressSkin:
		(_skin as HuntressSkin).show_bow(not blade and ranged == "bow")
	set_swing(0.0, false)


## A basic shot has just left. Only a body with a bow of its own shows it.
func shoot() -> void:
	if _skin is HuntressSkin:
		(_skin as HuntressSkin).shoot()


## angle turns the slash around the body: negative is to her right.
func set_swing(angle: float, show_trail: bool) -> void:
	if _skin and angle != 0.0 and is_zero_approx(_sword_pivot.rotation.y):
		_skin.once("Sword_Attack", 0.55)
	_sword_pivot.rotation.y = angle
	_trail.visible = show_trail
	_slash.visible = show_trail
	_slash.rotation.y = angle


func swing_angle() -> float:
	return _sword_pivot.rotation.y


func trail_shown() -> bool:
	return _trail.visible


## The ward looks the same throughout; the parry window is not shown on it.
func set_guard(raised: bool, _parrying: bool) -> void:
	if raised and not _shield.visible:
		_shield_material.set_shader_parameter("reveal", 0.2)
		_shield.scale = Vector3.ONE * 0.8
		var tween := create_tween().set_parallel()
		tween.tween_property(_shield_material, "shader_parameter/reveal", 1.0, 0.14)
		tween.tween_property(_shield, "scale", Vector3.ONE, 0.18) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shield.visible = raised


func set_stunned(stunned: bool) -> void:
	_stun_ring.visible = stunned


## A coloured orb overhead warns of a wind-up. Transparent hides it.
func set_casting(colour: Color) -> void:
	_orb.visible = colour.a > 0.0
	_orb.material_override.albedo_color = Vfx.vivid(colour)


## A sharp recoil away from the blow. away is in world space.
func jolt(away := Vector3.ZERO, strength := 1.0) -> void:
	if _skin:
		_skin.once("Hit_Chest", 0.3)
		# Snaps back at once, then settles.
		var local := Vector3.BACK if away.is_zero_approx() \
				else global_basis.orthonormalized().inverse() * away
		_stop_recoil()
		_skin.rotation = Vector3(local.z, 0.0, -local.x) * 0.3 * strength
		_skin.position = Vector3(local.x, 0.0, local.z) * 0.18 * strength
		_recoil = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_recoil.tween_property(_skin, "rotation", Vector3.ZERO, 0.28)
		_recoil.tween_property(_skin, "position", Vector3.ZERO, 0.28)
	if _jolt:
		_jolt.kill()
	_upper.rotation.x = 0.3
	_jolt = create_tween()
	_jolt.tween_property(_upper, "rotation:x", 0.0, 0.25)


## The body lights up for an instant.
func flash() -> void:
	Feedback.flash(self, _body_meshes())


## unseen is for enemies, who see nothing at all: no body, shield or wind-up orb.
## Otherwise stealth shades her.
func set_stealth(on: bool, unseen: bool) -> void:
	visible = not unseen
	_shaded = on and not unseen
	if _shaded and _shade == null:
		_shade = StandardMaterial3D.new()
		_shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shade.albedo_color = SHADE
	for mesh: MeshInstance3D in _body_meshes():
		mesh.transparency = SHADE_FADE if _shaded else 0.0
		mesh.material_overlay = _shade if _shaded else null
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## A hit's white flash takes the shade's place; this puts it back once faded.
func _keep_shade() -> void:
	for mesh: MeshInstance3D in _body_meshes():
		var coat := mesh.material_overlay as StandardMaterial3D
		if coat == null or coat.albedo_color.a <= 0.01:
			mesh.material_overlay = _shade


func _body_meshes() -> Array[Node]:
	var meshes: Array[Node] = []
	if _skin:
		meshes = _skin.find_children("*", "MeshInstance3D", true, false)
	else:  # the plain shapes, without the shield, orb and other effects
		for part: Node3D in [_upper] + _hips:
			meshes.append_array(part.find_children("*", "MeshInstance3D", true, false))
	return meshes


func _stop_recoil() -> void:
	if _recoil:
		_recoil.kill()
	if _skin and _skin.get_parent() == self:
		_skin.rotation = Vector3.ZERO
		_skin.position = Vector3.ZERO


func bow() -> void:
	_put_away()
	if _skin:
		_skin.bow()
	_jolt = create_tween()
	_jolt.tween_property(_upper, "rotation:x", -0.8, 0.8).set_trans(Tween.TRANS_SINE)


## Down on one knee, head lowered.
func kneel() -> void:
	_put_away()
	if _skin:
		_skin.kneel()
	_jolt = create_tween().set_parallel()
	_jolt.tween_property(_upper, "position:y", 0.45, 0.6)
	_jolt.tween_property(_upper, "rotation:x", -0.45, 0.6)
	for i in 2:
		_jolt.tween_property(_hips[i], "position:y", 0.45, 0.6)
	_jolt.tween_property(_hips[1], "rotation:x", PI / 2.0, 0.6)
	_jolt.tween_property(_knees[1], "rotation:x", -PI / 2.0, 0.6)
	_jolt.tween_property(_knees[0], "rotation:x", -PI / 2.0, 0.6)


## Stops all posing so that a ragdoll can carry the body off. Returns the
## pieces it may move, each as [node, centre of its shape, radius, height],
## in the node's own space: the upper body, both thighs, then both shins.
func go_limp() -> Array:
	_put_away()
	_upper.rotation = Vector3.ZERO
	if _skin is WyvernessSkin:  # the legs bend with the ragdoll's
		(_skin as WyvernessSkin).go_limp(_hips, _knees)
		_skin.reparent(_upper)
	elif _skin:  # falls stiffly with the upper body, for now
		_skin.freeze()
		_skin.reparent(_upper)
	for extra: Node3D in [_trail, _shield, _stun_ring, _orb]:
		extra.visible = false
	set_process(false)
	for i in _wings.size():  # folded, so they lie flatter
		_wings[i].rotation.y = -0.3 if i == 0 else 0.3
	var pieces := [[_upper, Vector3(0, 0.45, 0), 0.23, 1.1]]
	for leg: Node3D in _hips + _knees:
		pieces.append([leg, Vector3(0, -0.22, 0), 0.12, 0.46])
	return pieces


func _put_away() -> void:
	if _jolt:
		_jolt.kill()
	_stop_recoil()
	_slash.visible = false
	_posed = true
	for joint: Node3D in _hips + _knees:
		joint.rotation = Vector3.ZERO
	_sword_pivot.visible = false
	_ranged_weapon.visible = false


func _body() -> Node3D:
	return _upper.get_child(0)


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint


func _add_shield() -> void:
	_shield_material = ShaderMaterial.new()
	_shield_material.shader = WARD
	_shield_material.set_shader_parameter("runes", WARD_RUNES)
	_shield_material.set_shader_parameter("sigil", WARD_SIGIL)

	# A round dome in front of her: part of a sphere about her chest.
	const RINGS := 10
	const STEPS := 48
	const REACH := 1.05  # the sphere's radius
	const CAP := 1.05    # radians from the middle of the dome to its rim
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RINGS:
		for j in STEPS:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1),
					Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var out := float(i + corner.x) / RINGS
				var round_it := TAU * (j + corner.y) / STEPS
				var flat := Vector2(cos(round_it), sin(round_it))
				var lean := out * CAP
				surface.set_uv(Vector2(0.5, 0.5) + Vector2(flat.x, -flat.y) * out * 0.5)
				surface.add_vertex(Vector3(flat.x * sin(lean), flat.y * sin(lean),
						-cos(lean)) * REACH)
	_shield = MeshInstance3D.new()
	_shield.mesh = surface.commit()
	_shield.material_override = _shield_material
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield.position.y = 1.05
	_shield.visible = false
	add_child(_shield)

	# Motes drifting up off the rim.
	var rim := PackedVector3Array()
	for j in STEPS:
		var round_it := TAU * j / STEPS
		rim.append(Vector3(cos(round_it) * sin(CAP), sin(round_it) * sin(CAP), -cos(CAP)) * REACH)
	var motes := Vfx.particles(_shield, Vector3.ZERO, Vfx.STAR, Color(0.16, 0.45, 1.0),
			28, 0.7, 0.09, 0.12, Vector3.UP * 0.5, false)
	motes.local_coords = true  # they stay with the ward as she moves
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	motes.emission_points = rim

	var light := OmniLight3D.new()
	light.light_color = Color(0.16, 0.45, 1.0)
	light.light_energy = 0.9
	light.omni_range = 2.4
	light.position.z = -0.9
	_shield.add_child(light)


func _add_stun_ring() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.26
	ring.outer_radius = 0.34
	var material := _material(Color(1.0, 0.85, 0.2))
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stun_ring = MeshInstance3D.new()
	_stun_ring.mesh = ring
	_stun_ring.material_override = material
	_stun_ring.position.y = 2.2
	_stun_ring.visible = false
	add_child(_stun_ring)


## No one carries a sword model: a blade attack is a slash with its trail. This
## empty pivot still times it.
func _add_swing_pivot() -> void:
	_sword_pivot = Node3D.new()
	_sword_pivot.position = Vector3(0, 1.0, 0)
	_body().add_child(_sword_pivot)


func _add_bow() -> void:
	_ranged_weapon = Node3D.new()
	_ranged_weapon.position = Vector3(-0.45, 1.0, -0.15)
	_body().add_child(_ranged_weapon)
	if _skin is HuntressSkin:  # she holds her own
		return

	var wood := _material(Color(0.5, 0.3, 0.12))
	_part(_box(Vector3(0.05, 0.5, 0.05)), wood, Vector3(0, 0, -0.18), Vector3.ZERO, _ranged_weapon)
	for end: float in [-1.0, 1.0]:
		_part(_box(Vector3(0.045, 0.42, 0.045)), wood, Vector3(0, 0.4 * end, -0.09),
				Vector3(25 * end, 0, 0), _ranged_weapon)
	_part(_box(Vector3(0.01, 1.18, 0.01)), _material(Color.WHITE), Vector3.ZERO, Vector3.ZERO, _ranged_weapon)


## A sphere of red magic hovering where a bow would be held.
func _add_prism() -> void:
	_ranged_weapon = PrismOrb.new()
	_ranged_weapon.position = Vector3(-0.48, 1.1, -0.18)
	_body().add_child(_ranged_weapon)


## A faint fan showing the blade's full reach: 132 degrees, 2.8 units.
func _add_trail() -> void:
	var arc := deg_to_rad(132.0)
	_trail = Vfx.mesh_node(self, Vfx.arc_mesh(1.0, 2.8, arc),
			Vfx.material(Vfx.TRACE, Color(1.0, 0.0, 0.0)), Vector3(0, 1.0, 0))
	_trail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	# A second red edge near the tip of the blade.
	Vfx.mesh_node(_trail, Vfx.arc_mesh(2.2, 2.75, arc), Vfx.material(Vfx.TRACE, Color(1.0, 0.0, 0.0)))

	# A narrow white-hot crescent that travels across the fan: the blade itself.
	var edge := Vfx.material(Vfx.TRACE, Color(1.0, 0.0, 0.0))
	edge.albedo_color = Color(2.4, 1.9, 1.6)
	edge.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_slash = Vfx.mesh_node(self, Vfx.arc_mesh(1.3, 2.8, deg_to_rad(48.0)), edge, Vector3(0, 1.05, 0))
	_slash.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	_slash.visible = false


func _add_wing(side: float) -> void:
	var shoulder := Vector3(0.1, 1.35, 0.24)
	var inset := Vector3(0, 0, -0.1) if _skin else Vector3.ZERO  # a slimmer back
	var points: Array[Vector3] = [
		shoulder,
		Vector3(0.55, 1.75, 0.42),
		Vector3(0.95, 1.55, 0.5),
		Vector3(0.7, 1.35, 0.45),
		Vector3(0.65, 1.05, 0.42),
		Vector3(0.38, 1.22, 0.34),
		Vector3(0.22, 0.98, 0.28),
	]
	# Each wing hangs from its own pivot at the shoulder, so it can flap.
	var pivot := Node3D.new()
	if hero == "elsavier":
		pivot.scale = Vector3.ONE * 1.25  # bigger wings
	pivot.position = Vector3(shoulder.x * side, shoulder.y, shoulder.z) + inset
	_body().add_child(pivot)
	_wings.append(pivot)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, points.size() - 1):
		for point: Vector3 in [points[0], points[i], points[i + 1]]:
			var local := point - shoulder
			surface.add_vertex(Vector3(local.x * side, local.y, local.z))
	surface.generate_normals()

	var membrane := _material(armour_colour.darkened(0.2 if solid_armour else 0.45))
	membrane.cull_mode = BaseMaterial3D.CULL_DISABLED  # visible from both sides
	var wing := MeshInstance3D.new()
	wing.mesh = surface.commit()
	wing.material_override = membrane
	pivot.add_child(wing)


func _process(delta: float) -> void:
	if _skin:
		_skin.flying = flying
		_skin.dashing = dashing
	_flap_time = _flap_time + delta if flying else 0.0
	var angle := sin(_flap_time * 16.0) * 0.6
	for i in _wings.size():
		var side := -1.0 if i == 0 else 1.0
		_wings[i].rotation.y = angle * side
	_walk(delta)
	if _shaded:
		_keep_shade()


## Swings the legs to match how the model is really moving, so it works the same
## for the player, the AI, minions and a guest's puppets.
func _walk(delta: float) -> void:
	if delta <= 0.0:
		return
	var at := get_global_transform_interpolated().origin
	var velocity := (at - _last_at) / delta if _tracking else Vector3.ZERO
	_last_at = at
	_tracking = true
	if velocity.length() > 60.0:  # placed somewhere new, not walking
		velocity = Vector3.ZERO
	# Judged from the ground below, as puppets have no floor to ask about.
	# Vertical speed alone will not do: running on a hill climbs or drops fast.
	# The speed test covers standing on a ledge with the middle over the edge.
	var grounded := not dashing and not flying \
			and (absf(velocity.y) < 1.0 or _near_ground(at))
	if _skin:  # the body runs after this, so it uses the same answers
		_skin.velocity = velocity
		_skin.airborne = not grounded
	if _posed:
		return

	var local := global_basis.orthonormalized().inverse() * velocity
	var flat := Vector2(local.x, local.z)
	var speed := flat.length()
	var wanted := clampf(speed / 4.0, 0.0, 1.0) if grounded else 0.0
	_stride = move_toward(_stride, wanted, delta * 8.0)
	_air = move_toward(_air, 0.0 if grounded else 1.0, delta * 8.0)
	# Steps follow distance covered. Small bodies take quicker ones.
	var size := maxf(global_basis.get_scale().y, 0.1)
	_step_phase = wrapf(_step_phase + minf(speed, 9.0) * delta * 2.2 / size, 0.0, TAU)

	var way := flat / speed if speed > 0.1 else Vector2.ZERO
	var ahead := -way.y  # she faces -Z
	var reach := maxf(absf(ahead), 0.5) * (-1.0 if ahead < -0.1 else 1.0)
	for i in 2:
		var phase := _step_phase + PI * i
		var trail := 0.35 if i == 0 else 0.1  # uneven legs in the air
		_hips[i].rotation.x = sin(phase) * 0.65 * reach * _stride + trail * _air
		_hips[i].rotation.z = sin(phase) * 0.2 * way.x * _stride
		# The knee bends while that foot is swinging through.
		_knees[i].rotation.x = -maxf(cos(phase), 0.0) * 1.1 * _stride - 0.6 * _air


## Whether there is ground, or cover to stand on, just under the feet.
func _near_ground(feet: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
			feet + Vector3.UP * 0.6, feet + Vector3.DOWN * 0.5, 1)  # world only
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _part(mesh: Mesh, material: Material, at: Vector3, degrees := Vector3.ZERO,
		parent: Node3D = self) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation_degrees = degrees
	parent.add_child(instance)


func _material(colour: Color, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.metallic = metallic
	material.roughness = 0.6
	return material


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return mesh


func _cone(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	return mesh
