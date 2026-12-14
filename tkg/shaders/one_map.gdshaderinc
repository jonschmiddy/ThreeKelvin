// ONE'S MOTION TAKES on the map's cloud (`OneMotion.map`, a harness's `onetake=` only; all 0 off, and
// then nothing here changes a pixel). Why: docs/why/OneMotion.md#map-drift and #map-supernova

// THE GAS DRIFTS AND CURLS (`drift`): the take's clock, held in its poses, and the take (0 none)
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

// THE SUPERNOVA LIGHTS THE GAS (`supernova`): whole steps up the gas's own ramp round where it went
// (where it went on the gas's sky, how long ago, which take: 0 none)
uniform vec4 one_nova = vec4(-9999.0, -9999.0, -1.0, 0.0);

float oneNovaStep(vec2 sp) {
	int k = int(one_nova.w);
	if (k == 0 || one_nova.z < 0.0) {
		return 0.0;
	}
	// (the light moves in half-second steps, as the chart's does)
	float age = floor(one_nova.z * 2.0) / 2.0;
	float d = length((sp - one_nova.xy) * vec2(1.0, 1.15));
	if (k == 1) {
		// 1: A BUBBLE of light out to 110 px in 3 s, two steps up, then one, then out at 11 s
		float R = 12.0 + 98.0 * min(age / 3.0, 1.0);
		return d < R ? (age < 5.0 ? 2.0 : (age < 11.0 ? 1.0 : 0.0)) : 0.0;
	}
	if (k == 2) {
		// 2: A FRONT three steps up running out to 170 px in 6 s; behind it, two, then one
		float R = 8.0 + 162.0 * min(age / 6.0, 1.0);
		float front = (abs(d - R) < 9.0 && age < 7.0) ? 3.0 : 0.0;
		float behind = d < R ? (age < 7.0 ? 2.0 : (age < 13.0 ? 1.0 : 0.0)) : 0.0;
		return max(front, behind);
	}
	// 3: A SOFT FALLOFF cut in whole steps, wider as it dims: three, two, one, out at 12 s
	float r0 = mix(22.0, 70.0, min(age / 12.0, 1.0));
	float I = age < 3.0 ? 3.4 : (age < 7.0 ? 2.4 : (age < 12.0 ? 1.4 : 0.0));
	return floor(I / (1.0 + (d / r0) * (d / r0)));
}
// (a shell's or strands' gas, not drawn in steps here: light as the weather's, in proportion to the gas
// there (its colour `c0` and its light `Lev`), so the bright gas the brightest and the sky none)
vec3 oneNovaLev(vec2 sp, vec3 c0, vec3 Lev) {
	return 0.35 * oneNovaStep(sp) * (c0 + Lev);
}
