// THE FIELD'S ZOOM (Jon, Dec 10): the far sky behind LOCAL, the map and the
// chart as one picture zoomed out a step a distance (`NavField.zoom_step`),
// about your ship on a hop, on the camera's clock. `fz_on` false is today's
// sky (`bgLight`), untouched; at `fz_s` 1 and `fz_b` 0 this draws it too.
// Why: docs/why/NavField.md#field-zoom
// Needs `chart_kit.gdshaderinc` and `chart_bg.gdshaderinc`.

uniform bool fz_on = false;
// world px a screen px: 1 on LOCAL, the step on the map, its square on the chart
uniform float fz_s = 1.0;
// the world point at the frame's centre (a world point x = sp * fz_s + fz_b)
uniform vec2 fz_b = vec2(0.0);

// the step between the field's three depths of stars (cells 11, 24, 52 px)
const float FZ_Q = 2.2;
// a depth fades out over this much of a step below the deepest's size
const float FZ_FADE = 1.0;
// a far galaxy fades out between these sizes on screen (px)
const float FZ_GAL_LO = 1.5;
const float FZ_GAL_HI = 3.5;

// a point of the layer sliding `f` of the pan, in the zoomed field
vec2 fzAt(vec2 sp, float f) {
	return (sp - u_skyPan * f) * fz_s + fz_b + vec2(u_skySeed * 37.0, u_skySeed * 11.0);
}

// a depth's light at its own size: today's three, deep (0), mid (1), near (2)
float fzK(int l, float y) {
	return l == 0 ? 0.012 + 0.03 * pow(y, 4.0) : (l == 1 ? 0.02 + 0.12 * pow(y, 4.0) : 0.03 + 0.4 * pow(y, 5.0));
}

// a star of depth l: its size `u` in depths (l on LOCAL, less as the field
// shrinks), lit as the depth that size is, faded out below the deepest; one
// block a star at every scale (the block is `2 fz_s` world px wide)
vec3 fzStar(vec2 sp, int l) {
	float u = float(l) - log(fz_s) / log(FZ_Q);
	float w = smoothstep(-FZ_FADE, 0.0, u);
	if (w <= 0.0) {
		return vec3(0.0);
	}
	float f = l == 0 ? 0.04 : (l == 1 ? 0.10 : 0.20);
	float cell = l == 0 ? 11.0 : (l == 1 ? 24.0 : 52.0);
	float prob = l == 0 ? 0.16 : (l == 1 ? 0.22 : 0.3);
	vec4 s = kitStar(fzAt(sp, f), 2.0 * fz_s, cell, prob, 41 + l * 23);
	if (s.x < 0.5) {
		return vec3(0.0);
	}
	float uc = max(u, 0.0);
	int i = min(int(floor(uc)), 1);
	float k = mix(fzK(i, s.y), fzK(i + 1, s.y), clamp(uc - float(i), 0.0, 1.0));
	return kitStarTint(s.z) * k * w;
}

// the nearest far galaxy at the world point q (`bgGalaxy`'s, zoomed): its core
// spread over the block it falls in, so a small one dims rather than
// flickers; arms smoothed away below a few px; gone below about two
vec4 fzGalaxy(vec2 q) {
	const float CELL = 150.0;
	// (the block's spread over LOCAL's, world px squared: 0 on LOCAL)
	float v = (fz_s * fz_s - 1.0) / 3.0;
	ivec2 c0 = ivec2(floor(q / CELL));
	vec4 best = vec4(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 c = c0 + ivec2(i, j);
			vec3 h = kitHash3(c + ivec2(613, 2087));
			if (h.z > 0.5) {
				continue;
			}
			vec3 g = kitHash3(c + ivec2(77, 919));
			vec2 ctr = (vec2(c) + 0.15 + 0.7 * h.xy) * CELL;
			float size = 5.0 + 13.0 * g.x * g.x;
			vec2 d = q - ctr;
			if (dot(d, d) > 16.0 * (size * size + v)) {
				continue;
			}
			float seen = size / fz_s;
			float keep = v <= 0.0 ? 1.0 : smoothstep(FZ_GAL_LO, FZ_GAL_HI, seen);
			if (keep <= 0.0) {
				continue;
			}
			float an = g.y * KIT_TAU;
			float tilt = 0.25 + 0.75 * fract(g.z * 7.3);
			vec2 e = mat2(vec2(cos(an), -sin(an)), vec2(sin(an), cos(an))) * d;
			bool spiral = fract(g.z * 13.1) < 0.6;
			float kc = spiral ? 9.0 : 2.2;
			vec2 et = vec2(e.x, e.y / tilt);
			float r = length(et) / size;
			float core = exp(-r * r * kc);
			float disc = 0.0;
			if (v > 0.0) {
				// (each axis's spread plus the block's; the light kept)
				float sx = size * size / (2.0 * kc);
				float sy = sx * tilt * tilt;
				core = exp(-0.5 * (e.x * e.x / (sx + v) + e.y * e.y / (sy + v))) * sqrt(sx * sy / ((sx + v) * (sy + v)));
			}
			if (spiral) {
				float th = atan(et.y, et.x);
				float arms = 0.5 + 0.5 * cos(2.0 * (th - 2.4 * log(max(r, 0.05))) + g.x * 9.0);
				float lit = 0.35 + 0.9 * arms * arms;
				float rd = r;
				float amp = 1.0;
				if (v > 0.0) {
					lit = mix(0.6875, lit, smoothstep(2.5, 5.0, seen));
					rd = sqrt(r * r + v / (size * size));
					amp = size * size / (size * size + v);
				}
				disc = exp(-rd * 1.6) * lit * (1.0 - smoothstep(1.4, 2.4, rd)) * amp;
			}
			float bright = 0.45 + 0.55 * fract(h.z * 29.0);
			vec4 o = vec4(core * keep, disc * keep, spiral ? 0.75 : 0.0, bright);
			if (o.x + o.y > best.x + best.y) {
				best = o;
			}
		}
	}
	return best;
}

// all of it as linear light, zoomed (`bgLight`'s)
vec3 fzLight(vec2 sp, float starsSeen) {
	if (u_bgOn < 0.5) {
		return vec3(0.0);
	}
	vec2 nq = fzAt(sp, BG_F_NEB) / 420.0;
	float n = 0.5 + 0.5 * kitFbm2(nq + vec2(3.1, 7.7), 4);
	float m = smoothstep(0.62, 0.92, n);
	float hue = 0.5 + 0.5 * kitSnoise2(nq * 0.7 + vec2(11.0, 2.0));
	vec3 c = mix(vec3(0.004, 0.0012, 0.004), vec3(0.0008, 0.0026, 0.0045), hue) * m;
	vec4 g = fzGalaxy(fzAt(sp, BG_F_GAL));
	if (g.x + g.y > 0.003) {
		vec3 warm = vec3(1.0, 0.78, 0.52), blue = vec3(0.55, 0.68, 1.0);
		c += (warm * g.x * 0.16 + mix(warm, blue, g.z) * g.y * 0.08) * g.w;
	}
	if (starsSeen > 0.5) {
		for (int l = 0; l < 3; l++) {
			c += fzStar(sp, l);
		}
	}
	return c;
}
