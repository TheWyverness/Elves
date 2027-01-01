shader_type canvas_item;
// The land and sea of the world map: coastline, biomes, height shading and water.
// Positions here are map units (as in locations.gd) divided by 648.

uniform vec2 coast[32];
uniform int coast_points = 0;
uniform vec4 isles[16];  // middle x, y, half width, half height
uniform int isle_count = 0;
uniform vec2 world = vec2(5.556, 3.704);  // size of the whole map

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
		vec2 a = coast[i];
		vec2 b = coast[j];
		vec2 e = b - a;
		vec2 w = p - a;
		best = min(best, length(w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0)));
		if ((a.y > p.y) != (b.y > p.y) && p.x < a.x + e.x * (p.y - a.y) / e.y) {
			side = -side;
		}
	}
	return best * side;
}

// The same for the nearest of the islands.
float isle(vec2 p) {
	float best = -100.0;
	for (int i = 0; i < isle_count; i++) {
		vec2 r = isles[i].zw;
		best = max(best, (1.0 - length((p - isles[i].xy) / r)) * min(r.x, r.y));
	}
	return best;
}

// How strongly a spot belongs to the area around "centre", in map units.
float area(vec2 p, vec2 centre, vec2 radius) {
	vec2 d = (p - centre / 648.0) / (radius / 648.0);
	return 1.0 - smoothstep(0.65, 1.2, length(d));
}

float range_of(vec2 p, vec2 from, vec2 to, float width) {
	vec2 a = from / 648.0;
	vec2 e = to / 648.0 - a;
	vec2 w = p - a;
	float d = length(w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0));
	return exp(-d * d / (width * width));
}

float height(vec2 p) {
	float ridge = 1.0 - abs(fbm(p * 11.0) * 2.0 - 1.0);
	// The ring of Demon Mountain and the peak in its middle.
	vec2 from_centre = (p - vec2(1800.0, 1200.0) / 648.0) / (vec2(620.0, 485.0) / 648.0);
	float ring = exp(-pow((length(from_centre) - 1.05) / 0.2, 2.0));
	ring += exp(-dot(from_centre, from_centre) * 14.0);
	float mountains = ring
			+ range_of(p, vec2(1080.0, 580.0), vec2(1360.0, 690.0), 0.13)
			+ range_of(p, vec2(2540.0, 330.0), vec2(2860.0, 270.0), 0.13)
			+ range_of(p, vec2(3000.0, 500.0), vec2(3310.0, 490.0), 0.13)
			+ range_of(p, vec2(2540.0, 1860.0), vec2(2760.0, 1870.0), 0.11);
	return fbm(p * 4.5) * 0.55 + mountains * ridge * ridge * 0.75;
}

void fragment() {
	vec2 p = UV * world;
	// Bend the straight coast and region edges into ragged ones.
	vec2 bend = vec2(fbm(p * 7.0), fbm(p * 7.0 + 31.7)) - 0.5;
	float mainland = shore(p + bend * 0.11);
	float islands = isle(p + bend * 0.09);
	float d = max(mainland, islands);
	vec2 q = p + bend * 0.16;
	vec3 colour;

	if (d < 0.0) {
		float deep = smoothstep(0.0, 0.17, -d);
		colour = mix(vec3(0.36, 0.62, 0.66), vec3(0.11, 0.27, 0.41), deep);
		colour = mix(colour, vec3(0.06, 0.15, 0.27), smoothstep(0.35, 0.75, fbm(p * 2.5)) * deep);
		// Warm, bright shallows round the isles, and ice in the far north.
		float warm = area(q, vec2(450.0, 1300.0), vec2(750.0, 1150.0));
		colour = mix(colour, mix(vec3(0.25, 0.80, 0.76), vec3(0.07, 0.45, 0.60), smoothstep(0.0, 0.22, -d)), warm * 0.85);
		// Contour lines that follow the coast, fading out to sea.
		float line = smoothstep(0.82, 1.0, cos(-d * 260.0)) * (1.0 - smoothstep(0.015, 0.085, -d));
		colour += line * 0.13;
		float ice = area(q, vec2(1900.0, 0.0), vec2(1700.0, 520.0));
		colour = mix(colour, vec3(0.80, 0.88, 0.94), ice * smoothstep(0.52, 0.6, fbm(p * 9.0)));
		colour = mix(vec3(0.85, 0.92, 0.88), colour, smoothstep(0.0, 0.006, -d));
	} else {
		float h = height(q);
		colour = mix(vec3(0.35, 0.50, 0.23), vec3(0.58, 0.64, 0.31), smoothstep(0.2, 0.38, h));
		colour = mix(colour, vec3(0.67, 0.57, 0.35), smoothstep(0.36, 0.52, h));
		colour = mix(colour, vec3(0.45, 0.38, 0.31), smoothstep(0.52, 0.72, h));
		float woodland = area(q, vec2(3050.0, 1200.0), vec2(700.0, 950.0));
		colour = mix(colour, mix(vec3(0.20, 0.38, 0.16), vec3(0.45, 0.57, 0.24), fbm(p * 8.0)), woodland * 0.75);
		colour *= 0.88 + 0.24 * fbm(p * 26.0);

		float tropics = step(mainland, islands);
		colour = mix(colour, mix(vec3(0.13, 0.50, 0.23), vec3(0.45, 0.72, 0.25), fbm(p * 10.0)), tropics);
		float snow = area(q, vec2(1900.0, 200.0), vec2(1500.0, 680.0));
		colour = mix(colour, mix(vec3(0.70, 0.77, 0.84), vec3(0.94, 0.95, 0.97), fbm(p * 9.0)), snow);
		float desert = area(q, vec2(1800.0, 2230.0), vec2(1250.0, 640.0));
		float dunes = sin((q.x * 0.6 + q.y) * 190.0 + fbm(p * 8.0) * 14.0) * 0.035;
		colour = mix(colour, mix(vec3(0.85, 0.70, 0.42), vec3(0.93, 0.82, 0.55), fbm(p * 6.0)) + dunes, desert);
		// Brimstone: ash, dark rock, sulphur stains and glowing cracks.
		float burnt = area(q, vec2(1800.0, 1200.0), vec2(830.0, 660.0));
		colour = mix(colour, mix(vec3(0.20, 0.13, 0.13), vec3(0.43, 0.27, 0.20), fbm(p * 12.0)), burnt);
		colour = mix(colour, vec3(0.66, 0.55, 0.14), burnt * smoothstep(0.6, 0.74, fbm(p * 6.0 + 5.3)) * 0.7);
		float crack = 1.0 - smoothstep(0.0, 0.02, abs(fbm(q * 13.0) - 0.5));
		colour = mix(colour, vec3(1.0, 0.45, 0.08), crack * area(q, vec2(1800.0, 1200.0), vec2(620.0, 500.0)));

		// High ground shows its own colour through the biomes.
		float peak = smoothstep(0.62, 0.86, h);
		colour = mix(colour, mix(vec3(0.82, 0.84, 0.88), vec3(0.24, 0.18, 0.18), burnt), peak);

		// Light from the north west.
		float slope = h - height(q - vec2(0.006, 0.006));
		colour *= clamp(1.0 + slope * 7.0, 0.62, 1.35);

		vec3 beach = mix(vec3(0.87, 0.79, 0.57), vec3(0.83, 0.87, 0.91), snow);
		beach = mix(beach, vec3(0.97, 0.93, 0.76), tropics);
		beach = mix(beach, vec3(0.20, 0.15, 0.14), burnt);
		colour = mix(beach, colour, smoothstep(0.006, 0.022 + tropics * 0.012, d));
		colour = mix(vec3(0.20, 0.17, 0.12), colour, smoothstep(0.0, 0.0035, d));
	}

	// Paper grain and darkened edges.
	colour *= 0.95 + 0.1 * hash(floor(p * 700.0));
	vec2 edge = min(p, world - p);
	colour *= mix(0.62, 1.0, smoothstep(0.0, 0.16, min(edge.x, edge.y)));
	COLOR = vec4(colour, 1.0);
}
