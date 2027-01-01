extends Node3D
## Builds an arena in code from a biome and a seed, so the host and a guest get
## the same one. Every obstacle and hill has a twin rotated 180 degrees about the
## centre, so both sides get an identical view.

const RADIUS := 22.0
const GROUND_HALF_SIZE := 40.0
const WALL_DISTANCE := 23.3     # indoor walls, just past the edge
const CEILING_HEIGHT := 14.0    # above anything the camera can reach
const PASSAGE := 2.2            # least gap between two pieces of cover
const HERO_SPOTS: Array[Vector2] = [Vector2(0, 14), Vector2(2.5, 14), Vector2(-2.5, 14)]

## CC0 art from Poly Haven (see assets/environment/CREDITS.txt). Without that
## folder everything falls back to the flat colours below.
const TEXTURES := "res://assets/environment/textures/%s_%s_1k.jpg"
const SKIES := "res://assets/environment/sky/%s_2k.hdr"
const LowSunSky := preload("res://scripts/low_sun_sky.gdshader")
const Trees := preload("res://scripts/trees.gd")
const Ruins := preload("res://scripts/ruins.gd")
const BrimstoneGround := preload("res://scripts/brimstone_ground.gdshader")

## The outdoor sun: low in the evening, mostly side on so that neither side of an
## arena has to stare into it. Shadows are filled with cool blue light.
const SUN_ELEVATION := 15.0
const SUN_TURN := -75.0
const SUN_COLOUR := Color(1.0, 0.72, 0.45)
const SHADE_COLOUR := Color(0.48, 0.6, 0.86)
## Apparent width of the sun in degrees. Above 0, a shadow is crisp where it
## starts and grows softer the further it falls from what casts it.
const SUN_SOFTNESS := 2.0

## ground, stone, rock, trim and plant are colours. cover lists what may be
## generated. Indoor biomes get walls, a ceiling and their own light.
const BIOMES := {
	"meadow": {"indoor": false, "hills": 2.2, "cover": ["wall", "crates", "boulder", "tree"],
		"ground": Color(0.27, 0.42, 0.2), "stone": Color(0.48, 0.47, 0.45),
		"rock": Color(0.36, 0.35, 0.36), "trim": Color(0.5, 0.33, 0.17),
		"plant": Color(0.14, 0.3, 0.16),
		"sky": "kloofendal_48d_partly_cloudy_puresky", "photo_sun": Vector2(0.595, 0.234), "fill": 0.65, "sun": 2.8,
		"ground_art": ["leafy_grass", 3.0, Color(0.95, 1.0, 0.85)],
		"stone_art": ["castle_wall_varriation", 3.0, Color.WHITE],
		"rock_art": ["gray_rocks", 3.0, Color(0.9, 0.9, 0.9)]},
	"desert": {"indoor": false, "hills": 2.4, "cover": ["wall", "boulder", "cactus", "pillar"],
		"ground": Color(0.66, 0.52, 0.31), "stone": Color(0.72, 0.52, 0.32),
		"rock": Color(0.6, 0.4, 0.27), "trim": Color(0.5, 0.33, 0.17),
		"plant": Color(0.25, 0.45, 0.24),
		"sky": "qwantani_afternoon_puresky", "photo_sun": Vector2(0.6, 0.273), "fill": 0.65, "sun": 2.5,
		"ground_art": ["sand_01", 3.5, Color(1.0, 0.9, 0.72)],
		"stone_art": ["castle_wall_varriation", 3.0, Color(1.0, 0.82, 0.62)],
		"rock_art": ["cliff_side", 4.0, Color.WHITE]},
	"snow": {"indoor": false, "hills": 2.4, "cover": ["wall", "boulder", "tree", "ruin"],
		"ground": Color(0.7, 0.75, 0.83), "stone": Color(0.45, 0.5, 0.58),
		"rock": Color(0.55, 0.62, 0.72), "trim": Color(0.55, 0.78, 0.95),
		"plant": Color(0.3, 0.47, 0.45),
		"sky": "snow_field_puresky", "photo_sun": Vector2(0.587, 0.314), "fill": 0.65, "sun": 2.0,
		"ground_art": ["snow_02", 3.5, Color(0.92, 0.95, 1.0)],
		"stone_art": ["castle_wall_varriation", 3.0, Color(0.78, 0.86, 1.0)],
		"rock_art": ["gray_rocks", 3.0, Color(0.85, 0.93, 1.0)]},
	"dungeon": {"indoor": true, "hills": 0.0, "cover": ["wall", "crates", "pillar"],
		"ground": Color(0.24, 0.23, 0.25), "stone": Color(0.4, 0.38, 0.4),
		"rock": Color(0.2, 0.19, 0.22), "trim": Color(0.38, 0.25, 0.14),
		"plant": Color(0.2, 0.3, 0.2), "light": Color(1.0, 0.6, 0.25),
		"ambient": Color(0.5, 0.48, 0.6),
		"ground_art": ["cobblestone_floor_08", 3.0, Color(0.65, 0.63, 0.68)],
		"stone_art": ["castle_wall_varriation", 3.0, Color(0.75, 0.72, 0.78)],
		"rock_art": ["dark_rock", 3.0, Color.WHITE]},
	# Demon Mountain under the open sky: ash, dark rock, sulphur and glowing cracks.
	"brimstone": {"indoor": false, "hills": 2.0, "cover": ["wall", "boulder", "spike", "pillar"],
		"ground": Color(0.2, 0.15, 0.13), "stone": Color(0.31, 0.23, 0.22),
		"rock": Color(0.23, 0.17, 0.16), "trim": Color(0.1, 0.07, 0.11),
		"plant": Color(0.2, 0.2, 0.2),
		"sky": "kloofendal_48d_partly_cloudy_puresky", "photo_sun": Vector2(0.595, 0.234), "fill": 0.7, "sun": 2.8,
		"sun_elevation": 20.0, "smoke": 0.85, "haze": Color(0.42, 0.18, 0.11),
		"ground_art": ["burned_ground_01", 4.0, Color(0.62, 0.52, 0.5)],
		"stone_art": ["dark_rock", 3.0, Color(1.4, 1.1, 1.0)],
		"rock_art": ["dark_rock", 3.0, Color(1.15, 0.92, 0.85)]},
	"lava": {"indoor": true, "hills": 1.6, "cover": ["boulder", "spike", "pillar"],
		"ground": Color(0.17, 0.12, 0.11), "stone": Color(0.27, 0.2, 0.2),
		"rock": Color(0.2, 0.13, 0.12), "trim": Color(0.1, 0.07, 0.11),
		"plant": Color(0.2, 0.2, 0.2), "light": Color(1.0, 0.35, 0.08),
		"ambient": Color(0.7, 0.42, 0.35),
		"ground_art": ["burned_ground_01", 4.0, Color(0.8, 0.68, 0.64)],
		"stone_art": ["dark_rock", 3.0, Color(1.3, 1.0, 0.95)],
		"rock_art": ["dark_rock", 3.0, Color(1.0, 0.8, 0.75)]},
}

# Set these before adding the arena to the scene.
var biome := "meadow"
var layout_seed := 0
var keep_clear: Array[Vector2] = []

static var _hills: Array[Vector2] = []
static var _hill_height := 0.0
static var _hill_radius := 8.0
## How far from the middle fighters may go.
static var play_radius := RADIUS
# Open country (wilds.gd) shapes the ground with noise instead of twin hills.
static var _noise: FastNoiseLite
static var _noise_height := 0.0
static var _flats: Array = []  # [centre, radius, level] of level ground

var _random := RandomNumberGenerator.new()
var _look: Dictionary
var _taken: Array = []  # [centre, radius] of each piece of cover and its twin
var _environment: Environment
var _ground: Material
var _stone: StandardMaterial3D
var _rock: StandardMaterial3D
var _trim: StandardMaterial3D
var _plant: StandardMaterial3D
var _wood: StandardMaterial3D
var _bark: StandardMaterial3D


func _ready() -> void:
	_prepare()
	play_radius = RADIUS
	_noise = null

	_shape_hills()  # first: everything else sits on the ground
	_add_environment()
	_add_ground()
	_add_cover()
	if _look.indoor:
		_add_room()
	else:
		_add_outer_ring()
	if biome == "lava":
		_add_lava()


func _prepare() -> void:
	_look = BIOMES.get(biome, BIOMES.meadow)
	_random.seed = layout_seed
	_ground = _textured(_look.ground_art, _look.ground)
	_stone = _textured(_look.stone_art, _look.stone)
	_rock = _textured(_look.rock_art, _look.rock)
	_wood = _textured(["weathered_planks", 1.4, Color.WHITE], _look.trim)
	_bark = _textured(["pine_bark", 1.5, Color.WHITE], Color(0.28, 0.18, 0.11))
	if biome == "brimstone":
		_ground = _brimstone_ground()
	_trim = _material(_look.trim)
	_plant = _material(_look.plant)


## Ash with sulphur stains and glowing cracks, drawn by a shader so that they
## follow the hills. For show only: they do no damage.
func _brimstone_ground() -> Material:
	var art: Array = _look.ground_art
	if not ResourceLoader.exists(TEXTURES % [art[0], "diff"]):
		return _material(_look.ground)
	var material := ShaderMaterial.new()
	material.shader = BrimstoneGround
	for map: Array in [["albedo_map", "diff"], ["normal_map", "nor_gl"], ["rough_map", "rough"]]:
		material.set_shader_parameter(map[0], load(TEXTURES % [art[0], map[1]]))
	material.set_shader_parameter("tint", art[2])
	material.set_shader_parameter("metres", art[1])
	return material


## Height of the ground at a point on the map (x, z).
static func height_at(x: float, z: float) -> float:
	if _noise:
		return _wild_height(x, z)
	var height := 0.0
	for hill in _hills:
		var distance := Vector2(x, z).distance_to(hill)
		if distance < _hill_radius:
			height += _hill_height * 0.5 * (1.0 + cos(PI * distance / _hill_radius))
	return height


static func _wild_height(x: float, z: float) -> float:
	var height := _noise.get_noise_2d(x, z) * _noise_height
	for flat: Array in _flats:
		var distance := Vector2(x, z).distance_to(flat[0])
		if distance < flat[1] + 5.0:
			height = lerpf(flat[2], height, smoothstep(flat[1], flat[1] + 5.0, distance))
	return height


func _shape_hills() -> void:
	_hills.clear()
	_hill_height = _look.hills * _random.randf_range(0.7, 1.0)
	if _hill_height <= 0.0:
		return
	_hill_radius = _random.randf_range(7.5, 9.0)
	# Far enough out that the two hills never stack.
	var at := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(9.5, 12.0)
	_hills.append(at)
	_hills.append(-at)


func _add_environment() -> void:
	var environment := Environment.new()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	if _look.indoor:
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color.BLACK
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = _look.ambient
		environment.ambient_light_energy = 0.8
		environment.glow_enabled = true
		# A soft fill so that fighters stay readable between the lamps.
		sun.light_energy = 0.45
	else:
		var sky := Sky.new()
		var panorama := SKIES % _look.sky
		if ResourceLoader.exists(panorama):
			var material := ShaderMaterial.new()
			material.shader = LowSunSky
			material.set_shader_parameter("panorama", load(panorama))
			material.set_shader_parameter("photo_sun", _look.photo_sun)
			material.set_shader_parameter("smoke", _look.get("smoke", 0.0))
			sky.sky_material = material
		else:
			sky.sky_material = ProceduralSkyMaterial.new()  # draws the sun itself
		environment.background_mode = Environment.BG_SKY
		environment.sky = sky
		environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		environment.tonemap_white = 4.0
		# A flat blue fill, not the sky's own light, keeps the shadows cool.
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = SHADE_COLOUR
		environment.ambient_light_energy = _look.fill
		environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		sun.rotation_degrees = Vector3(-_look.get("sun_elevation", SUN_ELEVATION), SUN_TURN, 0)
		sun.light_color = SUN_COLOUR
		sun.light_energy = _look.sun
		sun.light_angular_distance = SUN_SOFTNESS
		# Long shadows need reach, and a grazing light needs more bias.
		sun.directional_shadow_max_distance = 90.0
		sun.directional_shadow_blend_splits = true
		sun.shadow_normal_bias = 2.0
	_environment = environment
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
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
	_add_body(mesh, mesh.create_trimesh_shape(), _ground, Transform3D.IDENTITY)

	# Carry the ground on to the horizon, under the hills, so the sky never
	# shows below it. For show only.
	if not _look.indoor:
		var beyond := PlaneMesh.new()
		beyond.size = Vector2(800, 800)
		_add_body(beyond, null, _ground, Transform3D(Basis.IDENTITY, Vector3(0, -0.05, 0)), false)
		_environment.fog_enabled = true
		_environment.fog_density = 0.004
		_environment.fog_aerial_perspective = 1.0  # fade into the sky's colours
		_environment.fog_sun_scatter = 0.15
		_environment.fog_sky_affect = 0.0
		_environment.fog_light_color = _look.get("haze", _environment.fog_light_color)

	# A ring marking the edge of the fighting area
	var ring := TorusMesh.new()
	ring.inner_radius = RADIUS - 0.15
	ring.outer_radius = RADIUS + 0.15
	ring.rings = 128
	var marker := MeshInstance3D.new()
	marker.mesh = ring
	marker.material_override = _trim
	marker.scale.y = 0.2
	add_child(marker)


func _add_cover() -> void:
	var kinds: Array = _look.cover
	var first := _random.randi() % kinds.size()
	var wanted := _random.randi_range(6, 8)  # pairs
	var placed := 0
	for attempt in 300:
		if placed == wanted:
			return
		# Taking turns means every arena shows the whole set.
		var kind: String = kinds[(first + placed) % kinds.size()]
		var size := _random.randf_range(0.8, 1.2)
		var blocks := _random.randi_range(3, 4)
		var footprint: float = {"wall": blocks * 0.6, "crates": 1.9, "boulder": 1.4 * size,
				"tree": 0.9, "cactus": 0.9, "pillar": 1.0, "spike": 1.0, "ruin": 2.0}[kind]
		var at := Vector2.from_angle(_random.randf() * TAU) \
				* sqrt(_random.randf()) * (RADIUS - footprint - 1.8)
		if not _fits(at, footprint):
			continue
		_taken.append([at, footprint])
		_taken.append([-at, footprint])
		placed += 1
		var degrees := _random.randf() * 360.0
		match kind:
			"wall":
				var heights := []
				for i in blocks:
					heights.append(_random.randf_range(0.8, 2.6))
				_wall(at, degrees, heights)
			"crates":
				_crate(at, 0.0, 1.4, degrees)
				_crate(at + Vector2.from_angle(deg_to_rad(-degrees)) * 1.35, 0.0, 1.1, degrees + 25.0)
				_crate(at, 1.4, 0.9, degrees + 40.0)
			"boulder":
				_boulder(at, 1.3 * size)
			"tree":
				_tree(at, size, true)
			"cactus":
				_cactus(at, size, degrees)
			"pillar":
				_pillar(at, size, degrees)
			"spike":
				_spike(at, size)
			"ruin":
				_ruin(at, degrees)


## Room for a piece and its twin, clear of each other, of other cover and of
## everywhere someone starts.
func _fits(at: Vector2, footprint: float) -> bool:
	if at.length() < footprint + PASSAGE / 2.0:
		return false
	for other: Array in _taken:
		if at.distance_to(other[0]) < footprint + other[1] + PASSAGE:
			return false
	for spot: Vector2 in HERO_SPOTS + keep_clear:
		if minf(at.distance_to(spot), at.distance_to(-spot)) < footprint + 1.5:
			return false
	return true


func _add_outer_ring() -> void:
	# Rocks just outside the edge. Solid, so the camera cannot go inside them.
	for i in 27:
		var angle := PI * i / 27.0
		var at := Vector2.from_angle(angle) * _random.randf_range(23.3, 23.8)
		_boulder(at, _random.randf_range(0.8, 1.3))

	# Scenery further out, beyond the camera's reach.
	for i in 22:
		var angle := PI * (i + _random.randf_range(-0.3, 0.3)) / 22.0
		var at := Vector2.from_angle(angle) * _random.randf_range(29.0, 35.0)
		var size := _random.randf_range(1.0, 1.5)
		_scenery(at, size)
	if biome == "brimstone":
		_add_peaks()


## What stands beyond the edge of an outdoor map.
func _scenery(at: Vector2, size: float) -> void:
	match biome:
		"desert":
			_cactus(at, size, _random.randf() * 360.0)
		"brimstone":
			# Ragged clumps of obsidian, no two the same height.
			for i in 3:
				_spike(at + Vector2.from_angle(_random.randf() * TAU) * i,
						size * _random.randf_range(0.5, 2.0) / (1.0 + 0.4 * i))
		_:
			_tree(at, size, false)


## Volcanic peaks on the skyline, low enough that the 20 degree sun clears them.
func _add_peaks() -> void:
	# Unlit, so the blue fill does not turn them grey. The haze still fades them.
	var dark := _material(Color(0.13, 0.055, 0.05))
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 9:
		var at := Vector2.from_angle(PI * (i + _random.randf_range(-0.3, 0.3)) / 9.0) \
				* _random.randf_range(150.0, 230.0)
		var peak := CylinderMesh.new()
		peak.height = at.length() * _random.randf_range(0.12, 0.25)
		peak.bottom_radius = peak.height * _random.randf_range(1.2, 1.9)
		peak.top_radius = peak.bottom_radius * 0.12
		peak.radial_segments = 11
		_add_pair(peak, null, dark, at, peak.height / 2.0 - 1.0, 0.0, false)


## Walls, ceiling and lamps.
func _add_room() -> void:
	const SIDES := 48
	var size := Vector3(TAU * WALL_DISTANCE / SIDES + 0.15, CEILING_HEIGHT, 1.5)
	for i in SIDES / 2:
		var angle := TAU * i / SIDES
		var at := Vector2.from_angle(angle) * (WALL_DISTANCE + _random.randf_range(0.0, 0.3))
		var material := _rock if i % 4 == 0 else _stone
		_add_pair(_box_mesh(size), _box_shape(size), material,
				at, CEILING_HEIGHT / 2.0 - 0.5, 90.0 - rad_to_deg(angle), false)

	var roof := Vector3(52.0, 1.0, 52.0)
	_add_body(_box_mesh(roof), _box_shape(roof), _rock,
			Transform3D(Basis.IDENTITY, Vector3(0, CEILING_HEIGHT + 0.5, 0)), false)

	var flame := _glowing(_look.light)
	var bulb := SphereMesh.new()
	bulb.radius = 0.25
	bulb.height = 0.7
	for i in 5:
		var at := Vector2.from_angle(PI * (i + 0.5) / 5.0) * (WALL_DISTANCE - 1.0)
		_add_pair(bulb, null, flame, at, 3.6, 0.0, false)
		for spot: Vector2 in [at * 0.95, -at * 0.95]:
			var lamp := OmniLight3D.new()
			lamp.light_color = _look.light
			lamp.light_energy = 2.5
			lamp.omni_range = 16.0
			lamp.position = Vector3(spot.x, height_at(spot.x, spot.y) + 3.8, spot.y)
			add_child(lamp)


## Glowing cracks and pools. For show only: they do no damage.
func _add_lava() -> void:
	var lava := _glowing(Color(1.0, 0.32, 0.03))
	for i in 14:
		var at := Vector2.from_angle(_random.randf() * PI) * _random.randf_range(3.0, 20.0)
		var crack := _box_mesh(Vector3(_random.randf_range(0.8, 2.5), 0.06, 0.12))
		_add_pair(crack, null, lava, at, 0.03, _random.randf() * 360.0, false)
	for i in 7:
		var at := Vector2.from_angle(PI * i / 7.0) * _random.randf_range(20.0, 21.0)
		var pool := CylinderMesh.new()
		pool.top_radius = _random.randf_range(0.5, 1.0)
		pool.bottom_radius = pool.top_radius
		pool.height = 0.08
		_add_pair(pool, null, lava, at, 0.02, 0.0, false)
	# Stalactites, high above the fight
	for i in 16:
		var at := Vector2.from_angle(_random.randf() * PI) * _random.randf_range(6.0, 21.0)
		var cone := CylinderMesh.new()
		cone.top_radius = _random.randf_range(0.4, 1.0)
		cone.bottom_radius = 0.0
		cone.height = _random.randf_range(1.0, 2.5)
		_add_pair(cone, null, _rock, at,
				CEILING_HEIGHT - cone.height / 2.0 - height_at(at.x, at.y), 0.0, false)


## Each of the helpers below places an object and its twin.
func _wall(centre: Vector2, degrees: float, heights: Array) -> void:
	var step := Vector2.from_angle(deg_to_rad(-degrees)) * 1.2
	for i in heights.size():
		var at := centre + step * (i - (heights.size() - 1) / 2.0)
		var height: float = heights[i]
		var size := Vector3(1.2, height + 0.4, 0.7)
		# Sunk so no gap shows on a slope.
		_add_pair(_box_mesh(size), _box_shape(size), _stone,
				at, size.y / 2.0 - 0.4, degrees)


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


## Only the trunk is solid, so shots and fighters pass under the branches.
func _tree(at: Vector2, size: float, solid: bool) -> void:
	if solid:
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.3 * size
		trunk.bottom_radius = 0.45 * size
		trunk.height = 3.0 * size
		_add_pair(null, trunk.create_convex_shape(), null, at, 1.4 * size, 0.0)
	# Picked from the spot, not from _random, so the layout of a seed is unchanged.
	var pick := absi(hash(Vector2i((at * 10.0).round())))
	var snowy := biome == "snow"
	var species := "pine" if snowy or pick % 4 == 0 else "broadleaf"
	_add_pair(Trees.mesh(species, pick / 4 % Trees.VARIANTS, snowy), null, null,
			at, 0.0, float(pick % 360), true, size)


func _cactus(at: Vector2, size: float, degrees: float) -> void:
	var stem := CylinderMesh.new()
	stem.top_radius = 0.4 * size
	stem.bottom_radius = 0.5 * size
	stem.height = 3.2 * size
	_add_pair(stem, stem.create_convex_shape(), _plant, at, 1.5 * size, degrees)
	var arm := _box_mesh(Vector3(1.7, 0.3, 0.3) * size)
	_add_pair(arm, null, _plant, at, 1.8 * size, degrees)
	var tip := _box_mesh(Vector3(0.3, 0.9, 0.3) * size)
	var out := Vector2.from_angle(deg_to_rad(-degrees)) * 0.7 * size
	_add_pair(tip, null, _plant, at + out, 2.3 * size, degrees)
	_add_pair(tip, null, _plant, at - out, 2.3 * size, degrees)


func _pillar(at: Vector2, size: float, degrees: float) -> void:
	var height := 4.5 * size
	var column := CylinderMesh.new()
	column.top_radius = 0.65
	column.bottom_radius = 0.75
	column.height = height
	column.radial_segments = 8
	_add_pair(column, column.create_convex_shape(), _stone, at, height / 2.0 - 0.3, degrees)
	var cap := _box_mesh(Vector3(1.6, 0.35, 1.6))
	_add_pair(cap, null, _rock, at, height - 0.3, degrees)


## Broken masonry under snow: an archway, a tower corner or fallen columns.
func _ruin(at: Vector2, degrees: float) -> void:
	# Picked from the spot, so that host, guest and both twins agree.
	var variant := absi(hash(Vector2i((at * 10.0).round()))) % Ruins.VARIANTS
	var ruin: Dictionary = Ruins.build(variant, _stone)
	var ground := height_at(at.x, at.y)
	for solid: Array in ruin.solids:
		var part: Transform3D = solid[1]
		var spot := at + Vector2(part.origin.x, part.origin.z).rotated(-deg_to_rad(degrees))
		# Level with the middle of the ruin, whatever the slope under this part.
		_add_pair(null, solid[0], null, spot,
				part.origin.y + ground - height_at(spot.x, spot.y),
				degrees + rad_to_deg(part.basis.get_euler().y))
	_add_pair(ruin.mesh, null, null, at, 0.0, degrees)


## Obsidian in the lava cavern.
func _spike(at: Vector2, size: float) -> void:
	var spike := CylinderMesh.new()
	spike.top_radius = 0.05
	spike.bottom_radius = 0.9 * size
	spike.height = 3.4 * size
	spike.radial_segments = 5
	_add_pair(spike, spike.create_convex_shape(), _trim, at, 1.5 * size, at.y * 53.0)


func _add_pair(mesh: Mesh, shape: Shape3D, material: Material,
		at: Vector2, lift: float, degrees: float, shadow := true, scale := 1.0) -> void:
	for turn: int in [0, 1]:
		var spot := at if turn == 0 else -at
		var place := Vector3(spot.x, height_at(spot.x, spot.y) + lift, spot.y)
		var basis := Basis(Vector3.UP, deg_to_rad(degrees + 180.0 * turn))
		_add_body(mesh, shape, material,
				Transform3D(basis.scaled(Vector3.ONE * scale), place), shadow)


## Adds a visible mesh, with collision if a shape is given.
func _add_body(mesh: Mesh, shape: Shape3D, material: Material, where: Transform3D,
		shadow := true) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	if not shadow:  # or the room would shut the fill light out
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


## art is [texture name, metres per repeat, tint]. The texture is projected
## from world space, so meshes of any size match and need no UVs of their own.
static func _textured(art: Array, fallback: Color) -> StandardMaterial3D:
	if not ResourceLoader.exists(TEXTURES % [art[0], "diff"]):
		return _material(fallback)
	var material := _material(art[2])
	material.albedo_texture = load(TEXTURES % [art[0], "diff"])
	material.normal_enabled = true
	material.normal_texture = load(TEXTURES % [art[0], "nor_gl"])
	material.roughness = 1.0
	material.roughness_texture = load(TEXTURES % [art[0], "rough"])
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE / float(art[1])
	return material


static func _glowing(colour: Color) -> StandardMaterial3D:
	var material := _material(colour)
	material.emission_enabled = true
	material.emission = colour
	material.emission_energy_multiplier = 2.0
	return material
