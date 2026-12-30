extends RefCounted
## What a hit looks like: sparks, a cut, a burst of light and a white flash.

const Vfx := preload("res://scripts/vfx.gd")

const LIFETIME := 0.4


static func sparks(parent: Node, at: Vector3, colour: Color) -> void:
	Vfx.fade(Vfx.sprite(parent, at, Vfx.SPARK, colour, 1.8), LIFETIME)
	Vfx.particles(parent, at, Vfx.STAR, colour, 20, LIFETIME * 1.5, 0.32, 4.5, Vector3.DOWN * 6.0)


## The moment of contact. away points the way the blow is travelling.
static func impact(parent: Node, at: Vector3, away: Vector3, colour: Color,
		melee: bool, heavy: bool) -> void:
	var size := 1.35 if heavy else 1.0
	# A hard core of light that bursts outward and is gone.
	var core := Vfx.sprite(parent, at, Vfx.GLOW, colour, 1.0 * size)
	core.scale = Vector3.ONE * 0.4
	core.create_tween().tween_property(core, "scale", Vector3.ONE * 1.3, 0.1)
	Vfx.fade(core, 0.14)

	var spray := Vfx.particles(parent, at, Vfx.SPARK, colour, roundi(14 * size), 0.22,
			0.45 * size, 11.0 * size, Vector3.DOWN * 12.0)
	if not away.is_zero_approx():
		spray.direction = (away + Vector3.UP * 0.25).normalized()
		spray.spread = 45.0

	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = 1.4 * size
	light.omni_range = 2.2
	light.position = at - away * 0.3
	parent.add_child(light)
	var dim := light.create_tween()
	dim.tween_property(light, "light_energy", 0.0, 0.16)
	dim.tween_callback(light.queue_free)

	if not melee:
		return
	# A streak across the body where the blade bit.
	var cut := Vfx.sprite(parent, at, Vfx.TRACE, colour, 1.0)
	var mat: StandardMaterial3D = cut.material_override
	mat.albedo_color = Color(2.5, 2.2, 1.9)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.no_depth_test = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	var camera := parent.get_viewport().get_camera_3d()
	if camera:  # facing the screen, tilted like a slash
		cut.basis = camera.global_basis * Basis(Vector3.BACK, randf_range(0.7, 1.2))
	cut.scale = Vector3(0.7, 1.2, 1.0) * size
	cut.create_tween().tween_property(cut, "scale", Vector3(0.25, 2.8, 1.0) * size, 0.12)
	Vfx.fade(cut, 0.15)


## Lays a fading white coat over these meshes. owner runs the fade.
static func flash(owner: Node, meshes: Array) -> void:
	var coat := StandardMaterial3D.new()
	coat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	coat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	coat.albedo_color = Color(1.0, 0.9, 0.8, 0.85)
	for mesh: MeshInstance3D in meshes:
		mesh.material_overlay = coat
	var tween := owner.create_tween()
	tween.tween_property(coat, "albedo_color:a", 0.0, 0.14).set_ease(Tween.EASE_IN)
