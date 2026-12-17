// ONE'S CHART LIFE (`ChartLife`, Jon's pick, Dec 14): a new star in a pink knot whose light pushes a
// bubble of pink gas out through the knot and the arm. Off (zero) nothing here runs.
// Why: docs/why/ChartLife.md
uniform float u_life = 0.0;           // births a minute in each pink knot; 0 off (not ONE, reduced motion, no gas)
const float LIFE_SLOT = 15.0;         // a knot's clock of slots (s): at most one birth a slot
const float LIFE_LEN = 30.0;          // a birth's life (s): the star blue, then fading

// gas the new star's light falls on (never the sky, dust, the hole or a star)
bool lifeGas(int m) {
	return m == M_ARM || m == M_KNOT || m == M_BILLOW || m == M_HA || m == M_O3 || m == M_REFL || m == M_HALO;
}
Cand lifeUp(Cand sc, float bands) {
	return cand(sc.m, sc.lv + bands / float(u_mlen[sc.m]), sc.sid, sc.aux);
}
// the block a point of the disc's plane is drawn on
ivec2 lifeBlk(vec2 gp) {
	return blockOf(scr(solidV(toView(gp, 0.0))));
}

// A pink knot in cell c, by the knot loop's own rule (`scene`'s knots): false where the cell has none,
// or a blue cluster, or a sparkle
bool lifeKnot(ivec2 c, out vec3 h, out vec2 ctr) {
	h = kitHash3(c + ivec2(5113, 911));
	ctr = (vec2(c) + 0.15 + 0.7 * h.xy) * 0.03;
	float rr = length(ctr);
	// (and none in the bulge, where the knot loop draws a knot but the bulge's light hides it)
	if (rr < max(0.1, 1.15 * u_g2.y) || rr > 0.95 || fract(h.z * 37.0) < 0.35 || fract(h.z * 91.0) > 0.86) {
		return false;
	}
	float A = armAt(ctr);
	return h.z <= 0.2 * A * A * A;
}
// its radius at rest on the screen, in blocks (the knot loop's, with no breath or bloom)
float lifeKnotR(vec3 h, float mag) {
	float sz = fract(h.z * 91.0);
	return clamp((0.0018 + 0.0048 * sz * sz) * u_k * u_zoom * mag, 1.0, 7.0) * 0.5;
}
// a point of the plane round the knot at ctr: at angle an, d blocks out (as drawn: gu a block across)
vec2 lifeAround(vec2 ctr, float an, float d, float mag) {
	return ctr + vec2(cos(an), sin(an)) * min(d * 2.0 / (u_k * u_zoom * mag), 0.034);
}
// a star's level on the cool star ramp: white, settling to a small blue star, fading at the end of life
float lifeStarLv(float a, float lit, float life, float blue) {
	if (a < lit) {
		return 0.97;
	}
	float lv = mix(0.97, blue, clamp((a - lit) / 1.1, 0.0, 1.0));
	return a > life - 3.0 ? mix(blue, 0.02, clamp((a - life + 3.0) / 3.0, 0.0, 1.0)) : lv;
}

// A BUBBLE: a new star in the knot whose light pushes a ring of bright pink gas out through the knot and
// the arm, lying in the disc (squashed as it is), the gas inside a band darker; it slows and fades
Cand lifeBubble(Px P, Cand sc, vec2 ctr, vec3 h, vec3 e, float a, float mag) {
	float Rk = lifeKnotR(h, mag);
	vec2 sp = lifeAround(ctr, TAU_B * e.y, Rk * 0.5 * e.x, mag);
	ivec2 sb = lifeBlk(sp);
	ivec2 d = P.blk - sb;
	if (d == ivec2(0)) {
		return cand(M_STAR, lifeStarLv(a, 0.5, LIFE_LEN, 0.35), 0, 0.0);
	}
	if (a < 0.25 && abs(d.x) + abs(d.y) == 1) {
		return cand(M_STAR, 0.8, 0, 0.0);
	}
	if (!lifeGas(sc.m) || a > 20.0) {
		return sc;
	}
	float Rx = clamp(3.2 * Rk, 4.0, 9.0) * (1.0 - exp(-a / 2.4));
	vec2 R = vec2(Rx, max(Rx * KIT_TILT * 1.3, 1.0));
	if (Rx < 0.8) {
		return sc;
	}
	vec2 fd = vec2(d);
	float e0 = length(fd / R);
	if (e0 > 1.0) {
		return sc;
	}
	bool rim = length((fd + vec2(1.0, 0.0)) / R) > 1.0 || length((fd - vec2(1.0, 0.0)) / R) > 1.0
		|| length((fd + vec2(0.0, 1.0)) / R) > 1.0 || length((fd - vec2(0.0, 1.0)) / R) > 1.0;
	if (rim) {
		// the swept-up gas: the knot ramp's brightest, a band down by 6 s, gone into the gas by 12
		float lv = a < 6.0 ? 0.8 : (a < 12.0 ? 0.55 : 0.3);
		return a < 16.0 ? cand(M_KNOT, lv, 0, 0.0) : sc;
	}
	// cleared inside, filled back in at 14 s
	return a < 14.0 ? lifeUp(sc, -1.0) : sc;
}

// The new stars: every pink knot within two cells (a birth stands beside its knot, past the knot
// loop's reach), each with births on its own clock of slots, a hash of the knot and the slot
Cand lifeBirth(Px P, vec2 g, float mag, Cand sc) {
	float p = clamp(u_life * LIFE_SLOT / 60.0, 0.0, 1.0);
	int n1 = int(floor(u_time / LIFE_SLOT));
	ivec2 kc0 = ivec2(floor(g / 0.03));
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			ivec2 c = kc0 + ivec2(i, j);
			for (int s = 0; s < 5; s++) {
				int n = n1 - s;
				vec3 e = kitHash3(c * 3 + ivec2(n * 7919 + 101, n * 131 + 77));
				float a = u_time - (float(n) + e.x) * LIFE_SLOT;
				if (float(s) * LIFE_SLOT > LIFE_LEN + LIFE_SLOT) {
					break;
				}
				if (e.z > p || a < 0.0 || a > LIFE_LEN) {
					continue;
				}
				vec3 h;
				vec2 ctr;
				if (!lifeKnot(c, h, ctr)) {
					break;
				}
				sc = lifeBubble(P, sc, ctr, h, e, a, mag);
			}
		}
	}
	return sc;
}
