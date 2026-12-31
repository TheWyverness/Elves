extends Node3D
## The courtyard behind the lobby, built in code like the arena. The structures
## and props are models (assets/fortress/CREDITS.txt) and the ground is textured.

signal picked(id: String)

const Module := preload("res://scripts/fortress/module.gd")
const Arena := preload("res://scripts/arena.gd")
const Trees := preload("res://scripts/trees.gd")

const MODELS := "res://assets/fortress/"

const SPOTS := {
	"blacksmith": Vector3(-9.5, 0, 0),
	"scholar": Vector3(-1.5, 0, -7.5),
	"vaultkeeper": Vector3(7.5, 0, -2),
	"world_map": Vector3(-0.5, 0, 2.5),
	"monster_forge": Vector3(8.0, 0, 6.5),
}
const LABEL_HEIGHTS := {"blacksmith": 5.0, "scholar": 8.2, "vaultkeeper": 5.3, "world_map": 3.4,
		"monster_forge": 5.0}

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
	match id:
		"blacksmith": _blacksmith(root)
		"scholar": _scholar(root)
		"vaultkeeper": _vault(root)
		"world_map": _map_table(root)
		"monster_forge": _monster_forge(root)
	_add_click_area(root, id)
	var light := OmniLight3D.new()
	light.light_color = module.colour
	light.light_energy = 1.6
	light.omni_range = 7.0
	light.position = Vector3(0, 2.5, 3)
	root.add_child(light)


func _blacksmith(root: Node3D) -> void:
	_place(root, "medieval/building_blacksmith_blue.gltf", Vector3(0, 0, -0.4), 3.8)
	_place(root, "medieval/weaponrack.gltf", Vector3(-2.7, 0, 1.3), 4.5, 30)
	_place(root, "medieval/barrel.gltf", Vector3(2.7, 0, 0.9), 4.5)
	_place(root, "medieval/bucket_water.gltf", Vector3(2.4, 0, 2.0), 4.5)
	_place(root, "medieval/resource_stone.gltf", Vector3(-2.3, 0, 2.6), 3.5, 20)
	_place(root, "medieval/resource_lumber.gltf", Vector3(3.2, 0, -0.6), 3.5, 90)


func _scholar(root: Node3D) -> void:
	_place(root, "medieval/building_tower_B_blue.gltf", Vector3.ZERO, 3.0)


func _vault(root: Node3D) -> void:
	_place(root, "medieval/building_home_B_yellow.gltf", Vector3(0, 0, -0.5), 3.7)
	_place(root, "dungeon/chest_gold.glb", Vector3(-2.3, 0, 1.5), 0.85, 20)
	_place(root, "dungeon/chest.glb", Vector3(2.3, 0, 1.5), 0.85, -20)
	_place(root, "dungeon/coin_stack_large.glb", Vector3(-1.1, 0, 2.3), 1.2)
	_place(root, "dungeon/coin_stack_medium.glb", Vector3(1.2, 0, 2.3), 1.2)
	_place(root, "dungeon/keg.glb", Vector3(2.5, 0, -0.4), 0.9)
	_place(root, "medieval/sack.gltf", Vector3(-2.3, 0, 0), 4.5)
	_place(root, "medieval/crate_A_big.gltf", Vector3(-2.5, 0, -1.2), 4.5, 15)


## A table bearing a small model of the land.
func _map_table(root: Node3D) -> void:
	_place(root, "dungeon/table_medium.glb", Vector3.ZERO, 2.3).scale.y = 1.5
	var top := 1.5  # the table's top
	var tile := 0.55
	var around: Array[String] = ["medieval/mountain_A_grass_trees.gltf",
			"medieval/trees_A_large.gltf", "", "medieval/hill_single_A.gltf",
			"medieval/trees_B_medium.gltf", ""]
	for i in 7:
		var at := Vector3(0, top, 0)
		if i > 0:
			at += Vector3(2.0 * tile, 0, 0).rotated(Vector3.UP, TAU * (i - 1) / 6.0)
		var water := i == 3 or i == 6
		# A hex tile is one unit thick, with its surface at its origin.
		var surface := Vector3(at.x, top + tile * 0.25, at.z)
		var piece := _place(root, "medieval/hex_water.gltf" if water else "medieval/hex_grass.gltf",
				surface, tile)
		piece.scale.y = tile * 0.25
		if i == 0:
			_place(root, "medieval/building_castle_blue.gltf", surface, 0.4)
		elif not water:
			_place(root, around[i - 1], surface, tile)
	_place(root, "medieval/flag_blue.gltf", Vector3(-1.9, top, 1.6), 3.0)


## A crypt where minions are raised, with a summoning circle before it.
func _monster_forge(root: Node3D) -> void:
	_place(root, "halloween/crypt.gltf", Vector3(0, 0, -0.9), 0.45)
	var circle := TorusMesh.new()
	circle.inner_radius = 1.15
	circle.outer_radius = 1.35
	_add(root, circle, Vector3(0, 0.08, 2.1), _glow(Color(0.95, 0.15, 0.45)))
	_place(root, "halloween/shrine_candles.gltf", Vector3(0, 0, 2.1), 0.8)
	for side: float in [-1.0, 1.0]:
		_place(root, "halloween/post_skull.gltf", Vector3(2.4 * side, 0, 0.3), 0.8, -25 * side)
		_place(root, "halloween/gravemarker_A.gltf", Vector3(2.7 * side, 0, -1.0), 0.9, -15 * side)
		_place(root, "halloween/skull_candle.gltf", Vector3(1.6 * side, 0, 2.4), 0.7)


## Stone walls with a gate at the back and a tower at each corner.
func _add_walls() -> void:
	for i in 5:
		var piece := "wall_straight_gate" if i == 2 else "wall_straight"
		_place(self, "medieval/%s.gltf" % piece, Vector3(-12 + i * 6, 0, -13), 3.0)
	for x: float in [-15.0, 15.0]:
		for i in 4:
			_place(self, "medieval/wall_straight.gltf", Vector3(x, 0, -10 + i * 6), 3.0, 90)
		for z: float in [-13.0, 11.0]:
			_place(self, "medieval/building_tower_A_blue.gltf", Vector3(x, 0, z), 3.4)
	for x: float in [-9.0, 6.0, 10.0]:
		_place(self, "dungeon/banner_shield_blue.glb", Vector3(x, 0.1, -12.1), 0.85)


## Cobbles inside the walls, grass outside, and worn or scorched earth where the
## work is done. The same photographed textures as the arenas.
func _add_ground() -> void:
	_floor(Vector2(140, 140), Vector3(0, -0.04, 0),
			Arena._textured(["leafy_grass", 4.0, Color(0.6, 0.85, 0.6)], Color(0.2, 0.28, 0.14)))
	_floor(Vector2(30, 24), Vector3(0, 0, -1), Arena._textured(
			["cobblestone_floor_08", 3.5, Color(0.9, 0.86, 0.84)], Color(0.3, 0.28, 0.27)))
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
	for x: float in [-27.0, -9.0, 11.0, 29.0]:
		_place(self, "medieval/mountain_A_grass_trees.gltf", Vector3(x, -0.5, -35), 6.0,
				random.randf_range(0, 360))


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
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.13, 0.1, 0.2)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.52, 0.68)
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -40, 0)
	sun.light_color = Color(1, 0.75, 0.55)  # low evening sun
	sun.shadow_enabled = true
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


func _place(parent: Node3D, file: String, at: Vector3, size: float, yaw := 0.0) -> Node3D:
	var model: Node3D = (load(MODELS + file) as PackedScene).instantiate()
	model.position = at
	model.scale = Vector3.ONE * size
	model.rotation_degrees.y = yaw
	parent.add_child(model)
	return model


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
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)


func _material(colour: Color, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.metallic = metallic
	return material


func _glow(colour: Color) -> StandardMaterial3D:
	var material := _material(colour)
	material.emission_enabled = true
	material.emission = colour
	return material
