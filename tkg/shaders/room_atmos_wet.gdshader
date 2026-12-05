shader_type canvas_item;
render_mode unshaded;

// THE ROOMS' AIR, the wet deck (RoomAtmos): a few puddles, each a mirror laid on the deck. Drawn at the end of
// `under`, over the room and its back life and before any stand, so it reads them from the screen; the hulls
// it mirrors come from their casters (the stands are drawn after it). Seen at the deck's slant, a puddle at
// row y shows a thing standing behind it (its feet on row f) at row 2f - y: a ship's belly, a walker's legs,
// the wall and its lamps (about the wall's foot). The front crew are drawn after it: their legs are a dark
// mirror under their feet. A drip's ring ripples it a pixel.
// Why: docs/why/RoomAtmos.md#wet-deck

#include "res://shaders/room_atmos.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float wet = 0.5;
uniform float t = 0.0;
// x middle, row middle, half width, half height
uniform vec4 puddles[8];
uniform int n_puddles = 0;
// walkers: x, feet row, x speed, 1 when drawn after this pass (front)
uniform vec4 walkers[8];
uniform int n_walkers = 0;
// the latest rings: x, row, born at, 0
uniform vec4 rings[8];
uniform vec3 tint = vec3(0.6);

varying vec2 fp;

void vertex() {
	fp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 at(vec2 p) {
	return texture(screen, clamp(p, vec2(0.5), vec2(959.5, 539.5)) / vec2(960.0, 540.0)).rgb;
}

vec4 cast_rgba(int c, vec2 q) {
	vec4 r = cr[c];
	vec2 uv = (q - r.xy) / r.zw;
	if (r.z <= 0.0 || uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return vec4(0.0);
	}
	if (c == 0) {
		return texture(cast0, uv);
	} else if (c == 1) {
		return texture(cast1, uv);
	}
	return texture(cast2, uv);
}

void fragment() {
	vec2 p = floor(fp) + 0.5;
	vec3 o = at(p);
	float inside = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= n_puddles) {
			break;
		}
		vec4 q = puddles[i];
		// a ragged edge that never moves
		float d = length((p - q.xy) / q.zw) + (vnoise(p / vec2(5.0, 2.0) + float(i) * 13.0) - 0.5) * 0.5;
		inside = max(inside, d < 1.0 ? (d > 0.86 ? 0.5 : 1.0) : 0.0);
	}
	// a back walker standing in it keeps his feet
	for (int w = 0; w < 8; w++) {
		if (w >= n_walkers) {
			break;
		}
		vec4 k = walkers[w];
		if (k.w < 0.5 && abs(p.x - k.x) < 5.0 && p.y <= k.y + 0.5 && p.y > k.y - 44.0) {
			inside = 0.0;
		}
	}
	if (inside <= 0.0) {
		discard;
	}
	// a ring nearby shifts the mirror a pixel
	float sx = 0.0;
	for (int r = 0; r < 8; r++) {
		float age = t - rings[r].z;
		if (age < 0.0 || age > 0.9) {
			continue;
		}
		float rad = 1.0 + 6.0 * age / 0.9;
		float e = length((p - rings[r].xy) / vec2(rad, max(1.0, rad * 0.34)));
		if (abs(e - 1.0) < 0.5) {
			sx = sign(p.x - rings[r].x);
		}
	}
	// what the puddle shows: the nearest thing standing behind it, else the wall, else the dark roof
	vec3 m = vec3(0.02);
	float best = -1.0;
	for (int c = 0; c < 3; c++) {
		float f = cd[c].x;
		if (cr[c].z <= 0.0 || f >= p.y || f <= best) {
			continue;
		}
		vec4 s = cast_rgba(c, vec2(p.x + sx, 2.0 * f - p.y));
		if (s.a > 0.5) {
			best = f;
			m = s.rgb * 0.5;
		}
	}
	for (int w = 0; w < 8; w++) {
		if (w >= n_walkers) {
			break;
		}
		vec4 k = walkers[w];
		float r = 2.0 * k.y - p.y;
		if (k.y < p.y && k.y > best && abs(p.x - k.x) < 3.0 && r > k.y - 12.0) {
			best = k.y;
			// a front walker is not on the screen yet: his legs are a dark streak
			m = k.w > 0.5 ? vec3(0.05, 0.05, 0.06) : at(vec2(p.x + sx, r)) * 0.8;
		}
	}
	if (best < 0.0) {
		float r = 2.0 * foot - p.y;
		m = r >= 0.0 ? at(vec2(p.x + sx, r)) * 0.8 : vec3(0.02);
	}
	// wet plate is darker; the mirror sits on it, stepped in thirds; its rim half as wet, and its far edge
	// catches the light a pixel
	float k = clamp(wet * 1.4, 0.0, 1.0) * inside;
	vec3 deck = o * (1.0 - 0.55 * k);
	float lv = floor(k * 3.0 + bayer4(p) * 0.99) / 3.0;
	vec3 sky = mix(vec3(1.0), tint, 0.4);
	float rim = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= n_puddles) {
			break;
		}
		vec4 q = puddles[i];
		if (abs(p.y - (q.y - q.w + 1.0)) < 0.5 && abs(p.x - q.x) < q.z * 0.6) {
			rim = 0.22 * k;
		}
	}
	COLOR = vec4(deck + m * sky * lv + o * rim, 1.0);
}
