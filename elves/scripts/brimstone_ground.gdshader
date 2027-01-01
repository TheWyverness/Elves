shader_type spatial;
// Brimstone ground: burnt earth, drifts of ash, sulphur stains and glowing
// cracks. Everything is laid out from world position, so it follows any hills.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float metres = 4.0;  // per repeat of the textures

varying vec2 place;

vec2 scatter(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xx + p.yz) * p.zy);
}

float noise(vec2 at) {
	vec2 i = floor(at);
	vec2 f = smoothstep(0.0, 1.0, fract(at));
	return mix(mix(scatter(i).x, scatter(i + vec2(1, 0)).x, f.x),
			mix(scatter(i + vec2(0, 1)).x, scatter(i + vec2(1, 1)).x, f.x), f.y);
}

// How far a point is from the nearest edge between scattered cells.
float edge(vec2 at) {
	vec2 i = floor(at);
	vec2 f = fract(at);
	float near = 8.0;
	float next = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 cell = vec2(float(x), float(y));
			float far = length(cell + scatter(i + cell) - f);
			if (far < near) {
				next = near;
				near = far;
			} else {
				next = min(next, far);
			}
		}
	}
	return next - near;
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = cross(NORMAL, TANGENT);
}

void fragment() {
	vec2 uv = place / metres;
	vec3 colour = texture(albedo_map, uv).rgb * tint;

	float ash = smoothstep(0.5, 0.75, noise(place * 0.13 + 7.0));
	colour = mix(colour, vec3(dot(colour, vec3(0.33))) * 1.5, ash * 0.7);

	float stain = noise(place * 0.17 + 31.0) * 0.75 + noise(place * 0.9) * 0.25;
	float sulphur = smoothstep(0.68, 0.8, stain);
	colour = mix(colour, colour * vec3(1.35, 1.15, 0.35) + vec3(0.025, 0.018, 0.0), sulphur * 0.8);

	// Cracks only in some patches, so that fighters stay easy to pick out.
	vec2 bent = place * 0.55 + vec2(noise(place * 0.8), noise(place * 0.8 + 19.0)) * 0.8;
	float patches = smoothstep(0.55, 0.72, noise(place * 0.11 + 53.0));
	float line = edge(bent);
	// Thinner than a pixel in the distance, so faded out to stop shimmer.
	float seen = 1.0 - smoothstep(0.08, 0.25, length(fwidth(bent)));
	float crack = (1.0 - smoothstep(0.02, 0.07, line)) * patches * seen;
	float scorch = (1.0 - smoothstep(0.05, 0.22, line)) * patches * seen;

	ALBEDO = colour * (1.0 - scorch * 0.65);
	EMISSION = vec3(1.0, 0.1, 0.0) * crack * (1.6 + 0.4 * sin(TIME * 1.4 + place.x + place.y));
	NORMAL_MAP = texture(normal_map, uv).rgb;
	ROUGHNESS = texture(rough_map, uv).r;
}
