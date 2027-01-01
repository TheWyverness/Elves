shader_type sky;
// The photographed sky with its own high sun dimmed, and a low orange sun drawn
// where the outdoor light comes from.

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform vec2 photo_sun;  // where the sun is in the photograph, in its UV
uniform vec3 sun_colour : source_color = vec3(1.0, 0.62, 0.3);
uniform float smoke = 0.0;  // 0 is a clear sky, 1 is all volcanic smoke

vec2 uv_of(vec3 way) {
	return vec2(fract(atan(way.x, -way.z) / TAU), acos(clamp(way.y, -1.0, 1.0)) / PI);
}

vec3 way_of(vec2 uv) {
	float around = uv.x * TAU;
	float down = uv.y * PI;
	return vec3(sin(around) * sin(down), cos(down), -cos(around) * sin(down));
}

void sky() {
	vec3 sun = LIGHT0_DIRECTION;
	// Turned so the photograph's sunny side is the side the new sun is on.
	float turn = photo_sun.x - uv_of(sun).x;
	vec2 uv = uv_of(EYEDIR) + vec2(turn, 0.0);
	vec3 colour = textureLod(panorama, uv, 0.0).rgb;

	// Take the old sun out: cap brightness, hardest around where it was.
	float old = smoothstep(0.75, 0.98, dot(way_of(uv), way_of(photo_sun)));
	float cap = mix(1.6, 0.55, old);
	colour /= max(1.0, max(colour.r, max(colour.g, colour.b)) / cap);

	// Brimstone smoke: dark red overhead, ember orange low down.
	float height = smoothstep(0.0, 0.5, EYEDIR.y);
	float light = dot(colour, vec3(0.3, 0.6, 0.1));
	vec3 fumes = mix(vec3(0.75, 0.15, 0.035), vec3(0.05, 0.018, 0.025), height) * (0.35 + light * 1.4);
	colour = mix(colour, fumes, smoke);

	// Evening warmth along the horizon, strongest towards the sun.
	float facing = max(dot(EYEDIR, sun), 0.0);
	float low = pow(1.0 - clamp(EYEDIR.y, 0.0, 1.0), 4.0);
	colour = mix(colour, colour * vec3(1.3, 0.85, 0.6), low * (0.35 + 0.65 * facing));
	colour += sun_colour * (pow(facing, 12.0) * 0.25 + pow(facing, 300.0) * 0.9);
	colour += sun_colour * smoothstep(0.99968, 0.99984, facing) * 14.0;
	COLOR = colour;
}
