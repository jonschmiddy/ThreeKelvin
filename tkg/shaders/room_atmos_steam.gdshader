shader_type canvas_item;
render_mode unshaded;

// THE ROOMS' AIR, a puff of steam or smoke (RoomAtmos) from a thing in the room: Korvan's crane's coolant line,
// Thalpyr's quench, Probate's torch cuts, the Old hangar's cracked pipe. Each puff is three soft blobs that part
// as they rise, grow and thin over a few seconds, their edges broken by a grain that moves with each blob in
// whole pixels; stepped in sixths with a 2x2 dither on the seams, and held thin where it passes in front of a
// stand. Its row in `data`: x0, y0, drift x, rise | birth, life, size, smoke (1) or steam (0).
// Why: docs/why/RoomAtmos.md#steam

#include "res://shaders/room_atmos.gdshaderinc"

uniform sampler2D data : filter_nearest, repeat_disable;
uniform float t = 0.0;
uniform float gain = 0.5;
uniform vec3 col = vec3(0.8);
uniform vec3 smoke = vec3(0.32, 0.30, 0.28);

const vec2 BOX = vec2(44.0, 56.0);

varying vec4 a;
varying vec4 b;

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	a = texelFetch(data, ivec2(0, INSTANCE_ID), 0);
	b = texelFetch(data, ivec2(1, INSTANCE_ID), 0);
	float age = t - b.x;
	vec2 at = age >= 0.0 && age <= b.y ? floor(a.xy) : vec2(-200.0);
	VERTEX = at + vec2(-BOX.x * 0.5, -BOX.y + 4.0) + VERTEX * BOX;
}

void fragment() {
	float age = t - b.x;
	if (age < 0.0 || age > b.y) {
		discard;
	}
	float u = age / b.y;
	vec2 p = floor(a.xy) + vec2(-BOX.x * 0.5, -BOX.y + 4.0) + floor(UV * BOX) + 0.5;
	float d = 0.0;
	for (int k = 0; k < 3; k++) {
		float side = float(k - 1);
		// each blob rises at its own pace and drifts apart from the others, in whole pixels
		vec2 c = floor(a.xy + vec2(a.z * age + side * (2.0 + 7.0 * u) * b.z, -a.w * age * (0.8 + 0.2 * float(k))));
		float r = (3.0 + 9.0 * sqrt(u) + float(k)) * b.z;
		float g = vnoise((p - c) / 4.0 + vec2(float(k) * 7.3, 0.0));
		float q = length((p - c) / vec2(r, r * 0.85)) + (g - 0.5) * 0.55;
		d += (1.0 - smoothstep(0.55, 1.0, q)) * (k == 1 ? 1.0 : 0.7);
	}
	// in over a fifth of a second, out over its last half
	float env = smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(0.45, 1.0, u));
	d = clamp(d * env * 0.6, 0.0, 1.0);
	// the 2x2 dither on a seam
	float s = d * 6.0;
	float f = floor(s);
	float w = clamp((s - f - 0.3) / 0.4, 0.0, 1.0);
	float bay = mod(2.0 * mod(floor(p.x), 2.0) + 3.0 * mod(floor(p.y), 2.0), 4.0) / 4.0;
	d = (f + (w > bay ? 1.0 : 0.0)) / 6.0;
	if (d <= 0.0) {
		discard;
	}
	float over = 0.0;
	for (int c = 0; c < 3; c++) {
		over = max(over, cast_at(c, p));
	}
	float lit = 0.75 + 0.5 * dot(air_at(p, 0), vec3(0.33));
	COLOR = vec4(mix(col, smoke, b.w) * lit, d * gain * (1.0 - 0.65 * over));
}
