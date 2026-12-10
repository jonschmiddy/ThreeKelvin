shader_type canvas_item;
render_mode unshaded;

// THE DEEP FIELD (Jon, Dec 10: "When you get to the STARCHART... that's when you
// should only really be seeing galaxies (think the hubble deep field)"): the
// field's galaxies, coming in past the map as its stars fade, on the same one
// zoom (`field_zoom.gdshaderinc`). Laid out in the chart's own px, drawn a block
// at a time in a few steps of its own colours over the field's palette cut (the
// system's palette made them grey dust), the galaxy's own alpha the fade.
// Why: docs/why/NavField.md#field-zoom

#include "res://shaders/chart_kit.gdshaderinc"
#include "res://shaders/chart_bg.gdshaderinc"
#include "res://shaders/field_zoom.gdshaderinc"

// each kind's steps, darkest to brightest (sRGB): warm, white, blue
const vec3 RAMP_W[4] = vec3[4](vec3(0.12, 0.09, 0.07), vec3(0.25, 0.17, 0.11), vec3(0.44, 0.31, 0.19), vec3(0.66, 0.52, 0.34));
const vec3 RAMP_N[4] = vec3[4](vec3(0.11, 0.11, 0.13), vec3(0.22, 0.21, 0.24), vec3(0.4, 0.38, 0.38), vec3(0.62, 0.6, 0.56));
const vec3 RAMP_B[4] = vec3[4](vec3(0.08, 0.1, 0.18), vec3(0.14, 0.2, 0.35), vec3(0.24, 0.33, 0.53), vec3(0.45, 0.54, 0.72));
// a big galaxy's bright core's own step
const vec3 CORE = vec3(0.8, 0.7, 0.52);
const vec3 SPECK = vec3(0.4, 0.13, 0.1);

// one galaxy's light at d (px from its centre, chart px) of kind `t`, size
// `sz` (px), turned `an`, its own randoms `g`: (light 0..1, core 0..1)
vec2 galShape(vec2 d, int t, float sz, float an, vec3 g) {
	vec2 e = mat2(vec2(cos(an), -sin(an)), vec2(sin(an), cos(an))) * d;
	if (t == 0) {
		// elliptical: a smooth oval, brightest in the middle
		float ar = 0.5 + 0.45 * g.x;
		float r = length(vec2(e.x, e.y / ar)) / sz;
		return vec2(exp(-r * r * 1.8), exp(-r * r * 7.0));
	}
	if (t == 1) {
		// spiral, near face on: a bright core and two arms
		float ar = 0.6 + 0.35 * g.x;
		vec2 f = vec2(e.x, e.y / ar);
		float r = length(f) / sz;
		float th = atan(f.y, f.x);
		float arms = 0.5 + 0.5 * cos(2.0 * (th - 2.4 * log(max(r, 0.08))) + g.y * 7.0);
		// (a body under the arms, so they read as one thing a block at a time, not scraps)
		float disc = exp(-r * 1.4) * (0.4 + 0.75 * arms) * (1.0 - smoothstep(0.85, 1.4, r));
		float core = exp(-r * r * 10.0);
		return vec2(max(disc, core), core);
	}
	if (t == 2) {
		// edge on: a thin streak with a bulge, the big ones split by their dust
		float th = 0.14 + 0.12 * g.x;
		float l = exp(-pow(e.x / sz, 2.0) * 1.1 - pow(e.y / (sz * th), 2.0) * 1.4);
		float bulge = exp(-dot(e, e) / (sz * sz) * 5.0);
		float lane = sz > 7.0 ? 1.0 - 0.8 * exp(-pow(e.y / (sz * th * 0.45), 2.0)) * (1.0 - bulge) : 1.0;
		return vec2(max(l * lane, bulge), bulge);
	}
	if (t == 3) {
		// irregular: a few knots in a loose cloud
		float r = length(e) / sz;
		float k = kitVnoise2(e / sz * 2.4 + g.xy * 40.0);
		return vec2(exp(-r * r * 1.4) * smoothstep(0.3, 0.7, k) * 1.2, 0.0);
	}
	// a merging pair: two cores and the light pulled out between them
	vec2 o = vec2(sz * 0.55, 0.0);
	float a = exp(-dot(e - o, e - o) / (sz * sz) * 4.0);
	float b = exp(-dot(e + o, e + o) / (sz * sz) * 6.0) * 0.85;
	float tail = exp(-pow(e.y / (sz * 0.22), 2.0) - pow(e.x / (sz * 1.4), 2.0)) * 0.4;
	float m = max(a, b);
	return vec2(max(m, tail), m * m);
}

// the brightest galaxy of one population at q: (step 0..4, ramp 0 warm 1 white
// 2 blue, a core) -- cell (px), the share of cells with one, its size range (px)
vec3 deepSet(vec2 q, float cell, float prob, vec2 size, int seed, vec2 lit_r) {
	ivec2 c0 = ivec2(floor(q / cell));
	vec3 best = vec3(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 c = c0 + ivec2(i, j);
			vec3 h = kitHash3(c + ivec2(seed * 7919, seed * 3571));
			if (h.z > prob) {
				continue;
			}
			vec3 g = kitHash3(c + ivec2(seed * 131 + 17, seed * 977 + 5));
			vec2 ctr = (vec2(c) + 0.2 + 0.6 * h.xy) * cell;
			float sz = mix(size.x, size.y, g.x * g.x);
			vec2 d = q - ctr;
			if (dot(d, d) > 4.0 * sz * sz + 4.0) {
				continue;
			}
			// the kinds: ellipticals, spirals, edge on, irregulars, a few pairs
			float kr = fract(h.z * 53.7 + g.z);
			int t = kr < 0.32 ? 0 : (kr < 0.62 ? 1 : (kr < 0.84 ? 2 : (kr < 0.95 ? 3 : 4)));
			vec2 s = galShape(d, t, sz, g.y * KIT_TAU, g);
			float lit = mix(lit_r.x, lit_r.y, fract(h.z * 29.0));
			float st = floor(s.x * lit * 4.0 + 0.45);
			if (st <= best.x) {
				continue;
			}
			float hue = fract(g.z * 17.3);
			float ramp = t == 0 || t == 4 ? (hue < 0.75 ? 0.0 : 1.0) : (t == 2 ? 1.0 : (hue < 0.7 ? 2.0 : 1.0));
			best = vec3(min(st, 4.0), ramp, sz > 9.0 ? s.y * lit : 0.0);
		}
	}
	return best;
}

vec3 ramp(float r, int s) {
	return r < 0.5 ? RAMP_W[s] : (r < 1.5 ? RAMP_N[s] : RAMP_B[s]);
}

void fragment() {
	COLOR = vec4(0.0);
	float w = fz_on ? smoothstep(1.0, 2.0, fzSteps()) : 0.0;
	if (w > 0.0 && u_bgOn > 0.5) {
		vec2 sp = (floor(SCREEN_UV * vec2(480.0, 270.0)) + 0.5) * 2.0 - vec2(480.0, 270.0);
		vec2 q = fzAt(sp, BG_F_GAL) / fz_deep + vec2(911.0, 377.0);
		// mostly small, some middling, a few large
		vec3 b = deepSet(q, 40.0, 0.55, vec2(3.5, 6.0), 301, vec2(0.4, 0.8));
		vec3 m = deepSet(q + 13.0, 95.0, 0.55, vec2(6.0, 11.0), 307, vec2(0.5, 0.9));
		if (m.x > b.x) {
			b = m;
		}
		vec3 l = deepSet(q + 41.0, 220.0, 0.6, vec2(12.0, 22.0), 311, vec2(0.7, 1.0));
		if (l.x > b.x) {
			b = l;
		}
		if (b.x >= 1.0) {
			int s = int(b.x) - 1;
			vec3 c = b.z > 0.55 && s >= 2 ? CORE : ramp(b.y, s);
			COLOR = vec4(c, w);
		} else {
			// the farthest: faint red specks, a block each
			vec4 k = kitStar(q, 2.0 * fz_s / fz_deep, 23.0, 0.07, 211);
			if (k.x > 0.5) {
				COLOR = vec4(SPECK * (0.6 + 0.4 * k.y), w);
			}
		}
	}
}
