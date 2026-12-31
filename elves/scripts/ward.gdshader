shader_type spatial;
// The raised shield: a magical ward, a domed spell circle of rings, runes and light.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.13, 0.34, 1.0, 1.0);
uniform float reveal = 1.0;  // the circle draws itself outwards as it is raised
uniform sampler2D runes : filter_linear_mipmap, repeat_enable;
uniform sampler2D sigil : filter_linear_mipmap, repeat_disable;

float ring(float r, float at, float half_width) {
	float soft = max(fwidth(r), 0.004);
	return 1.0 - smoothstep(half_width, half_width + soft * 1.5, abs(r - at));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

vec2 turned(vec2 p, float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;  // the rim is at radius 1
	float r = length(p);
	float a = atan(p.y, p.x);

	// Rings, with a wide soft halo around the outer one.
	float lines = max(ring(r, 0.955, 0.012), ring(r, 0.76, 0.008));
	lines = max(lines, ring(r, 0.54, 0.006) * 0.8);
	float halo = exp(-pow((r - 0.955) * 13.0, 2.0)) * 0.45;

	// A band of runes turning between the two outer rings.
	vec2 band_uv = vec2(fract(a / TAU + TIME * 0.05) * 2.0, (0.945 - r) / 0.175);
	float band = step(0.0, band_uv.y) * step(band_uv.y, 1.0);
	// Explicit gradients, so that no seam shows where the angle wraps.
	float glyphs = textureGrad(runes, band_uv, dFdx(p) * 1.5, dFdy(p) * 1.5).a * band;

	// The sigil turns the other way at the heart.
	vec2 s = turned(p, -TIME * 0.35) / 1.1 + 0.5;
	float seal = texture(sigil, s).a * step(r, 0.54);

	// Spokes of light ticking round between the inner rings.
	float spokes = pow(abs(cos((a - TIME * 0.6) * 6.0)), 60.0)
			* smoothstep(0.54, 0.6, r) * (1.0 - smoothstep(0.68, 0.76, r));

	// Living energy drifting across the dome, and waves running outwards.
	float flow = noise(turned(p, TIME * 0.4) * 3.5) * 0.6 + noise(p * 7.0 - TIME * 1.3) * 0.4;
	float veins = pow(1.0 - abs(flow * 2.0 - 1.0), 6.0) * smoothstep(0.1, 0.9, r);
	float wave = pow(fract(r * 1.6 - TIME * 0.8), 6.0);

	float light = clamp(max(max(lines, glyphs), max(seal * 0.75, spokes * 0.7)), 0.0, 1.0);
	float wash = 0.05 + 0.16 * r * r + veins * 0.3 + wave * 0.14;
	float inside = 1.0 - smoothstep(0.955, 1.0, r);
	float alpha = max(clamp(light + wash * (1.0 - light), 0.0, 1.0) * inside, halo);
	float front = reveal * 1.15;
	float grown = 1.0 - smoothstep(front - 0.1, front, r);
	float pulse = 0.92 + 0.08 * sin(TIME * 4.0);

	ALBEDO = tint.rgb * (1.2 + light * 1.1 + veins * 0.6);
	ALPHA = clamp(alpha * grown * pulse, 0.0, 1.0);
}
