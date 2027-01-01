extends Control
## The painted picture behind a regional map. It is drawn once into a texture
## (see world_map_screen.gd), never every frame.
## The land and sea are a shader; rivers, woods,
## mountains, roads and place markers are drawn over it. It is Locations.WORLD
## large, and all positions and sizes are in those map units. The screen moves
## and zooms the whole picture.

const Locations := preload("res://scripts/world/locations.gd")
const Land := preload("res://scripts/world/world_map.gdshader")

const INK := Color(0.16, 0.11, 0.07)
const PARCHMENT := Color(0.93, 0.85, 0.64)
const COLOURS := {"camp": Color(0.75, 0.55, 0.3), "village": Color(0.45, 0.65, 0.3),
		"city": Color(0.3, 0.5, 0.85), "ruin": Color(0.55, 0.55, 0.55), "dungeon": Color(0.55, 0.2, 0.55),
		"pass": Color(0.7, 0.25, 0.18), "capital": Color(0.85, 0.65, 0.2), "fortress": Color(0.7, 0.08, 0.1)}
## The mainland. The Elven Isles lie off its west coast.
const COAST: Array[Vector2] = [Vector2(1060, 170), Vector2(1400, 90), Vector2(1850, 50),
		Vector2(2350, 100), Vector2(2850, 130), Vector2(3300, 240), Vector2(3480, 560),
		Vector2(3420, 880), Vector2(3530, 1250), Vector2(3430, 1650), Vector2(3240, 1820),
		Vector2(2950, 1850), Vector2(2760, 2060), Vector2(2620, 2260), Vector2(2150, 2350),
		Vector2(1700, 2330), Vector2(1250, 2280), Vector2(990, 2080), Vector2(1110, 1800),
		Vector2(1060, 1500), Vector2(1120, 1260), Vector2(1070, 1100), Vector2(1150, 840),
		Vector2(990, 620), Vector2(940, 360)]
## The islands: x, y of the middle, then half width and half height.
const ISLES: Array[Vector4] = [
	Vector4(880, 1215, 135, 115), Vector4(700, 945, 150, 115), Vector4(690, 1485, 150, 120),
	Vector4(440, 715, 155, 125), Vector4(480, 1185, 140, 120), Vector4(450, 1715, 165, 125),
	Vector4(245, 1370, 185, 210), Vector4(210, 960, 80, 60), Vector4(790, 690, 60, 45),
	Vector4(780, 1760, 70, 55), Vector4(240, 1960, 95, 70), Vector4(640, 2040, 60, 45),
	Vector4(230, 430, 90, 65),
]
const RIVERS := [
	# East, through Aldermere to the sea.
	[Vector2(2620, 690), Vector2(2760, 820), Vector2(2730, 1060), Vector2(2930, 1290),
			Vector2(2960, 1470), Vector2(3250, 1660), Vector2(3450, 1680)],
	[Vector2(3190, 690), Vector2(3170, 920), Vector2(2930, 1060), Vector2(2730, 1060)],
	# North, off the snows.
	[Vector2(2240, 640), Vector2(2120, 520), Vector2(2290, 420), Vector2(2520, 250), Vector2(2560, 105)],
	[Vector2(1420, 620), Vector2(1350, 450), Vector2(1120, 400), Vector2(945, 370)],
]
const LAVA := [
	[Vector2(1770, 1090), Vector2(1760, 1000), Vector2(1830, 880), Vector2(1700, 800), Vector2(1560, 760)],
	[Vector2(1900, 1200), Vector2(1990, 1200), Vector2(2110, 1180), Vector2(2130, 1380),
			Vector2(2090, 1600), Vector2(2180, 1720)],
	[Vector2(1700, 1220), Vector2(1610, 1220), Vector2(1550, 1290), Vector2(1580, 1430),
			Vector2(1590, 1650), Vector2(1470, 1720)],
]
## Each lake or oasis: centre, half size, frozen.
const LAKES := [
	[Vector2(2120, 490), Vector2(90, 45), true], [Vector2(2740, 1065), Vector2(55, 30), false],
	[Vector2(1270, 2085), Vector2(45, 24), false], [Vector2(2060, 2155), Vector2(55, 28), false],
]
## Each wood: centre, radius, trees, kind.
const WOODS := [
	# Aldermere
	[Vector2(2700, 850), Vector2(160, 170), 90, "oak"], [Vector2(2900, 680), Vector2(200, 130), 90, "pine"],
	[Vector2(2930, 1330), Vector2(230, 190), 150, "oak"], [Vector2(3230, 1500), Vector2(190, 200), 120, "oak"],
	[Vector2(3280, 760), Vector2(150, 180), 80, "oak"], [Vector2(2660, 1590), Vector2(200, 170), 100, "oak"],
	[Vector2(3340, 1100), Vector2(110, 140), 40, "oak"], [Vector2(2950, 1760), Vector2(220, 80), 50, "oak"],
	# The north
	[Vector2(1300, 520), Vector2(210, 140), 80, "snow"], [Vector2(1570, 250), Vector2(210, 110), 60, "snow"],
	[Vector2(2480, 520), Vector2(220, 150), 80, "snow"], [Vector2(2900, 330), Vector2(280, 140), 90, "snow"],
	[Vector2(1170, 210), Vector2(150, 110), 40, "snow"],
	# Demon Mountain
	[Vector2(1620, 1050), Vector2(200, 130), 30, "dead"], [Vector2(2080, 1400), Vector2(230, 170), 35, "dead"],
	[Vector2(1500, 1450), Vector2(200, 150), 30, "dead"], [Vector2(2150, 1030), Vector2(170, 120), 22, "dead"],
	[Vector2(1830, 1360), Vector2(100, 60), 8, "dead"],
	# The wildlands
	[Vector2(1480, 2180), Vector2(240, 90), 28, "cactus"], [Vector2(2320, 1930), Vector2(240, 110), 30, "cactus"],
	[Vector2(1300, 1870), Vector2(180, 130), 24, "cactus"], [Vector2(2560, 2130), Vector2(150, 110), 14, "cactus"],
	[Vector2(2060, 2165), Vector2(110, 60), 10, "palm"], [Vector2(1270, 2095), Vector2(90, 50), 8, "palm"],
]
## Mountain ranges outside Demon Mountain: x, y and size.
const PEAKS: Array[Vector3] = [
	Vector3(1080, 560, 1.3), Vector3(1130, 630, 1.8), Vector3(1230, 660, 1.5), Vector3(1340, 690, 1.2),
	Vector3(2560, 340, 1.4), Vector3(2640, 300, 2.0), Vector3(2740, 350, 1.5), Vector3(2850, 210, 1.2),
	Vector3(3010, 500, 1.3), Vector3(3100, 470, 1.9), Vector3(3200, 520, 1.4), Vector3(3290, 470, 1.1),
	Vector3(2560, 1850, 1.2), Vector3(2650, 1890, 1.6), Vector3(2740, 1850, 1.1),
	Vector3(1180, 1730, 1.0), Vector3(1250, 1700, 1.4), Vector3(900, 1170, 0.5), Vector3(230, 1260, 0.9),
]
## Demon Mountain is a ring of ranges round the fortress, open at the four passes.
const RING_CENTRE := Vector2(1800, 1200)
const RING := Vector2(620, 485)
## Realms: id, name, where the name sits on the world map.
const REGIONS := [
	["demon", "DEMON MOUNTAIN", Vector2(1800, 1200)], ["aldermere", "KINGDOM OF ALDERMERE", Vector2(2950, 1250)],
	["isles", "THE ELVEN ISLES", Vector2(470, 450)], ["coalition", "COALITION OF MAGES", Vector2(1900, 400)],
	["wildlands", "BARBARIAN WILDLANDS", Vector2(1800, 2060)],
]

## The part of the map being painted, and the realm whose places are marked.
var area := Rect2(Vector2.ZERO, Locations.WORLD)
var realm := "demon"
var _road_cells := {}  # grid cell -> road points in it
var _land: ColorRect
var _ink: Control


func _ready() -> void:
	size = Locations.WORLD
	_land = ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = Land
	# The shader works in units of 648 map units, so its grain matches the ink.
	var coast := PackedVector2Array()
	for point in COAST:
		coast.append(point / 648.0)
	var isles := PackedVector4Array()
	for isle in ISLES:
		isles.append(isle / 648.0)
	material.set_shader_parameter("coast", coast)
	material.set_shader_parameter("coast_points", coast.size())
	material.set_shader_parameter("isles", isles)
	material.set_shader_parameter("isle_count", isles.size())
	material.set_shader_parameter("world", Locations.WORLD / 648.0)
	_land.material = material
	_ink = Control.new()
	_ink.draw.connect(_draw_ink)
	for layer: Control in [_land, _ink]:
		layer.size = Locations.WORLD
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)


func _draw_ink() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # the same map every time
	var roads := _roads(Locations.ROADS, 0.1)
	var routes := _roads(Locations.SEA_ROUTES, 0.14)
	_draw_sea(rng)
	_draw_rivers(RIVERS, Color(0.27, 0.53, 0.66), Color(0.12, 0.22, 0.26))
	_draw_rivers(LAVA, Color(1.0, 0.48, 0.08), Color(0.35, 0.06, 0.03))
	for lake: Array in LAKES:
		_draw_lake(lake[0], lake[1], lake[2])
	_draw_dunes(rng)
	for road: PackedVector2Array in roads:
		_ink.draw_polyline(road, Color(PARCHMENT, 0.6), 6.0, true)
		for i in range(0, road.size() - 1, 2):
			_ink.draw_line(road[i], road[i + 1], Color(0.36, 0.2, 0.09), 3.0, true)
	for route: PackedVector2Array in routes:
		for i in range(0, route.size() - 1, 2):
			_ink.draw_line(route[i], route[i + 1], Color(PARCHMENT, 0.85), 3.0, true)
	_draw_scenery(rng, roads)
	for place in Locations.ALL:
		if place.get("realm", "demon") == realm:
			_draw_marker(place)


## A smooth line through the points, with small wiggles.
func _curve(points: Array, wiggle: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	var last := points.size() - 1
	for i in last:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var before: Vector2 = points[maxi(i - 1, 0)]
		var after: Vector2 = points[mini(i + 2, last)]
		var steps := maxi(14, int(a.distance_to(b) / 10.0) / 2 * 2)
		for step in steps:
			var t := float(step) / steps
			var at := a.cubic_interpolate(b, before, after, t)
			var across := (b - a).normalized().orthogonal()
			line.append(at + across * sin(t * TAU * 2.0) * sin(t * PI) * wiggle)
	line.append(points[last])
	return line


func _roads(links: Array, bow: float) -> Array:
	var roads := []
	for i in links.size():
		var from: Vector2 = Locations.find(links[i][0]).at
		var to: Vector2 = Locations.find(links[i][1]).at
		var bend := (to - from).orthogonal() * (bow if i % 2 == 0 else -bow)
		roads.append(_curve([from, from.lerp(to, 0.5) + bend, to], 3.0))
	return roads


func _draw_sea(rng: RandomNumberGenerator) -> void:
	var foam := Color(0.85, 0.93, 0.95, 0.45)
	var placed := 0
	for attempt in 600:
		if placed >= 70:
			break
		var at := Vector2(rng.randf_range(60, Locations.WORLD.x - 60), rng.randf_range(60, Locations.WORLD.y - 60))
		if _on_land(at, 70.0):
			continue
		placed += 1
		for i in 3:
			var p := at + Vector2(rng.randf_range(-22, 22), i * 8 - 8)
			_ink.draw_arc(p, 6.0, PI * 1.15, PI * 1.85, 8, foam, 1.5, true)
			_ink.draw_arc(p + Vector2(10, 0), 6.0, PI * 1.15, PI * 1.85, 8, foam, 1.5, true)


## Whether a spot is on the mainland or an isle, or within margin of one.
func _on_land(p: Vector2, margin := 0.0) -> bool:
	for isle in ISLES:
		if ((p - Vector2(isle.x, isle.y)) / (Vector2(isle.z, isle.w) + Vector2.ONE * margin)).length() < 1.0:
			return true
	if Geometry2D.is_point_in_polygon(p, PackedVector2Array(COAST)):
		return true
	for i in COAST.size():
		if margin > 0.0 and p.distance_to(
				Geometry2D.get_closest_point_to_segment(p, COAST[i - 1], COAST[i])) < margin:
			return true
	return false


func _draw_rivers(paths: Array, water: Color, bank: Color) -> void:
	var lines := paths.map(func(r: Array) -> PackedVector2Array: return _curve(r, 10.0))
	for pass_index in 2:  # all the banks first, so that joins stay clean
		var colour := bank if pass_index == 0 else water
		var extra := 3.0 if pass_index == 0 else 0.0
		for line: PackedVector2Array in lines:
			for i in line.size() - 1:  # wider towards the mouth
				var width := lerpf(2.5, 10.0, float(i) / line.size()) + extra
				_ink.draw_line(line[i], line[i + 1], colour, width, true)
				_ink.draw_circle(line[i + 1], width * 0.5, colour)


func _draw_lake(at: Vector2, reach_by: Vector2, frozen: bool) -> void:
	var lake := PackedVector2Array()
	for i in 24:
		var angle := TAU * i / 24.0
		var reach := 1.0 + 0.2 * sin(angle * 3.0) + 0.12 * cos(angle * 5.0)
		lake.append(at + Vector2(cos(angle), sin(angle)) * reach_by * reach)
	_ink.draw_colored_polygon(lake, Color(0.68, 0.84, 0.92) if frozen else Color(0.27, 0.53, 0.66))
	lake.append(lake[0])
	_ink.draw_polyline(lake, Color(0.12, 0.22, 0.26), 2.0, true)


func _draw_dunes(rng: RandomNumberGenerator) -> void:
	for i in 260:
		var p := Vector2(rng.randf_range(1080, 2800), rng.randf_range(1840, 2290))
		if _on_land(p) and not _near_place(p, 55.0):
			_ink.draw_arc(p, rng.randf_range(9, 18), PI * 1.2, PI * 1.8, 10,
					Color(0.55, 0.38, 0.18, 0.75), 2.0, true)


func _near_place(p: Vector2, distance: float) -> bool:
	for place in Locations.ALL:
		# The marker and the name under it.
		var at: Vector2 = place.at
		if p.distance_to(at) < distance or p.distance_to(at + Vector2(0, distance * 0.8)) < distance:
			return true
	return false


## Road points are sorted into a grid, so that only nearby ones are measured.
## "distance" must be no more than CELL.
const CELL := 48.0


func _near_road(p: Vector2, distance: float) -> bool:
	var cell := Vector2i((p / CELL).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for q: Vector2 in _road_cells.get(cell + Vector2i(x, y), []):
				if q.distance_to(p) < distance:
					return true
	return false


## Mountains and trees together, drawn from north to south so that they overlap rightly.
func _draw_scenery(rng: RandomNumberGenerator, roads: Array) -> void:
	var things := []  # [position, kind, size]
	for road: PackedVector2Array in roads:
		for q in road:
			var cell := Vector2i((q / CELL).floor())
			if not _road_cells.has(cell):
				_road_cells[cell] = []
			_road_cells[cell].append(q)
	for peak in PEAKS:
		things.append([Vector2(peak.x, peak.y), "peak", peak.z])
	# The ring of Demon Mountain, two rows deep.
	for row in 2:
		var count := 62 + row * 10
		for i in count:
			var angle := TAU * (i + 0.5 * row) / count
			var p := RING_CENTRE + Vector2(cos(angle), sin(angle)) * RING * (1.0 + 0.12 * row)
			p += Vector2(rng.randf_range(-22, 22), rng.randf_range(-18, 18))
			var k := rng.randf_range(0.9, 1.7)
			if not _near_place(p, 60.0) and not _near_road(p, 48.0):
				things.append([p, "ash_peak", k])
	# The mountain itself, behind the fortress.
	for peak: Vector3 in [Vector3(1730, 1145, 2.4), Vector3(1875, 1150, 2.2), Vector3(1800, 1165, 4.2)]:
		things.append([Vector2(peak.x, peak.y), "ash_peak", peak.z])
	var trees := func(centre: Vector2, radius: Vector2, count: int, kind: String) -> void:
		var placed := 0
		for attempt in count * 3:
			if placed >= count:
				break
			var offset := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf())
			var p := centre + offset * radius
			if not _on_land(p) or _near_place(p, 48.0) or _near_road(p, 12.0):
				continue
			things.append([p, kind, rng.randf_range(1.0, 1.5)])
			placed += 1
	for wood: Array in WOODS:
		trees.call(wood[0], wood[1], wood[2], wood[3])
	for isle in ISLES:
		trees.call(Vector2(isle.x, isle.y), Vector2(isle.z, isle.w) * 0.8, int(isle.z * isle.w / 550.0), "palm")
	things.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	var seen := area.grow(100.0)
	for thing: Array in things:
		if not seen.has_point(thing[0]):
			continue
		if thing[1] in ["peak", "ash_peak"]:
			_draw_peak(thing[0], thing[2], thing[1] == "ash_peak")
		else:
			_draw_tree(thing[0], thing[1], thing[2])


func _draw_peak(at: Vector2, k: float, volcanic: bool) -> void:
	var top := at + Vector2(0, -30) * k
	var left := at + Vector2(-27, 12) * k
	var right := at + Vector2(27, 12) * k
	var foot := at + Vector2(5, 12) * k
	var rock := Color(0.38, 0.25, 0.22) if volcanic else Color(0.56, 0.49, 0.43)
	_ink.draw_colored_polygon(PackedVector2Array([top, foot, left]), rock.lightened(0.18))
	_ink.draw_colored_polygon(PackedVector2Array([top, right, foot]), rock.darkened(0.35))
	var cap := Color(1.0, 0.5, 0.12) if volcanic else Color(0.96, 0.97, 1.0)
	_ink.draw_colored_polygon(PackedVector2Array([top, top.lerp(right, 0.38),
			at + Vector2(5, -12) * k, top.lerp(foot, 0.5), at + Vector2(-3, -13) * k,
			top.lerp(left, 0.38)]), cap)
	_ink.draw_polyline(PackedVector2Array([left, top, right]), INK, 1.4 * sqrt(k) + 0.2, true)


func _draw_tree(at: Vector2, kind: String, k: float) -> void:
	if kind == "dead":
		for tip: Vector2 in [Vector2(0, -12), Vector2(-5, -10), Vector2(5, -9)]:
			_ink.draw_line(at + Vector2(0, -3) * k, at + tip * k, Color(0.1, 0.07, 0.06), 1.3 * k, true)
		_ink.draw_line(at + Vector2(0, 2) * k, at + Vector2(0, -4) * k, Color(0.1, 0.07, 0.06), 2.0 * k)
		return
	_ink.draw_circle(at + Vector2(3, 2) * k, 4.5 * k, Color(0, 0, 0, 0.25))
	if kind == "cactus":
		var green := Color(0.24, 0.43, 0.22)
		_ink.draw_line(at + Vector2(0, 3) * k, at + Vector2(0, -10) * k, green, 3.0 * k)
		for side: float in [-1.0, 1.0]:
			_ink.draw_polyline(PackedVector2Array([at + Vector2(0, -2 + side) * k,
					at + Vector2(4.5 * side, -2 + side) * k, at + Vector2(4.5 * side, -7 + side) * k]),
					green, 2.0 * k)
		return
	if kind == "palm":
		var crown := at + Vector2(2, -10) * k
		_ink.draw_polyline(PackedVector2Array([at + Vector2(0, 3) * k, at + Vector2(0.2, -4) * k, crown]),
				Color(0.4, 0.26, 0.12), 2.0 * k, true)
		for leaf: Vector2 in [Vector2(-9, 1), Vector2(-6, -5), Vector2(1, -7), Vector2(7, -4), Vector2(9, 2)]:
			_ink.draw_polyline(PackedVector2Array([crown, crown + leaf * Vector2(0.55, 0.8) * k,
					crown + leaf * k]), Color(0.1, 0.42, 0.18), 2.2 * k, true)
		return
	_ink.draw_line(at, at + Vector2(0, 3) * k, Color(0.3, 0.19, 0.1), 2.0 * k)
	if kind == "oak":
		_ink.draw_circle(at + Vector2(0, -3) * k, 6.0 * k, Color(0.14, 0.27, 0.12))
		_ink.draw_circle(at + Vector2(-1.2, -4.2) * k, 4.2 * k, Color(0.27, 0.44, 0.17))
		return
	var leaves := Color(0.12, 0.29, 0.22)
	var tip := at + Vector2(0, -12) * k
	_ink.draw_colored_polygon(PackedVector2Array([tip, at + Vector2(5.5, 0) * k, at + Vector2(-5.5, 0) * k]), leaves)
	_ink.draw_line(tip, at + Vector2(-5.5, 0) * k, leaves.lightened(0.3), 1.0 * k, true)
	if kind == "snow":
		_ink.draw_colored_polygon(PackedVector2Array([tip, at + Vector2(3, -5.5) * k,
				at + Vector2(-3, -5.5) * k]), Color(0.96, 0.97, 1.0))


## A round medallion with a little picture of the place. Places that are not in
## the game yet are faded.
func _draw_marker(place: Dictionary) -> void:
	var at: Vector2 = place.at
	var big := 1.0
	if place.kind == "fortress":
		big = 2.0
	elif place.kind == "capital":
		big = 1.5
	var locked: bool = place.get("locked", false)
	var colour: Color = COLOURS[place.kind].darkened(0.15)
	if locked:
		colour = colour.lerp(Color(0.5, 0.47, 0.42), 0.55)
	_ink.draw_circle(at + Vector2(2, 4) * big, 20.0 * big, Color(0, 0, 0, 0.35))
	_ink.draw_circle(at, 20.0 * big, INK)
	_ink.draw_circle(at, 18.0 * big, PARCHMENT.darkened(0.18) if locked else PARCHMENT)
	_ink.draw_circle(at, 15.0 * big, colour)
	_ink.draw_set_transform(at, 0.0, Vector2.ONE * big)
	var light := Color(0.98, 0.95, 0.85)
	var icon: String = place.get("icon", "")
	if icon == "":
		match place.kind:
			"village":
				icon = "houses"
			"camp":
				icon = "tent"
			"ruin":
				icon = "watchtower"
			"pass":
				icon = "banner"
			_:
				icon = "castle"
		if place.id in ["training", "duel"]:
			icon = place.id
	match icon:
		"training":  # archery target
			for ring: float in [10.0, 6.5, 3.0]:
				_ink.draw_circle(Vector2.ZERO, ring, Color(0.75, 0.15, 0.12) if ring != 6.5 else light)
		"duel":  # crossed swords
			for side: float in [-1.0, 1.0]:
				_ink.draw_line(Vector2(-9 * side, -9), Vector2(6 * side, 6), light, 2.6, true)
				_ink.draw_line(Vector2(2 * side, 8), Vector2(8 * side, 2), INK, 2.4, true)
				_ink.draw_line(Vector2(5 * side, 5), Vector2(9 * side, 9), INK, 2.4, true)
		"houses":
			_shape([-11, 1, -5, -6, 1, 1, -1, 1, -1, 8, -9, 8, -9, 1], light)
			_shape([0, -2, 6, -9, 12, -2, 10, -2, 10, 7, 2, 7, 2, -2], light)
		"watchtower":  # broken tower
			_shape([-6, 10, -5, -7, -2, -4, 0, -10, 3, -5, 6, -6, 6, 10], light)
			_ink.draw_rect(Rect2(-2, 3, 4, 7), INK)
		"crypt":  # gravestone
			_ink.draw_circle(Vector2(0, -3), 7, light)
			_ink.draw_rect(Rect2(-7, -3, 14, 12), light)
			_ink.draw_line(Vector2(0, -6), Vector2(0, 5), INK, 2.0)
			_ink.draw_line(Vector2(-4, -2), Vector2(4, -2), INK, 2.0)
		"tent":
			_shape([-11, 8, 0, -9, 11, 8], light)
			_shape([-3, 8, 0, 0, 3, 8], INK)
		"banner":
			_ink.draw_line(Vector2(-6, 10), Vector2(-6, -10), light, 2.4, true)
			_shape([-5, -10, 10, -6, 2, -2, 10, 2, -5, 2], light)
		"mine":  # pickaxe
			_ink.draw_line(Vector2(-6, 9), Vector2(5, -5), light, 2.6, true)
			_ink.draw_arc(Vector2(-2, 3), 11.0, PI * 1.42, PI * 1.97, 14, light, 3.0, true)
		_:  # castle
			_shape([-11, 9, -11, -8, -8, -8, -8, -5, -6, -5, -6, -8, -3, -8, -3, -2, -2, -2, -2, -10,
					2, -10, 2, -2, 3, -2, 3, -8, 6, -8, 6, -5, 8, -5, 8, -8, 11, -8, 11, 9], light)
			_ink.draw_circle(Vector2(0, 5), 3, INK)
			_ink.draw_rect(Rect2(-3, 5, 6, 4), INK)
	_ink.draw_set_transform(Vector2.ZERO)


## A filled shape from x, y pairs.
func _shape(numbers: Array, colour: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0, numbers.size(), 2):
		points.append(Vector2(numbers[i], numbers[i + 1]))
	_ink.draw_colored_polygon(points, colour)
