extends RefCounted
## Snow-covered ruins built in code from blocks of the biome's own masonry. A
## ruin stands on its origin and reaches about 2 from it. build() returns the
## mesh and the solid parts, as [shape, transform] pairs, for collision.

const VARIANTS := 3
const SINK := 0.9  # walls carry on below ground, so a slope shows no gap

static var _cache := {}
static var _snow: StandardMaterial3D


static func build(variant: int, stone: Material) -> Dictionary:
	var key := [variant, stone.get_instance_id()]
	if _cache.has(key):
		return _cache[key]
	if _snow == null:
		_snow = StandardMaterial3D.new()
		_snow.albedo_color = Color(0.86, 0.9, 0.97)
		_snow.roughness = 1.0
	var random := RandomNumberGenerator.new()
	random.seed = hash(["ruin", variant])
	var masonry := SurfaceTool.new()
	var snow := SurfaceTool.new()
	masonry.begin(Mesh.PRIMITIVE_TRIANGLES)
	snow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solids := []
	match variant:
		0:  # an archway, half of its span fallen
			_pier(random, masonry, snow, solids, Vector2(-1.35, 0), 6)
			_pier(random, masonry, snow, solids, Vector2(1.35, 0), 4)
			# What is left of the arch leans out from the taller pier.
			for i in 3:
				var at := Vector3(-0.92 + i * 0.42, 3.15 + [0.0, 0.22, 0.32][i], 0)
				_block(masonry, snow, at, Vector3(0.46, 0.4, 0.66),
						Vector3(0, 0, [0.55, 0.34, 0.12][i]), i == 2)
			_rubble(random, masonry, snow, Vector2(0.55, 0.75))
		1:  # the corner of a fallen tower, with an arrow slit
			var heights := [3.9, 3.1, 1.9, 1.1]
			for i in heights.size():
				_wall(random, masonry, snow, solids,
						Vector2(-1.2 + i * 0.7, -0.9), heights[i], 0.0, i == 1)
			for i in 2:
				_wall(random, masonry, snow, solids,
						Vector2(-1.2, -0.2 + i * 0.7), [2.8, 1.4][i], PI / 2.0, false)
			_rubble(random, masonry, snow, Vector2(0.5, 0.3))
		_:  # broken columns and a fallen drum
			_column(random, masonry, snow, solids, Vector2(-1.1, -0.5), 3.4)
			_column(random, masonry, snow, solids, Vector2(0.9, -0.8), 1.5)
			var drum := CylinderMesh.new()
			drum.top_radius = 0.45
			drum.bottom_radius = 0.45
			drum.height = 1.7
			drum.radial_segments = 8
			var lying := Transform3D(Basis.from_euler(Vector3(0, 0.45, PI / 2.0)),
					Vector3(0.35, 0.36, 0.85))
			masonry.append_from(drum, 0, lying)
			var box := BoxShape3D.new()
			box.size = Vector3(1.7, 0.8, 0.9)
			solids.append([box, Transform3D(Basis(Vector3.UP, 0.45), lying.origin)])
			_block(null, snow, lying.origin + Vector3(0, 0.43, 0), Vector3(1.4, 0.1, 0.4),
					Vector3(0, 0.45, 0), false)
			_rubble(random, masonry, snow, Vector2(-0.6, 0.7))
	var mesh := masonry.commit()
	snow.commit(mesh)
	mesh.surface_set_material(0, stone)
	mesh.surface_set_material(1, _snow)
	_cache[key] = {"mesh": mesh, "solids": solids}
	return _cache[key]


## A block of stone, with a skin of snow on top if asked.
static func _block(masonry: SurfaceTool, snow: SurfaceTool, at: Vector3, size: Vector3,
		turn: Vector3, capped: bool) -> void:
	var where := Transform3D(Basis.from_euler(turn), at)
	var box := BoxMesh.new()
	if masonry:
		box.size = size
		masonry.append_from(box, 0, where)
		if not capped:
			return
		box = BoxMesh.new()
		box.size = Vector3(size.x * 1.04, 0.11, size.z * 1.08)
		snow.append_from(box, 0, where.translated_local(Vector3(0, size.y / 2.0 + 0.04, 0)))
	else:
		box.size = size
		snow.append_from(box, 0, where)


## Courses of stones up to a ragged top, on a footing of snow.
static func _pier(random: RandomNumberGenerator, masonry: SurfaceTool, snow: SurfaceTool,
		solids: Array, at: Vector2, courses: int) -> void:
	var tall := courses * 0.5
	_block(masonry, snow, Vector3(at.x, -SINK / 2.0, at.y), Vector3(0.95, SINK, 0.95),
			Vector3.ZERO, false)
	for i in courses:
		var wide := random.randf_range(0.68, 0.8)
		_block(masonry, snow, Vector3(at.x, 0.25 + i * 0.5, at.y), Vector3(wide, 0.48, wide),
				Vector3(0, random.randf_range(-0.08, 0.08), 0), i == courses - 1)
	_solid(solids, Vector3(at.x, tall / 2.0, at.y), Vector3(0.76, tall, 0.76), 0.0)
	_drift(snow, at, 0.85)


## One upright strip of wall.
static func _wall(random: RandomNumberGenerator, masonry: SurfaceTool, snow: SurfaceTool,
		solids: Array, at: Vector2, height: float, yaw: float, slit: bool) -> void:
	var courses := int(height / 0.45)
	_block(masonry, snow, Vector3(at.x, -SINK / 2.0, at.y), Vector3(0.7, SINK, 0.55),
			Vector3(0, yaw, 0), false)
	for i in courses:
		var here := Vector3(at.x, 0.225 + i * 0.45, at.y)
		var top := i == courses - 1
		if slit and (i == 3 or i == 4):
			for side: float in [-0.24, 0.24]:
				_block(masonry, snow, here + Vector3(side, 0, 0), Vector3(0.22, 0.45, 0.52),
						Vector3(0, yaw, 0), top)
		else:
			_block(masonry, snow, here,
					Vector3(0.7, 0.44, random.randf_range(0.48, 0.56)), Vector3(0, yaw, 0), top)
	_solid(solids, Vector3(at.x, courses * 0.225, at.y), Vector3(0.7, courses * 0.45, 0.55), yaw)
	_drift(snow, at, 0.55)


static func _column(random: RandomNumberGenerator, masonry: SurfaceTool, snow: SurfaceTool,
		solids: Array, at: Vector2, height: float) -> void:
	_block(masonry, snow, Vector3(at.x, 0.2 - SINK / 2.0, at.y), Vector3(1.2, 0.4 + SINK, 1.2),
			Vector3.ZERO, true)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.42
	shaft.bottom_radius = 0.5
	shaft.height = height
	shaft.radial_segments = 8
	masonry.append_from(shaft, 0, Transform3D(Basis.IDENTITY,
			Vector3(at.x, 0.4 + height / 2.0, at.y)))
	# A jagged break at the top.
	for i in 3:
		var angle := i * TAU / 3.0 + random.randf()
		_block(masonry, snow, Vector3(at.x + cos(angle) * 0.18, 0.4 + height + 0.1,
				at.y + sin(angle) * 0.18), Vector3(0.3, random.randf_range(0.25, 0.6), 0.3),
				Vector3(0, angle, random.randf_range(-0.2, 0.2)), true)
	_solid(solids, Vector3(at.x, 0.2 + height / 2.0, at.y), Vector3(0.85, height + 0.4, 0.85), 0.0)


## Fallen stones, too low to need collision.
static func _rubble(random: RandomNumberGenerator, masonry: SurfaceTool, snow: SurfaceTool,
		at: Vector2) -> void:
	for i in 7:
		var spot := at + Vector2.from_angle(random.randf() * TAU) * random.randf_range(0.0, 0.8)
		var size := random.randf_range(0.2, 0.48)
		_block(masonry, snow, Vector3(spot.x, size * 0.2, spot.y),
				Vector3(size * 1.4, size * 0.8, size),
				Vector3(random.randf_range(-0.4, 0.4), random.randf() * TAU,
				random.randf_range(-0.4, 0.4)), i % 2 == 0)
	_drift(snow, at, 0.8)


## A low mound of snow banked against the stones.
static func _drift(snow: SurfaceTool, at: Vector2, radius: float) -> void:
	var mound := SphereMesh.new()
	mound.radius = radius
	mound.height = radius * 0.5
	mound.radial_segments = 10
	mound.rings = 4
	snow.append_from(mound, 0, Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.y)))


static func _solid(solids: Array, at: Vector3, size: Vector3, yaw: float) -> void:
	var box := BoxShape3D.new()
	# Reaches underground too, like the masonry.
	box.size = Vector3(size.x, size.y + SINK, size.z)
	solids.append([box, Transform3D(Basis(Vector3.UP, yaw), at - Vector3(0, SINK / 2.0, 0))])
