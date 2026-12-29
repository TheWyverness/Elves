shader_type spatial;
// The ground reticle: a rune-bound circle or fan, with the ability's emblem.
// Everything is measured in metres, so the bright rim is exactly the reach.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 0.7;       // 1.0 when it would land on someone
uniform float reach = 3.0;
uniform float arc = 6.28318;
uniform float emblem_ahead = 0.0;   // metres from the middle, forwards
uniform float emblem_size = 1.5;
uniform sampler2D emblem : filter_linear_mipmap, repeat_disable;
uniform sampler2D sigil : filter_linear_mipmap, repeat_disable;
uniform sampler2D runes : filter_linear_mipmap, repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest;

varying vec2 spot;  // x to the right, y backwards

void vertex() {
	spot = VERTEX.xz;
}

float line(float d, float half_width) {
	float soft = max(fwidth(d), 0.004);
	return 1.0 - smoothstep(max(half_width, soft) - soft, max(half_width, soft) + soft, abs(d));
}

float picture(sampler2D image, vec2 at, float size) {
	vec2 uv = at / size + 0.5;
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	return textureGrad(image, uv, dFdx(at) / size, dFdy(at) / size).a * inside;
}

vec3 rich(vec3 c) {
	// Pushed away from grey, so that pale spells still stand out on bright ground.
	return clamp(mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, 1.5), 0.0, 1.0);
}

void fragment() {
	float r = length(spot);
	float theta = atan(spot.x, -spot.y);
	bool full = arc > 6.27;
	float half_arc = arc * 0.5;

	float inside = 1.0 - smoothstep(reach - 0.01, reach + 0.03, r);
	float side = 100.0;  // metres to the nearer straight edge
	if (!full) {
		float off = half_arc - abs(theta);
		inside *= smoothstep(-0.02, 0.02, off * r);
		side = r * sin(clamp(off, 0.0, 1.5708));
	}
	float from_rim = reach - r;

	// Outline: a fine bright edge with a soft bloom inside it.
	float core = line(from_rim - 0.06, 0.05);
	float bloom = pow(clamp(1.0 - from_rim / 0.8, 0.0, 1.0), 2.0) * 0.48;
	if (!full) {
		float fade = smoothstep(0.2, reach * 0.6, r);
		core = max(core, line(side - 0.045, 0.036) * fade);
		bloom = max(bloom, pow(clamp(1.0 - side / 0.55, 0.0, 1.0), 2.0) * 0.36 * fade);
	}
	float inner = line(from_rim - 0.56, 0.018) * 0.7;

	// Runes circling just inside the rim, the same size whatever the reach.
	const float BAND = 0.34;
	float middle = max(reach - 0.33, 0.2);
	float repeats = max(1.0, floor(6.28318 * middle / (BAND * 10.667) + 0.5));
	vec2 uv = vec2(theta / 6.28318 * repeats + TIME * 0.025, 0.5 - (r - middle) / BAND);
	float in_band = step(0.0, uv.y) * step(uv.y, 1.0);
	float blur = length(fwidth(spot)) / (BAND * 10.667);
	float script = textureGrad(runes, uv, vec2(blur, 0.0), vec2(0.0, length(fwidth(spot)) / BAND)).a * in_band;

	// The emblem, over a slowly turning sigil.
	vec2 at = spot + vec2(0.0, emblem_ahead);
	float mark = picture(emblem, at, emblem_size);
	float turn = TIME * 0.35;
	mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	float seal = picture(sigil, spin * at, emblem_size * 1.85);

	// A ripple running outwards, quicker over a target.
	float wave = fract(TIME * mix(0.35, 0.8, step(0.9, strength)));
	float ripple = pow(clamp(1.0 - abs(r / reach - wave) * 7.0, 0.0, 1.0), 2.0) * (1.0 - wave) * 0.24;

	float light = max(max(core, script * 0.9), max(inner, mark * 0.75));
	light = max(light, seal * 0.45);
	float wash = 0.08 + bloom + ripple;
	// A dark contour outside the rim sets it off from sand and snow.
	float contour = max(line(from_rim + 0.02, 0.03), line(from_rim - 0.15, 0.025)) * 0.45 * (1.0 - core);
	float alpha = clamp(light + wash * (1.0 - light), 0.0, 1.0) * inside;
	alpha = max(alpha, contour * step(r, reach + 0.08)) * strength;

	// Drawn through hills so it is never lost, but dimmed behind whatever
	// stands in front of it, so that it does not paint over fighters.
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec4 front = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float hidden = smoothstep(0.25, 0.6, front.z / front.w - VERTEX.z);
	alpha *= mix(1.0, 0.35, hidden);

	// Deep colour in the wash and pale in the lines, to read on snow and in the dark.
	vec3 deep = rich(tint.rgb) * 0.62;
	vec3 pale = mix(rich(tint.rgb), vec3(1.0), 0.3);
	ALBEDO = mix(deep, pale, clamp(light * 1.2, 0.0, 1.0)) * (1.0 - contour * 1.6 * (1.0 - light));
	ALPHA = alpha;
}
