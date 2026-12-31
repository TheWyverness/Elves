shader_type spatial;
// The Prism's sphere: red magic swirling inside a bright-rimmed glass.
render_mode unshaded, blend_mix, cull_back, shadows_disabled;

float wisps(vec3 p, float t) {
	for (int i = 1; i < 4; i++) {
		p += sin(p.yzx * float(i) * 1.7 + t) / float(i);
	}
	return 0.5 + 0.5 * sin(p.x + p.y + p.z);
}

varying vec3 local;

void vertex() {
	local = normalize(VERTEX);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float swirl = pow(wisps(local * 3.0, TIME * 1.8), 3.0);
	float rim = pow(1.0 - facing, 2.5);
	float heart = pow(facing, 5.0) * (0.8 + 0.2 * sin(TIME * 5.0));

	vec3 colour = vec3(0.16, 0.0, 0.01);
	colour = mix(colour, vec3(1.4, 0.02, 0.02), swirl);
	colour += vec3(1.6, 0.06, 0.05) * rim;
	colour += vec3(1.8, 0.7, 0.55) * heart;
	ALBEDO = colour;
}
