extends RefCounted
## Trees built in code: a tapered trunk with real branches, and foliage made of
## many small cut-out cards painted with needles or leaves. A tree stands on its
## origin and is about 6.5 tall. Each shape is built once and then shared.

const Arena := preload("res://scripts/arena.gd")
const VARIANTS := 3
const ART := 256  # pixels across a foliage card
const SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float snow = 0.0;
varying float top;

void vertex() {
	top = COLOR.a;
	float time = TIME * 1.3 + MODEL_MATRIX[3].x + MODEL_MATRIX[3].z;
	float sway = 0.025 * smoothstep(1.5, 6.0, VERTEX.y);
	VERTEX.x += sin(time + VERTEX.y) * sway;
	VERTEX.z += cos(time * 0.8 + VERTEX.x * 2.0) * sway;
}

void fragment() {
	// Normals point out of the crown from either side of a card.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 paint = texture(art, UV);
	// Far away the mipmaps thin the cut-outs, so thicken them again.
	vec2 spread = fwidth(UV) * 256.0;
	ALPHA = paint.a * (1.0 + max(0.0, log2(max(spread.x, spread.y))) * 0.35);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	float frost = snow * smoothstep(0.5, 0.95, top) * smoothstep(0.2, 0.36, paint.g);
	ALBEDO = mix(paint.rgb * COLOR.rgb, vec3(0.82, 0.87, 0.95), frost);
	BACKLIGHT = ALBEDO * 0.6;
	ROUGHNESS = 1.0;
}
"""

static var _meshes := {}
static var _foliage := {}  # [species, snowy] -> material
static var _bark: StandardMaterial3D


## species is "pine" or "broadleaf".
static func mesh(species: String, variant: int, snowy := false) -> ArrayMesh:
	var key := [species, variant, snowy]
	if _meshes.has(key):
		return _meshes[key]
	var random := RandomNumberGenerator.new()
	random.seed = hash([species, variant])
	var wood := SurfaceTool.new()
	var cards := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	cards.begin(Mesh.PRIMITIVE_TRIANGLES)
	if species == "pine":
		_pine(random, wood, cards)
	else:
		_broadleaf(random, wood, cards)
	wood.index()
	var built := wood.commit()
	cards.commit(built)
	if _bark == null:
		_bark = Arena._textured(["pine_bark", 1.5, Color.WHITE], Color(0.28, 0.18, 0.11))
	built.surface_set_material(0, _bark)
	built.surface_set_material(1, _leaf_material(species, snowy))
	_meshes[key] = built
	return built


## Whorls of drooping boughs, shorter towards a pointed top.
static func _pine(random: RandomNumberGenerator, wood: SurfaceTool, cards: SurfaceTool) -> void:
	var height := random.randf_range(6.2, 6.9)
	_limb(wood, Vector3(0, -0.3, 0), Vector3(0, 0.35, 0), 0.6, 0.4, 10)  # root flare
	_limb(wood, Vector3(0, 0.3, 0), Vector3(0, 3.0, 0), 0.405, 0.27, 10)
	_limb(wood, Vector3(0, 3.0, 0), Vector3(0, height, 0), 0.27, 0.02, 8)
	var tiers := 15
	var turn := random.randf() * TAU
	for tier in tiers:
		var up := float(tier) / tiers
		var y := lerpf(1.9, height - 0.35, up)
		var reach := lerpf(2.1, 0.45, up)
		turn += 2.4
		var boughs := 7 if tier < 9 else 5
		for i in boughs:
			var angle := turn + TAU * i / boughs + random.randf_range(-0.25, 0.25)
			var out := Vector3(cos(angle), 0, sin(angle))
			var length := reach * random.randf_range(0.75, 1.15)
			var from := Vector3(0, y + random.randf_range(-0.12, 0.12), 0)
			var middle := from + out * length * 0.55 + Vector3.DOWN * length * 0.2
			var tip := from + out * length + Vector3.DOWN * length * 0.22
			_limb(wood, from, middle, 0.06 * (1.0 - up) + 0.015, 0.02, 3)
			var side := out.cross(Vector3.UP) * length * 0.34
			var shade := random.randf_range(0.75, 1.1)
			# A flat spray along the bough and a hanging one across it.
			_card(cards, from.lerp(middle, 0.2), tip, side, shade)
			_card(cards, from.lerp(middle, 0.5), tip + Vector3.DOWN * 0.05,
					Vector3.UP * length * 0.2 + side * 0.25, shade * 0.75)
	for i in 4:  # the leading shoot
		var side := Vector3(0.22, 0, 0).rotated(Vector3.UP, PI * i / 4.0)
		_card(cards, Vector3(0, height - 0.7, 0), Vector3(0, height + 0.15, 0), side, 0.85)


## A short trunk that forks into spreading boughs, each ending in clumps of leaves.
static func _broadleaf(random: RandomNumberGenerator, wood: SurfaceTool,
		cards: SurfaceTool) -> void:
	var fork := Vector3(random.randf_range(-0.15, 0.15), 2.5, random.randf_range(-0.15, 0.15))
	_limb(wood, Vector3(0, -0.3, 0), Vector3(0, 0.35, 0), 0.62, 0.42, 10)  # root flare
	_limb(wood, Vector3(0, 0.3, 0), fork, 0.425, 0.29, 10)
	var crown := Vector3(0, 4.2, 0)
	var tips: Array[Vector3] = [crown + Vector3(0, 1.5, 0), crown]
	_limb(wood, fork + Vector3.DOWN * 0.1, crown, 0.285, 0.09, 10)
	_limb(wood, crown, tips[0], 0.09, 0.02, 5)
	var turn := random.randf() * TAU
	for i in 6:
		var angle := turn + TAU * i / 6.0 + random.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		var from := fork.lerp(crown, random.randf_range(0.0, 0.7))
		var elbow := from + out * random.randf_range(0.8, 1.1) \
				+ Vector3.UP * random.randf_range(0.4, 0.9)
		_limb(wood, from, elbow, 0.15, 0.08, 6)
		tips.append(elbow + Vector3.UP * 0.35)  # leaves low in the crown too
		for j in 2:
			var bend := out.rotated(Vector3.UP, random.randf_range(0.3, 0.9) * (j * 2 - 1))
			var tip := elbow + bend * random.randf_range(0.6, 1.0) \
					+ Vector3.UP * random.randf_range(0.1, 1.0)
			_limb(wood, elbow, tip, 0.08, 0.015, 4)
			tips.append(tip)
	for tip in tips:
		for i in 26:
			var at := tip + _any(random) * random.randf_range(0.15, 0.75)
			var facing := (_any(random) + (at - crown).normalized()).normalized()
			var along := facing.cross(_any(random)).normalized()
			var side := facing.cross(along) * 0.38
			# Darker deep inside the crown and underneath.
			var shade := clampf(0.45 + (at - crown).length() * 0.22 + (at.y - crown.y) * 0.12,
					0.45, 1.15) * random.randf_range(0.85, 1.1)
			_card(cards, at - along * 0.38, at + along * 0.38, side, shade, crown)


static func _any(random: RandomNumberGenerator) -> Vector3:
	return Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1),
			random.randf_range(-1, 1)).normalized()


## A tapered length of trunk or branch.
static func _limb(tool: SurfaceTool, from: Vector3, to: Vector3, wide: float,
		narrow: float, sides: int) -> void:
	var along := (to - from).normalized()
	var x := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.BACK).normalized()
	var z := x.cross(along)
	for i in sides:
		var a := x.rotated(along, TAU * i / sides)
		var b := x.rotated(along, TAU * (i + 1) / sides)
		# Clockwise seen from outside, which Godot takes as the front.
		for corner: Array in [[from, a, wide], [to, a, narrow], [from, b, wide],
				[from, b, wide], [to, a, narrow], [to, b, narrow]]:
			tool.set_normal(corner[1])
			tool.add_vertex(corner[0] + corner[1] * corner[2])


## A card of foliage from stem to tip, side being half its width. Its normals
## point away from the middle of the tree, so the crown is lit as one mass.
static func _card(tool: SurfaceTool, stem: Vector3, tip: Vector3, side: Vector3,
		shade: float, middle := Vector3.INF) -> void:
	var corners := [[stem - side, Vector2(0, 1)], [tip - side, Vector2(0, 0)],
			[stem + side, Vector2(1, 1)], [stem + side, Vector2(1, 1)],
			[tip - side, Vector2(0, 0)], [tip + side, Vector2(1, 0)]]
	for corner: Array in corners:
		var at: Vector3 = corner[0]
		var from := middle if middle != Vector3.INF else Vector3(0, at.y - 0.6, 0)
		var normal := (at - from).normalized().lerp(Vector3.UP, 0.25).normalized()
		tool.set_normal(normal)
		tool.set_uv(corner[1])
		# Alpha says how much snow settles here.
		tool.set_color(Color(shade, shade, shade, clampf(normal.y * 1.4, 0.0, 1.0)))
		tool.add_vertex(at)


static func _leaf_material(species: String, snowy: bool) -> ShaderMaterial:
	var key := [species, snowy]
	if not _foliage.has(key):
		var shader := Shader.new()
		shader.code = SHADER
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("art",
				_needles() if species == "pine" else _leaves())
		material.set_shader_parameter("snow", 0.75 if snowy else 0.0)
		_foliage[key] = material
	return _foliage[key]


## A twig with side shoots, bristling with needles.
static func _needles() -> ImageTexture:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var image := Image.create_empty(ART, ART, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.12, 0.23, 0.12, 0.0))  # clear, but green at the edges
	var twig := Color(0.24, 0.16, 0.09)
	var shoots: Array = [[Vector2(128, 255), Vector2(128, 12)]]
	for i in 7:
		var base := Vector2(128, 232 - i * 29)
		for side: float in [-1.0, 1.0]:
			var reach := 105.0 - i * 11.0
			shoots.append([base, base + Vector2(side * reach, -reach * 0.55)])
	for shoot: Array in shoots:
		var from: Vector2 = shoot[0]
		var to: Vector2 = shoot[1]
		var along := (to - from).normalized()
		for i in int(from.distance_to(to) / 2.2):
			var base := from + along * i * 2.2
			var colour := Color(0.09, 0.2, 0.11).lerp(Color(0.27, 0.42, 0.18), random.randf())
			for side: float in [-1.0, 1.0]:
				var way := along.rotated(side * random.randf_range(0.6, 1.1))
				_stroke(image, base, base + way * random.randf_range(13, 24), 1.3, colour)
		_stroke(image, from, to, 1.6, twig)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## A spray of pointed leaves, each with a midrib.
static func _leaves() -> ImageTexture:
	var random := RandomNumberGenerator.new()
	random.seed = 23
	var image := Image.create_empty(ART, ART, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.2, 0.34, 0.1, 0.0))
	_stroke(image, Vector2(128, 254), Vector2(128, 90), 2.0, Color(0.25, 0.17, 0.09))
	for i in 62:
		var centre := Vector2(128, 122) + Vector2.from_angle(random.randf() * TAU) \
				* sqrt(random.randf()) * 93.0
		var along := Vector2.from_angle(random.randf() * TAU)
		var length := random.randf_range(20, 30)
		var colour := Color(0.14, 0.27, 0.07).lerp(Color(0.42, 0.55, 0.16), random.randf())
		for step in int(length * 2):
			var t := step / (length * 2.0)
			var spine := centre + along * (t - 0.5) * length
			var half := sin(PI * pow(t, 0.8)) * length * 0.27
			_stroke(image, spine, spine + along.orthogonal() * half, 1.0, colour)
			_stroke(image, spine, spine - along.orthogonal() * half, 1.0, colour.darkened(0.15))
		_stroke(image, centre - along * length * 0.5, centre + along * length * 0.35,
				0.8, colour.lightened(0.2))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _stroke(image: Image, from: Vector2, to: Vector2, width: float,
		colour: Color) -> void:
	var steps := maxi(int(from.distance_to(to)), 1)
	var size := maxi(roundi(width), 1)
	for i in steps + 1:
		var at := from.lerp(to, float(i) / steps)
		image.fill_rect(Rect2i(Vector2i(at), Vector2i(size, size))
				.intersection(Rect2i(0, 0, ART, ART)), colour)
