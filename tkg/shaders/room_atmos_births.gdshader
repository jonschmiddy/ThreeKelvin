shader_type canvas_item;
render_mode unshaded, blend_add;

// THE ROOMS' AIR, what the room throws (RoomAtmos): each instance born on the CPU from the room's own clock
// (its row in `data`: x0, y0, vx, vy | birth, life, kind, floor). The GPU flies it from its birth, so nothing
// is stepped per frame on the CPU. A kind:
//   0 a spark: under gravity, a 1 px head and a stepped tail, gone where it meets the deck
//   1 an ember: drifting slowly off the weld, cooling from yellow to a dull red
//   2 a weld's seam: a pixel the welder just laid, glowing orange and fading as it cools
//   3 a drip: a drop falling from the pipe to its puddle, seen where the lamps light it
//   4 a ring: spreading on the puddle where a drip landed
//   5 a spark that bounces: as 0, but one that meets the deck hops once and leaves a dot cooling orange to dark
//   6 the same seen only from its hop (the room draws the spark's flight itself)
//   7 a rust flake: fluttering down from the roof, lit by the lamps, lying a moment on the deck
//   8 slag: a glowing drop off a torch cut, cooling as it falls, a dot on the deck after
//   9 dust a walker kicks up: a few px up, slowing, settling, lit by the lamps
//  10 dust shaken off the rafters by something heavy landing: sifting down as a flake does
// A thing on the deck behind a stand (its floor row above the stand's feet) is hidden where the stand is.
// Why: docs/why/RoomAtmos.md#work

#include "res://shaders/room_atmos.gdshaderinc"

uniform sampler2D data : filter_nearest, repeat_disable;
uniform float t = 0.0;
uniform vec3 spark = vec3(1.0, 0.86, 0.56);
uniform vec3 ember = vec3(1.0, 0.72, 0.38);
uniform vec3 rust_col = vec3(0.62, 0.30, 0.14);
uniform vec3 dust_col = vec3(0.55, 0.52, 0.48);
uniform float gain = 1.0;
// each new layer's dial, 0..1
uniform float bounce = 0.0;
uniform float cool = 0.0;
uniform float drips = 0.0;
uniform float rust = 0.0;
uniform float slag = 0.0;
uniform float stir = 0.0;
uniform float shake = 0.0;

const float G = 320.0;
const float HALF = 8.0;
// a dot on the deck cools for DOT s; a ring spreads for RING s
const float DOT = 1.4;
const float RING = 0.9;

varying vec4 a;
varying vec4 b;
// the spark's hit on the deck (time, x) and its hop's landing (time, x); -1 when it burns out first
varying vec4 hop;

vec2 fly(float age) {
	return a.xy + a.zw * age + vec2(0.0, 0.5 * G * age * age);
}

// when a thrown thing meets the deck (b.w), or -1
float hit_t() {
	float dy = b.w - a.y;
	float disc = a.w * a.w + 2.0 * G * dy;
	if (disc < 0.0) {
		return -1.0;
	}
	return (-a.w + sqrt(disc)) / G;
}

vec4 make_hop() {
	vec4 h = vec4(-1.0);
	int k = int(b.z + 0.5);
	if (k == 5 || k == 6 || k == 8) {
		float th = hit_t();
		if (th > 0.0 && th < b.y) {
			float vy = a.w + G * th;
			float xh = a.x + a.z * th;
			// slag sticks where it lands; a spark hops once, about a fifth as high, half as far
			float up = k == 8 ? 0.0 : vy * 0.28;
			float tl = 2.0 * up / G;
			h = vec4(th, xh, th + tl, xh + a.z * 0.45 * tl);
		}
	}
	return h;
}

// where it is at `age`, in whole pixels
vec2 pos(float age) {
	int k = int(b.z + 0.5);
	if (k == 0 || k == 5 || k == 6 || k == 8) {
		if (hop.x > 0.0 && age >= hop.x) {
			if (age < hop.z) {
				float s = age - hop.x;
				float up = (hop.z - hop.x) * G * 0.5;
				return floor(vec2(hop.y + a.z * 0.45 * s, b.w - up * s + 0.5 * G * s * s));
			}
			return floor(vec2(hop.w, b.w));
		}
		return floor(fly(age));
	}
	if (k == 1) {
		return floor(a.xy + a.zw * age);
	}
	if (k == 3) {
		return floor(vec2(a.x, min(b.w, a.y + 0.5 * G * age * age)));
	}
	if (k == 7 || k == 10) {
		// a steady fall, swinging a pixel or two sideways as it tumbles, flat on the deck at the end
		float y = min(b.w, a.y + a.w * age);
		float ta = min(age, (b.w - a.y) / a.w);
		float sw = floor(sin(ta * a.z + a.x) * 1.6 + 0.5);
		return floor(vec2(a.x + sw + 0.6 * ta, y));
	}
	if (k == 9) {
		// kicked up, slowing in the air, settling back
		float e = 1.0 - exp(-3.0 * age);
		return floor(vec2(a.x + a.z * e / 3.0, a.y + a.w * e / 3.0 + 4.0 * age * age));
	}
	return floor(a.xy);
}

// how long it is drawn
float span() {
	int k = int(b.z + 0.5);
	if (k == 5 || k == 6 || k == 8) {
		return hop.x > 0.0 ? hop.z + DOT : b.y;
	}
	if (k == 3) {
		return sqrt(2.0 * max(0.0, b.w - a.y) / G);
	}
	if (k == 4) {
		return RING;
	}
	return b.y;
}

void vertex() {
	a = texelFetch(data, ivec2(0, INSTANCE_ID), 0);
	b = texelFetch(data, ivec2(1, INSTANCE_ID), 0);
	hop = make_hop();
	float age = t - b.x;
	vec2 head = age >= 0.0 && age <= span() ? pos(age) : vec2(-100.0);
	VERTEX = head - vec2(HALF) + VERTEX * (2.0 * HALF + 1.0);
}

// thirds
float lv3(float k) {
	return ceil(clamp(k, 0.0, 1.0) * 3.0) / 3.0;
}

// a deck thing behind a stand is hidden where the stand is
bool behind(vec2 q, float fl) {
	for (int c = 0; c < 3; c++) {
		if (cr[c].z > 0.0 && cd[c].x > fl + 1.0 && cast_at(c, q) > 0.5) {
			return true;
		}
	}
	return false;
}

// the lamps' light in the air at q (0..1), with a floor so a thing in the dark is just seen
float lit_at(vec2 q, float base) {
	vec3 l = air_at(q, 0);
	return clamp(base + max(l.r, max(l.g, l.b)) * 1.4, 0.0, 1.0);
}

// hot metal cooling: white-yellow, orange, a dull red, dark
vec3 cooling(float u) {
	vec3 c = mix(vec3(1.0, 0.86, 0.5), vec3(1.0, 0.48, 0.14), smoothstep(0.0, 0.35, u));
	return mix(c, vec3(0.42, 0.08, 0.03), smoothstep(0.35, 1.0, u));
}

void fragment() {
	float age = t - b.x;
	if (age < 0.0 || age > span()) {
		discard;
	}
	int k = int(b.z + 0.5);
	vec2 q = pos(age) - vec2(HALF) + floor(UV * (2.0 * HALF + 1.0));
	vec3 c = vec3(0.0);
	if (k == 0 || k == 5 || k == 6 || k == 8) {
		bool landed = hop.x > 0.0 && age >= hop.x;
		if (landed && age >= hop.z) {
			// the dot on the deck, cooling
			float u = (age - hop.z) / DOT;
			vec2 h = pos(age);
			// slag lands as a 2 px blob, a spark's dot is a pixel
			if (q != h && !(k == 8 && q == h + vec2(1.0, 0.0))) {
				discard;
			}
			float g = k == 8 ? slag : bounce;
			c = cooling(0.3 + 0.7 * u) * lv3(1.0 - u) * g;
		} else if (k == 8) {
			// a slag drop is a 2 px bead with a dimmer pixel trailing above it as it falls
			vec2 h = pos(age);
			if (q != h && q != h + vec2(0.0, -1.0) && q != h + vec2(0.0, -2.0)) {
				discard;
			}
			// slag cools as it falls: yellow off the cut, orange by the deck
			float trail = q.y < h.y - 1.5 ? 0.35 : 1.0;
			c = cooling(0.6 * age / max(0.05, hop.x > 0.0 ? hop.x : b.y)) * slag * trail * 1.2;
		} else {
			if (k == 6 && !landed) {
				discard;
			}
			float fade = 1.0 - min(age, b.y) / b.y;
			float head = ceil(fade * 3.0) - (landed ? 1.0 : 0.0);
			float lv = 0.0;
			// the head, then its tail a little behind it in time, each a level dimmer
			for (int i = 0; i < 4; i++) {
				float ai = age - float(i) * 0.02;
				if (ai < 0.0 || (landed && ai < hop.x)) {
					break;
				}
				vec2 s = pos(ai);
				if (!landed && s.y >= b.w) {
					continue;
				}
				float dl = i == 0 ? 0.0 : (i < 3 ? 1.0 : 2.0);
				if (s == q) {
					lv = max(lv, head - dl);
				}
			}
			if (lv <= 0.0) {
				discard;
			}
			c = spark * lv / 3.0 * (landed ? bounce : gain);
		}
	} else if (k == 1) {
		if (pos(age) != q) {
			discard;
		}
		float fade = 1.0 - age / b.y;
		c = mix(vec3(ember.r * 0.55, ember.g * 0.18, ember.b * 0.1), ember, fade) * ceil(fade * 3.0) / 3.0 * gain;
	} else if (k == 2) {
		if (pos(age) != q) {
			discard;
		}
		float u = age / b.y;
		c = cooling(u) * lv3(1.0 - u * u) * cool;
	} else if (k == 3) {
		// the drop and a pixel of streak above it
		vec2 h = pos(age);
		if (q != h && q != h - vec2(0.0, 1.0)) {
			discard;
		}
		if (behind(q, b.w)) {
			discard;
		}
		c = vec3(0.75, 0.82, 0.9) * lit_at(q, 0.35) * (q == h ? 1.0 : 0.5) * drips;
	} else if (k == 4) {
		// a flat ring on the puddle, growing and thinning
		float u = age / RING;
		float r = 1.0 + 6.0 * u;
		vec2 d = (q + 0.5 - (floor(a.xy) + 0.5)) / vec2(r, max(1.0, r * 0.34));
		float e = abs(length(d) - 1.0) * r;
		if (e > 0.6) {
			discard;
		}
		if (behind(q, b.w)) {
			discard;
		}
		c = vec3(0.8, 0.86, 0.95) * lit_at(q, 0.45) * lv3(1.0 - u) * drips;
	} else if (k == 7) {
		vec2 h = pos(age);
		bool big = a.z > 6.0;
		if (q != h && !(big && q == h + vec2(1.0, 0.0))) {
			discard;
		}
		if (behind(q, b.w)) {
			discard;
		}
		float down = (b.w - a.y) / a.w;
		float on = age > down ? lv3(1.0 - (age - down) / max(0.1, b.y - down)) : 1.0;
		c = rust_col * lit_at(q, 0.14) * on * rust;
	} else if (k == 10) {
		if (pos(age) != q || behind(q, b.w)) {
			discard;
		}
		float down = (b.w - a.y) / a.w;
		float on = age > down ? lv3(1.0 - (age - down) / max(0.1, b.y - down)) : 1.0;
		c = dust_col * lit_at(q, 0.55) * on * shake * 1.4;
	} else if (k == 9) {
		if (pos(age) != q) {
			discard;
		}
		if (behind(q, b.w)) {
			discard;
		}
		c = dust_col * lit_at(q, 0.5) * lv3(1.0 - age / b.y) * stir;
	}
	if (max(c.r, max(c.g, c.b)) <= 0.004) {
		discard;
	}
	COLOR = vec4(c, 1.0);
}
