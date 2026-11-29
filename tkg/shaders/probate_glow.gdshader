shader_type canvas_item;
render_mode unshaded;

// Probate's weld light. TEXTURE is the hull's light map from ProbateGlow: r the part (x40),
// g the pixel's row along its seam, b the art's own lightness. Every lit pixel is set to a
// colour off its part's ramp (the art's own colours), stepped with a 4x4 Bayer dither; at
// rest it is left alone. Why: docs/why/ProbateGlow.md#weld-light

uniform sampler2D ramps : filter_nearest;
uniform ivec3 ramp_n = ivec3(1, 1, 1);
uniform vec2 size = vec2(1.0);
uniform float t = 0.0;
uniform float chaos = 0.0;
uniform float breath = 0.5;
uniform float glass = 1.0;
uniform float strip = 1.0;
uniform float seed = 0.0;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

// a hot bead crawling down the seam's rows, from above the hull to below it, over and over
float crawl(float g, float speed, float width) {
	float pos = mod(t * speed + seed, size.y + 40.0) - 20.0;
	return exp(-abs(g - pos) / width);
}

void fragment() {
	vec2 px = floor(UV * size);
	vec4 d = texture(TEXTURE, (px + 0.5) / size);
	int part = int(round(d.r * 255.0 / 40.0));
	if (part == 0 || d.a < 0.5) {
		discard;
	}
	float lum = d.b;
	float g = d.g * 255.0;
	float lvl = 1.0;
	int row = 0;
	int n = ramp_n.x;
	if (part == 1) {
		vec2 cell = floor(px / 2.0);
		float shimmer = hash3(vec3(cell, floor(t * 6.0) + seed));
		lvl = 0.9 + 0.2 * breath + 0.22 * (shimmer - 0.5) + 0.4 * crawl(g, 26.0, 3.0);
		// a worn hull's bead cools for half a second now and then
		if (hash3(vec3(cell, floor(t * 2.0) + 71.0)) < 0.35 * chaos) {
			lvl *= 0.6;
		}
	} else if (part == 2) {
		float cyc = floor(t / 1.8);
		float hum = hash3(vec3(cyc, 3.0, seed)) < 0.4 * chaos ? 0.0 : 1.0;
		lvl = 0.88 + 0.7 * hum * crawl(g, 55.0, 4.0) + 0.08 * breath;
	} else if (part == 3) {
		lvl = glass;
		row = 1;
		n = ramp_n.y;
	} else {
		lvl = strip * (1.0 + 0.06 * (hash3(vec3(floor(px.y / 3.0), floor(t * 8.0), seed)) - 0.5));
		row = 2;
		n = ramp_n.z;
	}
	if (abs(lvl - 1.0) < 0.04) {
		discard;
	}
	float want = clamp(lum * lvl, 0.0, 1.0);
	// the fractional index along the ramp, by lightness
	float idx = 0.0;
	float prev = texelFetch(ramps, ivec2(0, row * 2 + 1), 0).r;
	if (want > prev) {
		idx = float(n - 1);
		for (int i = 1; i < 32; i++) {
			if (i >= n) {
				break;
			}
			float li = texelFetch(ramps, ivec2(i, row * 2 + 1), 0).r;
			if (want <= li) {
				idx = float(i - 1) + (want - prev) / max(li - prev, 0.0001);
				break;
			}
			prev = li;
		}
	}
	int lo = int(floor(idx));
	ivec2 q = ivec2(int(mod(px.x, 4.0)), int(mod(px.y, 4.0)));
	float th = (BAYER[q.y * 4 + q.x] + 0.5) / 16.0;
	int pick = clamp(lo + ((idx - float(lo)) > th ? 1 : 0), 0, n - 1);
	COLOR = vec4(texelFetch(ramps, ivec2(pick, row * 2), 0).rgb, 1.0);
}
