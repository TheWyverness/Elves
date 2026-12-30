shader_type spatial;
// Recolours the armour and wings to the team or tier colour, and leaves skin,
// hair and horns as painted. Each model's dye_mask says which is which.
render_mode cull_disabled;

uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color;
uniform bool solid;  // brighter, so that pale tier colours do not look bare
uniform sampler2D dye_mask : hint_default_black, filter_linear_mipmap;
uniform bool gain_in_mask;  // dye_mask's green holds gain / 4, part by part
uniform float gain = 1.0;  // evens out how dark a model's dyed parts are painted

void fragment() {
	vec3 painted = texture(albedo, UV).rgb;
	vec3 srgb = pow(painted, vec3(1.0 / 2.2));
	vec2 mask = texture(dye_mask, UV).rg;
	float dyed = mask.r;
	float lift = gain_in_mask ? mask.g * 4.0 : gain;
	float shade = clamp(srgb.r * lift * (solid ? 2.2 : 1.6), 0.0, 1.0);
	ALBEDO = mix(painted, tint * shade * shade, dyed);
	ROUGHNESS = 0.55;
}
