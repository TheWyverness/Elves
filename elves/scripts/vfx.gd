extends RefCounted
## Textured high fantasy effects, shared by abilities, weapons and hits.
## Textures: Kenney (CC0). Arrow: KayKit (CC0). See assets/vfx/CREDITS.txt.

const TRACE := preload("res://assets/vfx/trace_01.png")
const SLASH := preload("res://assets/vfx/slash_02.png")
const RUNES := preload("res://assets/vfx/magic_02.png")
const SWIRL := preload("res://assets/vfx/magic_05.png")
const FLAME := preload("res://assets/vfx/flame_01.png")
const WISP := preload("res://assets/vfx/flame_04.png")
const SMOKE := preload("res://assets/vfx/smoke_04.png")
const SPARK := preload("res://assets/vfx/spark_04.png")
const STAR := preload("res://assets/vfx/star_06.png")
const GLOW := preload("res://assets/vfx/light_01.png")
const TWIRL := preload("res://assets/vfx/twirl_02.png")
const SCORCH := preload("res://assets/vfx/scorch_01.png")
const DIRT := preload("res://assets/vfx/dirt_02.png")
const ARROW := preload("res://assets/vfx/arrow.gltf")

const GOLD := Color(1.0, 0.8, 0.35)


static func material(texture: Texture2D, colour: Color, glow := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture
	m.albedo_color = colour
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	if glow:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


static func mesh_node(parent: Node, mesh: Mesh, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_settle(node, parent)
	node.position = at
	parent.add_child(node)
	return node


## Effects are animated every frame, so physics smoothing would fight them. Parts of
## something that flies keep it, or they would jitter.
static func _settle(node: Node3D, parent: Node) -> void:
	if not (parent.is_in_group("projectiles") or parent.is_in_group("vfx_holder")):
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func fade(node: MeshInstance3D, time: float) -> void:
	var tween := node.create_tween()
	tween.tween_property(node.material_override, "albedo_color:a", 0.0, time).set_ease(Tween.EASE_IN) \
			.set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(node.queue_free)


## A picture that always faces the camera.
static func sprite(parent: Node, at: Vector3, texture: Texture2D, colour: Color, size: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var mat := material(texture, colour)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	return mesh_node(parent, quad, mat, at)


## A picture lying flat, such as a rune circle on the ground.
static func decal(parent: Node, at: Vector3, texture: Texture2D, colour: Color, size: float,
		glow := true) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * size
	return mesh_node(parent, plane, material(texture, colour, glow), at)


## A curved band around -Z. The texture runs across it, and fades out at both ends.
static func arc_mesh(inner: float, outer: float, arc: float) -> ArrayMesh:
	const STEPS := 24
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var way := Vector3.FORWARD.rotated(Vector3.UP, lerpf(-arc / 2.0, arc / 2.0, t))
		var shade := Color(1, 1, 1, clampf(sin(t * PI) * 1.6, 0.0, 1.0))
		for side in 2:
			surface.set_color(shade)
			surface.set_uv(Vector2(side, t))
			surface.add_vertex(way * (outer if side == 1 else inner))
	return surface.commit()


## A glowing ribbon between two points, visible from any side.
static func beam(parent: Node, from: Vector3, to: Vector3, colour: Color, width: float) -> Node3D:
	var holder := Node3D.new()
	_settle(holder, parent)
	holder.add_to_group("vfx_holder")
	var length := maxf(from.distance_to(to), 0.01)
	var way := (to - from) / length
	holder.position = (from + to) / 2.0
	if way != Vector3.ZERO:
		holder.basis = Basis.looking_at(way, Vector3.RIGHT if absf(way.y) > 0.99 else Vector3.UP)
	parent.add_child(holder)
	for i in 2:
		var quad := QuadMesh.new()
		quad.size = Vector2(width, length * 1.15)
		var piece := mesh_node(holder, quad, material(TRACE, colour))
		piece.rotation = Vector3(-PI / 2.0, 0, 0)
		piece.rotate_z(i * PI / 2.0)
	return holder


## A cloud of textured particles. A burst frees itself; otherwise it emits until freed.
static func particles(parent: Node, at: Vector3, texture: Texture2D, colour: Color, count: int,
		life: float, size: float, speed: float, gravity := Vector3.ZERO, burst := true,
		glow := true) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var mat := material(texture, Color.WHITE, glow)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = mat
	p.mesh = quad
	p.amount = count
	p.lifetime = life
	p.one_shot = burst
	p.explosiveness = 0.95 if burst else 0.0
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = gravity
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([colour.lightened(0.5), colour, Color(colour, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.position = at
	parent.add_child(p)
	if burst:
		p.finished.connect(p.queue_free)
	return p


## A wooden arrow with its point towards -Z.
static func arrow(parent: Node3D, at := Vector3.ZERO) -> Node3D:
	var model: Node3D = ARROW.instantiate()
	model.rotation.x = PI / 2.0
	model.scale = Vector3.ONE * 1.3
	model.position = at
	parent.add_child(model)
	return model
