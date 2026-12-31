shader_type canvas_item;
// The land and sea of the world map: coastline, biomes, height shading and water.
// Places on the map are fractions of it (0-1), as in locations.gd.

uniform vec2 coast[16];
uniform int coast_points = 0;
uniform float aspect = 1.778;  // map width over height

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += noise(p) * amp;
		p = p * 2.03 + vec2(17.1, 9.2);
		amp *= 0.5;
	}
	return sum;
}

// Distance to the coast, positive on land. Points are scaled so both axes match.
float shore(vec2 p) {
	float best = 100.0;
	float side = -1.0;
	for (int i = 0, j = coast_points - 1; i < coast_points; j = i, i++) {
		vec2 a = coast[i] * vec2(aspect, 1.0);
		vec2 b = coast[j] * vec2(aspect, 1.0);
		vec2 e = b - a;
		vec2 w = p - a;
		best = min(best, length(w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0)));
		if ((a.y > p.y) != (b.y > p.y) && p.x < a.x + e.x * (p.y - a.y) / e.y) {
			side = -side;
		}
	}
	return best * side;
}

// How strongly a spot belongs to the area around "centre".
float area(vec2 p, vec2 centre, vec2 radius) {
	vec2 d = (p - centre * vec2(aspect, 1.0)) / radius;
	return 1.0 - smoothstep(0.55, 1.25, length(d));
}

float range_of(vec2 p, vec2 from, vec2 to, float width) {
	vec2 a = from * vec2(aspect, 1.0);
	vec2 e = to * vec2(aspect, 1.0) - a;
	vec2 w = p - a;
	float d = length(w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0));
	return exp(-d * d / (width * width));
}

float height(vec2 p) {
	float ridge = 1.0 - abs(fbm(p * 11.0) * 2.0 - 1.0);
	float mountains = range_of(p, vec2(0.33, 0.24), vec2(0.52, 0.19), 0.085)
			+ range_of(p, vec2(0.73, 0.49), vec2(0.82, 0.21), 0.07)
			+ range_of(p, vec2(0.07, 0.28), vec2(0.21, 0.19), 0.075);
	return fbm(p * 4.5) * 0.55 + mountains * ridge * ridge * 0.75;
}

void fragment() {
	vec2 p = UV * vec2(aspect, 1.0);
	// Bend the straight coast and region edges into ragged ones.
	vec2 bend = vec2(fbm(p * 7.0), fbm(p * 7.0 + 31.7)) - 0.5;
	float d = shore(p + bend * 0.11);
	vec2 q = p + bend * 0.16;
	vec3 colour;

	if (d < 0.0) {
		float deep = smoothstep(0.0, 0.17, -d);
		colour = mix(vec3(0.36, 0.62, 0.66), vec3(0.11, 0.27, 0.41), deep);
		colour = mix(colour, vec3(0.06, 0.15, 0.27), smoothstep(0.35, 0.75, fbm(p * 2.5)) * deep);
		// Contour lines that follow the coast, fading out to sea.
		float line = smoothstep(0.82, 1.0, cos(-d * 260.0)) * (1.0 - smoothstep(0.015, 0.085, -d));
		colour += line * 0.13;
		colour = mix(vec3(0.85, 0.92, 0.88), colour, smoothstep(0.0, 0.006, -d));
	} else {
		float h = height(q);
		colour = mix(vec3(0.35, 0.50, 0.23), vec3(0.58, 0.64, 0.31), smoothstep(0.2, 0.38, h));
		colour = mix(colour, vec3(0.67, 0.57, 0.35), smoothstep(0.36, 0.52, h));
		colour = mix(colour, vec3(0.45, 0.38, 0.31), smoothstep(0.52, 0.72, h));
		colour *= 0.88 + 0.24 * fbm(p * 26.0);

		float snow = area(q, vec2(0.14, 0.28), vec2(0.42, 0.30));
		colour = mix(colour, mix(vec3(0.70, 0.77, 0.84), vec3(0.94, 0.95, 0.97), fbm(p * 9.0)), snow);
		float desert = area(q, vec2(0.73, 0.77), vec2(0.45, 0.27));
		float dunes = sin((q.x * 0.6 + q.y) * 190.0 + fbm(p * 8.0) * 14.0) * 0.035;
		colour = mix(colour, mix(vec3(0.85, 0.70, 0.42), vec3(0.93, 0.82, 0.55), fbm(p * 6.0)) + dunes, desert);
		float marsh = area(q, vec2(0.49, 0.48), vec2(0.21, 0.15));
		colour = mix(colour, mix(vec3(0.20, 0.31, 0.24), vec3(0.36, 0.41, 0.25), fbm(p * 18.0)), marsh);
		float burnt = area(q, vec2(0.63, 0.23), vec2(0.23, 0.18));
		colour = mix(colour, mix(vec3(0.25, 0.17, 0.15), vec3(0.45, 0.28, 0.20), fbm(p * 12.0)), burnt);
		float crack = 1.0 - smoothstep(0.0, 0.022, abs(fbm(q * 17.0) - 0.5));
		colour = mix(colour, vec3(1.0, 0.45, 0.08), crack * area(q, vec2(0.63, 0.23), vec2(0.15, 0.12)));
		float waste = area(q, vec2(0.89, 0.37), vec2(0.24, 0.22));
		colour = mix(colour, mix(vec3(0.20, 0.17, 0.24), vec3(0.37, 0.32, 0.40), fbm(p * 14.0)), waste);

		// High ground shows its own colour through the biomes.
		float peak = smoothstep(0.62, 0.86, h);
		colour = mix(colour, mix(vec3(0.82, 0.84, 0.88), vec3(0.24, 0.18, 0.18), max(burnt, waste)), peak);

		// Light from the north west.
		float slope = h - height(q - vec2(0.006, 0.006));
		colour *= clamp(1.0 + slope * 7.0, 0.62, 1.35);

		vec3 beach = mix(vec3(0.87, 0.79, 0.57), vec3(0.83, 0.87, 0.91), snow);
		colour = mix(beach, colour, smoothstep(0.006, 0.022, d));
		colour = mix(vec3(0.20, 0.17, 0.12), colour, smoothstep(0.0, 0.0035, d));
	}

	// Paper grain and darkened edges.
	colour *= 0.95 + 0.1 * hash(floor(UV * vec2(aspect, 1.0) * 700.0));
	vec2 edge = UV * (1.0 - UV);
	colour *= mix(0.62, 1.0, smoothstep(0.0, 0.07, min(edge.x, edge.y * 1.4)));
	COLOR = vec4(colour, 1.0);
}
