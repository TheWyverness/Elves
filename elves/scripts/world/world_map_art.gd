extends Control
## The picture of the world map. The land and sea are a shader; rivers, woods,
## mountains, roads and place markers are drawn over it. All positions are
## fractions of the map, and all sizes are for a map 648 high.

const Locations := preload("res://scripts/world/locations.gd")
const Land := preload("res://scripts/world/world_map.gdshader")

const INK := Color(0.16, 0.11, 0.07)
const PARCHMENT := Color(0.93, 0.85, 0.64)
const COLOURS := {"camp": Color(0.75, 0.55, 0.3), "village": Color(0.45, 0.65, 0.3),
		"city": Color(0.3, 0.5, 0.85), "ruin": Color(0.55, 0.55, 0.55), "dungeon": Color(0.55, 0.2, 0.55)}
## The bay at Silverport is the notch in the south coast.
const COAST: Array[Vector2] = [Vector2(0.04, 0.2), Vector2(0.17, 0.1), Vector2(0.3, 0.13),
		Vector2(0.55, 0.13), Vector2(0.72, 0.17), Vector2(0.9, 0.12), Vector2(0.97, 0.3),
		Vector2(0.94, 0.55), Vector2(0.95, 0.74), Vector2(0.8, 0.92), Vector2(0.73, 0.91),
		Vector2(0.695, 0.81), Vector2(0.65, 0.93), Vector2(0.5, 0.95), Vector2(0.27, 0.92),
		Vector2(0.06, 0.9)]
const RIVERS := [
	[Vector2(0.45, 0.23), Vector2(0.41, 0.33), Vector2(0.45, 0.41), Vector2(0.52, 0.48),
			Vector2(0.45, 0.58), Vector2(0.42, 0.68), Vector2(0.47, 0.8), Vector2(0.46, 0.935)],
	[Vector2(0.76, 0.44), Vector2(0.75, 0.55), Vector2(0.82, 0.62), Vector2(0.84, 0.69), Vector2(0.945, 0.72)],
	[Vector2(0.16, 0.25), Vector2(0.22, 0.42), Vector2(0.15, 0.52), Vector2(0.055, 0.55)],
]
## Each wood: centre, radius, trees, kind.
const WOODS := [
	[Vector2(0.1, 0.62), Vector2(0.06, 0.09), 70, "oak"],
	[Vector2(0.28, 0.45), Vector2(0.07, 0.09), 80, "oak"],
	[Vector2(0.25, 0.77), Vector2(0.05, 0.07), 35, "oak"],
	[Vector2(0.57, 0.66), Vector2(0.07, 0.1), 80, "oak"],
	[Vector2(0.09, 0.4), Vector2(0.06, 0.09), 45, "snow"],
	[Vector2(0.27, 0.29), Vector2(0.07, 0.07), 45, "snow"],
	[Vector2(0.55, 0.34), Vector2(0.04, 0.06), 25, "pine"],
	[Vector2(0.89, 0.53), Vector2(0.05, 0.1), 40, "pine"],
	[Vector2(0.52, 0.5), Vector2(0.09, 0.09), 28, "dead"],
	[Vector2(0.88, 0.27), Vector2(0.07, 0.08), 25, "dead"],
]
const PEAKS: Array[Vector3] = [  # x, y and size
	Vector3(0.33, 0.25, 0.8), Vector3(0.37, 0.22, 1.1), Vector3(0.42, 0.21, 1.35),
	Vector3(0.47, 0.19, 1.1), Vector3(0.52, 0.2, 0.85), Vector3(0.39, 0.27, 0.7),
	Vector3(0.09, 0.27, 0.9), Vector3(0.13, 0.22, 1.2), Vector3(0.21, 0.19, 0.85),
	Vector3(0.805, 0.23, 0.9), Vector3(0.79, 0.29, 1.15), Vector3(0.775, 0.38, 1.3),
	Vector3(0.75, 0.45, 1.0), Vector3(0.735, 0.52, 0.75), Vector3(0.6, 0.17, 0.8),
	Vector3(0.68, 0.19, 0.95),
]
const REGIONS := [["THE FROSTMARCH", Vector2(0.21, 0.47)], ["GREENVALE", Vector2(0.23, 0.875)],
		["DROWNED FEN", Vector2(0.56, 0.565)], ["CINDER HILLS", Vector2(0.54, 0.29)],
		["SUNSCAR SANDS", Vector2(0.84, 0.81)], ["THE BLACK WASTE", Vector2(0.87, 0.47)]]

var _land: ColorRect
var _ink: Control


func _ready() -> void:
	_land = ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = Land
	material.set_shader_parameter("coast", PackedVector2Array(COAST))
	material.set_shader_parameter("coast_points", COAST.size())
	_land.material = material
	_ink = Control.new()
	_ink.draw.connect(_draw_ink)
	for layer: Control in [_land, _ink]:
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	resized.connect(_on_resized)
	_on_resized()


func _on_resized() -> void:
	if size.y > 0:
		(_land.material as ShaderMaterial).set_shader_parameter("aspect", size.x / size.y)
	_ink.queue_redraw()


func _draw_ink() -> void:
	var s := size.y / 648.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # the same map every time
	var roads := _roads()
	_draw_sea(rng, s)
	_draw_rivers(s)
	_draw_dunes(rng, s)
	for road: PackedVector2Array in roads:
		_ink.draw_polyline(road, Color(PARCHMENT, 0.55), 5.0 * s, true)
		for i in range(0, road.size() - 1, 2):
			_ink.draw_line(road[i], road[i + 1], Color(0.36, 0.2, 0.09), 2.4 * s, true)
	_draw_scenery(rng, s, roads)
	for region: Array in REGIONS:
		_text(region[0], region[1] * size, 14.0 * s, INK, Color(PARCHMENT, 0.85))
	for place in Locations.ALL:
		_draw_marker(place, s)
	_draw_compass(Vector2(0.91, 0.9) * size - Vector2(0, 4) * s, 34.0 * s)
	_draw_title(Vector2(size.x * 0.83, 36.0 * s), s)
	_ink.draw_rect(Rect2(Vector2.ONE * 6, size - Vector2.ONE * 12), INK, false, 4.0)
	_ink.draw_rect(Rect2(Vector2.ONE * 11, size - Vector2.ONE * 22), Color(PARCHMENT, 0.7), false, 1.5)


## A smooth line through the points, in pixels, with small wiggles.
func _curve(points: Array, wiggle: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	var last := points.size() - 1
	for i in last:
		var a: Vector2 = points[i] * size
		var b: Vector2 = points[i + 1] * size
		var before: Vector2 = points[maxi(i - 1, 0)] * size
		var after: Vector2 = points[mini(i + 2, last)] * size
		for step in 14:
			var t := step / 14.0
			var at := a.cubic_interpolate(b, before, after, t)
			var across := (b - a).normalized().orthogonal()
			line.append(at + across * sin(t * TAU * 2.0) * sin(t * PI) * wiggle)
	line.append(points[last] * size)
	return line


func _roads() -> Array:
	var roads := []
	for i in Locations.ALL.size() - 1:
		var from: Vector2 = Locations.ALL[i].at
		var to: Vector2 = Locations.ALL[i + 1].at
		var bend := (to - from).orthogonal() * (0.1 if i % 2 == 0 else -0.1)
		roads.append(_curve([from, from.lerp(to, 0.5) + bend, to], 3.0 * size.y / 648.0))
	return roads


func _draw_sea(rng: RandomNumberGenerator, s: float) -> void:
	for at: Vector2 in [Vector2(0.03, 0.34), Vector2(0.025, 0.72), Vector2(0.22, 0.055), Vector2(0.45, 0.06),
			Vector2(0.65, 0.07), Vector2(0.975, 0.62), Vector2(0.975, 0.19), Vector2(0.37, 0.975),
			Vector2(0.58, 0.975), Vector2(0.16, 0.965), Vector2(0.82, 0.975)]:
		for i in 3:
			var p := at * size + Vector2(rng.randf_range(-22, 22), i * 7 - 7) * s
			_ink.draw_arc(p, 5.0 * s, PI * 1.15, PI * 1.85, 8, Color(0.85, 0.93, 0.95, 0.45), 1.3 * s, true)
			_ink.draw_arc(p + Vector2(8, 0) * s, 5.0 * s, PI * 1.15, PI * 1.85, 8,
					Color(0.85, 0.93, 0.95, 0.45), 1.3 * s, true)


func _draw_rivers(s: float) -> void:
	var water := Color(0.27, 0.53, 0.66)
	var lines := RIVERS.map(func(r: Array) -> PackedVector2Array: return _curve(r, 7.0 * s))
	for pass_index in 2:  # all the banks first, so that joins stay clean
		for line: PackedVector2Array in lines:
			for i in line.size() - 1:  # wider towards the mouth
				var width := lerpf(1.5, 7.0, float(i) / line.size()) * s
				_ink.draw_line(line[i], line[i + 1], Color(0.12, 0.22, 0.26) if pass_index == 0 else water,
						width + (2.4 * s if pass_index == 0 else 0.0), true)
				_ink.draw_circle(line[i + 1], (width + (2.4 * s if pass_index == 0 else 0.0)) * 0.5,
						Color(0.12, 0.22, 0.26) if pass_index == 0 else water)
	var lake := PackedVector2Array()
	for i in 24:
		var angle := TAU * i / 24.0
		var reach := 1.0 + 0.2 * sin(angle * 3.0) + 0.12 * cos(angle * 5.0)
		lake.append(Vector2(0.525, 0.475) * size + Vector2(cos(angle) * 40, sin(angle) * 22) * reach * s)
	_ink.draw_colored_polygon(lake, water)
	lake.append(lake[0])
	_ink.draw_polyline(lake, Color(0.12, 0.22, 0.26), 1.6 * s, true)


func _draw_dunes(rng: RandomNumberGenerator, s: float) -> void:
	for i in 34:
		var p := Vector2(rng.randf_range(0.57, 0.9), rng.randf_range(0.63, 0.86)) * size
		if not _near_place(p, 45.0 * s):
			_ink.draw_arc(p, rng.randf_range(7, 13) * s, PI * 1.2, PI * 1.8, 10,
					Color(0.55, 0.38, 0.18, 0.75), 1.6 * s, true)


func _near_place(p: Vector2, distance: float) -> bool:
	for place in Locations.ALL:
		# The marker and the name under it.
		if p.distance_to(place.at * size) < distance \
				or p.distance_to(place.at * size + Vector2(0, distance * 0.8)) < distance:
			return true
	return false


## Mountains and trees together, drawn from north to south so that they overlap rightly.
func _draw_scenery(rng: RandomNumberGenerator, s: float, roads: Array) -> void:
	var things := []  # [position, kind, size]
	for peak in PEAKS:
		things.append([Vector2(peak.x, peak.y) * size, "peak", peak.z * s])
	for wood: Array in WOODS:
		var placed := 0
		for attempt in wood[2] * 3:
			if placed >= wood[2]:
				break
			var offset := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf())
			var p: Vector2 = (wood[0] + offset * wood[1]) * size
			if _near_place(p, 38.0 * s) or roads.any(func(road: PackedVector2Array) -> bool:
					return Array(road).any(func(q: Vector2) -> bool: return q.distance_to(p) < 9.0 * s)):
				continue
			things.append([p, wood[3], rng.randf_range(0.8, 1.2) * s])
			placed += 1
	things.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for thing: Array in things:
		if thing[1] == "peak":
			_draw_peak(thing[0], thing[2])
		else:
			_draw_tree(thing[0], thing[1], thing[2])


func _draw_peak(at: Vector2, k: float) -> void:
	var top := at + Vector2(0, -30) * k
	var left := at + Vector2(-27, 12) * k
	var right := at + Vector2(27, 12) * k
	var foot := at + Vector2(5, 12) * k
	var volcanic := at.x > size.x * 0.56 and at.y < size.y * 0.3
	var rock := Color(0.38, 0.25, 0.22) if volcanic else Color(0.56, 0.49, 0.43)
	_ink.draw_colored_polygon(PackedVector2Array([top, foot, left]), rock.lightened(0.18))
	_ink.draw_colored_polygon(PackedVector2Array([top, right, foot]), rock.darkened(0.35))
	var cap := Color(1.0, 0.5, 0.12) if volcanic else Color(0.96, 0.97, 1.0)
	_ink.draw_colored_polygon(PackedVector2Array([top, top.lerp(right, 0.38),
			at + Vector2(5, -12) * k, top.lerp(foot, 0.5), at + Vector2(-3, -13) * k,
			top.lerp(left, 0.38)]), cap)
	_ink.draw_polyline(PackedVector2Array([left, top, right]), INK, 1.6 * k, true)


func _draw_tree(at: Vector2, kind: String, k: float) -> void:
	if kind == "dead":
		for tip: Vector2 in [Vector2(0, -12), Vector2(-5, -10), Vector2(5, -9)]:
			_ink.draw_line(at + Vector2(0, -3) * k, at + tip * k, Color(0.16, 0.12, 0.1), 1.3 * k, true)
		_ink.draw_line(at + Vector2(0, 2) * k, at + Vector2(0, -4) * k, Color(0.16, 0.12, 0.1), 2.0 * k)
		return
	_ink.draw_circle(at + Vector2(3, 2) * k, 4.5 * k, Color(0, 0, 0, 0.25))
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


## A round medallion with a little picture of the place.
func _draw_marker(place: Dictionary, s: float) -> void:
	var at: Vector2 = place.at * size
	_ink.draw_circle(at + Vector2(2, 4) * s, 20.0 * s, Color(0, 0, 0, 0.35))
	_ink.draw_circle(at, 20.0 * s, INK)
	_ink.draw_circle(at, 18.0 * s, PARCHMENT)
	_ink.draw_circle(at, 15.0 * s, COLOURS[place.kind].darkened(0.15))
	_ink.draw_set_transform(at, 0.0, Vector2.ONE * s)
	var light := Color(0.98, 0.95, 0.85)
	match place.id:
		"training":  # archery target
			for ring: float in [10.0, 6.5, 3.0]:
				_ink.draw_circle(Vector2.ZERO, ring, Color(0.75, 0.15, 0.12) if ring != 6.5 else light)
		"duel":  # crossed swords
			for side: float in [-1.0, 1.0]:
				_ink.draw_line(Vector2(-9 * side, -9), Vector2(6 * side, 6), light, 2.6, true)
				_ink.draw_line(Vector2(2 * side, 8), Vector2(8 * side, 2), INK, 2.4, true)
				_ink.draw_line(Vector2(5 * side, 5), Vector2(9 * side, 9), INK, 2.4, true)
		"oakhaven":  # two houses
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
		"silverport":  # sailing ship
			_shape([-11, 3, 11, 3, 7, 9, -7, 9], light)
			_shape([1, -11, 10, 1, 1, 1], light)
			_shape([-1, -8, -1, 1, -8, 1], light)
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


## Outlined text centred on a point.
func _text(text: String, at: Vector2, font_size: float, colour: Color, outline: Color) -> void:
	var font := get_theme_default_font()
	var points := roundi(font_size)
	var from := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x * 0.5, 0)
	_ink.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points,
			maxi(4, points / 2), outline)
	_ink.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, colour)


func _draw_compass(at: Vector2, r: float) -> void:
	_ink.draw_arc(at, r * 0.62, 0, TAU, 48, Color(PARCHMENT, 0.8), 1.5, true)
	for i in [1, 3, 5, 7, 0, 2, 4, 6]:  # the long points lie on top
		var direction := Vector2.from_angle(i * PI / 4.0 - PI / 2.0)
		var reach := r if i % 2 == 0 else r * 0.55
		var side := direction.orthogonal() * r * 0.16
		_ink.draw_colored_polygon(PackedVector2Array([at, at + side, at + direction * reach]), PARCHMENT)
		_ink.draw_colored_polygon(PackedVector2Array([at, at + direction * reach, at - side]), Color(0.45, 0.2, 0.12))
	_text("N", at + Vector2(0, -r - 4), r * 0.42, PARCHMENT, INK)


func _draw_title(at: Vector2, s: float) -> void:
	var box := Rect2(at - Vector2(120, 19) * s, Vector2(240, 38) * s)
	_ink.draw_rect(box, PARCHMENT)
	_ink.draw_rect(box, INK, false, 2.5 * s)
	_ink.draw_rect(box.grow(-4 * s), Color(INK, 0.6), false, 1.0)
	var font := get_theme_default_font()
	_ink.draw_string(font, at + Vector2(-120, 7) * s, "THE ELVEN REACHES",
			HORIZONTAL_ALIGNMENT_CENTER, 240 * s, roundi(18 * s), INK)
