extends Node3D
## Builds the whole arena in code. Every obstacle and hill has a twin rotated
## 180 degrees about the centre, so both duellists get an identical view.

const RADIUS := 22.0
const GROUND_HALF_SIZE := 40.0
const HILL_HEIGHT := 2.2
const HILL_RADIUS := 8.0
const HILLS: Array[Vector2] = [Vector2(11, 0), Vector2(-11, 0)]

var _grass := _material(Color(0.27, 0.42, 0.2))
var _stone := _material(Color(0.48, 0.47, 0.45))
var _rock := _material(Color(0.36, 0.35, 0.36))
var _wood := _material(Color(0.5, 0.33, 0.17))
var _bark := _material(Color(0.28, 0.18, 0.11))
var _leaves := _material(Color(0.14, 0.3, 0.16))


func _ready() -> void:
	_add_sky_and_sun()
	_add_ground()
	_add_cover()
	_add_outer_ring()


## Height of the ground at a point on the map (x, z).
static func height_at(x: float, z: float) -> float:
	var height := 0.0
	for hill in HILLS:
		var distance := Vector2(x, z).distance_to(hill)
		if distance < HILL_RADIUS:
			height += HILL_HEIGHT * 0.5 * (1.0 + cos(PI * distance / HILL_RADIUS))
	return height


func _add_sky_and_sun() -> void:
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)


func _add_ground() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cells := int(GROUND_HALF_SIZE * 2)  # one cell per metre
	for ix in cells:
		for iz in cells:
			var x := ix - GROUND_HALF_SIZE
			var z := iz - GROUND_HALF_SIZE
			# Two triangles, wound clockwise when seen from above.
			for corner: Vector2 in [
				Vector2(x, z), Vector2(x + 1, z), Vector2(x, z + 1),
				Vector2(x + 1, z), Vector2(x + 1, z + 1), Vector2(x, z + 1),
			]:
				surface.add_vertex(Vector3(corner.x, height_at(corner.x, corner.y), corner.y))
	surface.index()
	surface.generate_normals()
	var mesh := surface.commit()
	_add_body(mesh, mesh.create_trimesh_shape(), _grass, Transform3D.IDENTITY)

	# A dirt ring marking the edge of the fighting area
	var ring := TorusMesh.new()
	ring.inner_radius = RADIUS - 0.15
	ring.outer_radius = RADIUS + 0.15
	ring.rings = 128
	var marker := MeshInstance3D.new()
	marker.mesh = ring
	marker.material_override = _wood
	marker.scale.y = 0.2
	add_child(marker)


func _add_cover() -> void:
	# Broken walls: uneven blocks in a row
	_wall(Vector2(-4.5, 6.0), 0.0, [2.4, 2.4, 1.6, 0.8])
	_wall(Vector2(8.0, 11.5), 60.0, [0.9, 2.2, 2.2])

	# Crates
	_crate(Vector2(3.5, 4.5), 0.0, 1.4, 15.0)
	_crate(Vector2(4.9, 4.8), 0.0, 1.1, -10.0)
	_crate(Vector2(3.7, 4.6), 1.4, 0.9, 40.0)

	# Boulders
	_boulder(Vector2(-10.0, 11.0), 1.5)
	_boulder(Vector2(-2.0, 16.5), 0.8)

	# Trees
	_tree(Vector2(-16.0, 7.0), 1.0, true)
	_tree(Vector2(6.0, 17.5), 0.9, true)


func _add_outer_ring() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7  # same scenery every run

	# Rocks just outside the edge. Solid, so the camera cannot go inside them.
	for i in 27:
		var angle := PI * i / 27.0
		var at := Vector2.from_angle(angle) * random.randf_range(23.3, 23.8)
		_boulder(at, random.randf_range(0.8, 1.3))

	# Trees further out, beyond the camera's reach. Scenery only.
	for i in 22:
		var angle := PI * (i + random.randf_range(-0.3, 0.3)) / 22.0
		var at := Vector2.from_angle(angle) * random.randf_range(29.0, 35.0)
		_tree(at, random.randf_range(1.0, 1.5), false)


## Each of the helpers below places an object and its twin.
func _wall(centre: Vector2, degrees: float, heights: Array) -> void:
	var step := Vector2.from_angle(deg_to_rad(-degrees)) * 1.2
	for i in heights.size():
		var at := centre + step * (i - (heights.size() - 1) / 2.0)
		var height: float = heights[i]
		var size := Vector3(1.2, height, 0.7)
		# Sunk slightly so no gap shows on a slope.
		_add_pair(_box_mesh(size), _box_shape(size), _stone,
				at, height / 2.0 - 0.15, degrees)


func _crate(at: Vector2, lift: float, size: float, degrees: float) -> void:
	var dimensions := Vector3.ONE * size
	_add_pair(_box_mesh(dimensions), _box_shape(dimensions), _wood,
			at, lift + size / 2.0, degrees)


func _boulder(at: Vector2, radius: float) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 1.6
	mesh.radial_segments = 9  # few sides gives a chunky, rocky look
	mesh.rings = 5
	_add_pair(mesh, mesh.create_convex_shape(), _rock, at, radius * 0.45, at.x * 37.0)


func _tree(at: Vector2, size: float, solid: bool) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.3 * size
	trunk.bottom_radius = 0.45 * size
	trunk.height = 3.0 * size
	var trunk_shape: Shape3D = null
	if solid:
		trunk_shape = trunk.create_convex_shape()
	_add_pair(trunk, trunk_shape, _bark, at, 1.4 * size, 0.0)

	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.8 * size
	crown.height = 3.6 * size
	_add_pair(crown, null, _leaves, at, 4.4 * size, 0.0)


func _add_pair(mesh: Mesh, shape: Shape3D, material: Material,
		at: Vector2, lift: float, degrees: float) -> void:
	for turn: int in [0, 1]:
		var spot := at if turn == 0 else -at
		var place := Vector3(spot.x, height_at(spot.x, spot.y) + lift, spot.y)
		var basis := Basis(Vector3.UP, deg_to_rad(degrees + 180.0 * turn))
		_add_body(mesh, shape, material, Transform3D(basis, place))


## Adds a visible mesh, with collision if a shape is given.
func _add_body(mesh: Mesh, shape: Shape3D, material: Material, where: Transform3D) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	if shape == null:
		instance.transform = where
		add_child(instance)
		return

	var body := StaticBody3D.new()  # layer 1 (world) by default
	body.transform = where
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.add_child(instance)
	add_child(body)


func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _box_shape(size: Vector3) -> BoxShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return shape


static func _material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.9
	return material
