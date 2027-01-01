extends RefCounted
## Short-lived magic that shows where an ability struck.

const Replicator := preload("res://scripts/net/replicator.gd")

const Vfx := preload("res://scripts/vfx.gd")
const Trail := preload("res://scripts/arrow_trail.gd")

const LIFETIME := 0.6


## A flat slice in front of the caster.
static func fan(caster: Node3D, reach: float, arc: float, colour: Color, fire := false) -> void:
	show_fan(caster.get_parent(), caster.position, caster.facing_yaw, reach, arc, colour, fire)
	Replicator.record(["fan", caster.position, caster.facing_yaw, reach, arc, colour, fire])


## A ring that spreads out from the caster to the given radius.
static func ring(caster: Node3D, radius: float, colour: Color, holy := false) -> void:
	show_ring(caster.get_parent(), caster.position, radius, colour, holy)
	Replicator.record(["ring", caster.position, radius, colour, holy])


## A ring at any spot on the ground, such as where arrows are about to land.
static func ring_at(context: Node3D, at: Vector3, radius: float, colour: Color, holy := false) -> void:
	show_ring(context.get_parent(), at, radius, colour, holy)
	Replicator.record(["ring", at, radius, colour, holy])


## A volley of streaks falling inside a circle.
static func rain(context: Node3D, at: Vector3, radius: float, colour: Color) -> void:
	show_rain(context.get_parent(), at, radius, colour)
	Replicator.record(["rain", at, radius, colour])


## A fiery explosion filling a sphere.
static func blast(context: Node3D, at: Vector3, radius: float, colour: Color) -> void:
	show_blast(context.get_parent(), at, radius, colour)
	Replicator.record(["blast", at, radius, colour])


## Spikes of ice falling inside a circle.
static func ice(context: Node3D, at: Vector3, radius: float, colour: Color) -> void:
	show_ice(context.get_parent(), at, radius, colour)
	Replicator.record(["ice", at, radius, colour])


## A broad straight torrent of lightning.
static func surge(context: Node3D, from: Vector3, to: Vector3, radius: float, colour: Color) -> void:
	show_surge(context.get_parent(), from, to, radius, colour)
	Replicator.record(["surge", from, to, radius, colour])


## Sparks rising round a spot, for auras and boons.
static func motes(context: Node3D, at: Vector3, radius: float, colour: Color) -> void:
	show_motes(context.get_parent(), at, radius, colour)
	Replicator.record(["motes", at, radius, colour])


static func show_blast(parent: Node, at: Vector3, radius: float, colour: Color) -> void:
	Vfx.fade(Vfx.sprite(parent, at, Vfx.GLOW, colour, radius * 2.4), LIFETIME)
	Vfx.fade(Vfx.sprite(parent, at, Vfx.SCORCH, colour, radius * 1.6), LIFETIME)
	for texture: Texture2D in [Vfx.FLAME, Vfx.WISP]:
		Vfx.particles(parent, at, texture, colour, 30, 0.45, 1.2, radius / 0.45)
	var circle := Vfx.decal(parent, Vector3(at.x, at.y - 0.6, at.z), Vfx.RUNES, colour, radius * 2.0)
	Vfx.fade(circle, LIFETIME)


static func show_ice(parent: Node, at: Vector3, radius: float, colour: Color) -> void:
	Vfx.fade(Vfx.decal(parent, at + Vector3.UP * 0.08, Vfx.SWIRL, colour, radius * 2.0), LIFETIME)
	var frost := StandardMaterial3D.new()
	frost.albedo_color = Color(0.7, 0.92, 1.0, 0.85)
	frost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost.emission_enabled = true
	frost.emission = Color(0.15, 0.4, 0.6)
	frost.roughness = 0.15
	var spike := CylinderMesh.new()
	spike.top_radius = 0.14
	spike.bottom_radius = 0.0  # point down
	spike.height = 1.1
	spike.radial_segments = 6
	for i in 14:
		var spot := Vector2.from_angle(randf() * TAU) * radius * sqrt(randf())
		var node := Vfx.mesh_node(parent, spike, frost,
				at + Vector3(spot.x, randf_range(4.0, 7.0), spot.y))
		var tween := node.create_tween()
		tween.tween_property(node, "position:y", at.y + 0.4, randf_range(0.2, 0.35)) \
				.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.tween_interval(0.25)
		tween.tween_callback(node.queue_free)
	Vfx.particles(parent, at + Vector3.UP * 0.3, Vfx.STAR, colour, 24, 0.5, 0.25, radius)


static func show_surge(parent: Node, from: Vector3, to: Vector3, radius: float,
		colour: Color) -> void:
	var core := Vfx.beam(parent, from, to, colour, radius * 1.6)
	core.create_tween().tween_callback(core.queue_free).set_delay(LIFETIME * 0.4)
	var way := from.direction_to(to)
	var side := way.cross(Vector3.UP).normalized()
	var up := side.cross(way)
	for i in 5:
		var spread := Vector2.from_angle(i * TAU / 5.0) * radius * 0.75
		var offset := side * spread.x + up * spread.y
		show_bolt(parent, from, to + offset, colour)


static func show_motes(parent: Node, at: Vector3, radius: float, colour: Color) -> void:
	var sparks := Vfx.particles(parent, at + Vector3.UP * 0.2, Vfx.STAR, colour, 14, 0.6, 0.22,
			0.5, Vector3.UP * 3.0)
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = radius
	Vfx.fade(Vfx.decal(parent, at + Vector3.UP * 0.1, Vfx.RUNES, colour, radius * 2.0), LIFETIME)


## A jagged line of lightning between two points.
static func bolt(context: Node3D, from: Vector3, to: Vector3, colour: Color) -> void:
	show_bolt(context.get_parent(), from, to, colour)
	Replicator.record(["bolt", from, to, colour])


static func show_rain(parent: Node, at: Vector3, radius: float, colour: Color) -> void:
	Vfx.fade(Vfx.decal(parent, at + Vector3.UP * 0.08, Vfx.RUNES, colour, radius * 2.0), LIFETIME)
	for i in 18:
		var spot := Vector2.from_angle(randf() * TAU) * radius * sqrt(randf())
		var holder := Node3D.new()
		holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		holder.position = at + Vector3(spot.x, randf_range(3.0, 6.0), spot.y)
		holder.rotation.x = -PI / 2.0  # point down
		parent.add_child(holder)
		Vfx.arrow(holder)
		holder.add_child(Trail.new(holder))
		var tween := holder.create_tween()
		tween.tween_property(holder, "position:y", at.y + 0.45, LIFETIME * 0.6)
		tween.tween_interval(LIFETIME * 0.4)
		tween.tween_callback(holder.queue_free)


static func show_bolt(parent: Node, from: Vector3, to: Vector3, colour: Color) -> void:
	const PIECES := 9
	var last := from
	for i in PIECES:
		var next := from.lerp(to, float(i + 1) / PIECES)
		if i < PIECES - 1:
			next += Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
		for layer: Array in [[colour, 0.8], [Color(0.1, 1.0, 1.0), 0.25]]:
			var piece := Vfx.beam(parent, last, next, layer[0], layer[1])
			piece.create_tween().tween_callback(piece.queue_free).set_delay(LIFETIME * 0.5)
		last = next
	for end: Vector3 in [from, to]:
		Vfx.fade(Vfx.sprite(parent, end, Vfx.SPARK, colour, 1.4), LIFETIME)
	Vfx.particles(parent, to, Vfx.STAR, colour, 12, 0.4, 0.25, 4.0)


## A sweeping blade of light, or a cone of dragonfire.
static func show_fan(parent: Node, at: Vector3, yaw: float, reach: float, arc: float,
		colour: Color, fire := false) -> void:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	if fire:
		for texture: Texture2D in [Vfx.FLAME, Vfx.WISP]:
			var flames := Vfx.particles(parent, at + Vector3.UP + ahead * 0.5, texture,
					colour, 24, 0.4, 1.1, reach / 0.4)
			flames.direction = ahead
			flames.spread = rad_to_deg(arc) / 2.0
			flames.flatness = 0.8
		return
	for layer: Array in [[0.25, colour], [0.7, Color(1.0, 0.85, 0.0)]]:
		var sweep := Vfx.mesh_node(parent, Vfx.arc_mesh(reach * layer[0], reach, arc),
				Vfx.material(Vfx.TRACE, layer[1]), at + Vector3.UP)
		sweep.rotation.y = yaw
		Vfx.fade(sweep, LIFETIME)
	var slash := Vfx.decal(parent, at + Vector3.UP * 1.05 + ahead * reach * 0.55, Vfx.SLASH,
			colour, reach)
	slash.rotation.y = yaw
	Vfx.fade(slash, LIFETIME)
	Vfx.particles(parent, at + Vector3.UP + ahead * reach * 0.7, Vfx.STAR, colour, 16, 0.5, 0.22, 3.0)


## A shockwave with flying earth, or with holy light rising from a rune circle.
static func show_ring(parent: Node, at: Vector3, radius: float, colour: Color,
		holy := false) -> void:
	for texture: Texture2D in [Vfx.RUNES, Vfx.SWIRL]:
		var circle := Vfx.decal(parent, at + Vector3.UP * (0.1 if texture == Vfx.RUNES else 0.14),
				texture, colour, radius * 2.2)
		circle.scale = Vector3(0.2, 1.0, 0.2)
		var tween := circle.create_tween().set_parallel()
		tween.tween_property(circle, "scale", Vector3.ONE, LIFETIME)
		tween.tween_property(circle, "rotation:y", 1.5, LIFETIME * 1.8)
		Vfx.fade(circle, LIFETIME * 1.8)
	if holy:
		var motes := Vfx.particles(parent, at + Vector3.UP * 0.2, Vfx.STAR, Vfx.GOLD.lerp(colour, 0.5),
				30, 1.0, 0.3, 0.6, Vector3.UP * 3.0)
		motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		motes.emission_sphere_radius = minf(radius, 1.5)
		Vfx.fade(Vfx.sprite(parent, at + Vector3.UP, Vfx.GLOW, colour, 3.0), LIFETIME * 2.0)
	else:
		var debris := Vfx.particles(parent, at + Vector3.UP * 0.2, Vfx.DIRT, Color(0.6, 0.45, 0.3),
				30, 0.7, 0.6, radius * 1.5, Vector3.DOWN * 9.0)
		debris.flatness = 0.6
