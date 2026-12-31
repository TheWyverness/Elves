extends RefCounted
## Textured high fantasy effects, shared by abilities, weapons and hits.
## Textures: Kenney (CC0). The arrow is built here in code.
## Prism crystal: Kenney (CC0). See assets/vfx/CREDITS.txt.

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
const CRYSTAL := preload("res://assets/vfx/prism_crystal.obj")

const GOLD := Color(1.0, 0.8, 0.35)
# Red, so that a Prism is never mistaken for a rarity colour.
const PRISM_RED := Color(1.0, 0.0, 0.0)


## How far past full brightness effects go, so that the filmic sky does not dull them.
const ENERGY := 1.5

static var _bold := {}
static var _arrow_mesh: ArrayMesh


## Full strength colour. White and grey have no hue to keep, so they turn cyan.
static func vivid(colour: Color) -> Color:
	if colour.s < 0.08:
		return Color(0.0, 0.85, 1.0, colour.a)
	return Color.from_hsv(colour.h, clampf(colour.s * 1.35, 0.85, 1.0), 1.0, colour.a)


static func _energised(colour: Color) -> Color:
	return Color(colour.r * ENERGY, colour.g * ENERGY, colour.b * ENERGY, colour.a)


## The textures are faint grey wisps. This makes their shapes solid and leaves
## all the colour to the material.
static func bold(texture: Texture2D) -> Texture2D:
	if _bold.has(texture):
		return _bold[texture]
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var size := image.get_size()
	var data := image.get_data().slice(0, size.x * size.y * 4)
	var soft := texture == GLOW  # a halo should stay a halo
	for i in range(0, data.size(), 4):
		data[i] = 255
		data[i + 1] = 255
		data[i + 2] = 255
		if not soft:
			data[i + 3] = mini(int(pow(data[i + 3] / 255.0, 0.65) * 385.0), 255)
	var result := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data)
	result.generate_mipmaps()
	_bold[texture] = ImageTexture.create_from_image(result)
	return _bold[texture]


static func material(texture: Texture2D, colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = bold(texture)
	m.albedo_color = _energised(vivid(colour))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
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
static func decal(parent: Node, at: Vector3, texture: Texture2D, colour: Color, size: float) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * size
	return mesh_node(parent, plane, material(texture, colour), at)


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
		life: float, size: float, speed: float, gravity := Vector3.ZERO, burst := true) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var mat := material(texture, Color.WHITE)
	mat.albedo_color = _energised(Color.WHITE)  # the ramp below gives the hue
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
	ramp.colors = PackedColorArray([vivid(colour), vivid(colour), Color(vivid(colour), 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.position = at
	parent.add_child(p)
	if burst:
		p.finished.connect(p.queue_free)
	return p


## An arrow about 1.15 long with its point towards -Z: steel broadhead, thin ash
## shaft, three barred feather vanes, thread bindings and a horn nock.
static func arrow(parent: Node3D, at := Vector3.ZERO) -> Node3D:
	if _arrow_mesh == null:
		_arrow_mesh = _build_arrow()
	var model := MeshInstance3D.new()
	model.mesh = _arrow_mesh
	model.scale = Vector3.ONE * 1.15
	model.position = at
	parent.add_child(model)
	return model


static func _build_arrow() -> ArrayMesh:
	var mesh := ArrayMesh.new()

	# Wood, thread and horn
	var wood := _arrow_surface()
	_rod(wood, -0.38, 0.47, 0.014, 0.012, Color(0.62, 0.45, 0.26))
	for z: float in [-0.34, 0.262, 0.458]:
		_rod(wood, z, z + 0.022, 0.016, 0.016, Color(0.3, 0.05, 0.04))
	_rod(wood, 0.47, 0.505, 0.017, 0.013, Color(0.12, 0.09, 0.07))
	_commit_arrow(mesh, wood, 0.0, 0.65)

	# The head: four sharp facets to the point, four back to the socket
	var steel := _arrow_surface()
	var bright := Color(0.74, 0.76, 0.8)
	var tip := Vector3(0, 0, -0.52)
	var heel := Vector3(0, 0, -0.37)
	var ring: Array[Vector3] = [Vector3(0.046, 0, -0.405), Vector3(0, 0.013, -0.42),
			Vector3(-0.046, 0, -0.405), Vector3(0, -0.013, -0.42)]
	for i in 4:
		var one := ring[i]
		var two := ring[(i + 1) % 4]
		var out := Vector3(one.x + two.x, one.y + two.y, 0)
		_face(steel, tip, one, two, out + Vector3.FORWARD * 0.01, bright)
		_face(steel, heel, one, two, out + Vector3.BACK * 0.01, bright.darkened(0.25))
	_rod(steel, -0.39, -0.335, 0.019, 0.016, Color(0.45, 0.47, 0.5))
	_commit_arrow(mesh, steel, 0.85, 0.3)

	# Three vanes, swept back and barred like a hawk's feather
	var feather := _arrow_surface()
	var outline: Array[Vector2] = [Vector2(0.285, 0.014), Vector2(0.31, 0.036),
			Vector2(0.335, 0.049), Vector2(0.365, 0.057), Vector2(0.395, 0.061),
			Vector2(0.42, 0.059), Vector2(0.445, 0.05), Vector2(0.455, 0.014)]  # z, height
	for vane in 3:
		var way := Vector3.UP.rotated(Vector3.BACK, TAU * vane / 3.0)
		var side := way.cross(Vector3.BACK)
		var pale := Color(0.82, 0.79, 0.72) if vane > 0 else Color(0.36, 0.26, 0.18)
		for i in outline.size() - 1:
			var colour := pale if i % 2 == 0 else pale.darkened(0.45)
			var from := outline[i]
			var to := outline[i + 1]
			var root_from := way * 0.012 + Vector3(0, 0, from.x)
			var root_to := way * 0.012 + Vector3(0, 0, to.x)
			var top_from := way * from.y + Vector3(0, 0, from.x)
			var top_to := way * to.y + Vector3(0, 0, to.x)
			_face(feather, root_from, top_from, top_to, side, colour)
			_face(feather, root_from, top_to, root_to, side, colour)
	_commit_arrow(mesh, feather, 0.0, 0.9)
	return mesh


static func _arrow_surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


static func _commit_arrow(mesh: ArrayMesh, surface: SurfaceTool, metallic: float,
		roughness: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.metallic = metallic
	mat.roughness = roughness
	surface.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


## One flat triangle facing the way given (Godot's front faces wind clockwise).
static func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3,
		colour: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.dot(out) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	for corner: Vector3 in [a, b, c]:
		surface.set_color(colour)
		surface.set_normal(normal)
		surface.add_vertex(corner)


## A round, slightly tapered length along Z.
static func _rod(surface: SurfaceTool, from: float, to: float, from_radius: float,
		to_radius: float, colour: Color) -> void:
	const SIDES := 8
	for i in SIDES:
		var one := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / SIDES)
		var two := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / SIDES)
		var a := one * from_radius + Vector3(0, 0, from)
		var b := two * from_radius + Vector3(0, 0, from)
		var c := two * to_radius + Vector3(0, 0, to)
		var d := one * to_radius + Vector3(0, 0, to)
		_face(surface, a, b, c, one + two, colour)
		_face(surface, a, c, d, one + two, colour)
		_face(surface, Vector3(0, 0, to), d, c, Vector3.BACK, colour)


## A faceted red crystal, the Prism's splinters, 1 unit tall and upright.
static func crystal(parent: Node3D) -> MeshInstance3D:
	var glossy := StandardMaterial3D.new()
	glossy.albedo_color = Color(0.85, 0.02, 0.02)
	glossy.metallic = 0.3
	glossy.roughness = 0.2
	glossy.emission_enabled = true
	glossy.emission = Color(0.16, 0.0, 0.0)  # low enough that the facets still show
	var node := MeshInstance3D.new()
	node.mesh = CRYSTAL
	node.material_override = glossy
	parent.add_child(node)
	return node
