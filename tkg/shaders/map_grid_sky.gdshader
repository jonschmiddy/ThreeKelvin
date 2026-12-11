shader_type canvas_item;
render_mode unshaded, blend_mix;

// THE GRID'S TAKES WITH NO GRID (`-- mapgrid=F|G|H|J`, Jon to pick): one pass
// over the map's picture where the fabric would be, on the flat tilted plane the
// worlds sit on, from the fabric's own wells (`MapGridTakes`). F rings of equal
// pull round each body, G a web round each, H the sky bent round each, J motes
// falling in. Each is written over the sky the key will show, so it reads on cloud.
// Why: docs/why/SystemMapScreen.md#grid-takes-round-2

#include "res://shaders/map_keysafe.gdshaderinc"
#include "res://shaders/map_wave.gdshaderinc"

uniform vec2 origin = vec2(480.0, 270.0);
uniform float zoom = 1.0;
uniform float tilt = 0.38;
uniform float edge = 350.0;
uniform float star_d = 36.8;
uniform float star_w = 68.4;
uniform vec4 wells[16];
uniform int n_wells = 0;
uniform vec2 hole = vec2(18.0);
uniform vec3 worlds[16];
uniform int n_worlds = 0;
// F 0, G 1, H 2, J 3, and I 4 (its soft rings, over its grid)
uniform int look = 0;
// the map's own clock, s, and the ladder's fade as LOCAL comes close
uniform float clock = 0.0;
uniform float ma = 1.0;

const vec3 GREY = vec3(0.62, 0.64, 0.68);
// H: a body's ring of bent light, px a unit of sqrt(depth) x width, at zoom 1
const float LENS_K = 0.2;

// body `i` (-1 the star at the origin): x, z on the plane, depth, width
vec4 body(int i) {
	return i < 0 ? vec4(0.0, 0.0, star_d, star_w) : wells[i];
}

float hash1(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

vec2 to_screen(vec2 p) {
	return origin + vec2(p.x, p.y * tilt) * zoom;
}

// F: rings where the pull is 1.5 times the next ring's out, packed where it is steep
float contours(vec2 p) {
	float f = 0.0;
	for (int i = -1; i < n_wells; i++) {
		vec4 b = body(i);
		vec2 q = p - b.xy;
		f += b.z * b.w * b.w / (dot(q, q) + b.w * b.w);
	}
	float L = log(max(f, 1e-4)) / log(1.5);
	float w = fwidth(L);
	float line = 1.0 - clamp(abs(fract(L + 0.5) - 0.5) / max(w, 1e-4), 0.0, 1.0);
	return line * smoothstep(0.4, 0.2, w) * smoothstep(-3.5, -1.5, L) * mix(0.05, 0.13, smoothstep(-1.0, 7.0, L));
}

// G: a web round each body, its rings bunched toward the middle like a funnel's
float web(vec2 p) {
	float best = 0.0;
	for (int i = -1; i < n_wells; i++) {
		vec4 b = body(i);
		vec2 q = p - b.xy;
		float R = 4.0 * b.w;
		float r = length(q);
		float u = pow(r / R, 0.6);
		float th = atan(q.y, q.x) / TAU + 0.1 * (1.0 - u) * (1.0 - u);
		float ring = u * 7.0;
		float spk = th * 18.0;
		float wr = fwidth(ring);
		// (spokes' width taken across the angle's seam too, or the left spoke vanished)
		float ws = min(fwidth(spk), fwidth(fract(th + 0.5) * 18.0));
		float lr = (1.0 - clamp(abs(fract(ring + 0.5) - 0.5) / max(wr, 1e-4), 0.0, 1.0)) * smoothstep(0.4, 0.2, wr);
		float ls = (1.0 - clamp(abs(fract(spk + 0.5) - 0.5) / max(ws, 1e-4), 0.0, 1.0)) * smoothstep(0.4, 0.2, ws);
		float k = (1.0 - smoothstep(0.8, 1.0, r / R)) * smoothstep(0.05, 0.15, r / R) * step(0.0, b.z - 1e-4);
		best = max(best, max(lr, ls) * k * mix(0.05, 0.14, 1.0 - u));
	}
	return best;
}

// J: motes falling in along slow spirals, faster as they near, gone at the body
float dust(vec2 p, vec2 s) {
	float best = 0.0;
	for (int i = -1; i < n_wells; i++) {
		vec4 b = body(i);
		vec2 q = p - b.xy;
		float R = 4.5 * b.w;
		float r = length(q);
		if (r > R || b.z <= 0.0) {
			continue;
		}
		float th0 = atan(q.y, q.x) - 2.4 * pow(1.0 - r / R, 2.0);
		float lane = floor(th0 / TAU * 30.0 + 0.5);
		float thc = lane / 30.0 * TAU;
		for (int k = 0; k < 3; k++) {
			float h = hash1(lane * 7.13 + float(i) * 31.7 + float(k) * 3.1);
			float u = fract(clock / (8.0 + 6.0 * h) + h + float(k) / 3.0);
			float rm = R * (1.0 - u * u);
			float thm = thc + 2.4 * pow(1.0 - rm / R, 2.0);
			vec2 ms = to_screen(b.xy + rm * vec2(cos(thm), sin(thm)));
			vec2 d = abs(s - (floor(ms) + 0.5));
			if (max(d.x, d.y) < 0.5) {
				best = max(best, 0.5 * smoothstep(0.0, 0.12, u) * smoothstep(0.2 * b.w, 0.7 * b.w, rm));
			}
		}
	}
	return best;
}

// I: how far the grid's sheet has sunk at plane point q, as the fabric sinks it
float sheet_sink(vec2 q) {
	float d0 = star_d * star_w * star_w / (dot(q, q) + star_w * star_w);
	for (int i = 0; i < n_wells; i++) {
		vec2 e = q - wells[i].xy;
		d0 += wells[i].z * wells[i].w * wells[i].w / (dot(e, e) + wells[i].w * wells[i].w);
	}
	return 45.0 * tanh(d0 / 45.0);
}

// I: each body's wave as a soft ring, on the sunk sheet where the grid's lit lines
// are, so it reads round a small world whose grid has too few lines to carry it
float wave_rings(vec2 p) {
	float best = 0.0;
	for (int i = -1; i < n_wells; i++) {
		vec4 b = body(i);
		bool star = wave_star(i, star_d);
		if (!wave_on(b, star)) {
			continue;
		}
		float ph = wave_ph(i, star, clock);
		float R = ph * wave_reach(b, star, star_w, zoom);
		vec2 e = p - b.xy;
		// (nowhere near its ring: across, or above it, or below it by more than the sheet can sink)
		float m = 8.0 / zoom;
		if (wave_amp(ph) < 0.01 || abs(e.x) > R + m || e.y < -R - m / tilt || e.y > R + (m + 99.0) / tilt) {
			continue;
		}
		// (the ring's point toward this pixel, and how far the sheet sank there; for a
		// sun twice, the second from the first, as its well bends the ring a long way)
		for (int k = 0; k < (star ? 2 : 1); k++) {
			vec2 u = length(e) > 1e-3 ? normalize(e) : vec2(1.0, 0.0);
			e = vec2(p.x - b.x, p.y - b.y - sheet_sink(b.xy + R * u) * 2.2 / tilt);
		}
		float r = length(e);
		vec2 u = r > 1e-3 ? e / r : vec2(1.0, 0.0);
		float d = (r - R) * zoom * length(vec2(u.x, u.y * tilt));
		float sg = 1.4 + 1.2 * ph;
		// (in a beat later than the lit lines, or it lit the bottom of a sun's well as a bright lip)
		// (a sun's fainter: its lit lines carry it too)
		best = max(best, exp(-d * d / (sg * sg)) * wave_amp(ph) * smoothstep(0.06, 0.25, ph) * (star ? 0.28 : 0.42));
	}
	return best;
}

// H: how far the sky seen here is bent, px: a ring of bent light round each body
vec2 bend(vec2 s) {
	vec2 dfl = vec2(0.0);
	for (int i = -1; i < n_wells; i++) {
		vec4 b = body(i);
		if (b.z <= 0.0) {
			continue;
		}
		float e = LENS_K * sqrt(b.z) * b.w * zoom;
		vec2 v = s - to_screen(b.xy);
		dfl += e * e * v / max(dot(v, v), 1.0);
	}
	return dfl * ma;
}

void fragment() {
	vec2 s = FRAGCOORD.xy;
	vec2 p = vec2((s.x - origin.x) / zoom, (s.y - origin.y) / (zoom * tilt));
	float a = 0.0;
	if (look == 0) {
		a = contours(p);
	} else if (look == 1) {
		a = web(p);
	} else if (look == 3) {
		a = dust(p, s);
	} else if (look == 4) {
		a = wave_rings(p);
	}
	vec2 hq = (s - origin) / hole;
	bool clear = dot(hq, hq) < 1.0;
	for (int i = 0; i < n_worlds; i++) {
		vec2 e = s - worlds[i].xy;
		clear = clear || dot(e, e) < worlds[i].z * worlds[i].z;
	}
	if (clear) {
		discard;
	}
	if (look == 2) {
		// H: the field seen bent; the map's own picture (a sun's glow, a world) stays put
		vec2 dfl = bend(s);
		if (length(dfl) < 0.35) {
			discard;
		}
		vec3 below = texture(screen_tex, SCREEN_UV).rgb;
		vec3 f = key_field(s, below);
		vec3 t = mix(key_field(s - dfl, below), below, key_keeps(below));
		COLOR = vec4(field_on ? key_write(t, f) : t, 1.0);
	} else {
		a *= max(0.0, 1.0 - pow(length(p) / edge, 2.0)) * ma;
		if (a < 0.004) {
			discard;
		}
		COLOR = key_mark(s, SCREEN_UV, GREY, a);
	}
}
