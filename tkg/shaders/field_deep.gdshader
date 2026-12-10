shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// EACH DISTANCE ITS OWN SKY (Jon, Dec 10): LOCAL the stars, the map the gas
// clouds of the stretch of galaxy you are in, the chart a deep field of far
// galaxies (think the hubble deep field), all on the field's one zoom
// (`field_zoom.gdshaderinc`). The clouds come in on the way out of LOCAL and
// fade past the map; the galaxies come in past the map. Both are drawn a block
// at a time in a few steps of their own colours over the field's palette cut
// (the system's palette made them grey dust); the clouds add to the sky, so its
// stars still show through them, and a dark cloud dims the stars behind it.
// DIFFERENT EVERY RUN (Jon: "I want it to be different every time... I want the
// backdrop to be BEAUTIFUL"): the run's seed and the system pick the clouds'
// colours, kinds and count and the deep field's clusters, mix and rarities.
// Why: docs/why/NavField.md#field-zoom

#include "res://shaders/chart_kit.gdshaderinc"
#include "res://shaders/chart_bg.gdshaderinc"
#include "res://shaders/field_zoom.gdshaderinc"

// each galaxy kind's steps, darkest to brightest (sRGB): warm, white, blue
const vec3 RAMP_W[4] = vec3[4](vec3(0.12, 0.09, 0.07), vec3(0.25, 0.17, 0.11), vec3(0.44, 0.31, 0.19), vec3(0.66, 0.52, 0.34));
const vec3 RAMP_N[4] = vec3[4](vec3(0.11, 0.11, 0.13), vec3(0.22, 0.21, 0.24), vec3(0.4, 0.38, 0.38), vec3(0.62, 0.6, 0.56));
const vec3 RAMP_B[4] = vec3[4](vec3(0.08, 0.1, 0.18), vec3(0.14, 0.2, 0.35), vec3(0.24, 0.33, 0.53), vec3(0.45, 0.54, 0.72));
// a big galaxy's bright core's own step
const vec3 CORE = vec3(0.8, 0.7, 0.52);
const vec3 SPECK = vec3(0.4, 0.13, 0.1);
// THE CLOUDS' RAMPS, four steps each, added to the sky (no top step past 0.4,
// under the map's orbits and markers): magenta, rose, blue, teal, gold, violet
const vec3 NEB[24] = vec3[24](
	vec3(0.07, 0.02, 0.06), vec3(0.14, 0.04, 0.12), vec3(0.23, 0.07, 0.2), vec3(0.34, 0.12, 0.3),
	vec3(0.08, 0.022, 0.04), vec3(0.15, 0.045, 0.075), vec3(0.25, 0.08, 0.12), vec3(0.38, 0.13, 0.18),
	vec3(0.03, 0.05, 0.1), vec3(0.055, 0.095, 0.18), vec3(0.09, 0.15, 0.28), vec3(0.14, 0.23, 0.4),
	vec3(0.015, 0.05, 0.05), vec3(0.03, 0.1, 0.095), vec3(0.05, 0.17, 0.15), vec3(0.09, 0.26, 0.22),
	vec3(0.06, 0.045, 0.015), vec3(0.12, 0.09, 0.03), vec3(0.21, 0.16, 0.06), vec3(0.32, 0.25, 0.11),
	vec3(0.04, 0.025, 0.08), vec3(0.08, 0.05, 0.16), vec3(0.14, 0.09, 0.27), vec3(0.22, 0.15, 0.4));
// PAINTED's: the same six in B's own tokens (`SectorPainted`: H-alpha and the
// knots, the billows, reflection blue, O-III, dust gold, the pulsar's violet),
// held under the same ceiling
const vec3 NEB_P[24] = vec3[24](
	vec3(0.118, 0.039, 0.094), vec3(0.180, 0.039, 0.133), vec3(0.290, 0.086, 0.220), vec3(0.420, 0.078, 0.204),
	vec3(0.114, 0.078, 0.141), vec3(0.169, 0.129, 0.259), vec3(0.314, 0.204, 0.353), vec3(0.431, 0.251, 0.376),
	vec3(0.043, 0.071, 0.157), vec3(0.051, 0.086, 0.220), vec3(0.086, 0.165, 0.376), vec3(0.110, 0.204, 0.471),
	vec3(0.031, 0.094, 0.118), vec3(0.043, 0.184, 0.227), vec3(0.059, 0.290, 0.322), vec3(0.071, 0.384, 0.373),
	vec3(0.102, 0.063, 0.031), vec3(0.180, 0.118, 0.047), vec3(0.290, 0.196, 0.078), vec3(0.416, 0.290, 0.110),
	vec3(0.071, 0.055, 0.165), vec3(0.110, 0.086, 0.251), vec3(0.173, 0.141, 0.400), vec3(0.227, 0.188, 0.502));
// a run's two colours: magenta and blue, rose and teal, gold and violet, violet
// and teal, blue and teal, magenta and gold, rose and blue, violet and magenta
const ivec2 PAIRS[8] = ivec2[8](ivec2(0, 2), ivec2(1, 3), ivec2(4, 5), ivec2(5, 3), ivec2(2, 3), ivec2(0, 4), ivec2(1, 2), ivec2(5, 0));
const vec3 YOUNG = vec3(0.78, 0.84, 0.95);
// the clouds in PAINTED's tokens (`LocalSky`'s painted far sky)
uniform bool painted = false;

// THE DEEP FIELD'S CLUMPS (chart px): clusters (how many, by the run), loose
// groups, faint filaments, empty voids
const float CL_CELL = 430.0;
const float GR_CELL = 230.0;
const float GR_P = 0.5;
// a galaxy's cell: none to three in each, by how crowded it is there
const float GAL_CELL = 22.0;
// the nearer few, up front (how often, by the run)
const float FG_CELL = 820.0;

// THE MAP'S CLOUDS (world px): one site a cell at most
const float NEB_CELL = 1100.0;

// one galaxy's light at d (px from its centre, chart px) of kind `t`, size
// `sz` (px), turned `an`, its own randoms `g`: (light 0..1, core 0..1)
vec2 galShape(vec2 d, int t, float sz, float an, vec3 g) {
	vec2 e = mat2(vec2(cos(an), -sin(an)), vec2(sin(an), cos(an))) * d;
	if (t == 0) {
		// elliptical: a smooth oval, brightest in the middle
		float ar = 0.5 + 0.45 * g.x;
		float r = length(vec2(e.x, e.y / ar)) / sz;
		return vec2(exp(-r * r * 1.8), exp(-r * r * 7.0));
	}
	if (t == 1) {
		// spiral, near face on: a bright core and two arms
		float ar = 0.6 + 0.35 * g.x;
		vec2 f = vec2(e.x, e.y / ar);
		float r = length(f) / sz;
		float th = atan(f.y, f.x);
		float arms = 0.5 + 0.5 * cos(2.0 * (th - 2.4 * log(max(r, 0.08))) + g.y * 7.0);
		// (a body under the arms, so they read as one thing a block at a time, not scraps)
		float disc = exp(-r * 1.4) * (0.4 + 0.75 * arms) * (1.0 - smoothstep(0.85, 1.4, r));
		float core = exp(-r * r * 10.0);
		return vec2(max(disc, core), core);
	}
	if (t == 2) {
		// edge on: a thin streak with a bulge, the big ones split by their dust
		float th = 0.14 + 0.12 * g.x;
		float l = exp(-pow(e.x / sz, 2.0) * 1.1 - pow(e.y / (sz * th), 2.0) * 1.4);
		float bulge = exp(-dot(e, e) / (sz * sz) * 5.0);
		float lane = sz > 7.0 ? 1.0 - 0.8 * exp(-pow(e.y / (sz * th * 0.45), 2.0)) * (1.0 - bulge) : 1.0;
		return vec2(max(l * lane, bulge), bulge);
	}
	if (t == 3) {
		// irregular: a few knots in a loose cloud
		float r = length(e) / sz;
		float k = kitVnoise2(e / sz * 2.4 + g.xy * 40.0);
		return vec2(exp(-r * r * 1.4) * smoothstep(0.3, 0.7, k) * 1.2, 0.0);
	}
	// a merging pair: two cores and the light pulled out between them
	vec2 o = vec2(sz * 0.55, 0.0);
	float a = exp(-dot(e - o, e - o) / (sz * sz) * 4.0);
	float b = exp(-dot(e + o, e + o) / (sz * sz) * 6.0) * 0.85;
	float tail = exp(-pow(e.y / (sz * 0.22), 2.0) - pow(e.x / (sz * 1.4), 2.0)) * 0.4;
	float m = max(a, b);
	return vec2(max(m, tail), m * m);
}

// one galaxy at `ctr`, kept if it is the brightest here yet: `best` is
// (step 0..4, ramp 0 warm 1 white 2 blue, core)
vec3 galInto(vec3 best, vec2 q, vec2 ctr, int t, float sz, vec3 g, float lit, float ramp) {
	vec2 d = q - ctr;
	if (dot(d, d) > 4.0 * sz * sz + 4.0) {
		return best;
	}
	vec2 s = galShape(d, t, sz, g.y * KIT_TAU, g);
	float st = floor(s.x * lit * 4.0 + 0.45);
	if (st <= best.x) {
		return best;
	}
	return vec3(min(st, 4.0), ramp, sz > 9.0 ? s.y * lit : 0.0);
}

// the empty voids (0) and the rest (1)
float deepVoid(vec2 q) {
	return smoothstep(-0.3, 0.1, kitSnoise2(q / 520.0 + vec2(31.0, 7.0)));
}

// the faint threads between the clumps (0..1)
float deepFil(vec2 q) {
	vec2 p = q / 330.0 + vec2(5.0, 19.0);
	float r = 1.0 - abs(kitSnoise2(p + 0.45 * kitSnoise2(q / 140.0 + vec2(2.0, 8.0))));
	return smoothstep(0.8, 0.97, r);
}

// a young star at `at` (a block, its cross): 9 the block, 4 the cross, else 0
float youngStar(vec2 nq, vec2 at, bool cross) {
	vec2 o = abs(nq - at) / fz_s;
	if (o.x <= 1.0 && o.y <= 1.0) {
		return 9.0;
	}
	return cross && ((o.x <= 1.0 && o.y <= 3.0) || (o.y <= 1.0 && o.x <= 3.0)) ? 4.0 : 0.0;
}

// THE MAP'S CLOUDS at sp: (step 0..4, or 9 a young star; its ramp), and how
// much a dark cloud dims the sky behind (`dark`)
vec2 clouds(vec2 sp, ivec2 blk, out float dark) {
	dark = 0.0;
	// a system's own in this run: how rich its stretch is, where it sits
	vec3 sys = fzSys(4049);
	float rich = sys.z;
	float nebp = mix(0.5, 0.95, rich);
	ivec2 pair = PAIRS[int(fzRun(13).x * 8.0) % 8];
	vec2 nq = fzAt(sp, BG_F_NEB) + (sys.xy - 0.5) * 40000.0;
	float dith = (kitBayer4(blk) - 0.5) * 0.3;
	float best = 0.0;
	float ramp = 0.0;
	ivec2 c0 = ivec2(floor(nq / NEB_CELL));
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 c = c0 + ivec2(i, j);
			vec3 h = kitHash3(c + ivec2(613, 1931));
			if (h.z > nebp) {
				continue;
			}
			vec3 g = kitHash3(c + ivec2(4271, 77));
			vec3 k = kitHash3(c + ivec2(97, 5003));
			vec2 ctr = (vec2(c) + 0.15 + 0.7 * h.xy) * NEB_CELL;
			float rad = mix(300.0, 560.0, g.x);
			float str = mix(1.0, 1.4, k.y);
			vec2 d = nq - ctr;
			if (dot(d, d) > pow(rad * str * 1.5, 2.0)) {
				continue;
			}
			float an = g.y * KIT_TAU;
			vec2 e = mat2(vec2(cos(an), -sin(an)), vec2(sin(an), cos(an))) * d / rad;
			e.x /= str;
			vec2 p = e * 2.0 + g.xy * 50.0;
			float env = 1.0 - smoothstep(0.3, 1.2, length(e) + 0.3 * kitSnoise2(p * 0.6));
			if (env <= 0.0) {
				continue;
			}
			vec2 pw = p + 0.7 * vec2(kitFbm2(p * 0.8, 3), kitFbm2(p * 0.8 + vec2(5.2, 1.3), 3));
			float body = 0.5 + 0.5 * kitFbm2(pw, 4);
			float br = mix(0.6, 1.15, k.x) * mix(0.6, 1.0, rich);
			// its colours: one of the run's two, the other for its hot heart and threads
			bool swap = fract(k.x * 7.3) > 0.62;
			float ra = float(swap ? pair.y : pair.x);
			float rb = float(swap ? pair.x : pair.y);
			// the kinds: glowing gas, a blue reflection round its star, dark dust lit
			// at its rim, pillars, a shell with threads, a knot of young blue stars
			float kr = k.z;
			int kd = kr < 0.28 ? 0 : (kr < 0.42 ? 1 : (kr < 0.56 ? 2 : (kr < 0.68 ? 3 : (kr < 0.84 ? 4 : 5))));
			float l = 0.0;
			float l2 = 0.0;
			float st = 0.0;
			if (kd == 0 || kd == 3) {
				float fil = pow(1.0 - abs(kitSnoise2(pw * 1.6 + vec2(3.0, 1.0))), 6.0);
				l = env * (mix(0.3, 1.0, smoothstep(0.25, 0.8, body)) * (0.4 + 0.6 * env) + fil * 0.35);
				if (kd == 0 && g.z > 0.4) {
					// a dark lane across it, dimming the stars behind
					float lane = smoothstep(g.z > 0.75 ? 0.78 : 0.86, 0.96, 1.0 - abs(kitSnoise2(p * 0.3 + vec2(9.0, 4.0))));
					dark = max(dark, floor(lane * clamp(l * br * 3.0, 0.0, 1.0) * 2.0 + dith) * 0.2);
					l *= 1.0 - 0.9 * lane;
				}
				if (kd == 3) {
					// pillars rising into it, dark, lit at their edges
					float col = kitSnoise2(vec2(e.x * 2.6, 0.0) + g.xy * 9.0) + 0.15 * kitSnoise2(pw * 2.0);
					float tip = -0.15 + 0.55 * (0.5 + 0.5 * kitSnoise2(vec2(e.x * 4.0, 7.0) + g.yx * 5.0));
					float m = smoothstep(0.3, 0.42, col) * (1.0 - smoothstep(tip - 0.06, tip + 0.06, e.y));
					float rim = smoothstep(0.1, 0.45, m) * (1.0 - smoothstep(0.55, 0.9, m));
					dark = max(dark, floor(m * env * 2.0 + dith) * 0.25);
					l *= 1.0 - 0.95 * m;
					l2 = rim * env * 0.9;
				} else {
					// its hot heart in the other colour
					l2 = smoothstep(0.55, 0.85, l * br) * l;
				}
			} else if (kd == 1) {
				// soft and smooth, round the star that lights it
				l = pow(env, 1.4) * (0.5 + 0.5 * smoothstep(0.2, 0.9, body));
				ra = rb;
				st = youngStar(nq, ctr, true);
			} else if (kd == 2) {
				// dark dust, lit along its rim on the side toward its light
				// (a dark body in front of its own soft glow, so its edge reads as lit
				// cloud, never as a lone line)
				float dk = smoothstep(0.5, 0.85, env * (0.55 + 0.45 * body));
				dark = max(dark, floor(dk * 3.0 + dith) / 3.0 * 0.5);
				vec2 ld = normalize(g.xy - 0.5 + vec2(0.001));
				float side = 0.5 + 0.5 * dot(normalize(e + vec2(0.0001)), ld);
				float glow = pow(env, 0.8) * (0.45 + 0.55 * smoothstep(0.2, 0.9, body));
				float edge = smoothstep(0.0, 0.35, dk) * (1.0 - smoothstep(0.35, 0.8, dk));
				l = glow * (1.0 - dk) * (0.35 + 0.65 * side) * 0.8 + edge * side * glow * 0.6;
			} else if (kd == 4) {
				// a shell blown out by a dead star, threads round it, finer ones inside
				float r = length(e);
				float th = atan(e.y, e.x);
				float thr = pow(1.0 - abs(kitSnoise2(vec2(th * 2.5, r * 6.0) + pw * 0.4)), 5.0);
				float ring = exp(-pow((r - 0.7) / 0.14, 2.0));
				l = ring * (0.35 + 0.9 * thr) * (0.7 + 0.3 * body);
				l2 = exp(-pow((r - 0.48) / 0.16, 2.0)) * thr * 0.6;
			} else {
				// a knot of young blue stars in their own faint haze
				l = pow(env, 2.0) * 0.4 * (0.5 + 0.5 * body);
				ra = 2.0;
				for (int y = 0; y < 9; y++) {
					vec3 yh = kitHash3(c + ivec2(31 * y + 7, 211));
					vec2 at = ctr + (yh.xy - 0.5) * rad * mix(0.25, 0.8, yh.z);
					st = max(st, youngStar(nq, at, yh.z > 0.55));
				}
			}
			float s1 = floor(l * br * 4.0 + dith);
			float s2 = floor(l2 * br * 4.0 + dith);
			// a bright young star or two in the brightest glowing ones
			if ((kd == 0) && br > 0.8) {
				for (int y = 0; y < 2; y++) {
					vec3 yh = kitHash3(c + ivec2(31 * y + 7, 211));
					if (y == 1 && yh.z > 0.5) {
						break;
					}
					st = max(st, youngStar(nq, ctr + (yh.xy - 0.5) * rad * 0.7, true));
				}
			}
			if (st >= 9.0) {
				return vec2(9.0, 0.0);
			}
			if (st > 0.0 && st > max(s1, s2) && st > best) {
				best = st;
				ramp = kd == 5 ? 2.0 : rb;
			} else if (s2 >= s1 && s2 > best) {
				best = s2;
				ramp = rb;
			} else if (s1 > best) {
				best = s1;
				ramp = ra;
			}
		}
	}
	return vec2(min(best, 4.0), ramp);
}

// THE CHART'S DEEP FIELD at sp: (step 0..4, ramp 0 warm 1 white 2 blue, core),
// or a red speck (-1)
vec3 deepField(vec2 sp) {
	// the run's own field: where its clusters sit and how many, how old (red
	// ellipticals) or young (blue spirals), how many pairs merging and far specks,
	// a big one up front or not, the light of a rich cluster bent into arcs or not
	vec3 r3 = fzRun(3);
	vec3 r5 = fzRun(5);
	vec3 r7 = fzRun(7);
	float clp = mix(0.35, 0.85, r3.z);
	float age = r5.x;
	float merge = mix(0.02, 0.15, r5.z);
	float fgp = r7.x < 0.35 ? 0.0 : mix(0.45, 0.9, r7.y);
	bool lens = fzRun(9).x < 0.4;
	vec2 q = fzAt(sp, BG_F_GAL) / fz_deep + vec2(911.0, 377.0) + r3.xy * 6000.0;
	// the clumps near here: clusters (centre, radius, richness), groups (centre, radius, peak)
	vec4 cl[9];
	int ncl = 0;
	vec4 gr[9];
	int ngr = 0;
	ivec2 k0 = ivec2(floor(q / CL_CELL));
	ivec2 g0 = ivec2(floor(q / GR_CELL));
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
	vec3 best = vec3(0.0);
	// the many: none to three a cell, more where it is crowded
	ivec2 f0 = ivec2(floor(q / GAL_CELL));
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 c = f0 + ivec2(i, j);
			vec2 p = (vec2(c) + 0.5) * GAL_CELL;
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
			dn = min(dn, 0.9);
			for (int s = 0; s < 3; s++) {
				vec3 h = kitHash3(c + ivec2(301 + s * 7919, 4441 + s * 3571));
				if (h.z > dn) {
					continue;
				}
				vec3 g = kitHash3(c + ivec2(131 + s * 977, 17 + s * 613));
				vec2 ctr = (vec2(c) + 0.1 + 0.8 * h.xy) * GAL_CELL;
				// crowded: more and bigger ellipticals; alone: small blue spirals
				float big = 0.06 + 0.34 * crowd;
				float sz = g.x < big ? mix(6.0, 11.0, g.x / big) : mix(3.2, 6.0, (g.x - big) / (1.0 - big));
				float ell = clamp(mix(0.12, 0.7, crowd) + (age - 0.5) * 0.24, 0.05, 0.85);
				float kr = fract(h.z * 53.7 + g.z);
				int t = 0;
				if (kr >= ell) {
					float k2 = (kr - ell) / (1.0 - ell);
					if (k2 > 1.0 - merge) {
						t = 4;
					} else {
						float k3 = k2 / (1.0 - merge);
						t = k3 < 0.58 ? 1 : (k3 < 0.84 ? 2 : 3);
					}
				}
				float hue = fract(g.z * 17.3);
				float blue = mix(0.9, 0.45, age);
				float ramp = t == 0 || t == 4 ? (hue < 0.8 ? 0.0 : 1.0) : (t == 2 ? (hue < 0.6 ? 1.0 : 2.0) : (hue < blue ? 2.0 : 1.0));
				float lit = mix(0.42, 0.82, fract(h.z * 29.0 + g.y)) + 0.08 * crowd;
				best = galInto(best, q, ctr, t, sz, g, lit, ramp);
			}
		}
	}
	// each cluster's big elliptical at its heart, and round the rich ones in a
	// lensing run, the light of the galaxies behind bent into arcs
	for (int n = 0; n < ncl; n++) {
		vec3 g = kitHash3(ivec2(cl[n].xy) + ivec2(19, 23));
		best = galInto(best, q, cl[n].xy + (g.xy - 0.5) * 10.0, 0, mix(15.0, 21.0, g.z) * cl[n].w, g, 0.95, 0.0);
		if (lens && cl[n].w > 0.9) {
			vec2 v = q - cl[n].xy;
			float re = cl[n].z * 0.42;
			float a = exp(-pow((length(v) - re) / 2.4, 2.0));
			float th = atan(v.y, v.x);
			float arc = smoothstep(0.55, 0.85, 0.5 + 0.5 * sin(th * 2.0 + g.x * 9.0)) * (0.65 + 0.35 * sin(th * 5.0 + g.y * 9.0));
			float st = floor(a * arc * 4.2);
			if (st > best.x) {
				best = vec3(st, 2.0, 0.0);
			}
		}
	}
	// each group's brightest
	for (int n = 0; n < ngr; n++) {
		vec3 g = kitHash3(ivec2(gr[n].xy) + ivec2(71, 5));
		int t = g.z < 0.45 ? 0 : (g.z < 0.8 ? 1 : 2);
		best = galInto(best, q, gr[n].xy + (g.xy - 0.5) * 16.0, t, mix(8.0, 12.0, g.x), g, 0.85, t == 0 ? 0.0 : (t == 1 ? 2.0 : 1.0));
	}
	// now and then a big near one up front: a face-on spiral, an edge-on split
	// by its dust, or a giant elliptical
	if (fgp > 0.0) {
		ivec2 n0 = ivec2(floor(q / FG_CELL));
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				ivec2 c = n0 + ivec2(i, j);
				vec3 h = kitHash3(c + ivec2(883, 6007));
				if (h.z > fgp) {
					continue;
				}
				vec3 g = kitHash3(c + ivec2(409, 29));
				vec2 ctr = (vec2(c) + 0.2 + 0.6 * h.xy) * FG_CELL;
				int t = g.z < 0.45 ? 1 : (g.z < 0.75 ? 2 : 0);
				best = galInto(best, q, ctr, t, mix(38.0, 56.0, g.x), g, 0.95, t == 1 ? 2.0 : (t == 2 ? 1.0 : 0.0));
			}
		}
	}
	if (best.x < 1.0 && deepVoid(q) > 0.4) {
		// the farthest: faint red specks, a block each, none in the voids
		vec4 k = kitStar(q, 2.0 * fz_s / fz_deep, 23.0, mix(0.025, 0.12, r5.y), 211);
		if (k.x > 0.5) {
			return vec3(-1.0, k.y, 0.0);
		}
	}
	return best;
}

void fragment() {
	COLOR = vec4(0.0);
	if (!fz_on || u_bgOn < 0.5) {
		discard;
	}
	ivec2 blk = ivec2(floor(SCREEN_UV * vec2(480.0, 270.0)));
	vec2 sp = (vec2(blk) + 0.5) * 2.0 - vec2(480.0, 270.0);
	vec3 neb = vec3(0.0);
	float dark = 0.0;
	// the map's clouds: in on the way out of LOCAL, gone past the map
	float nw = fzClouds() * fzNear();
	if (nw > 0.0) {
		vec2 cs = clouds(sp, blk, dark);
		if (cs.x >= 9.0) {
			neb = YOUNG;
		} else if (cs.x >= 1.0) {
			int ni = int(cs.y) * 4 + int(cs.x) - 1;
			neb = painted ? NEB_P[ni] : NEB[ni];
		}
		neb *= nw;
		dark *= nw;
	}
	// the chart's deep field: in past the map
	float w = smoothstep(1.0, 2.0, fzSteps());
	vec3 gal = vec3(0.0);
	float ga = 0.0;
	if (w > 0.0) {
		vec3 b = deepField(sp);
		if (b.x >= 1.0) {
			int s = int(b.x) - 1;
			gal = b.z > 0.55 && s >= 2 ? CORE : (b.y < 0.5 ? RAMP_W[s] : (b.y < 1.5 ? RAMP_N[s] : RAMP_B[s]));
			ga = w;
		} else if (b.x < 0.0) {
			gal = SPECK * (0.6 + 0.4 * b.y);
			ga = w;
		}
	}
	// the clouds add to the sky (its stars show through), a dark one dims it,
	// a galaxy covers both
	COLOR = vec4(gal * ga + neb * (1.0 - ga), ga + dark * (1.0 - ga));
}
