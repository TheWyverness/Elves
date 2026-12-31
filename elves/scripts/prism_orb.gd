extends Node3D
## The Prism: a sphere of red magic circled by rune rings and crystal splinters.
## Used both in the hand and, flying, as its shot (forward is -Z).

const Vfx := preload("res://scripts/vfx.gd")
const ORB := preload("res://scripts/prism_orb.gdshader")

var flying := false  # set before adding to the scene

var _halo: MeshInstance3D
var _rings: Array[Node3D] = []
var _splinters := Node3D.new()
var _time := 0.0


func _ready() -> void:
	var radius := 0.12 if flying else 0.15
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	var glass := ShaderMaterial.new()
	glass.shader = ORB
	Vfx.mesh_node(self, sphere, glass)
	_halo = Vfx.sprite(self, Vector3.ZERO, Vfx.GLOW, Vfx.PRISM_RED, radius * 5.0)

	# Two thin hoops, each on its own tilt.
	for i in 2:
		var torus := TorusMesh.new()
		torus.inner_radius = radius * (1.45 + 0.3 * i)
		torus.outer_radius = torus.inner_radius + 0.008
		var metal := StandardMaterial3D.new()
		metal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		metal.albedo_color = Color(1.8, 0.25, 0.15)
		_rings.append(Vfx.mesh_node(self, torus, metal))

	_splinters.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_splinters)
	for i in 3:
		var splinter := Vfx.crystal(_splinters)
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0)
		splinter.position = way * radius * 2.2 + Vector3.UP * (i - 1) * 0.05
		splinter.scale = Vector3(0.06, 0.11, 0.06)
	if flying:  # they circle the line of flight
		_splinters.rotation.x = PI / 2.0

	# Motes are left behind in the world, so a moving Prism trails them.
	Vfx.particles(self, Vector3.ZERO, Vfx.STAR, Vfx.PRISM_RED, 24 if flying else 10,
			0.3 if flying else 0.8, 0.14 if flying else 0.07, 0.6 if flying else 0.18,
			Vector3.ZERO if flying else Vector3.UP * 0.4, false)

	var light := OmniLight3D.new()
	light.light_color = Vfx.PRISM_RED
	light.light_energy = 0.8
	light.omni_range = 2.0
	add_child(light)


func _process(delta: float) -> void:
	_time += delta
	var pace := 3.0 if flying else 1.0
	for i in _rings.size():
		var turn := _time * pace * (2.2 if i == 0 else -1.5)
		_rings[i].basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, 0.5 + 1.1 * i + turn * 0.4)
	if flying:
		_splinters.rotation.y += delta * 12.0
	else:
		_splinters.rotation.y += delta * 2.0
		_splinters.position.y = sin(_time * 2.6) * 0.025
	_halo.scale = Vector3.ONE * (1.0 + 0.12 * sin(_time * 5.0))
