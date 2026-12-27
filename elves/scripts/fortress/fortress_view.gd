extends Node3D
## The courtyard behind the lobby, built in code like the arena. Each building
## grows a little with every level.

signal picked(id: String)

const Module := preload("res://scripts/fortress/module.gd")

const SPOTS := {
	"blacksmith": Vector3(-9.5, 0, 0),
	"scholar": Vector3(-1.5, 0, -7.5),
	"vaultkeeper": Vector3(7.5, 0, -2),
	"world_map": Vector3(-0.5, 0, 2.5),
	"monster_forge": Vector3(8.0, 0, 6.5),
}
const LABEL_HEIGHTS := {"blacksmith": 5.0, "scholar": 7.4, "vaultkeeper": 5.0, "world_map": 2.8,
		"monster_forge": 4.4}

var _buildings := {}  # id -> Node3D
var _stone := _material(Color(0.42, 0.4, 0.44))
var _dark := _material(Color(0.22, 0.2, 0.25))
var _wood := _material(Color(0.42, 0.27, 0.15))
var _roof := _material(Color(0.32, 0.12, 0.16))
var _gold := _material(Color(0.95, 0.72, 0.25), 0.8)
var _banner := _material(Color(0.16, 0.34, 0.75))  # the player's blue


func _ready() -> void:
	_add_sky_and_light()
	var camera := Camera3D.new()
	camera.fov = 48.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 15, 22), Vector3(0, 1, -1.5))
	camera.make_current()
	_box(self, Vector3(80, 1, 80), Vector3(0, -0.5, 0), _material(Color(0.24, 0.23, 0.22)))
	_add_walls()


## Where a building's name sign belongs on screen.
func label_position(id: String) -> Vector2:
	var at: Vector3 = SPOTS[id] + Vector3.UP * LABEL_HEIGHTS[id]
	return get_viewport().get_camera_3d().unproject_position(at)


## (Re)builds one building at the given level.
func build(module: Module, level: int) -> void:
	var id := module.id
	if _buildings.has(id):
		_buildings[id].queue_free()
	var root := Node3D.new()
	root.position = SPOTS[id]
	add_child(root)
	_buildings[id] = root
	match id:
		"blacksmith": _blacksmith(root, level)
		"scholar": _scholar(root, level)
		"vaultkeeper": _vault(root, level)
		"world_map": _map_table(root, level)
		"monster_forge": _monster_forge(root, level)
	_add_click_area(root, id)
	var light := OmniLight3D.new()
	light.light_color = module.colour
	light.light_energy = 1.0 + level
	light.omni_range = 7.0
	light.position = Vector3(0, 2.5, 3)
	root.add_child(light)


func _blacksmith(root: Node3D, level: int) -> void:
	_box(root, Vector3(4.5, 2.6, 3), Vector3(0, 1.3, -0.5), _stone)
	_prism(root, Vector3(5, 1.6, 3.6), Vector3(0, 3.4, -0.5), _roof)
	for i in level:  # one more chimney per level
		_box(root, Vector3(0.6, 2.4, 0.6), Vector3(-1.6 + i * 0.9, 3.8, -1.2), _dark)
	_box(root, Vector3(1.4, 1.4, 0.2), Vector3(-0.8, 0.9, 1.0), _glow(Color(1, 0.45, 0.1)))
	_box(root, Vector3(0.5, 0.7, 0.5), Vector3(1.2, 0.35, 1.8), _wood)
	_box(root, Vector3(1.2, 0.35, 0.5), Vector3(1.2, 0.87, 1.8), _dark)  # anvil


func _scholar(root: Node3D, level: int) -> void:
	var height := 3.5 + level * 1.0
	_cylinder(root, 1.8, 1.8, height, Vector3(0, height / 2, 0), _stone)
	_cylinder(root, 0.0, 2.3, 2.2, Vector3(0, height + 1.1, 0), _material(Color(0.24, 0.18, 0.45)))
	for i in level + 1:
		_box(root, Vector3(0.5, 0.8, 0.2), Vector3(0, 1.0 + i * 1.2, 1.8),
				_glow(Color(0.65, 0.55, 1)))


func _vault(root: Node3D, level: int) -> void:
	_box(root, Vector3(4.2, 2.8, 3.4), Vector3(0, 1.4, 0), _dark)
	_box(root, Vector3(4.6, 0.5, 3.8), Vector3(0, 3.05, 0), _stone)
	_box(root, Vector3(1.6, 2.0, 0.2), Vector3(0, 1.0, 1.75), _wood)
	_box(root, Vector3(1.8, 0.18, 0.25), Vector3(0, 1.3, 1.8), _gold)
	for i in level * 2:  # more chests outside as it grows
		var at := Vector3((-1.6 if i % 2 == 0 else 1.6), 0.3 + floorf(i / 2.0) * 0.62, 2.4)
		_box(root, Vector3(0.9, 0.55, 0.6), at, _wood)
		_box(root, Vector3(0.95, 0.1, 0.65), at + Vector3(0, 0.12, 0), _gold)


func _map_table(root: Node3D, level: int) -> void:
	_cylinder(root, 2.4, 2.4, 0.3, Vector3(0, 1.0, 0), _wood)
	_cylinder(root, 0.6, 0.9, 0.9, Vector3(0, 0.45, 0), _dark)
	_cylinder(root, 2.0, 2.0, 0.08, Vector3(0, 1.19, 0), _material(Color(0.72, 0.62, 0.42)))
	var marks: Array[Vector2] = [Vector2(-0.9, 0.5), Vector2(0.7, -0.6), Vector2(0.9, 0.8),
			Vector2(-0.6, -0.9), Vector2(0, 0.1)]
	for i in level + 2:
		_cylinder(root, 0.0, 0.18, 0.5, Vector3(marks[i].x, 1.45, marks[i].y),
				_glow(Color(0.35, 0.7, 1)))


## A summoning circle around a cauldron, with more horned stones per level.
func _monster_forge(root: Node3D, level: int) -> void:
	_cylinder(root, 2.3, 2.5, 0.3, Vector3(0, 0.15, 0), _dark)
	_cylinder(root, 1.7, 1.7, 0.06, Vector3(0, 0.33, 0), _glow(Color(0.55, 0.05, 0.2)))
	_cylinder(root, 1.1, 0.8, 1.1, Vector3(0, 0.9, 0), _material(Color(0.12, 0.1, 0.13), 0.7))
	_cylinder(root, 0.95, 0.95, 0.08, Vector3(0, 1.48, 0), _glow(Color(1, 0.25, 0.5)))
	var spots: Array[Vector2] = [Vector2(-1.7, -0.9), Vector2(1.7, -0.9), Vector2(-1.9, 0.8),
			Vector2(1.9, 0.8), Vector2(-0.7, -1.9), Vector2(0.7, -1.9)]
	for i in level * 2:
		var at := Vector3(spots[i].x, 0, spots[i].y)
		_cylinder(root, 0.22, 0.34, 2.0, at + Vector3(0, 1.3, 0), _stone)
		_cylinder(root, 0.0, 0.22, 0.8, at + Vector3(0, 2.7, 0), _roof)


func _add_walls() -> void:
	for x in [-15.0, 15.0]:
		_box(self, Vector3(1.5, 3.5, 24), Vector3(x, 1.75, -1), _stone)
		for z in [-13.0, 11.0]:
			_cylinder(self, 2.0, 2.2, 6.0, Vector3(x, 3, z), _stone)
			_cylinder(self, 0.0, 2.5, 2.5, Vector3(x, 7.25, z), _roof)
	_box(self, Vector3(30, 4, 1.5), Vector3(0, 2, -13), _stone)
	for i in 13:
		_box(self, Vector3(1.2, 0.8, 1.6), Vector3(-12 + i * 2, 4.4, -13), _stone)
	for x in [-8.0, 5.0, 11.0]:
		_box(self, Vector3(1.4, 2.6, 0.1), Vector3(x, 2.4, -12.2), _banner)


func _add_sky_and_light() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.13, 0.1, 0.2)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.45, 0.42, 0.62)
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


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(parent, mesh, at, material)


func _prism(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := PrismMesh.new()
	mesh.size = size
	_add(parent, mesh, at, material)


func _cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3,
		material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	_add(parent, mesh, at, material)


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
