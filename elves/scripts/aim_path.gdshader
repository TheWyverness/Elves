shader_type spatial;
// A spell's path: two ribbons of light winding forwards inside a faint sheath.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 0.7;
uniform float path_length = 10.0;

varying vec3 local;

void vertex() {
	local = VERTEX;  // a unit cylinder, +Y towards the target
}

vec3 rich(vec3 c) {
	// Pushed away from grey, so that pale spells still stand out on bright ground.
	return clamp(mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, 1.5), 0.0, 1.0);
}

void fragment() {
	float along = (local.y + 0.5) * path_length;
	float around = atan(local.x, local.z) / 6.28318;
	float phase = fract(around * 2.0 - along * 0.32 + TIME * 0.9);
	float ribbon = pow(clamp(1.0 - abs(phase - 0.5) * 4.5, 0.0, 1.0), 1.6);
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float pulse = pow(fract(along * 0.3 - TIME * 1.3), 6.0);
	// Clear near the caster, so it never hides what is being aimed at.
	float fade = smoothstep(0.2, 2.5, along) * (1.0 - smoothstep(path_length - 0.5, path_length, along));

	ALBEDO = mix(rich(tint.rgb) * 0.75, vec3(1.0), ribbon * 0.3);
	ALPHA = clamp(ribbon * 0.9 + edge * 0.4 + pulse * 0.2 + 0.05, 0.0, 1.0) * fade * strength;
}
