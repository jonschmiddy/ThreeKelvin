// ONE'S DEEP FIELD (Jon, Dec 14, take 1 of round 4: "I want them to be real shaped galaxies that are
// believable... with good parallax and depth and color. Not just grey specks."): the chart's and the
// title's far galaxies, drawn after the one light (`OneStyle.dress_deep`) so nothing relights them, in
// B's chart tokens (`ChartPainted.RAMPS`), each a kind a person would know, each with a heart, in three
// depths that zoom and slide at their own rates. Why: docs/why/OneStyle.md#far-galaxies
// Needs `chart_kit`, `chart_bg`, `field_zoom` and field_deep's clumps (`deepVoid`, `deepFil`, the cells).

// the arms' blue, darkest first; the bulge's gold; the ball's (an elliptical's halo to its body); the knots
const vec3 OG_ARM[5] = vec3[5](vec3(0.114, 0.165, 0.361), vec3(0.184, 0.298, 0.569), vec3(0.310, 0.482, 0.776), vec3(0.525, 0.698, 0.910), vec3(0.812, 0.902, 0.984));
const vec3 OG_BUL[5] = vec3[5](vec3(0.612, 0.227, 0.118), vec3(0.824, 0.416, 0.149), vec3(0.941, 0.627, 0.251), vec3(0.984, 0.824, 0.478), vec3(1.0, 0.953, 0.816));
const vec3 OG_BALL[5] = vec3[5](vec3(0.169, 0.129, 0.259), vec3(0.314, 0.204, 0.353), vec3(0.541, 0.314, 0.384), vec3(0.784, 0.482, 0.384), vec3(0.945, 0.710, 0.514));
const vec3 OG_KNOT[3] = vec3[3](vec3(0.612, 0.196, 0.400), vec3(0.886, 0.404, 0.561), vec3(1.0, 0.702, 0.769));
const vec3 OG_DUST = vec3(0.149, 0.090, 0.102);
// (the farthest, dimmer and redder: a disc in the arms' deep blues round a violet middle, an elliptical in
// the ball's violet and rose; both with a peach heart, never the chart's orange marks)
const vec3 OG_FAR_S[3] = vec3[3](vec3(0.114, 0.165, 0.361), vec3(0.184, 0.298, 0.569), vec3(0.314, 0.204, 0.353));
const vec3 OG_FAR_E[3] = vec3[3](vec3(0.314, 0.204, 0.353), vec3(0.541, 0.314, 0.384), vec3(0.784, 0.482, 0.384));
// the kinds: elliptical, lenticular, spiral, barred spiral, edge-on disc, a pair pulling at each other
const int OG_E = 0;
const int OG_S0 = 1;
const int OG_S = 2;
const int OG_SB = 3;
const int OG_EDGE = 4;
const int OG_PAIR = 5;
// each depth's cell (chart px), its zoom on a hop (A) and its slide (B: LOCAL and the map; the chart):
// far, middle, near; the cluster's giants stand with the middle, the groups' brightest with the near
// (`CalmLadderTest`'s wheel check holds the B shares: keep them in step)
const float OG_CELL[3] = float[3](13.0, 22.0, 40.0);
const float OG_A[3] = float[3](-0.6, -0.5, -0.4);
const float OG_B[3] = float[3](0.01, 0.012, 0.015);
const float OG_BC[3] = float[3](0.02, 0.05, 0.09);

// JON'S NOTE ON THE TITLE (Dec 16: "like crunchy... like hard almost? ... they don't look diffuse or gassy...
// but more sharp"): three takes for him, a harness's `onesky=gal:N` (`OneStyle.sky_take`): 1 a soft glow
// round each, 2 gas edges dithered out into the sky, 3 the light falling off from the heart into a haze.
// 0 as he approved it. The colours, kinds and spread are the same in all four.
// Why: docs/why/OneStyle.md#round-5-takes
uniform int og_take = 0;

// a colour from ramp `k` (0 arm, 1 bulge, 2 ball, 3 knot) at step `s`, for depth `dep` (0 far),
// `dim` steps down (the middle depth's outskirts, the big one by the panel): rgb and its rank (0 none)
vec4 ogTone(int k, int s, int dep, int dim) {
	int t = s - dim;
	if (t < 0) {
		return vec4(0.0);
	}
	if (dep == 0) {
		// (the farthest: a body and its brighter middle; a disc's middle its violet, an elliptical's rose)
		t = clamp(t - 1, 0, 2);
		return vec4(k == 2 ? OG_FAR_E[t] : OG_FAR_S[k == 0 ? min(t, 1) : 2], float(t + 1));
	}
	if (k == 0) {
		return vec4(OG_ARM[min(t, 4)], float(t + 1));
	}
	if (k == 1) {
		return vec4(OG_BUL[min(t, 4)], float(t + 2));
	}
	if (k == 2) {
		return vec4(OG_BALL[min(t, 4)], float(t + 1));
	}
	return vec4(OG_KNOT[min(t, 2)], float(t + 3));
}

// THE HEART: the one block that holds a galaxy's middle, its brightest (`bq` chart px a block)
bool ogHeart(vec2 d, float bq) {
	return abs(d.x) <= 0.5 * bq && abs(d.y) <= 0.5 * bq;
}
vec4 ogHeartTone(int kind, int dep) {
	if (dep == 0) {
		return vec4(OG_BALL[4], 5.0);
	}
	return vec4(dep == 1 ? OG_BUL[3] : OG_BUL[4], 6.0);
}

// a log spiral's two arms at (r, th): how near the arm's middle line, in its own width (0 on it, 1 off it),
// `wind` how tightly they wind, `r0` where they start, `turn` the galaxy's own
float ogArm(float r, float th, float wind, float r0, float turn) {
	float ph = th - wind * log(max(r, 0.04) / r0) + turn;
	float dph = abs(mod(ph + KIT_PI * 0.5, KIT_PI) - KIT_PI * 0.5);
	return dph * r / sqrt(1.0 + wind * wind);
}

// ONE GALAXY at `d` (chart px from its middle), `bq` chart px a block: rgb and its rank (0 none).
// `R` its radius (chart px), `an` its turn, `ar` how round it is as seen, `g` its randoms, `chk` the block's
// checker (a seam between two steps is a block's checker, B's way)
vec4 ogGal(vec2 d, float bq, int kind, float R, float an, float ar, int dep, int dim, vec3 g, bool chk) {
	float reach = kind == OG_PAIR ? 2.3 * R : R;
	if (dot(d, d) > reach * reach + bq * bq) {
		return vec4(0.0);
	}
	if (ogHeart(d, bq)) {
		return ogHeartTone(kind, dep);
	}
	vec2 e = kitRot(an) * d / R;
	// (half a block, in the galaxy's own measure; the seam's checker shifts a step by it)
	float hb = 0.5 * bq / R;
	float j = (chk ? 0.5 : -0.5) * hb;
	float Rb = R / bq;
	if (og_take == 2) {
		// (take 2: each seam and the rim a 4 x 4 Bayer fixed to the galaxy, wider on the big ones, so a step
		// dissolves into the next as gas does)
		j = (kitBayer4(ivec2(floor(d / bq))) - 0.5) * 2.0 * hb * clamp(Rb * 0.22, 1.0, 2.5);
	}
	if (kind == OG_E) {
		float rho = length(vec2(e.x, e.y / ar)) + j;
		if (rho > 1.0) {
			return vec4(0.0);
		}
		if (Rb < 2.6) {
			return ogTone(2, rho < 0.62 ? 3 : 2, dep, dim);
		}
		// (cream and gold in the middle, a peach body, a violet halo)
		if (rho < 0.5) {
			return ogTone(1, rho < 0.28 ? 4 : 3, dep, dim);
		}
		return ogTone(2, rho < 0.72 ? 4 : (rho < 0.88 ? 2 : 1), dep, dep >= 2 ? dim : dim + (rho < 0.72 ? 0 : 1));
	}
	if (kind == OG_S0) {
		// a bright bulge in a flat lens with a crisp rim, no arms
		float rb = length(e) / 0.36 + j / 0.36;
		if (rb < 1.0) {
			// (the small ones' bulge no gold cross round the heart: peach)
			return rb < 0.55 && Rb >= 4.0 ? ogTone(1, 3, dep, dim) : ogTone(2, 4, dep, dim);
		}
		float rl = length(vec2(e.x, e.y / (ar * 0.42))) + j;
		if (rl > 1.0 || abs(e.y) > max(ar * 0.42, hb * 1.05)) {
			return vec4(0.0);
		}
		return ogTone(2, rl < 0.7 ? 3 : 2, dep, dim);
	}
	if (kind == OG_EDGE) {
		// a thin disc seen side on: a gold bulge at its middle, a dust lane a block below it on the big ones
		float ax = abs(e.x);
		if (ax > 1.0) {
			return vec4(0.0);
		}
		float half_t = max(0.1, hb * 1.02) * sqrt(max(1.0 - ax * ax, 0.0)) + (Rb >= 5.0 ? hb * 2.0 : 0.0) * (1.0 - ax);
		float bl = length(vec2(e.x / 0.3, e.y / 0.2)) + j / 0.25;
		bool lane = Rb >= 5.0 && abs(e.y - 2.0 * hb) < hb && ax < 0.82;
		if (bl < 1.0 && !lane && Rb >= 4.0) {
			return ogTone(1, bl < 0.6 ? 3 : 2, dep, dim);
		}
		if (abs(e.y) > half_t) {
			return vec4(0.0);
		}
		if (lane) {
			return vec4(OG_DUST, 1.5);
		}
		return ogTone(0, ax + j < 0.45 ? 3 : (ax + j < 0.8 ? 2 : 1), dep, dim);
	}
	// the discs: a spiral, a barred one, and a pair's bigger one
	vec2 f = vec2(e.x, e.y / ar);
	float r = length(f);
	float th = atan(f.y, f.x);
	float turn = g.z * KIT_TAU;
	bool barred = kind == OG_SB;
	float bul = barred ? 0.16 : mix(0.12, 0.24, g.x);
	if (kind == OG_PAIR) {
		// the companion, a small round one off its side with its own heart; the tail torn from one arm,
		// and a faint bridge between them
		vec2 co = vec2(1.35, 0.35);
		vec2 dc = d - kitRot(-an) * (co * R);
		if (ogHeart(dc, bq)) {
			return ogHeartTone(OG_E, dep);
		}
		float rc = length(dc) / (0.42 * R) + j / 0.42;
		if (rc < 1.0) {
			return ogTone(2, rc < 0.6 ? 4 : 3, dep, dim);
		}
		if (r > 1.0) {
			// (one arm carried on out, thinning)
			float ta = ogArm(r, th, 2.6, bul, turn);
			bool one = cos(th - 2.6 * log(r / bul) + turn) > 0.0;
			if (one && r < 2.2 && ta < hb * 1.1 * (2.4 - r)) {
				return r > 1.9 && chk ? ogTone(3, 0, dep, dim) : ogTone(0, r < 1.5 ? 2 : 1, dep, dim);
			}
			float t = clamp(dot(e, co) / dot(co, co), 0.0, 1.0);
			if (length(e - co * t) < hb * 1.05 && t > 0.6) {
				return ogTone(0, 1, dep, dim);
			}
			return vec4(0.0);
		}
	}
	if (r + j > 1.0) {
		return vec4(0.0);
	}
	if (Rb < 3.2) {
		// (a small one: a blue oval round its heart, brighter toward it; too few blocks for arms or a bulge,
		// and a gold cross would read as the chart's marks)
		return ogTone(0, r + j < 0.55 ? 2 : 1, dep, dim);
	}
	if (r + j < bul) {
		return ogTone(1, 3, dep, dim);
	}
	if (barred) {
		// the bar: gold, a block thick, the arms leaving from its ends
		if (abs(f.x) < 0.48 && abs(f.y) < max(0.09, hb * 1.02)) {
			return ogTone(1, abs(f.x) < 0.3 ? 2 : 1, dep, dim);
		}
	} else if (r + j < bul * 1.7) {
		return ogTone(1, 2, dep, dim);
	}
	float r0 = barred ? 0.48 : bul;
	float aw = ogArm(r, th, barred ? 2.0 : (Rb < 6.0 ? 1.8 : 2.4), r0, barred ? 0.0 : turn);
	float wide = Rb < 3.0 ? 0.55 : max(hb * 1.1, 0.09 + 0.05 * r);
	if (r > r0 * 0.9 && aw < wide) {
		// on an arm: young blue, a pink knot where stars are being born
		if (Rb >= 4.0 && r > 0.35 && kitHash1(ivec2(floor(d / bq)) + ivec2(int(g.x * 977.0), 31)) > 0.82) {
			return ogTone(3, r < 0.7 ? 1 : 0, dep, dim);
		}
		return ogTone(0, r + j < 0.55 ? 3 : 2, dep, dep >= 2 ? dim : dim + (r > 0.7 ? 1 : 0));
	}
	// between the arms: the disc's own faint light, darkest past the middle, so the arms stand out on it
	// and the whole still reads as one disc
	if (r + j < 0.8) {
		return ogTone(0, r < 0.4 && Rb < 6.0 ? 1 : 0, dep, dim);
	}
	return vec4(0.0);
}

// HOW FAR OUT a block `d` is in a galaxy's light: 0 its middle, 1 its rim (an ellipse round its body: an
// edge-on's thin, a lens's flat, a pair's round its companion too); `a2` the ellipse's narrow side
float ogRho(vec2 d, int kind, float R, float an, float ar, out float a2) {
	vec2 e = kitRot(an) * d / R;
	a2 = kind == OG_EDGE ? 0.2 : (kind == OG_S0 ? max(ar * 0.42, 0.36) : ar);
	float rho = length(vec2(e.x, e.y / a2));
	if (kind == OG_PAIR) {
		vec2 dc = d - kitRot(-an) * (vec2(1.35, 0.35) * R);
		rho = min(rho, length(dc) / (0.42 * R));
	}
	return rho;
}

// THE LIGHT PAST A GALAXY'S BODY (takes 1-3): rgb and its alpha, straight (0 none). `cap` how far out it
// may reach (chart px: inside the cells the field looks through). Its colour the body's outermost tone.
vec4 ogHalo(vec2 d, float bq, int kind, float R, float an, float ar, int dep, float cap) {
	float a2;
	float rho = ogRho(d, kind, R, an, ar, a2);
	// (at least a block and a half past the rim across its narrow side, more for take 3's haze)
	float H = clamp(1.5 * bq / (R * a2), 0.6, 2.0) * (og_take == 3 ? 1.4 : 1.0);
	H = min(H, cap / R - 1.0);
	float t = max(rho - 1.0, 0.0) / max(H, 1e-3);
	if (H <= 0.0 || t >= 1.0) {
		return vec4(0.0);
	}
	bool ell = kind == OG_E || kind == OG_S0;
	if (og_take == 2) {
		// 2, GAS EDGES: the body's outermost tone a step down, dithered (a 4 x 4 Bayer fixed to the galaxy,
		// so it rides with it) ever sparser out to nothing
		vec3 tone = dep == 0 ? (ell ? OG_FAR_E[0] : OG_FAR_S[0]) : (ell ? OG_BALL[1] : OG_ARM[1]);
		float dens = 0.55 * pow(1.0 - t, 1.3);
		return kitBayer4(ivec2(floor(d / bq)) + ivec2(1, 2)) < dens ? vec4(tone, 1.0) : vec4(0.0);
	}
	vec3 tone = dep == 0 ? (ell ? OG_FAR_E[1] : OG_FAR_S[1]) : (ell ? OG_BALL[2] : OG_ARM[2]);
	if (og_take == 1) {
		// 1, A SOFT GLOW round the solid body, smooth, brightest at its rim
		float A = dep == 0 ? 0.3 : (dep == 1 ? 0.36 : 0.42);
		return vec4(tone, A * (1.0 - t) * (1.0 - t));
	}
	// 3, THE HAZE the body's light falls off into
	return vec4(tone, (dep == 0 ? 0.2 : 0.28) * pow(1.0 - t, 1.5));
}

// take 3: how much of the sky a body's block covers, by how far out it is (the heart all of it)
float ogBodyA(vec2 d, float bq, int kind, float R, float an, float ar) {
	if (og_take != 3 || ogHeart(d, bq)) {
		return 1.0;
	}
	float a2;
	return mix(1.0, 0.38, smoothstep(0.1, 1.0, ogRho(d, kind, R, an, ar, a2)));
}
// (the stronger of two lights past the bodies)
vec4 ogMore(vec4 a, vec4 b) {
	return b.a > a.a ? b : a;
}

// a galaxy's kind, by how crowded it is there (crowds old and round, the field young and in discs)
int ogKind(float k, float crowd, float age, int dep) {
	float ell = clamp(mix(0.1, 0.55, crowd) + (age - 0.5) * 0.16, 0.06, 0.7);
	if (k < ell) {
		return OG_E;
	}
	float k2 = (k - ell) / (1.0 - ell);
	if (dep == 0) {
		return k2 < 0.7 ? OG_S : OG_EDGE;
	}
	return k2 < 0.1 ? OG_S0 : (k2 < 0.48 ? OG_S : (k2 < 0.68 ? OG_SB : (k2 < 0.92 ? OG_EDGE : OG_PAIR)));
}

// the depth `l`'s point for sp, and its block in chart px
vec2 ogAt(vec2 sp, int l, vec2 off, out float bq) {
	float f = fzF(BG_F_GAL, OG_B[l], OG_BC[l]);
	bq = 2.0 * fzSL(OG_A[l]) * fzM(f) / fz_deep;
	return fzAtL(sp, f, OG_A[l]) / fz_deep + off;
}

// ONE's deep field at sp: premultiplied (a galaxy's blocks cover the sky, alpha 1, but in take 3; 0 none)
vec4 oneField(vec2 sp, ivec2 blk) {
	vec3 r3 = fzRun(3);
	vec3 r5 = fzRun(5);
	vec3 r7 = fzRun(7);
	float clp = mix(0.25, 0.6, r3.z);
	float age = r5.x;
	float fgp = r7.x < 0.35 ? 0.0 : mix(0.45, 0.9, r7.y);
	bool lens = fzRun(9).x < 0.4;
	bool chk = ((blk.x + blk.y) & 1) == 1;
	vec2 off = vec2(911.0, 377.0) + r3.xy * 6000.0;
	float bq1;
	vec2 q1 = ogAt(sp, 1, off, bq1);
	// the clumps (in the middle depth's measure; each depth reads them at its own point, so a clump slides
	// apart in its depths as the view moves)
	vec4 cl[9];
	int ncl = 0;
	vec4 gr[9];
	int ngr = 0;
	ivec2 k0 = ivec2(floor(q1 / CL_CELL));
	ivec2 g0 = ivec2(floor(q1 / GR_CELL));
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 c = k0 + ivec2(i, j);
			vec3 h = kitHash3(c + ivec2(7741, 1303));
			if (h.z <= clp) {
				cl[ncl] = vec4((vec2(c) + 0.2 + 0.6 * h.xy) * CL_CELL, mix(80.0, 120.0, fract(h.z * 37.0)), mix(0.7, 1.3, fract(h.z * 91.0)));
				ncl++;
			}
			c = g0 + ivec2(i, j);
			h = kitHash3(c + ivec2(2207, 9157));
			if (h.z <= GR_P) {
				vec3 g = kitHash3(c + ivec2(51, 3313));
				gr[ngr] = vec4((vec2(c) + 0.2 + 0.6 * h.xy) * GR_CELL, mix(22.0, 34.0, g.x), mix(0.2, 0.45, g.y));
				ngr++;
			}
		}
	}
	// NEAREST FIRST, each depth hiding what is behind it: now and then a big one up front, a face-on
	// spiral, a barred one, an edge-on split by its dust, or a giant elliptical
	// (takes 1-3: the strongest light past a body seen so far, and how much of the sky the body covers)
	vec4 halo = vec4(0.0);
	float ba = 1.0;
	if (fgp > 0.0) {
		float ff = fzF(BG_F_GAL, FG_B, FG_BC);
		float bqf = 2.0 * fzSL(FG_A) * fzM(ff) / fz_deep;
		vec2 qf = fzAtL(sp, ff, FG_A) / fz_deep + off;
		ivec2 n0 = ivec2(floor(qf / FG_CELL));
		vec4 best = vec4(0.0);
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				ivec2 c = n0 + ivec2(i, j);
				vec3 h = kitHash3(c + ivec2(883, 6007));
				if (h.z > fgp) {
					continue;
				}
				vec3 g = kitHash3(c + ivec2(409, 29));
				vec2 ctr = (vec2(c) + 0.2 + 0.6 * h.xy) * FG_CELL;
				int t = g.z < 0.35 ? OG_S : (g.z < 0.55 ? OG_SB : (g.z < 0.78 ? OG_EDGE : OG_E));
				float sz = mix(38.0, 56.0, g.x);
				// (never under the chart's side panel or its bars: stepped down as it reaches them)
				vec2 at = (((ctr - off) * fz_deep - fz_b - vec2(u_skySeed * 37.0, u_skySeed * 11.0) - fz_p * fz_s) / fzSL(FG_A) + fz_p + u_skyPan * ff) / fzM(ff);
				float rs = 1.2 * sz * fz_deep / (fzSL(FG_A) * fzM(ff));
				float open = (1.0 - smoothstep(150.0, 200.0, at.x + rs)) * smoothstep(-235.0, -195.0, at.y - rs) * (1.0 - smoothstep(195.0, 235.0, at.y + rs));
				if (open <= 0.1) {
					continue;
				}
				float arf = t == OG_EDGE ? 1.0 : mix(0.55, 0.95, h.x);
				vec4 o = ogGal(qf - ctr, bqf, t, sz, g.y * KIT_TAU, arf, 3, 0, g, chk);
				// (going, its own blocks drop out a few at a time, so it fades and never turns into a fragment)
				if (open < 1.0 && kitHash1(ivec2(floor((qf - ctr) / bqf)) + ivec2(613, 89)) > open) {
					continue;
				}
				if (o.a > best.a) {
					best = o;
					ba = ogBodyA(qf - ctr, bqf, t, sz, g.y * KIT_TAU, arf);
				} else if (o.a <= 0.0 && og_take > 0) {
					halo = ogMore(halo, ogHalo(qf - ctr, bqf, t, sz, g.y * KIT_TAU, arf, 3, 2.6 * sz) * vec4(1.0, 1.0, 1.0, open));
				}
			}
		}
		if (best.a > 0.0) {
			return vec4(best.rgb * ba, ba);
		}
	}
	// then the near depth (the groups' brightest among it), the middle (the clusters' giants and the light
	// bent round them), the far
	for (int l = 2; l >= 0; l--) {
		float bq = bq1;
		vec2 q = q1;
		if (l != 1) {
			q = ogAt(sp, l, off, bq);
		}
		vec4 best = vec4(0.0);
		if (l == 2) {
			for (int n = 0; n < ngr; n++) {
				vec3 g = kitHash3(ivec2(gr[n].xy) + ivec2(71, 5));
				int t = g.z < 0.25 ? OG_E : (g.z < 0.55 ? OG_S : (g.z < 0.75 ? OG_SB : (g.z < 0.88 ? OG_EDGE : OG_PAIR)));
				vec2 dg = q - (gr[n].xy + (g.xy - 0.5) * 16.0);
				float Rg = mix(12.0, 17.0, g.x);
				float arg = t == OG_EDGE ? 1.0 : mix(0.55, 0.95, fract(g.x * 13.0));
				vec4 o = ogGal(dg, bq, t, Rg, g.y * KIT_TAU, arg, 2, 0, g, chk);
				if (o.a > best.a) {
					best = o;
					ba = ogBodyA(dg, bq, t, Rg, g.y * KIT_TAU, arg);
				} else if (o.a <= 0.0 && og_take > 0) {
					halo = ogMore(halo, ogHalo(dg, bq, t, Rg, g.y * KIT_TAU, arg, 2, 2.6 * Rg));
				}
			}
		}
		if (l == 1) {
			for (int n = 0; n < ncl; n++) {
				vec3 g = kitHash3(ivec2(cl[n].xy) + ivec2(19, 23));
				vec2 dc = q - (cl[n].xy + (g.xy - 0.5) * 10.0);
				float Rc = mix(10.0, 14.0, g.z) * cl[n].w;
				vec4 o = ogGal(dc, bq, OG_E, Rc, g.y * KIT_TAU, mix(0.65, 0.9, g.x), 2, 0, g, chk);
				if (o.a > best.a) {
					best = o;
					ba = ogBodyA(dc, bq, OG_E, Rc, g.y * KIT_TAU, mix(0.65, 0.9, g.x));
				} else if (o.a <= 0.0 && og_take > 0) {
					halo = ogMore(halo, ogHalo(dc, bq, OG_E, Rc, g.y * KIT_TAU, mix(0.65, 0.9, g.x), 2, 2.6 * Rc));
				}
				if (o.a <= 0.0 && lens && cl[n].w > 0.9) {
					// (round a rich cluster, the light of galaxies behind it bent into thin blue arcs)
					vec2 v = q - cl[n].xy;
					float re = cl[n].z * 0.42;
					float th = atan(v.y, v.x);
					float arc = smoothstep(0.55, 0.85, 0.5 + 0.5 * sin(th * 2.0 + g.x * 9.0)) * (0.65 + 0.35 * sin(th * 5.0 + g.y * 9.0));
					if (abs(length(v) - re) < 0.5 * bq && arc > 0.45 && best.a < 2.0) {
						best = vec4(arc > 0.75 ? OG_ARM[3] : OG_ARM[2], 2.0);
						ba = og_take == 3 ? 0.6 : 1.0;
					}
				}
			}
		}
		// the many, none or one a cell, more where it is crowded
		float cell = OG_CELL[l];
		ivec2 f0 = ivec2(floor(q / cell));
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				ivec2 c = f0 + ivec2(i, j);
				vec2 p = (vec2(c) + 0.5) * cell;
				float dn = (0.022 + 0.32 * deepFil(p)) * deepVoid(p);
				float crowd = 0.0;
				for (int n = 0; n < ncl; n++) {
					float r2 = dot(p - cl[n].xy, p - cl[n].xy) / (cl[n].z * cl[n].z);
					dn += (exp(-r2) * 0.42 + exp(-r2 * 6.0) * 0.8) * cl[n].w;
					crowd = max(crowd, exp(-r2 * 0.7));
				}
				for (int n = 0; n < ngr; n++) {
					float r2 = dot(p - gr[n].xy, p - gr[n].xy) / (gr[n].z * gr[n].z);
					float e = exp(-r2);
					dn += gr[n].w * e;
					crowd = max(crowd, 0.5 * e);
				}
				// (how many a depth holds: the far a crowd of small ones, the near a few)
				dn = min(dn * (l == 0 ? 0.9 : (l == 1 ? 1.3 : 0.7)), 0.92);
				vec3 h = kitHash3(c + ivec2(301 + l * 7919, 4441 + l * 3571));
				if (h.z > dn) {
					continue;
				}
				vec3 g = kitHash3(c + ivec2(131 + l * 977, 17 + l * 613));
				int t = ogKind(fract(h.z * 53.7 + g.z), crowd, age, l);
				float sz = l == 0 ? mix(3.0, 4.5, g.x) : (l == 1 ? mix(4.5, 7.5, g.x) : mix(8.0, 12.0, g.x));
				vec2 ctr = (vec2(c) + 0.5 + (h.xy - 0.5) * max(1.0 - 2.4 * sz / cell, 0.0)) * cell;
				float ar = t == OG_EDGE ? 1.0 : (t == OG_E ? mix(0.6, 0.95, g.y) : mix(0.45, 0.95, g.y));
				vec4 o = ogGal(q - ctr, bq, t, sz, fract(g.y * 7.0) * KIT_TAU, ar, l, 0, g, chk);
				if (o.a > best.a) {
					best = o;
					ba = ogBodyA(q - ctr, bq, t, sz, fract(g.y * 7.0) * KIT_TAU, ar);
				} else if (o.a <= 0.0 && og_take > 0) {
					// (within the cells the field looks through: a cell from its middle)
					halo = ogMore(halo, ogHalo(q - ctr, bq, t, sz, fract(g.y * 7.0) * KIT_TAU, ar, l, 0.95 * cell));
				}
			}
		}
		if (best.a > 0.0) {
			return vec4(best.rgb * ba, ba);
		}
	}
	// (takes 1-3: no body here, the light past one; premultiplied)
	return vec4(halo.rgb * halo.a, halo.a);
}
