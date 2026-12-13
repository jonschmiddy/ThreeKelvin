// THE FIELD'S ZOOM (Jon, Dec 10): the far sky behind LOCAL, the map and the
// chart as one picture zoomed out a step a distance (`FieldZoom`), about your
// ship on a hop, on the camera's clock. LOCAL sees the stars round you, the
// map their gas clouds too; out to the chart they shrink and fade as a deep
// field of galaxies comes in (`field_deep.gdshader`). `fz_on` false is today's sky (`bgLight`), untouched.
// Why: docs/why/NavField.md#field-zoom
// Needs `chart_kit.gdshaderinc` and `chart_bg.gdshaderinc`.

uniform bool fz_on = false;
// world px a screen px: 1 on LOCAL, the step on the map, its square on the chart
uniform float fz_s = 1.0;
// the world point at the frame's centre (a world point x = sp * fz_s + fz_b)
uniform vec2 fz_b = vec2(0.0);
// the chart's own scale (the step squared): the deep field is laid out at it
uniform float fz_deep = 4.0;
// LOCAL's galaxy band, on (1) or off (0): `-- fieldband=off`
uniform float fz_band = 1.0;
// THE RUN'S OWN SKY (Jon, Dec 10: "I want it to be different every time"): the
// run's galaxy seed, so every run's sky differs and stays the same all run (and
// for every co-op peer and film of it)
uniform float fz_run = 0.0;
// DEPTH (Jon, Dec 10: "the objects in the back seem flat... is the depth? Is
// there parallax?"), three ideas switched alone by `-- fielddepth=A|B|C|all`
// (`FieldZoom.depth`): 1 A, each layer zooms at its own rate on a hop; 2 B,
// each slides at a clearly different rate as the view moves; 4 C, depth drawn
// into the things themselves. 0 is round 4.
uniform int fz_depth = 0;
// A: the hop's centre (px from the frame's centre) and how far its near layers
// lead it (in steps: + out, - in; 0 at rest, so every distance at rest is round 4's)
uniform vec2 fz_p = vec2(0.0);
uniform float fz_lead = 0.0;
// THE WHEEL (Dec 12): how far the screen's camera has moved in on its zoom's focus since it came
// up (`NavField.sky_in`), 0 at rest on arrival. Why: docs/why/NavField.md#wheel-parallax
uniform float fz_in = 0.0;

// the step between the field's three depths of stars (cells 11, 24, 52 px)
const float FZ_Q = 2.2;
// a depth fades out over this much of a step below the deepest's size
const float FZ_FADE = 1.0;

// A: a layer's own scale at depth `a` (near +, far -): ahead of the hop's own
// for the near ones, behind it for the far, the hop's at rest
float fzSL(float a) {
	return (fz_depth & 1) != 0 ? fz_s * pow(sqrt(max(fz_deep, 1.0)), a * fz_lead) : fz_s;
}

// B: a layer's slide, today's `f` or its own spread one: `fb` at LOCAL and on
// the map, `fc` on the chart. Where a sun and planets stand (LOCAL, the map)
// every layer slides well under them (they slide 1): at 0.75 the map's near
// stars went almost with the sun and Jon read them as in front of it
float fzF(float f, float fb, float fc) {
	return (fz_depth & 2) != 0 ? mix(fb, fc, smoothstep(1.0, 2.0, 2.0 * log(fz_s) / log(max(fz_deep, 1.0001)))) : f;
}

// the wheel's share for a layer sliding `f` of the pan: world px a screen px, as
// a camera moving in on the focus sees a layer that far back (near more, far less)
float fzM(float f) {
	return 1.0 - f * fz_in;
}

// a point of the layer at depth `a` sliding `f` of the pan, in the zoomed
// field (A: zoomed at its own rate about the hop's centre)
vec2 fzAtL(vec2 sp, float f, float a) {
	vec2 q = sp * fzM(f) - u_skyPan * f;
	return (q - fz_p) * fzSL(a) + fz_p * fz_s + fz_b + vec2(u_skySeed * 37.0, u_skySeed * 11.0);
}

// a point of the layer sliding `f` of the pan, in the zoomed field
vec2 fzAt(vec2 sp, float f) {
	return (sp * fzM(f) - u_skyPan * f) * fz_s + fz_b + vec2(u_skySeed * 37.0, u_skySeed * 11.0);
}

// each layer's depth for A and its slide for B: deep, mid and near stars, the
// haze, the band, the map's clouds, the chart's galaxies
const float FZ_A[3] = float[3](0.0, 0.35, 0.7);
const float FZ_B[3] = float[3](0.06, 0.12, 0.2);
const float FZ_BC[3] = float[3](0.25, 0.45, 0.75);

// the run's own randoms, by `salt`
vec3 fzRun(int salt) {
	return kitHash3(ivec2(int(fz_run), salt * 7 + 3));
}

// this system's own in this run, by `salt`
vec3 fzSys(int salt) {
	return kitHash3(ivec2(int(fz_run) * 131 + int(u_skySeed * 100.0 + 0.5), salt * 7 + 5));
}

// how far out, in steps: LOCAL 0, the map 1, the chart 2
float fzSteps() {
	return 2.0 * log(fz_s) / log(max(fz_deep, 1.0001));
}

// how much of the neighbourhood is left (1 to the map, going on the way to the chart)
float fzNear() {
	return 1.0 - smoothstep(1.0, 2.0, fzSteps());
}

// how far the map's clouds have come in: none at LOCAL, all by the map
float fzClouds() {
	return smoothstep(0.15, 1.0, fzSteps());
}

// a depth's light at its own size: today's three, deep (0), mid (1), near (2)
float fzK(int l, float y) {
	return l == 0 ? 0.012 + 0.03 * pow(y, 4.0) : (l == 1 ? 0.02 + 0.12 * pow(y, 4.0) : 0.03 + 0.4 * pow(y, 5.0));
}

// a star of depth l: its size `u` in depths (l on LOCAL, less as the field
// shrinks), lit as the depth that size is, faded out below the deepest; one
// block a star at every scale (the block is `2 fz_s` world px wide). Out to
// the chart all but its brightest few fade with the neighbourhood.
vec3 fzStar(vec2 sp, int l) {
	float f = fzF(l == 0 ? 0.04 : (l == 1 ? 0.10 : 0.20), FZ_B[l], FZ_BC[l]);
	// (the wheel's share too: a star stays one block, lit as the depth its size is)
	float sl = fzSL(FZ_A[l]) * fzM(f);
	float u = float(l) - log(sl) / log(FZ_Q);
	float w = smoothstep(-FZ_FADE, 0.0, u);
	if (w <= 0.0) {
		return vec3(0.0);
	}
	float cell = l == 0 ? 11.0 : (l == 1 ? 24.0 : 52.0);
	float prob = l == 0 ? 0.16 : (l == 1 ? 0.22 : 0.3);
	// (each system its own: denser or sparser)
	vec3 sv = fzSys(11);
	vec4 s = kitStar(fzAtL(sp, f, FZ_A[l]), 2.0 * sl, cell, prob * mix(0.65, 1.4, sv.x), 41 + l * 23);
	// (no warm or cool system: a star's colour moved, or its warm or cool ones
	// thinned, and RADIANT's LOCAL no longer drew the field's stars, FieldEdgeTest)
	if (s.x < 0.5) {
		return vec3(0.0);
	}
	float uc = max(u, 0.0);
	int i = min(int(floor(uc)), 1);
	float k = mix(fzK(i, s.y), fzK(i + 1, s.y), clamp(uc - float(i), 0.0, 1.0));
	w *= mix(s.y > 0.8 ? 0.8 : 0.0, 1.0, fzNear());
	// (C: the brightest near ones brighter still, a small cross round them: `fzCross`)
	if ((fz_depth & 4) != 0 && l == 2 && s.y > 0.94) {
		k *= 1.6;
	}
	return kitStarTint(s.z) * k * w;
}

// SOMETIMES A NEARBY OPEN CLUSTER: a knot of young stars a near star's size,
// zooming and fading as the near stars do
vec3 fzCluster(vec2 sp) {
	vec3 h = fzSys(23);
	if (h.z > 0.3) {
		return vec3(0.0);
	}
	float f = fzF(0.2, FZ_B[2], FZ_BC[2]);
	float sl = fzSL(FZ_A[2]) * fzM(f);
	float u = 2.0 - log(sl) / log(FZ_Q);
	float w = smoothstep(-FZ_FADE, 0.0, u) * fzNear();
	if (w <= 0.0) {
		return vec3(0.0);
	}
	vec2 q = fzAtL(sp, f, FZ_A[2]);
	vec2 c = (h.xy - 0.5) * vec2(640.0, 340.0) + vec2(u_skySeed * 37.0, u_skySeed * 11.0);
	float r = mix(60.0, 120.0, fzSys(29).x);
	vec2 d = q - c;
	float p = 0.6 * exp(-dot(d, d) / (r * r));
	if (p < 0.02) {
		return vec3(0.0);
	}
	vec4 s = kitStar(q, 2.0 * sl, 15.0, p, 151);
	if (s.x < 0.5) {
		return vec3(0.0);
	}
	// (a few dozen bright ones, not a stipple of faint ones)
	float sy = 0.45 + 0.55 * s.y;
	float uc = clamp(u, 0.0, 2.0);
	int i = min(int(floor(uc)), 1);
	float k = mix(fzK(i, sy), fzK(i + 1, sy), clamp(uc - float(i), 0.0, 1.0));
	return kitStarTint(0.6 + 0.4 * s.z) * k * w;
}

// C: A SMALL CROSS ROUND THE BRIGHTEST NEAR STARS, an arm a block each way
// (the near depth's own stars, as `kitStar` lays them)
vec3 fzCross(vec2 sp) {
	float f = fzF(0.2, FZ_B[2], FZ_BC[2]);
	float sl = fzSL(FZ_A[2]) * fzM(f);
	float u = 2.0 - log(sl) / log(FZ_Q);
	float w = smoothstep(-FZ_FADE, 0.0, u) * fzNear();
	if (w <= 0.0) {
		return vec3(0.0);
	}
	vec2 q = fzAtL(sp, f, FZ_A[2]);
	float blk = 2.0 * sl;
	float prob = 0.3 * mix(0.65, 1.4, fzSys(11).x);
	int seed = 41 + 2 * 23;
	ivec2 c0 = ivec2(floor(q / 52.0));
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 c = c0 + ivec2(i, j);
			vec3 h = kitHash3(c + ivec2(seed * 7919, seed * 3571));
			if (h.z > prob) {
				continue;
			}
			vec2 d = abs(q - (vec2(c) + h.xy) * 52.0) / blk;
			if (d.x <= 0.5 && d.y <= 0.5) {
				continue;
			}
			if ((d.x <= 1.5 && d.y <= 0.5) || (d.y <= 1.5 && d.x <= 0.5)) {
				vec3 g = kitHash3(c + ivec2(seed * 131 + 17, seed * 977 + 5));
				if (g.x > 0.94) {
					return kitStarTint(g.y) * fzK(2, g.x) * 0.22 * w;
				}
			}
		}
	}
	return vec3(0.0);
}

// all of it as linear light, zoomed: the neighbourhood's faint haze and stars (the
// map's clouds and the chart's galaxies are drawn after the palette: `field_deep.gdshader`)
vec3 fzLight(vec2 sp, float starsSeen) {
	if (u_bgOn < 0.5) {
		return vec3(0.0);
	}
	vec2 nq = fzAtL(sp, fzF(BG_F_NEB, 0.03, 0.1), -0.15) / 420.0;
	float n = 0.5 + 0.5 * kitFbm2(nq + vec2(3.1, 7.7), 4);
	float m = smoothstep(0.62, 0.92, n);
	float hue = 0.5 + 0.5 * kitSnoise2(nq * 0.7 + vec2(11.0, 2.0));
	vec3 c = mix(vec3(0.004, 0.0012, 0.004), vec3(0.0008, 0.0026, 0.0045), hue) * m * fzNear();
	if (starsSeen > 0.5) {
		for (int l = 0; l < 3; l++) {
			c += fzStar(sp, l);
		}
		c += fzCluster(sp);
		if ((fz_depth & 4) != 0) {
			c += fzCross(sp);
		}
	}
	return c;
}
