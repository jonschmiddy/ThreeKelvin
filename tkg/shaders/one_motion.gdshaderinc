// ONE'S MOTION on the painted chart (`OneMotion.chart`, ONE only; off, nothing here runs): the core's
// disc turns, the pink knots breathe, a supernova lights the gas. Why: docs/why/OneMotion.md
uniform bool u_one = false;
uniform vec4 u_one_sn = vec4(-9.0, -9.0, -1.0, 0.0);   // the supernova: plane x, y, age s (< 0: none)

// THE CORE'S DISC TURNS. Its own streaks slip past one another twice as fast as PAINTED's, on the
// frame's own clock: a pose a frame, so a streak or an arc moves a fraction of a block a frame and
// the blocks it crosses change one at a time. Why: docs/why/OneMotion.md#smooth
float oneDiscT() {
	return u_time * 2.0;
}
// the disc's plane point the direct image shows at S (rs), as `lh_sample` finds it
vec2 oneDiscP(vec2 S, out bool ok) {
	float tc = sqrt(max(1.0 - lh_tilt * lh_tilt, 0.0));
	float al = atan(S.y, S.x);
	float sa = sin(al), ca = cos(al);
	float ph = atan(-lh_tilt, sa * tc);
	if (ph <= 0.0) {
		ph += LH_PI;
	}
	float uu = lh_lens_at(length(S), ph).r;
	ok = uu < 0.97 && uu > 1.0 / LH_OUT;
	float sp = sin(ph), cp = cos(ph);
	return vec2(sp * ca, -lh_tilt * sp * sa + tc * cp) / max(uu, 1e-3);
}
// the light on the disc at S, as heat (the hole ramp's bands, `holeAt`): two broad bright arcs going
// round once in 12 s, a glint on each
float oneDiscHeat(vec2 S) {
	bool ok;
	vec2 Pd = oneDiscP(S, ok);
	if (!ok) {
		return 0.0;
	}
	float psi = atan(Pd.y, Pd.x);
	float a = LH_TAU * u_time / 12.0;
	float e = 0.3 * pow(0.5 + 0.5 * cos(2.0 * (psi - a)), 4.0);
	for (int i = 0; i < 2; i++) {
		vec2 d = Pd - 4.1 * vec2(cos(a + LH_PI * float(i)), sin(a + LH_PI * float(i)));
		e += 0.7 * exp(-dot(d, d) / 0.14);
	}
	return e;
}

// THE KNOTS BREATHE: a pink knot's pose (-1 dimmest to +1 brightest) on its own 8-16 s cycle, read
// smoothly, so its size and light pass every block and band between (the drawing still lands on
// whole blocks and whole bands of the knot ramp). Why: docs/why/OneMotion.md#smooth
float oneKnotPose(vec3 h) {
	float per = 8.0 * (1.0 + fract(h.x * 13.0));
	return sin(TAU_B * u_time / per + h.y * 40.0);
}
// a pose's step in light (the knot ramp's level) and in size, at +1
const vec2 ONE_KNOT_STEP = vec2(0.25, 0.25);
// the gas round a knot lit a band up as it nears its brightest: the lit patch grows out from the knot
// to 2.2 knot radii at the top of the breath (its inner 1.6 a little brighter) and draws back
Cand oneKnotGlow(Cand sc, float dd, float pose) {
	float g = clamp((pose - 0.3) / 0.7, 0.0, 1.0);
	if (g > 0.0 && dd < 1.0 + 1.2 * g && sc.m != M_SKY && sc.m < M_HOLE && sc.m != M_KNOT) {
		return cand(M_KNOT, 0.22 + 0.1 * step(dd, 1.0 + 0.6 * g), 0, 0.0);
	}
	return sc;
}

// THE SUPERNOVA LIGHTS THE GAS: the star's light falling off with distance in whole bands up the
// gas's own ramp (never over the sky), its reach growing as it steps down from three bands to none at
// 12 s, in half-second steps. The star itself a plus at most (`supernovaSprite`).
Cand oneSnLight(Cand sc, vec2 g) {
	float age = u_one_sn.z;
	if (!u_one || age < 0.0 || sc.m == M_SKY || sc.m >= M_HOLE) {
		return sc;
	}
	float d = length(g - u_one_sn.xy), a = floor(age * 2.0) / 2.0;
	float r0 = 0.025 + 0.035 * min(a / 4.0, 1.0);
	float I = a < 3.0 ? 3.4 : (a < 7.0 ? 2.4 : (a < 12.0 ? 1.4 : 0.0));
	float n = floor(I / (1.0 + sq(d / r0)));
	if (n < 0.5) {
		return sc;
	}
	return cand(sc.m, sc.lv + n / float(u_mlen[sc.m]), sc.sid, sc.aux);
}
