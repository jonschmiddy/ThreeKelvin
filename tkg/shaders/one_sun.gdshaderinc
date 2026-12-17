// ONE: THE SUN LIGHTS ITS OWN GAS (Jon's pick, Dec 14: round 2's sunlit take 1): a warm wash in three
// steps out from the sun, PAINTED's checker at each step's edge, in the sun's own colour, out to
// `os_reach` of its drawn radii in every view. Only the gas: `one_light` lights a sky's own cloud, and
// `field_deep` its far clouds as it draws them, never the band or the sky under them.
// Why: docs/why/OneStyle.md#sunlit
uniform bool os_on = false;
// the sun: where (game px), its drawn radius, its colour (linear, brightest channel 1)
uniform vec2 os_at = vec2(-9999.0);
uniform float os_r = 8.0;
uniform vec3 os_col = vec3(1.0, 0.72, 0.36);
uniform float os_reach = 14.0;

float os_lum(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// the sun's hue in sRGB, its brightest channel 1
vec3 os_hue() {
	vec3 s = pow(max(os_col, vec3(0.0)), vec3(1.0 / 2.2));
	return s / max(s.r, max(s.g, s.b));
}

// the wash's step at block `ip` (game px): 0 to 1 in thirds
float os_step(ivec2 ip) {
	float reach = max(os_reach * os_r, 60.0);
	float f = clamp(1.0 - length(vec2(ip) - os_at) / reach, 0.0, 1.0);
	if (f <= 0.0) {
		return 0.0;
	}
	f = pow(f, 1.4);
	float chk = ((ip.x + ip.y) & 1) == 1 ? 0.25 : -0.25;
	return clamp(floor(f * 3.0 + chk + 0.5 - 0.25), 0.0, 3.0) / 3.0;
}

// gas `b` (its light over the void) lit a step `s`: carried up, and a little of the sun's hue mixed
// in, its brightness kept
vec3 os_lit(vec3 b, float s) {
	vec3 o = b * (1.0 + 0.75 * s);
	float l = os_lum(o);
	vec3 h = os_hue();
	return mix(o, h * (l / max(os_lum(h), 1e-3)), 0.5 * s);
}
