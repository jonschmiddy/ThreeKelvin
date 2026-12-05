shader_type canvas_item;
render_mode unshaded;

// THE ROOMS' AIR, first (RoomAtmos): drawn straight after the room's picture, before any life or stand, so
// the screen it reads holds the bare room and nothing else. Three things read it:
//   the heat shimmer: over a burning weld (the work's box), a furnace mouth or a lamp's hot housing, a pixel
//   takes its neighbour a whole pixel across where a rising wave clears the dial (only bare air: nothing
//   standing is drawn yet);
//   the brushed deck: under the wall's foot, the wall mirrored, dim, rough and gone within a few rows;
//   the plate: the deck's brushed grain, short streaks along each row that catch the lamps over them.
// Why: docs/why/RoomAtmos.md#the-early-pass

#include "res://shaders/room_atmos.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, filter_nearest;
// the brushed deck: strength, rows it lasts, the deck's colour
uniform float metal = 0.0;
uniform float metal_rows = 16.0;
uniform vec3 tint = vec3(0.6);
// the plate's grain and sheen (0..1)
uniform float plate = 0.0;
// the shimmer's dial (0..1) and the room clock
uniform float shimmer = 0.0;
uniform float t = 0.0;
// the work's heat boxes and the room's still ones: x, y, w, h, each (strongest at the bottom)
uniform vec4 heat[12];
uniform int n_heat = 0;
// columns rising off a source: x middle, the source's row, width, height (strongest just above the source)
uniform vec4 cols[8];
uniform int n_cols = 0;

varying vec2 fp;

void vertex() {
	fp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash1(float n) {
	return fract(sin(n * 12.9898 + 78.233) * 43758.5453);
}

float hash2(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 at(vec2 p) {
	return texture(screen, (clamp(p, vec2(0.5), vec2(959.5, 539.5))) / vec2(960.0, 540.0)).rgb;
}

// the wave at p (-1..1): waves rising two a second, a crest every 7 rows, wavering across
float wave(vec2 p, float tq) {
	float wob = sin(p.x / 6.0 + hash1(floor(p.x / 9.0)) * 6.28) * 1.7;
	return sin(6.2832 * (2.0 * tq + p.y / 7.0) + wob);
}

// a box's whole-pixel shift at p: -1, 0 or 1 (over a weld: the look Jon keeps)
float box_shift(vec2 p, float tq) {
	float amp = 0.0;
	for (int i = 0; i < 12; i++) {
		if (i >= n_heat) {
			break;
		}
		vec4 r = heat[i];
		float cx = r.x + r.z * 0.5;
		float across = 1.0 - smoothstep(r.z * 0.25, r.z * 0.6, abs(p.x - cx));
		float up = smoothstep(r.y - 6.0, r.y + 6.0, p.y) * (1.0 - smoothstep(r.y + r.w - 4.0, r.y + r.w + 2.0, p.y));
		float rise = 0.35 + 0.65 * smoothstep(r.y, r.y + r.w, p.y);
		amp = max(amp, across * up * rise);
	}
	if (amp <= 0.0) {
		return 0.0;
	}
	float v = wave(p, tq) * amp * 3.0;
	float lv = clamp(round(v), -3.0, 3.0);
	float thr = clamp(ceil((1.0 - shimmer) * 3.0 + 0.001), 1.0, 3.0);
	return abs(lv) >= thr ? sign(lv) : 0.0;
}

// a column's shift: on the wave's crests, a share of the pixels that thins as the air rises and cools and
// toward every edge, so it has no line anywhere
float col_shift(vec2 p, float tq) {
	float amp = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= n_cols) {
			break;
		}
		vec4 c = cols[i];
		float u = (c.y - p.y) / c.w;
		if (u < -0.12 || u > 1.0) {
			continue;
		}
		float hw = c.z * (0.45 + 0.3 * max(u, 0.0));
		float across = 1.0 - smoothstep(hw * 0.35, hw, abs(p.x - c.x));
		float along = smoothstep(-0.12, 0.04, u) * pow(1.0 - clamp(u, 0.0, 1.0), 1.6);
		amp = max(amp, across * along);
	}
	if (amp <= 0.0) {
		return 0.0;
	}
	float v = wave(p, tq);
	if (abs(v) < 0.45) {
		return 0.0;
	}
	float share = amp * clamp(shimmer * 2.6, 0.0, 1.0);
	return hash2(floor(p / vec2(2.0, 1.0)) + tq * 87.31) < share ? sign(v) : 0.0;
}

void fragment() {
	vec2 p = floor(fp) + 0.5;
	vec3 o = at(p);
	if (shimmer > 0.0) {
		// the field changes 12 times a second
		float tq = floor(t * 12.0) / 12.0;
		float s = box_shift(p, tq);
		if (s == 0.0) {
			s = col_shift(p, tq);
		}
		if (s != 0.0) {
			o = at(p + vec2(s, 0.0));
		}
	}
	float dy = p.y - foot;
	if (metal > 0.0 && dy > 0.0 && dy < metal_rows) {
		// a row's grain: brushed streaks, each row its own sideways slip and sheen
		float row = floor(p.y);
		float slip = floor(hash1(row) * 3.0) - 1.0;
		float grain = 0.65 + 0.35 * hash1(row + 91.0);
		vec2 q = vec2(p.x + slip, foot - dy + 1.0);
		vec3 r = (at(q + vec2(-1.0, 0.0)) + 2.0 * at(q) + at(q + vec2(1.0, 0.0))) * 0.25;
		float k = pow(1.0 - dy / metal_rows, 2.0) * grain;
		o += r * tint * step6(k, p) * metal;
	}
	if (plate > 0.0 && dy > 1.0) {
		// the grain: each row broken into streaks 6 to 30 px long, a streak a little lighter or darker than the
		// next, so the deck reads as brushed plate
		float row = floor(p.y);
		float seg = floor((p.x + hash1(row) * 40.0) / (6.0 + 24.0 * hash1(row + 7.0)));
		float g = hash2(vec2(seg, row));
		float grain = g > 0.82 ? 1.0 : (g < 0.12 ? -1.0 : 0.0);
		// the sheen: each lamp's light caught along the streaks under it, wide across and short in depth (light
		// on brushed steel spreads along the grain), only on the streaks that face it; it follows the lamp's level
		float z = dy / KD;
		vec3 sh = vec3(0.0);
		for (int i = 0; i < MAX_LAMPS; i++) {
			if (i >= n_lamps) {
				break;
			}
			if (lc[i].a <= 0.0) {
				continue;
			}
			float ax = (p.x - la[i].x) / (lb[i].x + 34.0);
			float az = (z - le[i].w) / 70.0;
			float e = exp(-ax * ax - az * az);
			if (e < 0.05) {
				continue;
			}
			sh += lc[i].rgb * lc[i].a * e;
		}
		float lift = g > 0.45 ? 1.0 : (g > 0.25 ? 0.5 : 0.0);
		float m = max(sh.r, max(sh.g, sh.b));
		vec3 shc = m > 0.0 ? sh / m : vec3(0.0);
		float s3 = floor(clamp(m * lift, 0.0, 1.0) * 3.0 + bayer4(p) * 0.99) / 3.0;
		o *= 1.0 + 0.05 * grain * plate;
		o += o * shc * s3 * 0.55 * plate;
	}
	COLOR = vec4(o, 1.0);
}
