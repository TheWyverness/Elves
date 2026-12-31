extends MeshInstance3D
## A modest green wake behind an arrow: a ribbon through where its fletching has
## just been. It draws itself out as the arrow flies and fades away when it stops.

const LIFETIME := 0.07  # seconds of flight that the ribbon covers
const WIDTH := 0.085
const COLOUR := Color(0.25, 1.0, 0.4, 0.6)
const TAIL := Vector3(0, 0, 0.45)

var _arrow: Node3D
var _points: Array = []  # [position, age], newest first
var _ribbon := ImmediateMesh.new()


func _init(arrow: Node3D) -> void:
	_arrow = arrow
	top_level = true  # the points are places in the world
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _ribbon
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	material_override = mat


func _ready() -> void:
	global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	for point: Array in _points:
		point[1] += delta
	while not _points.is_empty() and _points.back()[1] > LIFETIME:
		_points.pop_back()
	_points.push_front([_arrow.get_global_transform_interpolated() * TAIL, 0.0])
	_draw()


func _draw() -> void:
	_ribbon.clear_surfaces()
	var camera := get_viewport().get_camera_3d()
	if camera == null or _points.size() < 2 \
			or _points[0][0].distance_squared_to(_points.back()[0]) < 0.01:
		return
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _points.size():
		var at: Vector3 = _points[i][0]
		var along: Vector3 = _points[maxi(i - 1, 0)][0] - _points[mini(i + 1, _points.size() - 1)][0]
		var side := along.cross(camera.global_position - at).normalized()
		var left := 1.0 - float(i) / (_points.size() - 1)
		for edge: float in [-0.5, 0.5]:
			_ribbon.surface_set_color(Color(COLOUR, COLOUR.a * left))
			_ribbon.surface_add_vertex(at + side * edge * WIDTH * left)
	_ribbon.surface_end()
