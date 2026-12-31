extends Node3D
## A camp's fire: a ring of stones, charred logs, licking flames, sparks, smoke
## and a flickering light. For show only, with no collision. It uses no seeded
## randomness, so it does not disturb the layout of the country.

const SMOKE := preload("res://assets/vfx/smoke_04.png")
const LIGHT_ENERGY := 2.5
const FLAME := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise : repeat_enable;
uniform float phase = 0.0;

void vertex() {
	// Turns about the upright axis to face the camera.
	vec3 to_camera = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
	vec3 forward = normalize(vec3(to_camera.x, 0.0, to_camera.z));
	vec3 right = cross(vec3(0.0, 1.0, 0.0), forward);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0),
			vec4(forward, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float up = 1.0 - UV.y;
	float n = texture(noise, vec2(UV.x * 0.8 + phase, UV.y * 0.7 + TIME * 1.1)).r;
	float fine = texture(noise, vec2(UV.x * 1.7 - phase, UV.y * 1.5 + TIME * 1.9)).r;
	float x = (UV.x - 0.5) * 2.0 + (n - 0.5) * 1.1 * up;
	// A teardrop, torn apart towards its tip.
	float width = smoothstep(0.0, 0.22, up) * (1.0 - up * 0.85);
	float body = 1.0 - smoothstep(width * 0.45, width, abs(x));
	body *= smoothstep(up * 0.75 - 0.2, up * 0.75 + 0.15, fine * 0.6 + n * 0.4);
	float heat = clamp(body * (1.25 - up) - abs(x) * 0.3, 0.0, 1.0);
	vec3 colour = mix(vec3(0.75, 0.09, 0.01), vec3(1.0, 0.45, 0.03), smoothstep(0.1, 0.5, heat));
	colour = mix(colour, vec3(1.0, 0.88, 0.45), smoothstep(0.55, 0.95, heat));
	ALBEDO = colour * 1.7;
	ALPHA = clamp(body * 1.3, 0.0, 1.0) * smoothstep(1.0, 0.7, up);
}
"""

static var _noise: NoiseTexture2D

var _light: OmniLight3D
var _time := randf() * 100.0


func _ready() -> void:
	var stone := _material(Color(0.3, 0.28, 0.27))
	var bark := _material(Color(0.16, 0.09, 0.05))
	var char_end := _material(Color(0.07, 0.05, 0.04))
	var ember := _material(Color(1.0, 0.3, 0.04), 2.2)

	_disc(0.72, 0.04, _material(Color(0.05, 0.04, 0.035)), 0.02)
	for i in 11:
		var angle := TAU * i / 11.0
		var rock := SphereMesh.new()
		rock.radius = randf_range(0.15, 0.21)
		rock.height = rock.radius * 1.5
		rock.radial_segments = 7
		rock.rings = 3
		_part(rock, stone, Vector3(cos(angle) * 0.78, 0.09, sin(angle) * 0.78),
				Vector3(randf(), randf() * TAU, randf()))
	for i in 12:  # the ember bed
		var coal := BoxMesh.new()
		coal.size = Vector3.ONE * randf_range(0.08, 0.15)
		var at := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 0.45
		_part(coal, ember if i % 2 == 0 else char_end, Vector3(at.x, 0.08, at.y),
				Vector3(randf(), randf(), randf()))
	for i in 5:  # logs leaning together
		var angle := TAU * i / 5.0 + 0.3
		var log_mesh := CylinderMesh.new()
		log_mesh.top_radius = 0.065
		log_mesh.bottom_radius = 0.095
		log_mesh.height = 0.95
		log_mesh.radial_segments = 7
		var out := Vector3(cos(angle), 0, sin(angle))
		var along := (Vector3.UP * 0.62 - out * 0.5).normalized()
		var wood := MeshInstance3D.new()
		wood.mesh = log_mesh
		wood.material_override = bark
		wood.transform = Transform3D(Basis(Quaternion(Vector3.UP, along)),
				out * 0.3 + Vector3.UP * 0.36)
		add_child(wood)

	if _noise == null:
		var source := FastNoiseLite.new()
		source.frequency = 0.035
		source.fractal_octaves = 3
		_noise = NoiseTexture2D.new()
		_noise.noise = source
		_noise.seamless = true
		_noise.normalize = true
	var shader := Shader.new()
	shader.code = FLAME
	# [width, height, x, z]
	for flame: Array in [[0.95, 1.55, 0.0, 0.0], [0.6, 1.0, 0.24, 0.12],
			[0.55, 0.9, -0.22, 0.14], [0.5, 0.8, 0.02, -0.24]]:
		var quad := QuadMesh.new()
		quad.size = Vector2(flame[0], flame[1])
		quad.center_offset = Vector3(0, flame[1] / 2.0, 0)
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("noise", _noise)
		material.set_shader_parameter("phase", randf())
		_part(quad, material, Vector3(flame[2], 0.12, flame[3]), Vector3.ZERO)

	_add_sparks()
	_add_smoke()
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.52, 0.16)
	_light.light_energy = LIGHT_ENERGY
	_light.omni_range = 12.0
	_light.position.y = 1.4
	add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	var flicker := sin(_time * 11.0) * 0.5 + sin(_time * 17.3) * 0.3 + sin(_time * 5.1) * 0.2
	_light.light_energy = LIGHT_ENERGY * (1.0 + flicker * 0.18)


func _add_sparks() -> void:
	var spark := BoxMesh.new()
	spark.size = Vector3.ONE * 0.03
	spark.material = _material(Color(1.0, 0.6, 0.15), 3.0)
	var sparks := CPUParticles3D.new()
	sparks.mesh = spark
	sparks.amount = 24
	sparks.lifetime = 1.6
	sparks.preprocess = 1.6
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.3
	sparks.direction = Vector3.UP
	sparks.spread = 22.0
	sparks.initial_velocity_min = 0.8
	sparks.initial_velocity_max = 2.0
	sparks.gravity = Vector3(0.25, 0.3, 0)
	sparks.scale_amount_min = 0.4
	sparks.position.y = 0.5
	add_child(sparks)


func _add_smoke() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = SMOKE
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 1.1
	puff.material = material
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(0.2, 0.18, 0.17, 0.0),
			Color(0.25, 0.23, 0.22, 0.28), Color(0.4, 0.4, 0.42, 0.0)])
	var smoke := CPUParticles3D.new()
	smoke.mesh = puff
	smoke.amount = 14
	smoke.lifetime = 4.0
	smoke.preprocess = 4.0
	smoke.direction = Vector3.UP
	smoke.spread = 10.0
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 0.9
	smoke.gravity = Vector3(0.12, 0.05, 0)
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.3
	smoke.color_ramp = fade
	smoke.position.y = 1.5
	add_child(smoke)


func _disc(radius: float, height: float, material: Material, lift: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	_part(mesh, material, Vector3(0, lift, 0), Vector3.ZERO)


func _part(mesh: Mesh, material: Material, at: Vector3, turn: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation = turn
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


static func _material(colour: Color, glow := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.95
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = colour
		material.emission_energy_multiplier = glow
	return material
