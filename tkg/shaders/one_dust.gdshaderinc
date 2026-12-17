// ONE'S LIT DUST ON A CLEAR-SKY MAP (Jon, Dec 17: "Give every system a faint glow of lit dust around its
// sun... Shadows always have something to land on"; `OneShadow.dress_map`): the system's own dust, a thin
// disc in its plane lit by its sun, brightest by the sun and fading out past the last orbit, in the
// sun's colour, in four flat steps, a 2x2 checker at each seam. Never on a nebula's map (it has its gas).
// Needs `chart_kit` and `one_drift`. Why: docs/why/OneShadow.md#lit-dust

uniform bool dust_on = false;
// how bright it is at its brightest (sRGB added), the take Jon picks between (`OneShadow.DUST`)
uniform float dust_k = 0.0;
// each sun's place on the screen (px) and its light's colour; a twin's star B the second
uniform vec2 dust_at = vec2(480.0, 270.0);
uniform vec3 dust_col = vec3(1.0, 0.86, 0.62);
uniform vec2 dust_at2 = vec2(-9999.0);
uniform vec3 dust_col2 = vec3(1.0, 0.74, 0.48);
uniform bool dust_two = false;
// the last orbit's radius across the screen (px), and the plane's tilt (`SystemView.TILT`)
uniform float dust_r = 300.0;
uniform float dust_tilt = 0.38;

// how much of a sun's light the dust at `px` has: a bright core by the sun on a faint floor out to
// the last orbit, gone a little past it (measured on the plane, so the disc is as tilted as the orbits)
float dust_fall(vec2 px, vec2 at) {
	vec2 d = px - at;
	float r = length(vec2(d.x, d.y / dust_tilt));
	float near = exp(-r / (0.22 * dust_r));
	return (0.15 + 0.85 * near) * (1.0 - smoothstep(0.95 * dust_r, 1.45 * dust_r, r));
}

// the dust's light at `px` (a block's centre), `bay` the block's 2x2 order
vec3 dust_light(vec2 px, float bay) {
	if (!dust_on) {
		return vec3(0.0);
	}
	// (mottled, the mottle drifting as the gas does, `one_drift`)
	float m = 0.85 + 0.3 * kitSnoise2((px - oneLayer(0.65, px)) / 70.0);
	float a1 = dust_fall(px, dust_at);
	float a2 = dust_two ? dust_fall(px, dust_at2) : 0.0;
	float a = (a1 + a2) * m;
	if (a <= 0.0) {
		return vec3(0.0);
	}
	vec3 hue = (dust_col * a1 + dust_col2 * a2) / max(a1 + a2, 1e-4);
	// (paled toward white, as sunlit dust is: added over the navy, the sun's own yellow went olive)
	hue = mix(hue, vec3(1.0), 0.35);
	// four flat steps, each seam a checker, as the gas is painted
	float lv = clamp(floor(a * 3.5 + (bay - 0.5) * 0.5 + 0.5), 0.0, 4.0) / 3.5;
	return hue * lv * dust_k;
}
