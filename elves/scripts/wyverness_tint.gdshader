shader_type spatial;
// Recolours the red of the armour and wings to the team or tier colour, and
// leaves skin, hair and horns as painted.
render_mode cull_disabled;

uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color;
uniform bool solid;  // brighter, so that pale tier colours do not look bare
uniform bool masked;  // take what to dye from dye_mask, not from the paint
uniform sampler2D dye_mask : hint_default_black, filter_linear_mipmap;
uniform float gain = 1.0;  // evens out how dark a model's reds are painted

void fragment() {
	vec3 painted = texture(albedo, UV).rgb;
	vec3 srgb = pow(painted, vec3(1.0 / 2.2));
	float redness = (srgb.r - max(srgb.g, srgb.b)) / max(srgb.r, 0.001);
	// UV2.x is 0 on her head and hair. His mask already leaves his head out.
	float dyed = smoothstep(0.15, 0.35, redness) * smoothstep(0.08, 0.16, srgb.r) * UV2.x;
	if (masked) {
		dyed = texture(dye_mask, UV).r;
	}
	float shade = clamp(srgb.r * gain * (solid ? 2.2 : 1.6), 0.0, 1.0);
	ALBEDO = mix(painted, tint * shade * shade, dyed);
	ROUGHNESS = 0.55;
}
