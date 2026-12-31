extends "res://scripts/arena.gd"
## Open country for exploration battles: much larger than an arena and the same
## on no two sides. Rolling ground, scattered groves and ruins, enemy camps well
## away from where the player starts, trails that patrols walk, rings of rocks
## where ambushes lie and a spot for the red portal. Built from a biome and a seed.
##
## It reuses the arena's props. _add_pair is replaced so that each is placed
## once instead of being mirrored.

const OUTDOOR_RADIUS := 70.0
const INDOOR_RADIUS := 60.0   # a great cavern or hall
const CELL := 2.0             # ground mesh spacing
const START_CLEAR := 7.0
const CAMP_CLEAR := 7.0       # level ground around each fire
const CAMP_DISTANCE := 38.0   # least distance from the start to any camp
const CAMP_SPACING := 30.0    # wanted distance between camps
const CLUSTERS := 55
const HIDDEN_CHESTS := 2      # out in the country, besides one at each camp
const PATROL_REACH := 13.0    # from the middle of a patrol's loop to its corners
const TRAIL_CLEAR := 2.5      # no cover this near a trail, so patrols do not snag
const AMBUSH_CLEAR := 13.0    # no scattered cover this near an ambush
const AMBUSH_ROCKS := 11.5    # how far out its ring of rocks stands
const ROCKS_PER_AMBUSH := 5
const PORTAL_DISTANCE := 30.0 # least distance from the start to the portal
const PORTAL_CLEAR := 5.0     # level ground around it, free of cover

# Set before adding to the scene, along with biome and layout_seed.
var camp_count := 3
var patrol_count := 0
var ambush_count := 0

# Filled in while building.
var start := Vector2.ZERO
var camps: Array[Vector2] = []  # nearest to the start first
var routes: Array[PackedVector2Array] = []  # each patrol's loop of corners
var ambushes: Array[Vector2] = []
var ambush_rocks: Array = []  # per ambush, a PackedVector2Array
var chest_spots: Array[Vector2] = []
var portal_spot := Vector2.ZERO


func _ready() -> void:
	_prepare()
	play_radius = INDOOR_RADIUS if _look.indoor else OUTDOOR_RADIUS
	_shape_land()  # first: everything else sits on the ground
	_add_environment()
	_add_haze()
	_add_ground()
	for camp in camps:
		_add_camp(camp)
	for spot in ambushes:
		_add_ambush_rocks(spot)
	_scatter_cover()
	_hide_chests()
	if _look.indoor:
		_add_cavern()
	else:
		_add_border()


## Picks the start, camps, trails and ambushes, then levels the ground where
## needed.
func _shape_land() -> void:
	_hills.clear()
	_flats.clear()
	_noise = FastNoiseLite.new()
	_noise.seed = layout_seed
	_noise.frequency = 0.028
	_noise.fractal_octaves = 2
	_noise_height = 2.5 if _look.indoor else 5.0

	# The player enters from a random edge.
	start = Vector2.from_angle(_random.randf() * TAU) * (play_radius - 9.0)
	var spacing := CAMP_SPACING
	while camps.size() < camp_count:
		var found := false
		for attempt in 200:
			var at := Vector2.from_angle(_random.randf() * TAU) \
					* sqrt(_random.randf()) * (play_radius - 11.0)
			if at.distance_to(start) < CAMP_DISTANCE:
				continue
			if camps.any(func(other: Vector2) -> bool: return at.distance_to(other) < spacing):
				continue
			camps.append(at)
			found = true
			break
		if not found:
			spacing *= 0.85  # crowded: allow them a little closer
	camps.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(start) < b.distance_squared_to(start))
	_plan_patrols()
	_plan_ambushes()
	_plan_portal()

	# Levels are read before any flat exists, so each keeps the land's own height.
	var flats := [[start, START_CLEAR, _noise.get_noise_2d(start.x, start.y) * _noise_height]]
	for camp in camps:
		flats.append([camp, CAMP_CLEAR, _noise.get_noise_2d(camp.x, camp.y) * _noise_height])
	for spot in ambushes:
		flats.append([spot, CAMP_CLEAR, _noise.get_noise_2d(spot.x, spot.y) * _noise_height])
	flats.append([portal_spot, PORTAL_CLEAR,
			_noise.get_noise_2d(portal_spot.x, portal_spot.y) * _noise_height])
	_flats.assign(flats)


## Triangular loops which keep away from the start, the camps and each other.
## The distances shrink if the country is too crowded to fit them.
func _plan_patrols() -> void:
	var middles: Array[Vector2] = []
	while routes.size() < patrol_count:
		var slack := 1.0
		var middle := Vector2.ZERO
		var route := PackedVector2Array()
		for attempt in 1500:
			if attempt % 100 == 99:
				slack *= 0.9
			middle = Vector2.from_angle(_random.randf() * TAU) \
					* sqrt(_random.randf()) * (play_radius - PATROL_REACH - 6.0)
			var turn := _random.randf() * TAU
			route = PackedVector2Array()
			for i in 3:
				route.append(middle + Vector2.from_angle(turn + i * TAU / 3.0) * PATROL_REACH)
			if middles.all(func(m: Vector2) -> bool: return m.distance_to(middle) >= 30.0 * slack) \
					and _from_route(start, route) >= 24.0 * slack \
					and camps.all(func(c: Vector2) -> bool:
						return _from_route(c, route) >= 12.0 * slack):
				break
		middles.append(middle)
		routes.append(route)


## Ambushes lie on the way from the start to a camp, so they get walked into.
func _plan_ambushes() -> void:
	while ambushes.size() < ambush_count:
		var slack := 1.0
		var at := Vector2.ZERO
		for attempt in 1500:
			if attempt % 100 == 99:
				slack *= 0.9
			var camp: Vector2 = camps[_random.randi() % camps.size()]
			var way := camp - start
			at = start + way * _random.randf_range(0.35, 0.7) \
					+ way.orthogonal().normalized() * _random.randf_range(-7.0, 7.0)
			if at.length() <= play_radius - AMBUSH_ROCKS - 2.0 \
					and at.distance_to(start) >= 20.0 * slack \
					and camps.all(func(c: Vector2) -> bool: return at.distance_to(c) >= 20.0 * slack) \
					and ambushes.all(func(a: Vector2) -> bool: return at.distance_to(a) >= 24.0 * slack) \
					and routes.all(func(r: PackedVector2Array) -> bool:
						return _from_route(at, r) >= 14.0 * slack):
				break
		ambushes.append(at)


## Anywhere away from the start and clear of the enemy's ground.
func _plan_portal() -> void:
	var slack := 1.0
	for attempt in 1500:
		if attempt % 100 == 99:
			slack *= 0.9
		portal_spot = Vector2.from_angle(_random.randf() * TAU) \
				* sqrt(_random.randf()) * (play_radius - 8.0)
		if portal_spot.distance_to(start) >= PORTAL_DISTANCE * slack \
				and camps.all(func(c: Vector2) -> bool:
					return portal_spot.distance_to(c) >= 14.0 * slack) \
				and ambushes.all(func(a: Vector2) -> bool:
					return portal_spot.distance_to(a) >= 16.0 * slack) \
				and routes.all(func(r: PackedVector2Array) -> bool:
					return _from_route(portal_spot, r) >= 6.0 * slack):
			return


## How near a point is to any part of a patrol's loop.
func _from_route(at: Vector2, route: PackedVector2Array) -> float:
	var nearest := INF
	for i in route.size():
		var on := Geometry2D.get_closest_point_to_segment(at, route[i], route[(i + 1) % route.size()])
		nearest = minf(nearest, at.distance_to(on))
	return nearest


## Boulders for an ambush to step out from: the one sign that it is there.
func _add_ambush_rocks(at: Vector2) -> void:
	var rocks := PackedVector2Array()
	var turn := _random.randf() * TAU
	for i in ROCKS_PER_AMBUSH:
		var spot := at + Vector2.from_angle(turn + i * TAU / ROCKS_PER_AMBUSH) * AMBUSH_ROCKS
		rocks.append(spot)
		# A trail squeezed in close by stays clear.
		if routes.all(func(r: PackedVector2Array) -> bool:
				return _from_route(spot, r) > TRAIL_CLEAR + 1.5):
			_boulder(spot, 1.5)
			_taken.append([spot, 1.6])
	ambush_rocks.append(rocks)


## Distance haze, so that what lies ahead shows itself as you approach.
func _add_haze() -> void:
	_environment.fog_enabled = true
	_environment.fog_density = 0.012 if _look.indoor else 0.018
	if _look.indoor:
		_environment.ambient_light_energy = 1.4  # lamps are far apart in here
	_environment.fog_sky_affect = 0.3
	_environment.fog_light_color = Color(0.06, 0.03, 0.04) if _look.indoor \
			else Color(0.6, 0.66, 0.74)


func _add_ground() -> void:
	var half := play_radius + 24.0
	var cells := int(half * 2.0 / CELL)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in cells + 1:
		for ix in cells + 1:
			var x := ix * CELL - half
			var z := iz * CELL - half
			surface.add_vertex(Vector3(x, height_at(x, z), z))
	for iz in cells:
		for ix in cells:
			var corner := iz * (cells + 1) + ix
			var below := corner + cells + 1
			# Wound clockwise when seen from above.
			for index: int in [corner, corner + 1, below, corner + 1, below + 1, below]:
				surface.add_index(index)
	surface.generate_normals()
	var mesh := surface.commit()
	_add_body(mesh, mesh.create_trimesh_shape(), _ground, Transform3D.IDENTITY)


## A fire and some stores mark where a band has settled.
func _add_camp(at: Vector2) -> void:
	var flame := CylinderMesh.new()
	flame.top_radius = 0.0
	flame.bottom_radius = 0.45
	flame.height = 1.2
	var fire := Color(1.0, 0.45, 0.08)
	_add_pair(flame, null, _glowing(fire), at, 0.6, 0.0, false)
	var lamp := OmniLight3D.new()
	lamp.light_color = fire
	lamp.light_energy = 2.5
	lamp.omni_range = 12.0
	lamp.position = Vector3(at.x, height_at(at.x, at.y) + 1.6, at.y)
	add_child(lamp)
	var angle := _random.randf() * TAU
	for i in 3:
		var spot := at + Vector2.from_angle(angle + i * TAU / 3.0) * 4.5
		_crate(spot, 0.0, _random.randf_range(0.7, 1.1), _random.randf() * 360.0)
		_taken.append([spot, 0.8])
	# A chest between two of the stores.
	chest_spots.append(at + Vector2.from_angle(angle + TAU / 6.0) * 5.0)


## Chests off the beaten track, clear of cover and well away from the start.
func _hide_chests() -> void:
	var wanted := camp_count + HIDDEN_CHESTS
	for attempt in 500:
		if chest_spots.size() >= wanted:
			return
		var at := Vector2.from_angle(_random.randf() * TAU) \
				* sqrt(_random.randf()) * (play_radius - 6.0)
		if at.distance_to(start) < 20.0 or not _open(at, 1.0) \
				or chest_spots.any(func(other: Vector2) -> bool: return at.distance_to(other) < 18.0):
			continue
		chest_spots.append(at)
		_taken.append([at, 1.0])


## Cover grows in clumps of one kind, which makes groves, rock fields and ruins
## with open ground between them.
func _scatter_cover() -> void:
	var kinds: Array = _look.cover
	for i in CLUSTERS:
		var centre := Vector2.from_angle(_random.randf() * TAU) \
				* sqrt(_random.randf()) * (play_radius - 3.0)
		var kind: String = kinds[_random.randi() % kinds.size()]
		for j in _random.randi_range(1, 5):
			var at := centre + Vector2.from_angle(_random.randf() * TAU) \
					* _random.randf_range(0.0, 7.0)
			_place(kind, at)


func _place(kind: String, at: Vector2) -> void:
	var size := _random.randf_range(0.8, 1.3)
	var blocks := _random.randi_range(2, 5)
	var footprint: float = {"wall": blocks * 0.6, "crates": 1.9, "boulder": 1.4 * size,
			"tree": 0.9, "cactus": 0.9, "pillar": 1.0, "spike": 1.0}[kind]
	if not _open(at, footprint):
		return
	_taken.append([at, footprint])
	var degrees := _random.randf() * 360.0
	match kind:
		"wall":
			var heights := []
			for i in blocks:
				heights.append(_random.randf_range(0.8, 3.2))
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


## Inside the border, clear of the start, camps, ambushes, trails and other
## cover.
func _open(at: Vector2, footprint: float) -> bool:
	if at.length() > play_radius - footprint - 1.0:
		return false
	if at.distance_to(start) < footprint + START_CLEAR:
		return false
	if at.distance_to(portal_spot) < footprint + PORTAL_CLEAR:
		return false
	for camp in camps:
		if at.distance_to(camp) < footprint + CAMP_CLEAR - 1.0:
			return false
	for spot in ambushes:
		if at.distance_to(spot) < footprint + AMBUSH_CLEAR:
			return false
	for route in routes:
		if _from_route(at, route) < footprint + TRAIL_CLEAR:
			return false
	for other: Array in _taken:
		if at.distance_to(other[0]) < footprint + other[1] + PASSAGE:
			return false
	return true


## Outdoors: a broken line of rocks at the edge and scenery beyond it.
func _add_border() -> void:
	var rocks := int(TAU * play_radius / 3.5)
	for i in rocks:
		var at := Vector2.from_angle(TAU * i / rocks) \
				* (play_radius + _random.randf_range(1.3, 2.2))
		_boulder(at, _random.randf_range(1.0, 1.8))
	for i in 70:
		var at := Vector2.from_angle(TAU * (i + _random.randf_range(-0.3, 0.3)) / 70.0) \
				* _random.randf_range(play_radius + 7.0, play_radius + 18.0)
		var size := _random.randf_range(1.1, 1.8)
		if biome == "desert":
			_cactus(at, size, _random.randf() * 360.0)
		else:
			_tree(at, size, false)


## Indoors: walls, a ceiling, lamps, and lava pools where there is lava.
func _add_cavern() -> void:
	var wall_at := play_radius + 1.3
	var sides := int(TAU * wall_at / 3.0)
	var size := Vector3(TAU * wall_at / sides + 0.2, CEILING_HEIGHT + 6.0, 1.5)
	for i in sides:
		var angle := TAU * i / sides
		var at := Vector2.from_angle(angle) * (wall_at + _random.randf_range(0.0, 0.6))
		var material := _rock if i % 4 == 0 else _stone
		var where := Transform3D(Basis(Vector3.UP, deg_to_rad(90.0 - rad_to_deg(angle))),
				Vector3(at.x, CEILING_HEIGHT / 2.0 - 2.0, at.y))
		_add_body(_box_mesh(size), _box_shape(size), material, where, false)

	var roof := Vector3(wall_at * 2.0 + 6.0, 1.0, wall_at * 2.0 + 6.0)
	_add_body(_box_mesh(roof), _box_shape(roof), _rock,
			Transform3D(Basis.IDENTITY, Vector3(0, CEILING_HEIGHT + 0.5, 0)), false)

	# Lamps on a loose grid, so no stretch is left black.
	var step := 24.0
	var reach := int(play_radius / step)
	for ix in range(-reach, reach + 1):
		for iz in range(-reach, reach + 1):
			var at := Vector2(ix, iz) * step \
					+ Vector2(_random.randf_range(-5, 5), _random.randf_range(-5, 5))
			if at.length() > play_radius:
				continue
			var lamp := OmniLight3D.new()
			lamp.light_color = _look.light
			lamp.light_energy = 3.5
			lamp.omni_range = 26.0
			lamp.position = Vector3(at.x, height_at(at.x, at.y) + 5.0, at.y)
			add_child(lamp)

	if biome == "lava":
		var lava := _glowing(Color(1.0, 0.32, 0.03))
		for i in 110:
			var at := Vector2.from_angle(_random.randf() * TAU) \
					* sqrt(_random.randf()) * (play_radius - 2.0)
			var crack := _box_mesh(Vector3(_random.randf_range(0.8, 3.0), 0.12, 0.14))
			_add_pair(crack, null, lava, at, 0.03, _random.randf() * 360.0, false)


## One object, not the arena's mirrored two.
func _add_pair(mesh: Mesh, shape: Shape3D, material: Material,
		at: Vector2, lift: float, degrees: float, shadow := true, scale := 1.0) -> void:
	var place := Vector3(at.x, height_at(at.x, at.y) + lift, at.y)
	var basis := Basis(Vector3.UP, deg_to_rad(degrees))
	_add_body(mesh, shape, material,
			Transform3D(basis.scaled(Vector3.ONE * scale), place), shadow)
