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
// 1: the mist in two banks at two depths (Solari's), the far one fine and slow, the near one broad
uniform float mist_two = 0.0;
// walkers on the deck parting it: x, feet row, x speed, 0; and how much (the stir dial)
uniform vec4 wakes[8];
uniform int n_wakes = 0;
uniform float stir = 0.0;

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
	for (int i = 0; i < MAX_LAMPS; i++) {
		if (i >= n_lamps) {
			break;
		}
		if (lc[i].a <= 0.0 || !in_box(i, p)) {
			continue;
		}
		vec3 c = lc[i].rgb * lc[i].a;
		if (deck && pools > 0.0) {
			pool += c * pool_of(i, p, march > 0);
		}
		if (haze > 0.0) {
			air += c * air_of(i, p, march);
		}
	}
	vec3 o = dst * (1.0 - sh) * (1.0 + pool * pools) + air * haze;
	if (mist > 0.0) {
		float m = step6(mist_at(p), p) * mist;
		o = o * (1.0 - 0.4 * m) + m * mist_col * (1.0 + 2.0 * pool);
	}
	COLOR = vec4(o, 1.0);
}
