// ONE'S MOTION on the map's cloud (`OneMotion.map`, ONE only; off, nothing here changes a pixel).
// Why: docs/why/OneMotion.md#map-drift and #map-supernova

// THE GAS DRIFTS AND SWIRLS: `one_drift.gdshaderinc`, which the field's clouds in a clear sky share
#include "res://shaders/one_drift.gdshaderinc"

// THE SUPERNOVA LIGHTS THE GAS (Jon, Dec 14, take 3): a ring of light running out through the gas from
// where it went (a light echo), lit only where the ring is (where it went on the gas's sky, how long
// ago, on (1) or off (0)). Read on the frame's clock in fractions of a step, so the band memory cuts it
// along the gas's own shading and it runs out a block at a time. Why: docs/why/OneMotion.md#map-supernova
uniform vec4 one_nova = vec4(-9999.0, -9999.0, -1.0, 0.0);

// the ring's light at the cloud's point `sp`, in steps of the gas's ramp: out at 26 px a second, about
// 30 px wide, five steps up at first, two by 12 s, gone by 13
float oneNovaStep(vec2 sp) {
	if (one_nova.w < 0.5 || one_nova.z < 0.0) {
		return 0.0;
	}
	float age = one_nova.z;
	// (the star's own point carried as the cloud's is, so the ring stays round the star on the screen)
	float d = length((sp - oneDrifted(one_nova.xy)) * vec2(1.0, 1.15));
	float R = 26.0 * age;
	float w = 12.0 + 1.2 * age;
	float I = 5.4 * smoothstep(0.0, 0.4, age) * (1.0 - 0.6 * clamp(age / 12.0, 0.0, 1.0)) * (1.0 - smoothstep(11.0, 13.0, age));
	return I * exp(-pow((d - R) / w, 2.0));
}
// (a shell's or strands' gas, not drawn in steps here: light as the weather's, in proportion to the gas
// there (its colour `c0` and its light `Lev`), so the bright gas the brightest and the sky none)
vec3 oneNovaLev(vec2 sp, vec3 c0, vec3 Lev) {
	return 0.35 * oneNovaStep(sp) * (c0 + Lev);
}
