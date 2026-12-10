shader_type canvas_item;
render_mode unshaded;

// THE ROOMS' AIR, behind the stands (RoomAtmos): over the room and its back life, in one pass reading the
// screen: the shade (edges, corners and the back wall a step darker), each lamp's light on the deck with the
// stands' shadows falling away from it, its beam in the haze, and a thin mist at the deck's ankle height.
// The stands, the hulls and the front life are drawn after this, so none of it ever lies on a ship.
// Why: docs/why/RoomAtmos.md#the-light-pass

#include "res://shaders/room_atmos.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, filter_nearest;
// the dials, already in their layers' units
uniform float haze = 0.5;
uniform float pools = 1.0;
uniform float shade = 0.15;
uniform float mist = 0.03;
// steps along a beam to its lamp (0: no shadow volumes, GRAPHICS LOW's 4)
uniform int march = 8;
// the stands' middle and reach (x, y, rx, ry): the shade's ellipse round them
uniform vec4 focus = vec4(480.0, 280.0, 470.0, 165.0);
uniform vec3 mist_col = vec3(0.4);
uniform float t = 0.0;
// 1: the mist in two banks at two depths (Thalpyr's), the far one fine and slow, the near one broad
uniform float mist_two = 0.0;
// walkers on the deck parting it: x, feet row, x speed, 0; and how much (the stir dial)
uniform vec4 wakes[8];
uniform int n_wakes = 0;
uniform float stir = 0.0;
// round 2: the crew's shadows under each lamp and each arc, the arcs' flash on the deck, the crane's shadow
uniform float shadows = 0.0;
uniform float flash = 0.0;
// each arc: x, y, its deck row, its level this frame
uniform vec4 arcs[4];
uniform int n_arcs = 0;
// the crane's load: left, right, strength, foot row; and its top row
uniform vec4 crane = vec4(-99.0, -99.0, 0.0, 0.0);
uniform float crane_top = 0.0;

// what burns on its own in the room's picture (R over 0): the shade leaves it alone (a Shipyard's lamps and windows)
uniform sampler2D own_map : filter_nearest, repeat_disable;
uniform bool has_own = false;

varying vec2 fp;

void vertex() {
	fp = room_px((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy);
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

// how far inside lamp i's cone a deck point is (1 inside, 0 outside), whatever its pool's strength
float cone_in(int i, vec2 p) {
	float z = (p.y - foot) / KD;
	vec3 v = vec3(p.x - la[i].x, -lb[i].y, z - la[i].z);
	vec3 ax = vec3(0.0, -cos(ld[i].x), sin(ld[i].x));
	float ang = acos(clamp(dot(v, ax) / length(v), -1.0, 1.0));
	return 1.0 - smoothstep(la[i].w - ld[i].y, la[i].w + ld[i].y, ang);
}

// a walker's shadow on the deck at p from a light whose ground point is g, h px over it: a stroke from his feet
// away from the light, as long as he is tall over the light's height, narrowing, swinging as he passes it
float walker_shadow(vec2 g, float h, vec2 p) {
	float s = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= n_wakes) {
			break;
		}
		vec2 f = wakes[i].xy;
		if (p.y < f.y - 1.0) {
			continue;
		}
		vec2 d = vec2(f.x - g.x, (f.y - g.y) / KD);
		float dl = length(d);
		if (dl < 2.0) {
			continue;
		}
		vec2 u = d / dl;
		vec2 q = vec2(p.x - f.x, (p.y - f.y) / KD);
		float along = dot(q, u);
		// longer than a high lamp would truly throw, so it reads at the game's scale
		float len = clamp(10.0 + 0.5 * dl + 36.0 * dl / max(h - 36.0, 10.0), 10.0, 70.0);
		if (along < -1.0 || along > len) {
			continue;
		}
		float across = abs(q.x * u.y - q.y * u.x);
		if (across < 3.0 - 1.5 * along / len) {
			s = max(s, 0.75 - 0.35 * along / len);
		}
	}
	return s * clamp(shadows * 1.6, 0.0, 1.0);
}

// a walker parts the mist round his legs and leaves a wake behind him that closes over a second
float wake_at(vec2 p) {
	float k = 1.0;
	for (int i = 0; i < 8; i++) {
		if (i >= n_wakes) {
			break;
		}
		vec4 w = wakes[i];
		float dy = (p.y - (w.y - 3.0)) / 5.0;
		if (abs(dy) > 1.6) {
			continue;
		}
		float back = (p.x - w.x) * -sign(w.z);
		float len = abs(w.z) > 0.5 ? 8.0 + 2.5 * min(abs(w.z), 12.0) : 0.0;
		float rx = back > 0.0 ? 8.0 * (1.0 - back / max(len, 1.0)) + 2.0 : 8.0;
		float e = length(vec2((p.x - w.x) / rx, dy));
		if (back > 0.0 && back < len) {
			e = min(e, length(vec2(0.0, dy)) + back / len);
		}
		k = min(k, smoothstep(0.55, 1.15, e));
	}
	return mix(1.0, k, clamp(stir * 1.4, 0.0, 1.0));
}

// the mist's two banks drift sideways in whole pixels, each on its own wide, flat grain
float mist_at(vec2 p) {
	float d;
	float deck;
	if (mist_two > 0.5) {
		// far: low by the wall, fine grain, slow; near: over the front of the deck, broad, a little faster
		float far = vnoise(vec2((p.x - floor(2.0 * t)) / 30.0, p.y / 4.0)) * (smoothstep(foot + 4.0, foot + 14.0, p.y)
			* (1.0 - smoothstep(foot + 34.0, foot + 52.0, p.y)));
		float near = (0.6 * vnoise(vec2((p.x - floor(6.0 * t)) / 58.0, p.y / 9.0))
			+ 0.4 * vnoise(vec2((p.x + floor(4.0 * t)) / 30.0 + 17.0, p.y / 6.0 + 3.0)))
			* (smoothstep(foot + 120.0, foot + 160.0, p.y) * (1.0 - smoothstep(470.0, 530.0, p.y)));
		d = max(far * 0.95, near);
		deck = 1.0;
	} else {
		float a = vnoise(vec2((p.x - floor(5.0 * t)) / 46.0, p.y / 7.0));
		float b = vnoise(vec2((p.x + floor(3.0 * t)) / 24.0 + 17.0, p.y / 5.0 + 3.0));
		d = 0.6 * a + 0.4 * b;
		deck = smoothstep(foot + 12.0, foot + 40.0, p.y) * (1.0 - smoothstep(470.0, 530.0, p.y));
	}
	return smoothstep(0.42, 0.85, d) * deck * wake_at(p);
}

void fragment() {
	vec2 p = floor(fp) + 0.5;
	vec3 dst = texture(screen, SCREEN_UV).rgb;
	// the shade: the frame's edges round the stands, and the back wall, a sixth at a time
	vec2 e = (p - focus.xy) / focus.zw;
	float edge = smoothstep(0.8, 1.5, length(e));
	float back = (1.0 - smoothstep(foot - 40.0, foot + 6.0, p.y)) * 0.55;
	float sh = step6(max(edge, back), p) * shade;
	vec3 pool = vec3(0.0);
	vec3 air = vec3(0.0);
	bool deck = p.y > foot;
	float walk_sh = 0.0;
	for (int i = 0; i < MAX_LAMPS; i++) {
		if (i >= n_lamps) {
			break;
		}
		if (lc[i].a <= 0.0 || !in_box(i, p)) {
			continue;
		}
		vec3 c = lc[i].rgb * lc[i].a;
		// (an uplight throws no pool on the deck: its pool is 0)
		if (deck && pools > 0.0 && le[i].y > 0.0) {
			float pl = pool_of(i, p, march > 0);
			// a walker's shadow where this lamp's cone meets the deck: its own pool gone, and the room's own
			// light there a step darker (a room's baked light is most of what a lamp shows on its deck)
			if (shadows > 0.0) {
				float cone = cone_in(i, p);
				if (cone > 0.0) {
					float ws = walker_shadow(vec2(la[i].x, lb[i].z), lb[i].y, p) * cone;
					pl *= 1.0 - ws;
					walk_sh = max(walk_sh, ws);
				}
			}
			pool += c * pl;
		}
		if (haze > 0.0) {
			air += c * air_of(i, p, march);
		}
	}
	// an arc's flash on the deck round its welder: blue-white, flickering, the crew's shadows jumping away from it
	vec3 arc = vec3(0.0);
	if (deck && flash > 0.0) {
		for (int i = 0; i < 4; i++) {
			if (i >= n_arcs) {
				break;
			}
			vec4 a = arcs[i];
			vec2 q = vec2(p.x - a.x, (p.y - a.z) / KD);
			float e = a.w * pow(clamp(1.0 - length(q) / 120.0, 0.0, 1.0), 1.6);
			if (e > 0.0) {
				float ws = walker_shadow(a.xz, a.z - a.y, p);
				e *= 1.0 - ws;
				walk_sh = max(walk_sh, ws * a.w);
				arc += vec3(0.7, 0.85, 1.0) * step6(e, p) * 1.3;
			}
		}
	}
	// the crane's shadow: it hangs behind the ships, so it falls only on the back wall behind its load (a little
	// below it, from the lamps over and in front of it) and the deck by the wall; this pass is drawn before every
	// stand and hull, so it never lands on one
	if (crane.z > 0.0) {
		float across = smoothstep(crane.x - 12.0, crane.x + 6.0, p.x) * (1.0 - smoothstep(crane.y - 6.0, crane.y + 12.0, p.x));
		float band = 0.0;
		if (deck) {
			band = 1.0 - smoothstep(foot + 6.0, foot + 34.0, p.y);
		} else if (p.y > crane_top + 6.0 && !(p.y < crane.w && p.x >= crane.x && p.x <= crane.y)) {
			band = (1.0 - smoothstep(crane.w + 4.0, crane.w + 22.0, p.y)) * 0.8;
		}
		sh = max(sh, step6(across * band * crane.z * 0.4, p));
	}
	sh = max(sh, step6(walk_sh * 0.42, p));
	if (has_own && texture(own_map, p / room_size).r > 0.0) {
		sh = 0.0;
	}
	vec3 o = dst * (1.0 - sh) * (1.0 + pool * pools + arc) + air * haze;
	if (mist > 0.0) {
		float m = step6(mist_at(p), p) * mist;
		o = o * (1.0 - 0.4 * m) + m * mist_col * (1.0 + 2.0 * pool);
	}
	COLOR = vec4(o, 1.0);
}
