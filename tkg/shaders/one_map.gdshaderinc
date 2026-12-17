// ONE'S MOTION on the map's cloud (`OneMotion.map`, ONE only; off, nothing here changes a pixel).
// Why: docs/why/OneMotion.md#map-drift and #map-supernova

// THE GAS DRIFTS AND CURLS: its clock, held in its poses (2 a second), and on (1) or off (0)
uniform vec2 one_drift = vec2(0.0);

// the cloud's own point `sp` carried along the current and curled, in whole blocks: a slow slide along
// the current (to and fro over minutes, 2 px a second at most) and a smooth curl turning over it
vec2 oneDrifted(vec2 sp) {
	if (one_drift.y < 0.5) {
		return sp;
	}
	float t = one_drift.x;
	vec2 dir = normalize(vec2(0.55, -0.16));
	vec2 q = sp / 150.0;
	vec2 w = vec2(kitSnoise2(q + vec2(t * 0.05, 0.0)), kitSnoise2(q + vec2(4.7, 1.9 - t * 0.05)));
	return sp - floor((dir * 70.0 * sin(t / 35.0) + w * 6.0) / 2.0 + 0.5) * 2.0;
}

// THE SUPERNOVA LIGHTS THE GAS: whole steps up the gas's own ramp round where it went (where it went
// on the gas's sky, how long ago, on (1) or off (0))
uniform vec4 one_nova = vec4(-9999.0, -9999.0, -1.0, 0.0);

// a soft falloff cut in whole steps, wider as it dims: three, two, one, out at 12 s
float oneNovaStep(vec2 sp) {
	if (one_nova.w < 0.5 || one_nova.z < 0.0) {
		return 0.0;
	}
	// (the light moves in half-second steps, as the chart's does)
	float age = floor(one_nova.z * 2.0) / 2.0;
	float d = length((sp - one_nova.xy) * vec2(1.0, 1.15));
	float r0 = mix(22.0, 70.0, min(age / 12.0, 1.0));
	float I = age < 3.0 ? 3.4 : (age < 7.0 ? 2.4 : (age < 12.0 ? 1.4 : 0.0));
	return floor(I / (1.0 + (d / r0) * (d / r0)));
}
// (a shell's or strands' gas, not drawn in steps here: light as the weather's, in proportion to the gas
// there (its colour `c0` and its light `Lev`), so the bright gas the brightest and the sky none)
vec3 oneNovaLev(vec2 sp, vec3 c0, vec3 Lev) {
	return 0.35 * oneNovaStep(sp) * (c0 + Lev);
}
