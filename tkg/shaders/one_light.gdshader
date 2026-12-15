shader_type canvas_item;
render_mode unshaded, blend_disabled;

// ONE'S LIGHT AFTER THE ONE LIGHT (`OneStyle.light_after`; Jon's round 2 picks, Dec 14): the sky drawn so
// far read back once more and lit by the system's own sun, its glow round it, and the map's cloud lit
// as billows. One fragment a block. Why: docs/why/OneStyle.md#light

#include "res://shaders/one_sun.gdshaderinc"

uniform sampler2D sky : hint_screen_texture, filter_nearest;
// B's void (#070a12)
uniform vec3 void_c = vec3(0.027451, 0.039216, 0.070588);
// THE SUN'S OWN GLOW (LOCAL): soft, no rays and no rings, out to 5 of its radii
uniform bool sunglow = false;
// DEEPER NEBULAS (the map in a cloud): RADIANT's own light on its cloud (`rad`, the far picture B paints,
// one texel a block) taken as the billows' height and lit from the core over the paint's colours, at
// half strength
uniform bool nebdepth = false;
uniform sampler2D rad : filter_nearest;
// the galaxy's core, game px, as the one light's (`sky_repaint`'s `core_at`)
uniform vec2 core_at = vec2(-3000.0, -1500.0);
// A BRIGHT CLOUD KEEPS ITS COLOURS (LOCAL in a sky of its own cloud; the sweep's F9, Dec 14): the light
// added here never clips a channel to white; past `keep_at` the brightest channel rolls off and the
// colour is scaled with it, so its hue and its saturation hold. Why: docs/why/OneStyle.md#bright-cloud
uniform bool keep_col = false;
uniform float keep_at = 0.62;

vec3 T(ivec2 p) {
	ivec2 s = textureSize(sky, 0);
	return texelFetch(sky, clamp(p, ivec2(0), s - ivec2(1)), 0).rgb;
}

// how much there is over the void
float D(vec3 c) {
	return max(os_lum(c) - os_lum(void_c), 0.0);
}

float R(ivec2 b) {
	ivec2 s = textureSize(rad, 0);
	return os_lum(texelFetch(rad, clamp(b, ivec2(0), s - ivec2(1)), 0).rgb);
}

// a step of 0..n from x in 0..n, the step's edge a one-block checker half a step wide (PAINTED's
// transitions)
float stepped(float x, ivec2 ip, float n) {
	float chk = ((ip.x + ip.y) & 1) == 1 ? 0.25 : -0.25;
	return clamp(floor(x + chk + 0.5 - 0.25), 0.0, n);
}

vec3 sun_glow(ivec2 ip, vec3 c) {
	float d = length(vec2(ip) - os_at) / max(os_r, 1.0);
	float g = clamp(1.0 - (d - 0.8) / (5.0 - 0.8), 0.0, 1.0);
	g = g * g;
	if (g <= 0.0) {
		return c;
	}
	// (added light in the sun's colour; the gas or band under it a little brighter too, never so much
	// that the glow reads as the band's blue on one side and the sun's on the other)
	vec3 o = c + os_hue() * 0.16 * g + (c - void_c) * g * 0.4;
	return keep_col ? max(o, vec3(0.0)) : clamp(o, 0.0, 1.0);
}

// RADIANT's light a block round p (its billows' broad shapes)
float Rb(vec2 p) {
	ivec2 b = ivec2(round(p));
	return (R(b) * 4.0 + R(b + ivec2(1, 0)) + R(b - ivec2(1, 0)) + R(b + ivec2(0, 1)) + R(b - ivec2(0, 1))) / 8.0;
}

vec3 neb_depth(ivec2 ip, vec3 c) {
	if (D(c) < 0.008) {
		return c;
	}
	// every billow a body: its height RADIANT's own light, its side toward the core lit and its far
	// side in shade, in the one light's four flat steps, halfway back to the paint's own
	vec2 p = vec2(ip);
	vec2 g = vec2(Rb(p + vec2(2.0, 0.0)) - Rb(p - vec2(2.0, 0.0)), Rb(p + vec2(0.0, 2.0)) - Rb(p - vec2(0.0, 2.0)));
	vec3 n = normalize(vec3(-g * 16.0, 1.0));
	vec2 u = normalize(core_at - p + vec2(1e-3));
	vec3 lv = normalize(vec3(u, 0.6));
	float sh = dot(n, lv) / lv.z;
	float s = stepped(clamp((sh - 0.45) / 0.35, 0.0, 3.0), ip, 3.0);
	float q = s < 0.5 ? 0.38 : (s < 1.5 ? 0.72 : (s < 2.5 ? 1.2 : 1.75));
	q = mix(q, 1.0, 0.5);
	vec3 o = void_c + (c - void_c) * q;
	// (the shade a little cooler, the lit side a little paler)
	o = s < 1.5 ? mix(o, o * vec3(0.85, 0.9, 1.25), 0.5) : mix(o, vec3(os_lum(o)) * vec3(1.05, 1.03, 1.0), 0.18 * (s - 1.0));
	return clamp(o, 0.0, 1.0);
}

// `c` (lit, unclamped) with its brightest channel rolled off past `keep_at`, never above the picture's
// own `src` where that is brighter, and the colour scaled with it
vec3 kept(vec3 c, vec3 src) {
	float m = max(c.r, max(c.g, c.b));
	float k = max(keep_at, max(src.r, max(src.g, src.b)));
	if (m <= k) {
		return c;
	}
	float m2 = k + (1.0 - k) * (1.0 - exp(-(m - k) / max(1.0 - k, 1e-3)));
	return c * (m2 / m);
}

void fragment() {
	ivec2 ip = ivec2(floor(SCREEN_UV / SCREEN_PIXEL_SIZE));
	vec3 c = T(ip);
	if (nebdepth) {
		c = neb_depth(ip, c);
	}
	if (os_on) {
		float s = os_step(ip);
		if (s > 0.0 && D(c) >= 0.008) {
			c = void_c + os_lit(c - void_c, s);
		}
	}
	if (sunglow) {
		c = sun_glow(ip, c);
	}
	if (keep_col) {
		c = kept(c, T(ip));
	}
	COLOR = vec4(c, 1.0);
}
