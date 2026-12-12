// THE FIELD IN EACH STYLE (Dec 12, `-- stylefield=on`): the same stars, clouds and
// galaxies in the same places, drawn in the style's own hand. Why: docs/why/NavField.md#style-field
// Needs `field_zoom.gdshaderinc`.

// 0 today's, 1 PAINTED, 2 RADIANT (`FieldZoom.style_code`)
uniform int fs_style = 0;

// PAINTED's twinkle: poses a second, and how long a star rests between (frames)
const float FS_FPS = 6.0;
const float FS_REST_LO = 54.0;
const float FS_REST_HI = 150.0;

// PAINTED's galaxies in B's tokens (`ChartPainted.RAMPS`): warm on the old gold ramp (the chart's
// dim gold), white on the cool stars', blue on the arms'; each darkest to brightest
const vec3 GAL_PW[4] = vec3[4](vec3(0.196, 0.133, 0.055), vec3(0.337, 0.235, 0.102), vec3(0.533, 0.384, 0.157), vec3(0.745, 0.549, 0.243));
const vec3 GAL_PN[4] = vec3[4](vec3(0.071, 0.102, 0.188), vec3(0.110, 0.133, 0.212), vec3(0.227, 0.278, 0.400), vec3(0.490, 0.576, 0.769));
const vec3 GAL_PB[4] = vec3[4](vec3(0.059, 0.071, 0.188), vec3(0.114, 0.165, 0.361), vec3(0.184, 0.298, 0.569), vec3(0.310, 0.482, 0.776));
const vec3 GAL_PCORE = vec3(1.0, 0.847, 0.627);
const vec3 GAL_PHOT = vec3(1.0, 0.953, 0.816);
const vec3 SPECK_P[2] = vec3[2](vec3(0.227, 0.110, 0.102), vec3(0.541, 0.290, 0.220));
// PAINTED's star arms: cool and warm, dim arm, arm, tip
const vec3 ARM_PC[3] = vec3[3](vec3(0.227, 0.278, 0.400), vec3(0.490, 0.576, 0.769), vec3(0.839, 0.894, 1.0));
const vec3 ARM_PW[3] = vec3[3](vec3(0.431, 0.369, 0.282), vec3(1.0, 0.847, 0.627), vec3(1.0, 0.965, 0.886));

// PAINTED's hand dither: a 2x2 checker, a step's edge drawn as a band of alternate blocks
float fsChecker(ivec2 blk) {
	return ((blk.x + blk.y) & 1) == 0 ? 1.0 : -1.0;
}

// THE NEAR STARS' ARMS at sp (sRGB light to add): PAINTED's brightest few twinkle now and
// then, a held pose a frame (a cross that grows a block and back); RADIANT's brightest throw
// four long thin spikes, as a photograph's do. The near depth's own stars, as `fzCross` finds them.
vec3 fsArms(vec2 sp) {
	if (fs_style == 0) {
		return vec3(0.0);
	}
	float f = fzF(0.2, FZ_B[2], FZ_BC[2]);
	float sl = fzSL(FZ_A[2]) * fzM(f);
	float u = 2.0 - log(sl) / log(FZ_Q);
	float w = smoothstep(-FZ_FADE, 0.0, u) * mix(0.8, 1.0, fzNear());
	if (w <= 0.0) {
		return vec3(0.0);
	}
	vec2 q = fzAtL(sp, f, FZ_A[2]);
	float blk = 2.0 * sl;
	float prob = 0.3 * mix(0.65, 1.4, fzSys(11).x);
	int seed = 41 + 2 * 23;
	// (fewer out to the chart, where the shrunk field shows many more stars at once)
	float out2 = smoothstep(1.0, 2.0, fzSteps());
	float thr = fs_style == 1 ? mix(0.8, 0.9, out2) : mix(0.88, 0.975, out2);
	float n = floor(TIME * FS_FPS);
	vec3 o = vec3(0.0);
	ivec2 c0 = ivec2(floor(q / 52.0));
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 c = c0 + ivec2(i, j);
			vec3 h = kitHash3(c + ivec2(seed * 7919, seed * 3571));
			if (h.z > prob) {
				continue;
			}
			vec3 g = kitHash3(c + ivec2(seed * 131 + 17, seed * 977 + 5));
			if (g.x < thr) {
				continue;
			}
			vec2 d = abs(q - (vec2(c) + h.xy) * 52.0) / blk;
			float lo = min(d.x, d.y);
			float hi = max(d.x, d.y);
			if (lo > 0.5) {
				continue;
			}
			if (fs_style == 1) {
				// a pose a frame: arm 1, 2, 2 with its heart lit, 1, then rest
				vec3 r = kitHash3(c + ivec2(seed * 57 + 3, seed * 11 + 91));
				float per = floor(mix(FS_REST_LO, FS_REST_HI, r.x));
				int k = int(mod(n + floor(r.y * per), per));
				if (k > 3) {
					continue;
				}
				float arm = k == 0 || k == 3 ? 1.0 : 2.0;
				// (its tokens a step down where the star is small and faint, out past the map)
				int sh = u < 1.0 ? 1 : 0;
				bool warm = g.y < 0.45;
				vec3 dim = sh > 0 ? vec3(0.0) : (warm ? ARM_PW[0] : ARM_PC[0]);
				vec3 mid = warm ? ARM_PW[1 - sh] : ARM_PC[1 - sh];
				vec3 tip = warm ? ARM_PW[2 - sh] : ARM_PC[2 - sh];
				if (hi <= 0.5) {
					o = max(o, k == 2 ? tip : vec3(0.0));
				} else if (hi <= 1.5) {
					o = max(o, arm < 2.0 ? dim : mid);
				} else if (hi <= 2.5 && arm >= 2.0) {
					o = max(o, dim);
				}
			} else {
				// spikes as long as the star is bright, thinning out to nothing
				if (hi <= 0.5) {
					continue;
				}
				// (lit as the star is at this size, as `fzStar` lights it)
				float uc = max(u, 0.0);
				int li = min(int(floor(uc)), 1);
				float k = mix(fzK(li, g.x), fzK(li + 1, g.x), clamp(uc - float(li), 0.0, 1.0));
				float len = mix(2.5, 6.0, (g.x - thr) / (1.0 - thr)) * mix(0.5, 1.0, clamp(uc * 0.5, 0.0, 1.0)) * mix(1.0, 0.7, out2);
				float a = 1.0 - (hi - 0.5) / len;
				if (a <= 0.0) {
					continue;
				}
				o = max(o, kitToSrgb(kitStarTint(g.y) * k * 0.5 * a * a) * w);
			}
		}
	}
	return o * (fs_style == 1 ? w : 1.0);
}
