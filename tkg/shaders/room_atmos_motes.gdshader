shader_type canvas_item;
render_mode unshaded, blend_add;

// THE ROOMS' AIR, its loose motes (RoomAtmos): one instance a mote, placed from its own number, so nothing is
// stored or stepped on the CPU. Each lives a while, drifts in a straight line (whole pixels: a mote never
// steps back), fades in and out, and is born again somewhere new. Brightness in thirds.
//   mode 0, dust: seen only where a lamp's beam falls on it, in that beam's colour; flecks past 100
//   mode 1, glow: an ember off the furnaces, burning by itself
//   mode 2, lit: grit or paint falling, seen only in a beam
// Why: docs/why/RoomAtmos.md#motes

#include "res://shaders/room_atmos.gdshaderinc"

uniform int mode = 0;
uniform float t = 0.0;
// where they start: x0, y0, x1, y1
uniform vec4 box = vec4(0.0, 0.0, 960.0, 480.0);
// speed: vx lo, vx hi, vy lo, vy hi (px a second)
uniform vec4 vel = vec4(-1.0, 1.0, -0.4, 0.4);
uniform float life = 20.0;
// the share of instances shown (the dial), and how bright
uniform float shown = 1.0;
uniform float gain = 1.0;
// past 100 on Dust: the share drawn as 2-3 px flecks
uniform float flecks = 0.0;
uniform vec3 col = vec3(1.0);
// a glow's sources: x, y, spread x, spread y
uniform vec4 src[8];
uniform int n_src = 0;
// steps along a beam to its lamp for the light a mote is seen in
uniform int march = 6;

varying vec2 base;
varying float env;
varying float bright;
varying float big;

float h(float n) {
	return fract(sin(n * 12.9898 + 78.233) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float ph = h(id * 3.17) * life;
	float cyc = floor((t + ph) / life);
	float age = t + ph - cyc * life;
	float k = id * 1.731 + cyc * 9.137;
	vec2 v = vec2(mix(vel.x, vel.y, h(k + 0.3)), mix(vel.z, vel.w, h(k + 0.7)));
	vec2 p0;
	if (mode == 1 && n_src > 0) {
		int s = int(floor(h(k + 0.9) * float(n_src)));
		vec4 q = src[min(s, n_src - 1)];
		p0 = q.xy + vec2((h(k + 1.1) - 0.5) * 2.0 * q.z, (h(k + 1.3) - 0.5) * 2.0 * q.w);
	} else {
		p0 = mix(box.xy, box.zw, vec2(h(k + 1.1), h(k + 1.3)));
	}
	base = floor(p0 + v * age);
	env = pow(sin(3.14159 * age / life), mode == 1 ? 0.5 : 0.8);
	bright = mix(0.5, 1.0, h(k + 1.7)) * (h(id * 5.3) < shown ? 1.0 : 0.0);
	big = h(id * 7.9) < flecks ? (h(k + 2.1) < 0.5 ? 2.0 : 3.0) : 1.0;
	VERTEX = base + VERTEX * big;
}

void fragment() {
	vec2 p = floor(base + UV * big) + 0.5;
	if (bright <= 0.0) {
		discard;
	}
	vec3 c = col;
	float v = env * bright;
	if (mode != 1) {
		vec3 a = air_at(p, march);
		float l = max(a.r, max(a.g, a.b));
		c = l > 0.0 ? a / l : vec3(0.0);
		if (mode == 2) {
			c *= col;
		}
		v *= clamp(l * 1.6, 0.0, 1.0);
	}
	float lev = floor(clamp(v * gain, 0.0, 1.0) * 3.0 + 0.35) / 3.0;
	if (lev <= 0.0) {
		discard;
	}
	COLOR = vec4(c * lev, 1.0);
}
