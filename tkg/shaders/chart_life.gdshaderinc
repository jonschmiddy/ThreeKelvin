// ONE'S CHART LIFE, takes for Jon (`ChartLife`, a harness's `chartlife=birth:N,pulsar:N`): new stars in
// the pink knots, and the pulsars' beams lighting the gas. Off (both zero) nothing here runs.
// Why: docs/why/ChartLife.md
uniform vec4 u_life = vec4(0.0);      // star birth: take (0 off, 1-3), births a minute a pink knot, 0, 0
uniform int u_life_np = 0;            // pulsar beams in the gas (pulsar take 3): how many
uniform vec4 u_life_psr[8];           // each: its mark's middle (chart px), the beams' reach (px), their angle on the screen (rad)

// gas the new stars' and the beams' light falls on (never the sky, dust, the hole or a star)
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

// TAKE 1, A FLASH AND A LASTING BLUE STAR: a white plus drawing back to its middle, the knot's gas lit
// a band round it for the moment, then a small blue star
Cand lifeFlash(Px P, Cand sc, vec2 ctr, vec3 h, vec3 e, float a, float life, float mag) {
	float Rk = lifeKnotR(h, mag);
	vec2 sp = lifeAround(ctr, TAU_B * fract(e.y * 7.13 + e.x * 3.1), max(Rk, 1.0) * (0.3 + 1.0 * e.y), mag);
	ivec2 d = P.blk - lifeBlk(sp);
	int ax = abs(d.x), ay = abs(d.y);
	if (ax == 0 && ay == 0) {
		return cand(M_STAR, lifeStarLv(a, 0.9, life, 0.35), 0, 0.0);
	}
	if (a < 0.6 && ax + ay == 1) {
		return cand(M_STAR, a < 0.3 ? 0.9 : 0.6, 0, 0.0);
	}
	if (a < 0.9 && lifeGas(sc.m) && length(vec2(d) * vec2(1.0, 1.6)) < 3.2 * (1.0 - a / 0.9)) {
		return lifeUp(sc, 1.0);
	}
	return sc;
}

// TAKE 2, A KNOT KINDLING INTO A CLUSTER: it swells and brightens over 4 s, three or four blue stars
// light in it one after another, then it settles a little, bigger and brighter than it was, the new stars in
// its pink, and goes back to the knot it was as they fade
const ivec2 LIFE_CL[6] = ivec2[](ivec2(-1, 0), ivec2(1, -1), ivec2(0, 1), ivec2(2, 0), ivec2(-1, -1), ivec2(1, 1));
Cand lifeKindle(Px P, Cand sc, vec2 ctr, vec3 h, vec3 e, float a, float life, float mag) {
	float Rk = lifeKnotR(h, mag);
	float sw = a < 4.0 ? smoothstep(0.0, 4.0, a) : (a < 6.0 ? 1.0
		: mix(1.0, 0.4, smoothstep(6.0, 12.0, a)) * (1.0 - smoothstep(life - 6.0, life, a)));
	ivec2 kb = lifeBlk(ctr);
	ivec2 d = P.blk - kb;
	// the new stars, in whole blocks round the knot's middle, spread with its size
	int ns = 3 + int(e.x * 1.99);
	int sp = max(1, int(Rk * 0.7 + 0.5));
	int o = int(e.y * 5.99);
	for (int q = 0; q < 4; q++) {
		float tq = 2.6 + 0.8 * float(q);
		if (q >= ns || a < tq) {
			continue;
		}
		if (d == LIFE_CL[(o + q) % 6] * sp) {
			float bl = 0.3 + 0.2 * fract(e.z * 31.0 + float(q) * 0.37);
			return cand(M_STAR, lifeStarLv(a - tq, 0.35, life - tq, bl), 0, 0.0);
		}
	}
	float R = max(Rk, 1.0) * (1.0 + 0.9 * max(sw, 0.0));
	float dd = length(vec2(d) * vec2(1.0, 1.4)) / R;
	if (sw > 0.0 && dd < 1.0 && (sc.m == M_KNOT || lifeGas(sc.m))) {
		float lv = sc.m == M_KNOT ? sc.lv : 0.25 + 0.3 * (1.0 - dd);
		return cand(M_KNOT, lv + 0.35 * sw * (1.0 - 0.5 * dd), 0, 0.0);
	}
	return sc;
}

// TAKE 3, A BUBBLE: a new star in the knot whose light pushes a ring of bright pink gas out through the
// knot and the arm, lying in the disc (squashed as it is), the gas inside a band darker; it slows and fades
Cand lifeBubble(Px P, Cand sc, vec2 ctr, vec3 h, vec3 e, float a, float life, float mag) {
	float Rk = lifeKnotR(h, mag);
	vec2 sp = lifeAround(ctr, TAU_B * e.y, Rk * 0.5 * e.x, mag);
	ivec2 sb = lifeBlk(sp);
	ivec2 d = P.blk - sb;
	if (d == ivec2(0)) {
		return cand(M_STAR, lifeStarLv(a, 0.5, life, 0.35), 0, 0.0);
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
	int tk = int(u_life.x + 0.5);
	float slot = tk == 1 ? 10.0 : (tk == 2 ? 20.0 : 15.0);
	float life = tk == 1 ? 32.0 : (tk == 2 ? 44.0 : 30.0);
	float p = clamp(u_life.y * (tk == 1 ? 1.0 : (tk == 2 ? 0.3 : 0.35)) * slot / 60.0, 0.0, 1.0);
	int n1 = int(floor(u_time / slot));
	ivec2 kc0 = ivec2(floor(g / 0.03));
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			ivec2 c = kc0 + ivec2(i, j);
			for (int s = 0; s < 5; s++) {
				int n = n1 - s;
				vec3 e = kitHash3(c * 3 + ivec2(n * 7919 + 101, n * 131 + 77));
				float a = u_time - (float(n) + e.x) * slot;
				if (float(s) * slot > life + slot) {
					break;
				}
				if (e.z > p || a < 0.0 || a > life) {
					continue;
				}
				vec3 h;
				vec2 ctr;
				if (!lifeKnot(c, h, ctr)) {
					break;
				}
				if (tk == 1) {
					sc = lifeFlash(P, sc, ctr, h, e, a, life, mag);
				} else if (tk == 2) {
					sc = lifeKindle(P, sc, ctr, h, e, a, life, mag);
				} else {
					sc = lifeBubble(P, sc, ctr, h, e, a, life, mag);
				}
			}
		}
	}
	return sc;
}

// PULSAR TAKE 3, BEAMS IN THE GAS: each pulsar's two beams reach out through the gas round it and light
// it two bands as they cross, a band of wake just behind; the empty sky never
Cand lifeBeams(Px P, Cand sc) {
	if (!lifeGas(sc.m)) {
		return sc;
	}
	float up = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= u_life_np) {
			break;
		}
		vec4 ps = u_life_psr[i];
		vec2 d = vec2(P.blk - blockOf(ps.xy));
		float L = max(ps.z * 0.5, 6.0);
		float r = length(d);
		if (r < 1.5 || r > L) {
			continue;
		}
		// the signed angle to the nearer beam (the beams turn toward a growing angle)
		float off = mod(atan(d.y, d.x) - ps.w + 1.5707963, 3.1415927) - 1.5707963;
		if (abs(sin(off)) * r < 0.6 + 0.03 * r) {
			up = 2.0;
		} else if (off < 0.0 && off > -0.32 && r < 0.8 * L) {
			up = max(up, 1.0);
		}
	}
	return up > 0.0 ? lifeUp(sc, up) : sc;
}
