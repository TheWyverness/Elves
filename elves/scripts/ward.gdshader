shader_type spatial;
// The raised shield: a clear elven ward in the shape of a heater shield.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.16, 0.45, 1.0, 1.0);
uniform vec4 parry_tint : source_color = vec4(1.0, 0.76, 0.24, 1.0);
uniform float parry = 0.0;   // 1.0 while a hit would be parried
uniform float reveal = 1.0;  // grows from the middle as it is raised
uniform vec2 size = vec2(1.8, 1.3);  // metres, along the curve and up
uniform sampler2D emblem : filter_linear_mipmap, repeat_disable;
uniform sampler2D sigil : filter_linear_mipmap, repeat_disable;

float line(float d, float half_width) {
	float soft = max(fwidth(d), 0.003);
	return 1.0 - smoothstep(max(half_width, soft) - soft, max(half_width, soft) + soft, abs(d));
}

float picture(sampler2D image, vec2 at, float across) {
	vec2 uv = at / across + 0.5;
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	return texture(image, uv).a * inside;
}

void fragment() {
	vec2 p = (UV - 0.5) * size;  // x across, y up
	// Outline: a crest with a small peak, straight flanks, a pointed foot.
	float top = 0.55 + 0.07 * pow(1.0 - clamp(abs(p.x) / 0.8, 0.0, 1.0), 2.0);
	float low = clamp((0.05 - p.y) / 0.68, 0.0, 1.0);
	float half_width = 0.80 * sqrt(max(1.0 - pow(low, 1.7), 0.0));
	float edge = max(abs(p.x) - half_width, max(p.y - top, -0.63 - p.y));  // below 0 inside

	float inside = 1.0 - smoothstep(-0.005, 0.02, edge);
	float border = line(edge + 0.028, 0.022);
	float fillet = line(edge + 0.09, 0.008) * 0.7;
	float bloom = pow(clamp(1.0 + edge / 0.30, 0.0, 1.0), 2.0) * 0.46;

	float turn = TIME * 0.3;
	mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	vec2 face = vec2(FRONT_FACING ? p.x : -p.x, -p.y + 0.02);
	float seal = picture(sigil, spin * face, 0.98);
	float mark = picture(emblem, face, 0.44);

	// A glint that crosses the ward now and then.
	float sweep = fract(TIME * 0.45) * 4.0 - 2.0;
	float glint = pow(clamp(1.0 - abs(p.x + p.y * 0.6 - sweep) * 5.0, 0.0, 1.0), 2.0) * 0.14;

	float light = max(max(border * 0.95, fillet), max(seal * 0.6, mark * 0.7));
	float wash = 0.09 + bloom + glint + parry * 0.10;
	float alpha = clamp(light + wash * (1.0 - light), 0.0, 1.0) * inside;
	float grown = 1.0 - smoothstep(reveal * 1.2 - 0.12, reveal * 1.2, length(p));

	vec3 colour = mix(tint.rgb, parry_tint.rgb, parry);
	ALBEDO = mix(colour * 0.85, vec3(1.0), light * (0.2 + parry * 0.45));
	ALPHA = clamp(alpha * grown * mix(1.0, 1.55, parry), 0.0, 1.0);
}
