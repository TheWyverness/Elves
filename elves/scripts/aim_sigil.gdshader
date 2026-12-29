shader_type spatial;
// The mark at the end of a spell's path. Always faces the camera.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 0.7;
uniform sampler2D emblem : filter_linear_mipmap, repeat_disable;
uniform sampler2D sigil : filter_linear_mipmap, repeat_disable;
uniform sampler2D halo : filter_linear_mipmap, repeat_disable;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

vec2 turned(vec2 uv, float angle) {
	uv -= 0.5;
	return vec2(uv.x * cos(angle) - uv.y * sin(angle), uv.x * sin(angle) + uv.y * cos(angle)) + 0.5;
}

vec3 rich(vec3 c) {
	// Pushed away from grey, so that pale spells still stand out on bright ground.
	return clamp(mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, 1.5), 0.0, 1.0);
}

void fragment() {
	float seal = texture(sigil, turned(UV, TIME * 0.6)).a;
	float ring = texture(halo, turned(UV, -TIME * 1.1)).a;
	vec2 small = (UV - 0.5) * 2.3 + 0.5;
	float inside = step(0.0, small.x) * step(small.x, 1.0) * step(0.0, small.y) * step(small.y, 1.0);
	float mark = texture(emblem, small).a * inside;
	float light = max(seal, mark * 0.85);

	vec3 colour = rich(tint.rgb);
	ALBEDO = mix(colour * 0.55, mix(colour, vec3(1.0), 0.3), light);
	ALPHA = clamp(light + ring * 0.55 * (1.0 - light), 0.0, 1.0) * strength;
}
