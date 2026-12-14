// ONE'S MOTION TAKES on the painted chart (`OneMotion`, a harness's `onetake=` only; all 0 off,
// and then nothing here runs): (the core's disc, the knots, the supernova's light, 0), each 1-3.
// Why: docs/why/OneMotion.md
uniform ivec4 u_one = ivec4(0);
uniform vec4 u_one_sn = vec4(-9.0, -9.0, -1.0, 0.0);   // the supernova: plane x, y, age s (< 0: none)

// a clock held in poses: `fps` a second
float oneHeld(float fps) { return floor(u_time * fps) / fps; }

// THE CORE'S DISC TURNS. Its own clock (the streaks slipping past one another, `lh_disc_shade`):
// today's, or a take's, faster and held
float oneDiscT() {
	return u_one.x == 1 ? oneHeld(4.0) * 2.0 : (u_one.x == 2 ? oneHeld(6.0) * 3.0 : oneHeld(8.0) * 2.0);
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
// the take's light on the disc at S, as heat (the hole ramp's bands, `holeAt`): 1 two broad bright
// arcs turning once in 12 s with a glint on each; 2 five glints, each at its own ring's pace; 3 one
// hot clump round in 8 s with a fading tail
float oneDiscHeat(vec2 S) {
	bool ok;
	vec2 Pd = oneDiscP(S, ok);
	if (!ok) {
		return 0.0;
	}
	float r = length(Pd), psi = atan(Pd.y, Pd.x), e = 0.0;
	if (u_one.x == 1) {
		float a = LH_TAU * oneHeld(4.0) / 12.0;
		e = 0.3 * pow(0.5 + 0.5 * cos(2.0 * (psi - a)), 4.0);
		for (int i = 0; i < 2; i++) {
			vec2 d = Pd - 4.1 * vec2(cos(a + LH_PI * float(i)), sin(a + LH_PI * float(i)));
			e += 0.7 * exp(-dot(d, d) / 0.14);
		}
	} else if (u_one.x == 2) {
		float tq = oneHeld(6.0);
		for (int i = 0; i < 5; i++) {
			float rg = 3.4 + 0.7 * float(i);
			float a = 1.3 * float(i) * 2.399 + 3.0 * 0.32 * pow(3.0 / rg, 1.5) * tq;
			vec2 d = Pd - rg * vec2(cos(a), sin(a));
			e += 1.1 * exp(-dot(d, d) / 0.16);
		}
	} else {
		float a = LH_TAU * oneHeld(8.0) / 8.0;
		vec2 d = Pd - 3.9 * vec2(cos(a), sin(a));
		e = 1.2 * exp(-dot(d, d) / 0.3);
		// (the tail: the ring behind it, a quarter turn, fading)
		float back = mod(a - psi, LH_TAU);
		e += 0.7 * exp(-sq(r - 3.9) / 0.3) * (back < 1.6 ? 1.0 - back / 1.6 : 0.0);
	}
	return e;
}

// THE KNOTS BREATHE: a pink knot's pose (its light and size, `scene`'s knots) on the take's cycle:
// 1 three poses, 6-12 s round; 2 five poses, 3-6 s round; 3 three poses, 8-16 s, lighting the gas
// round it on its brightest
float oneKnotPose(vec3 h) {
	float per = u_one.y == 2 ? 3.0 + 3.0 * fract(h.x * 13.0) : (u_one.y == 1 ? 6.0 : 8.0) * (1.0 + fract(h.x * 13.0));
	float br = 0.5 + 0.5 * sin(TAU_B * u_time / per + h.y * 40.0);
	return u_one.y == 2 ? floor(br * 4.999) - 2.0 : floor(br * 2.999) - 1.0;
}
// a pose's step in light (the knot ramp's level) and in size
vec2 oneKnotStep() { return u_one.y == 2 ? vec2(0.12, 0.12) : vec2(0.25, 0.25); }
// take 3: the gas within 2.2 knot radii a band up on the knot's brightest pose
Cand oneKnotGlow(Cand sc, float dd, float pose) {
	if (u_one.y == 3 && pose > 0.5 && dd < 2.2 && sc.m != M_SKY && sc.m < M_HOLE && sc.m != M_KNOT) {
		return cand(M_KNOT, 0.22 + 0.1 * step(dd, 1.6), 0, 0.0);
	}
	return sc;
}

// THE SUPERNOVA LIGHTS THE GAS: its light spreading through the gas round the star in ONE's steps
// (bands up on the gas's own ramp, never over the sky), then fading. 1 a lit bubble growing to 0.09 gu
// in held half-seconds, two bands then one; 2 a bright front stepping out to 0.13 gu with the gas lit a
// band behind it; 3 the star's light falling off with distance, in whole bands, its reach growing
// and its strength stepping down. The star itself a plus at most (`supernovaSprite`).
Cand oneSnLight(Cand sc, vec2 g, float blk) {
	float age = u_one_sn.z;
	if (u_one.z == 0 || age < 0.0 || sc.m == M_SKY || sc.m >= M_HOLE) {
		return sc;
	}
	float d = length(g - u_one_sn.xy), a = floor(age * 2.0) / 2.0, n = 0.0;
	if (u_one.z == 1) {
		float R = 0.09 * min(a / 3.0, 1.0);
		n = d < R ? (a < 5.0 ? 2.0 : (a < 11.0 ? 1.0 : 0.0)) : 0.0;
	} else if (u_one.z == 2) {
		float R = 0.13 * min(a / 6.0, 1.0);
		float fade = a < 7.0 ? 1.0 : (a < 13.0 ? 0.5 : 0.0);
		n = abs(d - R) < 1.5 * blk && a < 7.0 ? 3.0 : (d < R ? 2.0 * fade : 0.0);
	} else {
		float r0 = 0.025 + 0.035 * min(a / 4.0, 1.0);
		float I = a < 3.0 ? 3.4 : (a < 7.0 ? 2.4 : (a < 12.0 ? 1.4 : 0.0));
		n = floor(I / (1.0 + sq(d / r0)));
	}
	if (n < 0.5) {
		return sc;
	}
	return cand(sc.m, sc.lv + n / float(u_mlen[sc.m]), sc.sid, sc.aux);
}
