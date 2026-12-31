extends RefCounted
## The parts the fortress's buildings are put together from: blocks, roofs,
## columns and so on, in the arenas' photographed textures, and the scanned
## models (assets/fortress/CREDITS.txt).

const Arena := preload("res://scripts/arena.gd")

const MODELS := "res://assets/fortress/models/%s/%s_1k.gltf"
const ROOFS := "res://assets/fortress/textures/roof_%s_%s.jpg"
const ROOF_REPEAT := 2.2  # metres of roof that one tile texture covers

static var _materials := {}


## A photographed ground or wall texture, projected from world space.
static func textured(art: String, repeat: float, tint := Color.WHITE) -> StandardMaterial3D:
	var key := [art, repeat, tint]
	if not _materials.has(key):
		_materials[key] = Arena._textured([art, repeat, tint], tint)
	return _materials[key]


## Roof tiles, "slate" or "clay". Laid by the roof's own UVs, so they run down
## the slope.
static func tiles(kind: String, tint := Color.WHITE) -> StandardMaterial3D:
	var key := ["roof", kind, tint]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.albedo_texture = load(ROOFS % [kind, "diff"])
		material.normal_enabled = true
		material.normal_texture = load(ROOFS % [kind, "nor_gl"])
		material.roughness_texture = load(ROOFS % [kind, "rough"])
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[key] = material
	return _materials[key]


static func plain(colour: Color, roughness := 0.9, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.metallic = metallic
	return material


static func glow(colour: Color, energy := 1.5) -> StandardMaterial3D:
	var material := plain(colour)
	material.emission_enabled = true
	material.emission = colour
	material.emission_energy_multiplier = energy
	return material


static func add(parent: Node3D, mesh: Mesh, at: Vector3, material: Material,
		turn := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation_degrees = turn
	parent.add_child(instance)
	return instance


static func box(parent: Node3D, size: Vector3, at: Vector3, material: Material,
		turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(parent, mesh, at, material, turn)


static func cylinder(parent: Node3D, bottom: float, top: float, height: float, at: Vector3,
		material: Material, turn := Vector3.ZERO, sides := 20) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = sides
	return add(parent, mesh, at, material, turn)


## A squared timber from one point to another.
static func beam(parent: Node3D, from: Vector3, to: Vector3, thick: float,
		material: Material) -> void:
	var instance := box(parent, Vector3(thick, from.distance_to(to), thick),
			(from + to) / 2.0, material)
	instance.quaternion = Quaternion(Vector3.UP, (to - from).normalized())


## A tiled gable roof with its ridge running front to back, and the two
## triangular walls under it. at is the middle of the eaves.
static func gable(parent: Node3D, at: Vector3, width: float, depth: float, rise: float,
		roof: Material, wall: Material) -> void:
	var half := width / 2.0 + 0.3
	var deep := depth / 2.0 + 0.3
	var drop := rise * 0.3 / (width / 2.0)
	var slope := Vector2(half, rise + drop).length()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var corners := [
			[Vector3(0, rise, -deep), Vector2(-deep, 0)],
			[Vector3(0, rise, deep), Vector2(deep, 0)],
			[Vector3(side * half, -drop, deep), Vector2(deep, slope)],
			[Vector3(side * half, -drop, -deep), Vector2(-deep, slope)]]
		for i: int in ([0, 1, 2, 0, 2, 3] if side > 0.0 else [0, 2, 1, 0, 3, 2]):
			tool.set_uv(corners[i][1] / ROOF_REPEAT)
			tool.add_vertex(corners[i][0])
	tool.generate_normals()
	tool.generate_tangents()
	add(parent, tool.commit(), at, roof)
	for z: float in [-depth / 2.0 + 0.1, depth / 2.0 - 0.1]:
		var prism := PrismMesh.new()
		prism.size = Vector3(width - 0.1, rise - 0.08, 0.16)
		add(parent, prism, at + Vector3(0, (rise - 0.08) / 2.0, z), wall)
	var timber := textured("weathered_planks", 1.2, Color(0.4, 0.3, 0.22))
	beam(parent, at + Vector3(0, rise + 0.03, -deep), at + Vector3(0, rise + 0.03, deep),
			0.16, timber)
	for z: float in [-deep, deep]:  # barge boards
		for side: float in [-1.0, 1.0]:
			beam(parent, at + Vector3(0, rise, z), at + Vector3(side * half, -drop, z),
					0.14, timber)


## A pointed slate roof on a round tower.
static func spire(parent: Node3D, at: Vector3, radius: float, height: float,
		roof: Material) -> void:
	const SIDES := 32
	var slope := Vector2(radius, height).length()
	var around := roundf(TAU * radius / ROOF_REPEAT)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		for corner: Array in [[i + 0.5, 0.0], [i + 1.0, 1.0], [float(i), 1.0]]:
			var angle: float = TAU * corner[0] / SIDES
			var reach: float = radius * corner[1]
			tool.set_uv(Vector2(around * corner[0] / SIDES, slope * corner[1] / ROOF_REPEAT))
			tool.add_vertex(Vector3(cos(angle) * reach, height * (1.0 - corner[1]),
					sin(angle) * reach))
	tool.generate_normals()
	tool.generate_tangents()
	add(parent, tool.commit(), at, roof)


## A scanned model, stood with the middle of its base at `at`. part picks one
## piece out of a file that holds several.
static func model(parent: Node3D, id: String, at: Vector3, size: Variant = 1.0,
		yaw := 0.0, part := "") -> Node3D:
	var scene: Node3D = (load(MODELS % [id, id]) as PackedScene).instantiate()
	var piece: Node3D = scene
	if part != "":
		piece = scene.find_child(part, true, false)
		piece.get_parent().remove_child(piece)
		piece.owner = null
		scene.free()
		piece.position = Vector3.ZERO
	var bounds := _bounds(piece, piece.transform)
	piece.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	var holder := Node3D.new()
	holder.add_child(piece)
	holder.position = at
	holder.rotation_degrees.y = yaw
	holder.scale = size if size is Vector3 else Vector3.ONE * float(size)
	parent.add_child(holder)
	return holder


static func _bounds(node: Node3D, where: Transform3D) -> AABB:
	var bounds := AABB()
	if node is MeshInstance3D:
		bounds = where * (node as MeshInstance3D).get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var inner := _bounds(child, where * (child as Node3D).transform)
			if inner.has_surface():
				bounds = bounds.merge(inner) if bounds.has_surface() else inner
	return bounds
