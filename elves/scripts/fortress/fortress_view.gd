extends Node3D
## The courtyard behind the lobby, built in code like the arena. The walls, towers
## and props are scanned models (assets/fortress/CREDITS.txt), and the buildings
## are put together from photographed textures (masonry.gd).

signal picked(id: String)

const Module := preload("res://scripts/fortress/module.gd")
const Arena := preload("res://scripts/arena.gd")
const Trees := preload("res://scripts/trees.gd")
const Masonry := preload("res://scripts/fortress/masonry.gd")
const Campfire := preload("res://scripts/campfire.gd")

const SKY := "res://assets/environment/sky/qwantani_afternoon_puresky_2k.hdr"

const SPOTS := {
	"blacksmith": Vector3(-9.5, 0, 0),
	"scholar": Vector3(-1.5, 0, -7.5),
	"vaultkeeper": Vector3(7.0, 0, -3.8),
	"world_map": Vector3(-0.5, 0, 2.5),
	"monster_forge": Vector3(10.0, 0, 5.0),
}
const SIZE := 1.2  # how much larger than life the buildings stand, to read well
const LABEL_HEIGHTS := {"blacksmith": 6.0, "scholar": 9.9, "vaultkeeper": 6.2, "world_map": 3.4,
		"monster_forge": 5.4}

var _buildings := {}  # id -> Node3D


func _ready() -> void:
	_add_sky_and_light()
	var camera := Camera3D.new()
	camera.fov = 48.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 15, 22), Vector3(0, 1, -1.5))
	camera.make_current()
	_add_ground()
	_add_walls()
	_add_surroundings()


## Where a building's name sign belongs on screen.
func label_position(id: String) -> Vector2:
	var at: Vector3 = SPOTS[id] + Vector3.UP * LABEL_HEIGHTS[id]
	return get_viewport().get_camera_3d().unproject_position(at)


## Builds one building.
func build(module: Module) -> void:
	var id := module.id
	if _buildings.has(id):
		_buildings[id].queue_free()
	var root := Node3D.new()
	root.position = SPOTS[id]
	add_child(root)
	_buildings[id] = root
	var body := Node3D.new()
	body.scale = Vector3.ONE * SIZE
	root.add_child(body)
	match id:
		"blacksmith": _blacksmith(body)
		"scholar": _scholar(body)
		"vaultkeeper": _vault(body)
		"world_map": _map_table(body)
		"monster_forge": _monster_forge(body)
	_add_click_area(root, id)
	var light := OmniLight3D.new()
	light.light_color = module.colour
	light.light_energy = 0.45
	light.omni_range = 6.0
	light.position = Vector3(0, 2.5, 3)
	root.add_child(light)


## An open forge beside a tiled stone workshop.
func _blacksmith(root: Node3D) -> void:
	var stone := Masonry.textured("castle_wall_varriation", 2.6)
	var wood := _timber()
	var iron := Masonry.plain(Color(0.24, 0.24, 0.26), 0.38, 0.85)
	# The workshop.
	Masonry.box(root, Vector3(2.6, 2.2, 2.4), Vector3(-1.2, 1.1, -0.9), stone)
	Masonry.gable(root, Vector3(-1.2, 2.2, -0.9), 2.6, 2.4, 1.3,
			Masonry.tiles("clay", Color(0.75, 0.7, 0.68)), wood)
	Masonry.model(root, "large_castle_door", Vector3(-1.2, 0, 0.3), 0.6)
	# The hearth and its chimney.
	Masonry.box(root, Vector3(1.9, 0.9, 1.3), Vector3(1.3, 0.45, -1.1), stone)
	Masonry.box(root, Vector3(1.9, 1.5, 0.45), Vector3(1.3, 1.6, -1.55), stone)
	Masonry.box(root, Vector3(0.8, 2.3, 0.7), Vector3(1.3, 3.4, -1.55), stone)
	Masonry.box(root, Vector3(1.0, 0.18, 0.9), Vector3(1.3, 4.6, -1.55), stone)
	Masonry.box(root, Vector3(1.3, 0.06, 0.8), Vector3(1.3, 0.92, -0.95),
			Masonry.glow(Color(1.0, 0.25, 0.03), 1.2))
	var coal := Masonry.plain(Color(0.05, 0.045, 0.04), 0.8)
	for i in 14:
		var coal_at := Vector3(0.8 + 0.17 * (i % 7), 0.97, -1.15 + 0.3 * (i / 7))
		Masonry.box(root, Vector3.ONE * (0.11 + 0.02 * (i % 3)), coal_at, coal,
				Vector3(i * 37, i * 53, i * 19))
	_lamp(root, Vector3(1.3, 1.5, -0.6), Color(1.0, 0.45, 0.12), 2.0, 4.5)
	# The anvil on its stump.
	Masonry.cylinder(root, 0.42, 0.36, 0.55, Vector3(0.9, 0.27, 1.1),
			Masonry.textured("pine_bark", 1.0))
	Masonry.box(root, Vector3(0.5, 0.14, 0.34), Vector3(0.9, 0.61, 1.1), iron)
	Masonry.box(root, Vector3(0.28, 0.22, 0.22), Vector3(0.9, 0.78, 1.1), iron)
	Masonry.box(root, Vector3(0.85, 0.2, 0.36), Vector3(0.9, 0.98, 1.1), iron)
	Masonry.cylinder(root, 0.13, 0.01, 0.55, Vector3(1.59, 0.99, 1.1), iron, Vector3(0, 0, -90))
	Masonry.model(root, "ornate_war_hammer", Vector3(0.45, 0, 1.45), 1.5, 30).rotation_degrees.z = -18
	# A rack of blades.
	for x: float in [-3.0, -1.7]:
		Masonry.beam(root, Vector3(x, 0, 1.2), Vector3(x, 1.25, 1.2), 0.12, wood)
	for y: float in [0.45, 1.15]:
		Masonry.beam(root, Vector3(-3.1, y, 1.2), Vector3(-1.6, y, 1.2), 0.1, wood)
	for i in 4:
		Masonry.model(root, "antique_estoc", Vector3(-2.8 + i * 0.36, 0.05, 1.34), Vector3(2.0, 1.15, 2.0))
	Masonry.model(root, "wine_barrel_01", Vector3(2.8, 0, 0.3), 1.4)
	Masonry.model(root, "wooden_bucket_01", Vector3(2.1, 0, 1.5), 1.9)
	_heap(root, Vector3(2.7, 0, -1.1), 9, 2.2, Color(0.25, 0.24, 0.23))  # coal
	for i in 4:  # bar stock
		Masonry.box(root, Vector3(0.9, 0.06, 0.07), Vector3(-0.6 + 0.05 * i, 0.04, 1.65 + 0.2 * i),
				iron, Vector3(0, i * 4 - 6, 0))


## A round stone tower under a slate spire.
func _scholar(root: Node3D) -> void:
	var wood := _timber()
	Masonry.model(root, "modular_fort_01", Vector3.ZERO, Vector3(0.21, 0.38, 0.21), 0,
			"modular_fort_01_tower_round")
	for i in 8:
		var post := Vector3(1.05, 0, 0).rotated(Vector3.UP, TAU * i / 8.0)
		Masonry.beam(root, post + Vector3.UP * 4.5, post + Vector3.UP * 5.8, 0.14, wood)
	Masonry.spire(root, Vector3(0, 5.65, 0), 1.85, 2.5, Masonry.tiles("slate", Color(0.6, 0.68, 0.9)))
	Masonry.cylinder(root, 0.04, 0.0, 0.7, Vector3(0, 8.4, 0),
			Masonry.plain(Color(0.6, 0.45, 0.18), 0.35, 0.9))
	Masonry.model(root, "large_castle_door", Vector3(0, 0, 1.62), 0.62)
	var light := Masonry.glow(Color(1.0, 0.62, 0.25), 1.3)
	for window: Array in [[0.0, 2.8, 1.43], [-38.0, 3.7, 1.34], [40.0, 2.0, 1.52]]:
		var frame := Node3D.new()
		frame.rotation_degrees.y = window[0]
		root.add_child(frame)
		var at := Vector3(0, window[1], window[2])
		Masonry.box(frame, Vector3(0.3, 0.6, 0.1), at, light)
		Masonry.box(frame, Vector3(0.04, 0.6, 0.04), at + Vector3(0, 0, 0.06), wood)
		for y: float in [-0.34, 0.0, 0.34]:
			Masonry.box(frame, Vector3(0.42, 0.07, 0.16), at + Vector3(0, y, 0.02), wood)
		for x: float in [-0.19, 0.19]:
			Masonry.box(frame, Vector3(0.08, 0.7, 0.16), at + Vector3(x, 0, 0.02), wood)


## A stone and timber treasury with a golden-tiled roof.
func _vault(root: Node3D) -> void:
	var stone := Masonry.textured("castle_wall_varriation", 2.6)
	var wood := _timber()
	var planks := Masonry.textured("weathered_planks", 1.6, Color(0.95, 0.85, 0.7))
	Masonry.box(root, Vector3(3.6, 1.9, 2.6), Vector3(0, 0.95, -0.7), stone)
	Masonry.box(root, Vector3(3.7, 1.1, 2.7), Vector3(0, 2.45, -0.7), planks)
	for x: float in [-1.85, -0.65, 0.65, 1.85]:
		Masonry.beam(root, Vector3(x, 1.9, 0.67), Vector3(x, 3.0, 0.67), 0.14, wood)
	for y: float in [1.93, 2.98]:
		Masonry.beam(root, Vector3(-1.9, y, 0.68), Vector3(1.9, y, 0.68), 0.16, wood)
	for side: float in [-1.0, 1.0]:
		Masonry.beam(root, Vector3(1.8 * side, 1.95, 0.68), Vector3(0.7 * side, 2.95, 0.68),
				0.11, wood)
		Masonry.box(root, Vector3(0.42, 0.55, 0.06), Vector3(1.25 * side, 2.4, 0.66),
				Masonry.glow(Color(1.0, 0.65, 0.25), 0.9))
	Masonry.gable(root, Vector3(0, 3.0, -0.7), 3.7, 2.7, 1.6,
			Masonry.tiles("clay", Color(1.0, 0.92, 0.5)), planks)
	Masonry.model(root, "large_castle_door", Vector3(0, 0, 0.62), 0.62)
	Masonry.model(root, "treasure_chest", Vector3(-2.1, 0, 1.5), 1.45, 25)
	Masonry.model(root, "treasure_chest", Vector3(2.0, 0, 1.6), 1.25, -20)
	Masonry.model(root, "wine_barrel_01", Vector3(2.55, 0, -0.1), 1.45)
	Masonry.model(root, "wine_barrel_01", Vector3(2.9, 0, -1.2), 1.3, 70)
	Masonry.model(root, "wooden_crate_02", Vector3(-2.6, 0, -0.6), 1.25, 10)
	Masonry.model(root, "wooden_crate_02", Vector3(-2.55, 0.56, -0.7), 0.9, -18)
	Masonry.model(root, "brass_vase_01", Vector3(-1.2, 0, 1.15), 1.4)
	Masonry.model(root, "brass_goblets", Vector3(1.05, 0, 1.35), 1.8)
	_coins(root, Vector3(-1.1, 0, 2.1), 0.55, 170)
	_coins(root, Vector3(0.95, 0, 2.25), 0.4, 90)


## The land in miniature on an oak table.
func _map_table(root: Node3D) -> void:
	Masonry.model(root, "wooden_table_02", Vector3.ZERO, Vector3(3.7, 1.85, 3.7))
	var top := 1.49
	Masonry.box(root, Vector3(3.7, 0.04, 2.3), Vector3(0, top + 0.01, 0),
			Masonry.plain(Color(0.55, 0.43, 0.27)))
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 1.1
	var height := func(x: float, z: float) -> float:
		var edge := 1.0 - maxf(absf(x) / 1.6, absf(z) / 0.95)
		var rough := noise.get_noise_2d(x, z) + 0.16
		var peak := maxf(0.0, 1.0 - Vector2(x - 0.85, z + 0.35).length() / 0.75)
		return clampf(edge * 5.0, 0.0, 1.0) * (rough * 0.28 + peak * peak * 0.55)
	var colour := func(y: float) -> Color:
		if y < 0.0:
			return Color(0.32, 0.27, 0.17)
		if y < 0.16:
			return Color(0.17, 0.25, 0.08).lerp(Color(0.28, 0.24, 0.14), y / 0.16)
		return Color(0.3, 0.27, 0.23).lerp(Color(0.85, 0.87, 0.9), smoothstep(0.28, 0.42, y))
	var land := top + 0.08
	_terrain(root, Vector3(0, land, 0), Vector2(3.2, 1.9), Vector2i(80, 48), height, colour,
			Masonry.plain(Color.WHITE))
	var water := Masonry.plain(Color(0.04, 0.13, 0.2, 0.9), 0.08, 0.3)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	Masonry.box(root, Vector3(3.2, 0.02, 1.9), Vector3(0, land - 0.005, 0), water)
	var random := RandomNumberGenerator.new()
	random.seed = 12
	for i in 130:
		var x := random.randf_range(-1.4, 1.4)
		var z := random.randf_range(-0.8, 0.8)
		var y: float = height.call(x, z)
		if y > 0.025 and y < 0.17 and Vector2(x, z).length() > 0.3:
			var tree := Masonry.add(root, Trees.mesh("pine", i % Trees.VARIANTS),
					Vector3(x, land + y - 0.005, z), null)
			tree.scale = Vector3.ONE * random.randf_range(0.022, 0.032)
	Masonry.model(root, "modular_fort_01", Vector3(0, land + float(height.call(0.0, 0.0)) - 0.02, 0),
			0.026, 0, "modular_fort_01_tower_round")
	for x: float in [-1.72, 1.72]:
		Masonry.model(root, "brass_candleholders", Vector3(x, top, -0.8), 1.0, 0,
				"brass_candleholder_02")
	Masonry.model(root, "brass_goblets", Vector3(1.75, top, 0.9), 1.1, 0, "brass_goblet_01")


## A crypt where minions are raised, with a summoning circle before it.
func _monster_forge(root: Node3D) -> void:
	var stone := Masonry.textured("castle_wall_varriation", 2.4, Color(0.55, 0.55, 0.62))
	var rock := Masonry.textured("dark_rock", 2.0, Color(0.8, 0.8, 0.85))
	Masonry.box(root, Vector3(3.6, 0.25, 3.0), Vector3(0, 0.12, -0.9), rock)
	Masonry.box(root, Vector3(3.0, 0.2, 0.5), Vector3(0, 0.1, 0.7), rock)
	Masonry.box(root, Vector3(2.9, 2.4, 1.9), Vector3(0, 1.45, -1.25), stone)
	for x: float in [-1.35, 1.35]:
		Masonry.box(root, Vector3(0.5, 0.18, 0.5), Vector3(x, 0.34, 0.25), rock)
		Masonry.cylinder(root, 0.19, 0.16, 2.1, Vector3(x, 1.45, 0.25), stone)
		Masonry.box(root, Vector3(0.5, 0.18, 0.5), Vector3(x, 2.56, 0.25), rock)
	Masonry.box(root, Vector3(3.4, 0.3, 2.9), Vector3(0, 2.8, -0.9), rock)
	Masonry.gable(root, Vector3(0, 2.95, -0.9), 3.2, 2.7, 1.05,
			Masonry.tiles("slate", Color(0.55, 0.52, 0.6)), stone)
	Masonry.box(root, Vector3(1.6, 1.9, 0.04), Vector3(0, 1.2, -0.29),
			Masonry.plain(Color(0.015, 0.008, 0.015), 1.0))
	Masonry.model(root, "large_iron_gate", Vector3(0, 0.25, -0.2), 0.62)
	_lamp(root, Vector3(0, 1.0, 0.15), Color(0.85, 0.1, 0.35), 1.2, 3.0)

	var ring := Masonry.glow(Color(0.95, 0.1, 0.4), 2.0)
	for radius: float in [1.3, 1.0]:
		var circle := TorusMesh.new()
		circle.inner_radius = radius - 0.035
		circle.outer_radius = radius
		circle.rings = 64
		Masonry.add(root, circle, Vector3(0, 0.05, 2.2), ring).scale.y = 0.3
	for i in 18:  # runes between the rings
		var angle := TAU * i / 18.0
		var at := Vector3(cos(angle) * 1.15, 0.05, 2.2 + sin(angle) * 1.15)
		for stroke in 2:
			Masonry.box(root, Vector3(0.03, 0.02, 0.18), at, ring,
					Vector3(0, -rad_to_deg(angle) + 90 + (stroke * 2 - 1) * (15 + i % 3 * 20), 0))
	Masonry.model(root, "stone_fire_pit", Vector3(0, -0.08, 2.2), 0.85)
	_lamp(root, Vector3(0, 0.8, 2.2), Color(0.95, 0.15, 0.45), 1.4, 3.5)
	for side: float in [-1.0, 1.0]:
		Masonry.box(root, Vector3(0.85, 0.6, 0.85), Vector3(2.35 * side, 0.3, 0.2), rock)
		Masonry.model(root, "gothic_statue", Vector3(2.35 * side, 0.6, 0.2), 0.9, -20 * side)
		Masonry.model(root, "brass_candleholders", Vector3(1.6 * side, 0, 2.3), 1.3, -20 * side,
				"brass_candleholder_03")
		for i in 3:  # leaning headstones
			var at := Vector3(side * (2.55 + 0.35 * (i % 2)), 0.32, -0.6 - i * 0.65)
			var lean := Vector3(-8 + i * 5, -12 * side, side * (i * 6 - 5))
			Masonry.box(root, Vector3(0.5, 0.65, 0.14), at, rock, lean)
			Masonry.cylinder(root, 0.25, 0.25, 0.14, at + Vector3(0, 0.33, 0), rock,
					lean + Vector3(90, 0, 0))
	Masonry.model(root, "tree_stump_01", Vector3(-3.0, -0.05, 1.8), 0.8, 40)


func _timber() -> StandardMaterial3D:
	return Masonry.textured("weathered_planks", 1.2, Color(0.42, 0.32, 0.24))


func _lamp(parent: Node3D, at: Vector3, colour: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	parent.add_child(light)


## A pile of scanned rocks.
func _heap(parent: Node3D, at: Vector3, count: int, size: float, shade: Color) -> void:
	for i in count:
		var spread := Vector3(0.36 * sqrt(float(i) / count), 0, 0).rotated(Vector3.UP, i * 2.4)
		var lump := Masonry.model(parent, "rock_07",
				at + spread + Vector3.UP * 0.2 * (1.0 - float(i) / count), size, i * 77)
		for mesh: MeshInstance3D in lump.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = Masonry.plain(Color(shade, 0.0))


## A spill of gold coins, deepest in the middle.
func _coins(parent: Node3D, at: Vector3, radius: float, count: int) -> void:
	var coin := CylinderMesh.new()
	coin.top_radius = 0.065
	coin.bottom_radius = 0.065
	coin.height = 0.018
	coin.radial_segments = 14
	coin.rings = 0
	coin.material = Masonry.plain(Color(0.95, 0.68, 0.24), 0.28, 1.0)
	var coins := MultiMesh.new()
	coins.transform_format = MultiMesh.TRANSFORM_3D
	coins.mesh = coin
	coins.instance_count = count
	var random := RandomNumberGenerator.new()
	random.seed = count
	for i in count:
		var reach := random.randf() * radius
		var spot := Vector3(reach, 0, 0).rotated(Vector3.UP, random.randf() * TAU)
		spot.y = 0.015 + random.randf() * 0.32 * (1.0 - reach / radius)
		var tilt := Basis.from_euler(Vector3(random.randf_range(-0.5, 0.5),
				random.randf() * TAU, random.randf_range(-0.5, 0.5)))
		coins.set_instance_transform(i, Transform3D(tilt, spot))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = coins
	instance.position = at
	parent.add_child(instance)


## A height field, coloured by height.
func _terrain(parent: Node3D, at: Vector3, size: Vector2, cells: Vector2i, height: Callable,
		colour: Callable, material: StandardMaterial3D) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in cells.y + 1:
		for i in cells.x + 1:
			var x := (float(i) / cells.x - 0.5) * size.x
			var z := (float(j) / cells.y - 0.5) * size.y
			var y: float = height.call(x, z)
			tool.set_color(colour.call(y))
			tool.add_vertex(Vector3(x, y, z))
	for j in cells.y:
		for i in cells.x:
			var a := j * (cells.x + 1) + i
			var b := a + cells.x + 1
			for index: int in [a, a + 1, b, a + 1, b + 1, b]:
				tool.add_index(index)
	tool.generate_normals()
	var skin := material.duplicate() as StandardMaterial3D
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	Masonry.add(parent, tool.commit(), at, skin)


## Weathered stone walls with a gatehouse at the back and a tower at each corner.
func _add_walls() -> void:
	const WALL := "modular_fort_01_wall_thin_straight_01"
	var size := Vector3(0.36, 0.33, 4.19 / 14.82)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			Masonry.model(self, "modular_fort_01", Vector3(side * (4.55 + i * 4.17), 0, -13),
					size, 90, WALL)
		for i in 5:
			Masonry.model(self, "modular_fort_01", Vector3(side * 15, 0, -10.6 + i * 4.8),
					Vector3(0.36, 0.33, 4.9 / 14.82), 0 if side < 0.0 else 180, WALL)
		for z: float in [-13.0, 11.0]:
			Masonry.model(self, "modular_fort_01", Vector3(side * 15, 0, z), 0.3, 0,
					"modular_fort_01_tower_round")
		# A small tower either side of the gate.
		Masonry.model(self, "modular_fort_01", Vector3(side * 2.2, 0, -13),
				Vector3(0.14, 0.34, 0.14), 0, "modular_fort_01_tower_round")
	var stone := Masonry.textured("castle_wall_varriation", 2.6, Color(0.8, 0.77, 0.72))
	Masonry.box(self, Vector3(3.0, 1.0, 1.0), Vector3(0, 3.55, -13), stone)
	for x in 4:
		Masonry.box(self, Vector3(0.42, 0.4, 1.0), Vector3(-1.2 + x * 0.8, 4.25, -13), stone)
	Masonry.model(self, "large_castle_door", Vector3(0, 0, -12.75), 1.05)
	for x: float in [-9.0, 6.0, 10.0]:
		_banner(Vector3(x, 0, -12.45))


## A heraldic cloth hung on the wall, with a shield before it.
func _banner(at: Vector3) -> void:
	var cloth := Masonry.plain(Color(0.035, 0.075, 0.2), 1.0)
	var trim := Masonry.plain(Color(0.45, 0.32, 0.1), 0.5, 0.6)
	Masonry.cylinder(self, 0.05, 0.05, 1.5, at + Vector3(0, 2.85, 0.08), _timber(),
			Vector3(0, 0, 90))
	for i in 9:  # folds
		var x := (i - 4) * 0.13
		var length := 2.1 - absf(x) * 0.5
		var fold := at + Vector3(x, 2.82 - length / 2.0, 0.045 * (i % 2))
		Masonry.box(self, Vector3(0.14, length, 0.04), fold, cloth)
		Masonry.box(self, Vector3(0.14, 0.08, 0.05), fold - Vector3(0, length / 2.0, 0), trim)
	Masonry.model(self, "kite_shield", at + Vector3(0, 0.95, 0.2), 1.1)


## Cobbles inside the walls, grass outside, and worn or scorched earth where the
## work is done. The same photographed textures as the arenas.
func _add_ground() -> void:
	_floor(Vector2(260, 260), Vector3(0, -0.04, 0),
			Arena._textured(["leafy_grass", 4.0, Color(0.6, 0.85, 0.6)], Color(0.2, 0.28, 0.14)))
	_floor(Vector2(30, 24), Vector3(0, 0, -1), Arena._textured(
			["cobblestone_floor_08", 3.5, Color(0.72, 0.69, 0.67)], Color(0.3, 0.28, 0.27)))
	var grass := ["leafy_grass", 3.0, Color(0.85, 0.95, 0.75)]
	_patch(Vector3(-9, 0.01, -8.5), Vector2(5.0, 3.5), grass)
	_patch(Vector3(9.5, 0.012, -9), Vector2(4.5, 3.2), grass)
	_patch(Vector3(-10.5, 0.014, 8), Vector2(4.0, 3.0), grass)
	var earth := ["sand_01", 3.0, Color(0.55, 0.42, 0.3)]
	_patch(SPOTS.blacksmith + Vector3(0, 0.02, 1.2), Vector2(4.6, 3.4), earth)
	_patch(SPOTS.scholar + Vector3(0, 0.022, 0.8), Vector2(3.2, 2.8), earth)
	_patch(SPOTS.monster_forge + Vector3(0, 0.024, 0.6), Vector2(4.6, 4.2),
			["burned_ground_01", 3.0, Color(0.9, 0.75, 0.75)])


## Woods and hills past the walls.
func _add_surroundings() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7  # the same every visit
	for i in 46:
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := Vector3(side * random.randf_range(20, 34), 0, random.randf_range(-24, 14))
		if i < 18:  # behind the back wall
			at = Vector3(random.randf_range(-32, 32), 0, random.randf_range(-27, -18))
		_grove(random, at)
	_add_mountains()


## A ragged, snow-capped range along the horizon.
func _add_mountains() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.07
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 5
	var height := func(x: float, z: float) -> float:
		var depth := clampf(1.0 - absf(z) / 14.0, 0.0, 1.0)
		var ridge := clampf(noise.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
		return depth * (1.5 + ridge * ridge * 11.0) - 0.5
	var colour := func(y: float) -> Color:
		return Color(0.36, 0.36, 0.39).lerp(Color.WHITE, smoothstep(4.0, 6.5, y))
	_terrain(self, Vector3(0, 0, -48), Vector2(150, 28), Vector2i(220, 48), height, colour,
			Masonry.textured("gray_rocks", 9.0, Color(1.7, 1.75, 1.9)))


## A few full-grown trees close together.
func _grove(random: RandomNumberGenerator, middle: Vector3) -> void:
	for i in 3:
		var tree := MeshInstance3D.new()
		tree.mesh = Trees.mesh("pine" if random.randf() < 0.4 else "broadleaf",
				random.randi() % Trees.VARIANTS)
		tree.position = middle + Vector3(random.randf_range(1.2, 2.2), 0, 0).rotated(
				Vector3.UP, TAU * i / 3.0 + random.randf())
		tree.rotation.y = random.randf() * TAU
		tree.scale = Vector3.ONE * random.randf_range(0.7, 1.05)
		add_child(tree)


func _add_sky_and_light() -> void:
	var sky_material := PanoramaSkyMaterial.new()
	sky_material.panorama = load(SKY)
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.6
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 4.0
	environment.tonemap_exposure = 0.92
	environment.ssao_enabled = true
	environment.ssao_radius = 0.8
	environment.glow_enabled = true
	environment.glow_intensity = 0.4
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color(0.56, 0.6, 0.7)
	environment.fog_depth_begin = 45.0
	environment.fog_depth_end = 160.0
	environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -42, 0)
	sun.light_color = Color(1, 0.84, 0.66)  # late afternoon sun
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)


## Lets the building itself be clicked, not only its sign.
func _add_click_area(root: Node3D, id: String) -> void:
	var area := Area3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var height: float = LABEL_HEIGHTS[id] - 0.5
	box.size = Vector3(4.5, height, 4)
	shape.shape = box
	shape.position.y = height / 2
	area.add_child(shape)
	area.input_event.connect(func(_c: Node, event: InputEvent, _p: Vector3, _n: Vector3, _i: int) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			picked.emit(id))
	root.add_child(area)


func _floor(size: Vector2, at: Vector3, material: Material) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	_add(self, mesh, at, material)


## A rough-edged oval of another ground, fading into what lies under it.
func _patch(at: Vector3, radius: Vector2, art: Array) -> void:
	const POINTS := 32
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vertex := func(i: int, reach: float, alpha: float) -> void:
		var angle := TAU * (i % POINTS) / POINTS
		var rough := 1.0 + 0.09 * sin(angle * 3.0 + at.x) + 0.06 * sin(angle * 7.0 + at.z)
		surface.set_color(Color(1, 1, 1, alpha))
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3(cos(angle) * radius.x, 0, sin(angle) * radius.y) * reach * rough)
	for i in POINTS:
		surface.set_color(Color.WHITE)
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3.ZERO)
		vertex.call(i, 0.7, 1.0)
		vertex.call(i + 1, 0.7, 1.0)
		vertex.call(i, 0.7, 1.0)
		vertex.call(i, 1.0, 0.0)
		vertex.call(i + 1, 1.0, 0.0)
		vertex.call(i, 0.7, 1.0)
		vertex.call(i + 1, 1.0, 0.0)
		vertex.call(i + 1, 0.7, 1.0)
	# Its texture is tinted by the albedo colour, so a copy can take the fade.
	var material: StandardMaterial3D = Arena._textured(art, art[2])
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	_add(self, surface.commit(), at, material)


func _add(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> void:
	Masonry.add(parent, mesh, at, material)
