shader_type canvas_item;
render_mode unshaded, blend_disabled;

// THE SKY REPAINTED (Dec 12, round 2 of the style field, `-- stylefield=P1|P2|P3|R1|R2|R3`, off by
// default): the sky's own picture so far -- its far sky, clouds, galaxies and stars, before the sun,
// the worlds and the marks -- drawn again in one take's hand, the same things in the same places.
// Why: docs/why/NavField.md#sky-takes

uniform sampler2D sky : hint_screen_texture, filter_nearest;
// (its mipmaps: the sky's broad shapes, for the flow, the light and the knots)
uniform sampler2D skym : hint_screen_texture, filter_linear_mipmap;
// 1 cel, 2 print, 3 brush (PAINTED); 4 light through gas, 5 long exposure, 6 one light (RADIANT)
uniform int take = 0;
// the style's void (sRGB)
uniform vec3 void_c = vec3(0.035, 0.047, 0.078);
// the light (the system's star; the chart's core) and the core, game px from the top-left
uniform vec2 light_at = vec2(240.0, -300.0);
uniform vec2 core_at = vec2(-3000.0, -1500.0);
// the play (game px down: from x, whole by y) and the system's star's own patch (x, y, r): kept calm
uniform vec2 play = vec2(9000.0, 9001.0);
uniform vec3 calm = vec3(0.0);

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
// a printer's screen: dots that grow from a cell's middle
const float CLUSTER[16] = float[16](12.0, 5.0, 6.0, 13.0, 4.0, 0.0, 1.0, 7.0, 11.0, 3.0, 2.0, 8.0, 15.0, 10.0, 9.0, 14.0);

// P2's inks (sRGB): the void's two navies, slate, violet in three, teal in three, ochre in two, and the
// stars' two whites. None is the chart's arm blue or its bulge gold.
const vec3 INK[13] = vec3[13](
	vec3(0.043, 0.063, 0.125), vec3(0.078, 0.110, 0.200), vec3(0.165, 0.224, 0.361),
	vec3(0.169, 0.129, 0.259), vec3(0.290, 0.204, 0.400), vec3(0.478, 0.353, 0.588),
	vec3(0.059, 0.188, 0.251), vec3(0.114, 0.400, 0.439), vec3(0.227, 0.659, 0.604),
	vec3(0.290, 0.204, 0.094), vec3(0.541, 0.392, 0.188),
	vec3(0.784, 0.847, 0.910), vec3(1.0, 0.949, 0.847));

float bayer(ivec2 p) {
	ivec2 q = p & ivec2(3);
	return (BAYER[q.y * 4 + q.x] + 0.5) / 16.0;
}

vec3 T(ivec2 p) {
	ivec2 s = textureSize(sky, 0);
	return texelFetch(sky, clamp(p, ivec2(0), s - ivec2(1)), 0).rgb;
}

float L(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// the sky's mean over about 2^lod px round p
vec3 M(vec2 p, float lod) {
	return textureLod(skym, (p + 0.5) / vec2(textureSize(sky, 0)), lod).rgb;
}

// how much there is over the void: gas, a galaxy, a star
float D(vec3 c) {
	return max(L(c) - L(void_c), 0.0);
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// a colour's own hue at a density over the void
vec3 at_d(vec3 c, float d) {
	float d0 = D(c);
	vec3 v = c - void_c;
	return d0 > 1e-4 ? clamp(void_c + v * (d / d0), 0.0, 1.0) : void_c;
}

// ---------------------------------------------------------------- P1 CEL
// Flat fills in four hard bands, a darker hand line inside each band's lower edge and a lit one on its
// upper-left, no dither; the stars sprites in three sizes, the faintest dropped.
// (left, up, right, down)
const ivec2 NB[4] = ivec2[4](ivec2(-1, 0), ivec2(0, -1), ivec2(1, 0), ivec2(0, 1));
const float CEL_T[4] = float[4](0.012, 0.05, 0.1, 0.17);
const float CEL_LV[5] = float[5](0.0, 0.024, 0.075, 0.135, 0.215);

int cel_band(float d) {
	int b = 0;
	for (int i = 0; i < 4; i++) {
		b += d >= CEL_T[i] ? 1 : 0;
	}
	return b;
}

vec3 cel_fill(vec3 m, int b, float w) {
	if (b == 0) {
		return void_c;
	}
	// (in the play the bands keep the sky's own light, only flattened)
	vec3 c = at_d(m, mix(CEL_LV[b], D(m), w * 0.6));
	return floor(c * 64.0 + 0.5) / 64.0;
}

vec3 cel(ivec2 ip, float w) {
	vec3 C[49];
	float Lm[49];
	for (int j = 0; j < 7; j++) {
		for (int i = 0; i < 7; i++) {
			vec3 t = T(ip + ivec2(i - 3, j - 3));
			C[j * 7 + i] = t;
			Lm[j * 7 + i] = L(t);
		}
	}
	// the inner 5x5: each one's lift over its four neighbours (a star's), and the gas with stars taken out
	float S[25];
	vec3 G[25];
	for (int j = 0; j < 5; j++) {
		for (int i = 0; i < 5; i++) {
			int k = (j + 1) * 7 + (i + 1);
			float e = Lm[k] - max(max(Lm[k - 1], Lm[k + 1]), max(Lm[k - 7], Lm[k + 7]));
			S[j * 5 + i] = e;
			G[j * 5 + i] = e > 0.02 ? (C[k - 1] + C[k + 1] + C[k - 7] + C[k + 7]) * 0.25 : C[k];
		}
	}
	// the 3x3 means about the centre and its four neighbours, and their bands
	vec3 mc = vec3(0.0);
	vec3 mn[4] = vec3[4](vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0));
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			mc += G[(j + 2) * 5 + (i + 2)];
			for (int n = 0; n < 4; n++) {
				ivec2 q = NB[n] + ivec2(i, j) + ivec2(2);
				mn[n] += G[q.y * 5 + q.x];
			}
		}
	}
	// (the mean only smooths a dither's small steps: a galaxy's or a filament's own detail is kept)
	mc /= 9.0;
	mc = abs(D(G[12]) - D(mc)) < 0.03 ? mc : G[12];
	int b = cel_band(D(mc));
	vec3 o = cel_fill(mc, b, w);
	// the hand line: inked where a band meets a lower one below or right, lit where above or left
	int lo_a = 9, lo_b = 9;
	for (int n = 0; n < 4; n++) {
		vec3 gn = G[(2 + NB[n].y) * 5 + 2 + NB[n].x];
		vec3 mm = mn[n] / 9.0;
		int bn = cel_band(D(abs(D(gn) - D(mm)) < 0.03 ? mm : gn));
		if (bn < b) {
			if (n < 2) {
				lo_a = min(lo_a, bn);
			} else {
				lo_b = min(lo_b, bn);
			}
		}
	}
	if (lo_b < 9) {
		vec3 under = lo_b == 0 ? void_c : cel_fill(mc, lo_b, w);
		o = b == 1 ? mix(void_c, o, 0.5) * 0.7 : under * 0.72;
	} else if (lo_a < 9 && b >= 2) {
		o = cel_fill(mc, min(b + 1, 4), w);
		o = mix(o, vec3(L(o)), -0.15);
	}
	// THE STARS as sprites: a dot, a round 3x3, a 5x5 disc by their lift; the faintest left out
	float best = 0.0;
	vec3 sp = vec3(0.0);
	for (int j = 0; j < 5; j++) {
		for (int i = 0; i < 5; i++) {
			float e = S[j * 5 + i];
			if (e < 0.05) {
				continue;
			}
			int k = (j + 1) * 7 + (i + 1);
			vec3 sc = C[k];
			float l = Lm[k];
			vec3 tint = sc / max(max(sc.r, max(sc.g, sc.b)), 1e-3);
			vec2 dv = vec2(float(i - 2), float(j - 2));
			float r = length(dv);
			// (its size: by its lift, in the play a step smaller)
			int sz = e < 0.13 ? 0 : (e < 0.26 ? 1 : 2);
			if (w > 0.5) {
				sz = max(sz - 1, 0);
			}
			float k_ = 0.0;
			vec3 col = tint;
			if (r < 0.5) {
				k_ = 1.0;
				col = mix(tint, vec3(1.0), sz == 0 ? 0.25 : 0.6) * min(l * (sz == 0 ? 1.05 : 1.25), 1.0) / max(L(mix(tint, vec3(1.0), 0.4)), 0.2);
			} else if (sz >= 1 && r < 1.1) {
				k_ = 0.8;
				col = tint * l * (sz == 2 ? 1.0 : 0.75);
			} else if (sz >= 1 && r < 1.5) {
				k_ = 0.6;
				col = tint * l * (sz == 2 ? 0.7 : 0.38);
			} else if (sz == 2 && r < 2.3) {
				k_ = 0.4;
				col = tint * l * 0.4;
			}
			if (k_ > 0.0 && L(col) > best) {
				best = L(col);
				sp = col;
			}
		}
	}
	if (best > L(o)) {
		o = clamp(sp, 0.0, 1.0);
	}
	return o;
}

// ---------------------------------------------------------------- P2 PRINT
// Thirteen inks, the sky pressed onto them, the steps between two inks a printer's dot screen; the
// void one flat ink.
vec3 print_(ivec2 ip, vec3 c, float w) {
	float d = D(c);
	if (d < 0.006) {
		return void_c;
	}
	// (bolder: its light a third further from the void, its colour fuller; in the play as it was)
	vec3 g = void_c + (c - void_c) * mix(1.35, 1.0, w);
	float gl = L(g);
	g = clamp(mix(vec3(gl), g, mix(1.35, 1.1, w)), 0.0, 1.0);
	vec3 c8 = g * 255.0;
	int a = -1, s = -1;
	float ad = 1e9, sd = 1e9;
	for (int k = -1; k < 13; k++) {
		vec3 p = (k < 0 ? void_c : INK[max(k, 0)]) * 255.0;
		vec3 dv = c8 - p;
		float dd = dv.r * dv.r * 2.0 + dv.g * dv.g * 4.0 + dv.b * dv.b * 3.0;
		if (dd < ad) {
			s = a; sd = ad; a = k; ad = dd;
		} else if (dd < sd) {
			s = k; sd = dd;
		}
	}
	vec3 A = a < 0 ? void_c : INK[max(a, 0)];
	vec3 B = s < 0 ? void_c : INK[max(s, 0)];
	vec3 v = (B - A) * 255.0;
	float t = clamp(dot(c8 - A * 255.0, v) / max(dot(v, v), 1.0), 0.0, 1.0);
	// (only two inks that sit near each other are screened; far apart, the nearer printed flat)
	if (length(v) > 90.0) {
		t = 0.0;
	}
	ivec2 q = ip & ivec2(3);
	float th = (CLUSTER[q.y * 4 + q.x] + 0.5) / 16.0;
	return t > th ? B : A;
}

// ---------------------------------------------------------------- P3 BRUSH
// The sky in strokes along its own flow (round its clouds and its galaxies' arms): each tone's edge a
// ragged run of strokes, the colour dragged along them; the stars kept.
vec3 brush(ivec2 ip, vec3 c, float w) {
	vec2 p = vec2(ip);
	// THE FLOW: across the slope of the 4 px and the 16 px means, a steady slant where there is none
	vec2 g = vec2(D(M(p + vec2(3.0, 0.0), 2.0)) - D(M(p - vec2(3.0, 0.0), 2.0)),
		D(M(p + vec2(0.0, 3.0), 2.0)) - D(M(p - vec2(0.0, 3.0), 2.0)));
	vec2 gw = vec2(D(M(p + vec2(10.0, 0.0), 4.0)) - D(M(p - vec2(10.0, 0.0), 4.0)),
		D(M(p + vec2(0.0, 10.0), 4.0)) - D(M(p - vec2(0.0, 10.0), 4.0)));
	vec2 gg = g + gw * 0.6 + vec2(0.0004, -0.0007);
	vec2 f = normalize(vec2(-gg.y, gg.x));
	// a star kept as it is
	float lc = L(c);
	float nm = max(max(L(T(ip + ivec2(1, 0))), L(T(ip - ivec2(1, 0)))), max(L(T(ip + ivec2(0, 1))), L(T(ip - ivec2(0, 1)))));
	bool star = lc - nm > 0.03;
	// THE STROKE: the paper's grain drawn out along the flow, and the colour dragged with it
	float n = 0.0;
	vec3 sm = vec3(0.0);
	for (int k = -3; k <= 3; k++) {
		vec2 q = p + f * float(k);
		n += h21(floor(q) + vec2(0.37, 0.71));
		vec3 t = M(q, 1.0);
		// (a star's light left where it is)
		sm += min(t, M(p, 2.0) + vec3(0.05));
	}
	n = clamp((n / 7.0 - 0.5) * 3.2 + 0.5, 0.0, 1.0);
	sm /= 7.0;
	if (star) {
		return c;
	}
	float d = D(sm);
	float amp = mix(1.0, 0.45, w);
	// the tone's step by the stroke: its edge a ragged run of strokes
	float x = d / 0.04 + (n - 0.5) * 1.1 * amp;
	float b = floor(clamp(x, 0.0, 6.0));
	vec3 o = b < 0.5 ? void_c : at_d(sm, (b + 0.15) * 0.04 * mix(1.0, 0.85, w));
	// (each stroke a shade lighter or darker in a lit sky; in the bare void only near gas, faint)
	float near = smoothstep(0.004, 0.02, D(M(p, 5.0)));
	if (b < 0.5) {
		o = void_c * (1.0 + (n > 0.72 ? 0.28 : 0.0) * near * amp);
	} else {
		o *= 1.0 + (n > 0.7 ? 0.12 : (n < 0.3 ? -0.1 : 0.0)) * amp;
	}
	return clamp(o, 0.0, 1.0);
}

// ---------------------------------------------------------------- R1 LIGHT THROUGH GAS
// The light behind the clouds: their edges toward it rimmed, their thick hearts glowing from inside,
// their dust in silhouette, and thin gas lit in shafts where nothing stands between it and the light.
vec3 through(ivec2 ip, vec3 c, float w) {
	vec2 p = vec2(ip);
	float d0 = D(c);
	vec2 tl = light_at - p;
	float dl = max(length(tl), 1.0);
	vec2 u = tl / dl;
	float bay = bayer(ip);
	// (near the light the sky stays dark: the sun and the worlds are the light there)
	float near_l = 1.0 - smoothstep(25.0, 70.0, dl);
	float k = (1.0 - w * 0.55) * (1.0 - near_l);
	// a star kept as it is
	float nm = max(max(L(T(ip + ivec2(1, 0))), L(T(ip - ivec2(1, 0)))), max(L(T(ip + ivec2(0, 1))), L(T(ip - ivec2(0, 1)))));
	if (L(c) - nm > 0.03) {
		return c;
	}
	float m1 = D(M(p, 1.0));
	vec2 g = vec2(D(M(p + vec2(2.0, 0.0), 1.0)) - D(M(p - vec2(2.0, 0.0), 1.0)),
		D(M(p + vec2(0.0, 2.0), 1.0)) - D(M(p - vec2(0.0, 2.0), 1.0)));
	float deep = D(M(p, 3.0));
	vec3 o = c;
	// THE HEART: thick gas lit from inside, its colour fuller, a step or two up
	if (d0 > 0.01) {
		float heart = smoothstep(0.05, 0.14, deep) * smoothstep(0.03, 0.08, d0);
		float lift = 1.0 + floor(heart * 2.0 + bay) * 0.35 * k;
		vec3 h = void_c + (c - void_c) * lift;
		o = mix(vec3(L(h)), h, 1.0 + 0.35 * heart * k);
	}
	// THE DUST: a lane with gas on both sides of it goes to silhouette, darker than the void
	float lane = max(min(D(M(p - vec2(4.0, 0.0), 1.0)), D(M(p + vec2(4.0, 0.0), 1.0))),
		min(D(M(p - vec2(0.0, 4.0), 1.0)), D(M(p + vec2(0.0, 4.0), 1.0)))) - m1 - 0.02;
	if (lane > 0.0) {
		o = lane > 0.025 + 0.03 * bay ? void_c * 0.45 : mix(o, void_c * 0.6, 0.6);
	}
	// THE RIM: the edge whose outside faces the light, a line of the gas's colour gone pale
	float facing = dot(-g, u);
	if (d0 > 0.008 && facing > 0.012 + 0.02 * bay) {
		vec3 rim = mix(o, vec3(0.9, 0.92, 1.0) * max(L(o) * 2.6, 0.14), 0.55);
		o = mix(o, rim, k * smoothstep(0.012, 0.05, facing));
	}
	// THE SHAFTS: thin gas lit by as much of the light as the gas between lets by, in the shadow of
	// a thick cloud a shaft of dark
	float medium = smoothstep(0.003, 0.01, d0) * (1.0 - smoothstep(0.03, 0.08, d0));
	if (medium > 0.0 && k > 0.0) {
		float occ = 0.0;
		float st = clamp(dl / 7.0, 3.0, 14.0);
		for (int i = 1; i <= 6; i++) {
			occ += D(M(p + u * st * float(i), 2.0));
		}
		float shade = 1.0 - exp(-occ * 14.0);
		// (stepped: a level or none, a dither between)
		if (shade > 0.55 + 0.3 * bay) {
			o = mix(o, void_c, 0.55 * medium * k);
		} else if ((1.0 - shade) * medium * k / (1.0 + dl / 160.0) > 0.25 + 0.5 * bay) {
			o += vec3(0.018, 0.02, 0.026);
		}
	}
	return clamp(o, 0.0, 1.0);
}

// ---------------------------------------------------------------- R2 LONG EXPOSURE
// A deep photograph: the void black, the emission's colour full, its fine filaments drawn out, the dense
// knots glowing in two steps round them, and each bright star a soft disc in a ring sized by its light.
vec3 exposure(ivec2 ip, vec3 c, float w) {
	vec2 p = vec2(ip);
	float bay = bayer(ip);
	vec3 b = max(c - void_c, vec3(0.0));
	float l = L(b);
	// THE FILAMENTS: the gas over its 4 px mean, drawn out
	float hp = l - L(max(M(p, 2.0) - void_c, vec3(0.0)));
	float k = 1.0 - w * 0.5;
	float ls = l * mix(1.25, 1.0, w) + max(hp, 0.0) * 1.3 * k;
	// the colour full, pulled off red toward rose and violet (a warm sky reads as danger)
	vec3 hue = l > 1e-4 ? b / l : vec3(0.0);
	hue = vec3(hue.r * 0.8 + hue.b * 0.2, hue.g + hue.r * 0.08, hue.b + hue.r * 0.3);
	hue = max(mix(vec3(1.0), hue, mix(1.9, 1.3, w)), vec3(0.0));
	hue /= max(L(hue), 0.2);
	vec3 o = hue * ls;
	// THE KNOTS: dense gas glows round itself, two flat steps, dithered at their edges
	float kn = L(max(M(p, 3.0) - void_c, vec3(0.0)));
	vec3 kh = max(M(p, 3.0) - void_c, vec3(0.0)) / max(kn, 1e-3);
	float glow = (kn > 0.06 + 0.02 * bay ? 0.016 : 0.0) + (kn > 0.11 + 0.02 * bay ? 0.016 : 0.0);
	o += kh * glow * k;
	// THE STARS' HALOS: a soft disc and a ring with a gap, sized by the star's light; never a cross
	float best = 0.0;
	vec3 hc = vec3(0.0);
	for (int j = -3; j <= 3; j++) {
		for (int i = -3; i <= 3; i++) {
			ivec2 q = ip + ivec2(i, j);
			vec3 sc = T(q);
			float sl = L(sc);
			if (sl < 0.3) {
				continue;
			}
			float nb = max(max(L(T(q + ivec2(1, 0))), L(T(q - ivec2(1, 0)))), max(L(T(q + ivec2(0, 1))), L(T(q - ivec2(0, 1)))));
			if (sl < nb) {
				continue;
			}
			float r = length(vec2(float(i), float(j)));
			float R = 1.6 + 2.4 * smoothstep(0.3, 0.85, sl) * k;
			vec3 tint = sc / max(max(sc.r, max(sc.g, sc.b)), 1e-3);
			float a = 0.0;
			if (r < 0.5) {
				a = 1.0;
			} else if (r <= R * 0.5) {
				a = 0.42;
			} else if (abs(r - R) < 0.5) {
				a = 0.2;
			} else if (r < R) {
				a = bay > 0.5 ? 0.07 : 0.0;
			}
			vec3 v = (r < 0.5 ? sc : tint * sl) * a;
			if (L(v) > best) {
				best = L(v);
				hc = v;
			}
		}
	}
	o = max(o, hc);
	// (the void truly black, never quite nothing)
	return clamp(max(o, vec3(0.006, 0.006, 0.012)), 0.0, 1.0);
}

// ---------------------------------------------------------------- R3 ONE LIGHT
// One light, the galaxy's core: every cloud and galaxy a body with a side lit toward it and a side in
// shade, and a cloud nearer the core shading the one behind it; four flat steps of light.
vec3 one_light(ivec2 ip, vec3 c, float w) {
	vec2 p = vec2(ip);
	float d0 = D(c);
	float bay = bayer(ip);
	float nm = max(max(L(T(ip + ivec2(1, 0))), L(T(ip - ivec2(1, 0)))), max(L(T(ip + ivec2(0, 1))), L(T(ip - ivec2(0, 1)))));
	if (L(c) - nm > 0.03 || d0 < 0.006) {
		return c;
	}
	float h = D(M(p, 2.0));
	vec2 g = vec2(D(M(p + vec2(2.0, 0.0), 2.0)) - D(M(p - vec2(2.0, 0.0), 2.0)),
		D(M(p + vec2(0.0, 2.0), 2.0)) - D(M(p - vec2(0.0, 2.0), 2.0)));
	vec3 n = normalize(vec3(-g * 30.0, 1.0));
	vec2 u = normalize(core_at - p + vec2(1e-3));
	vec3 lv = normalize(vec3(u, 0.6));
	float sh = dot(n, lv) / lv.z;
	// the cloud between here and the light shades this one
	float occ = 0.0;
	for (int i = 1; i <= 5; i++) {
		occ = max(occ, D(M(p + u * 4.0 * float(i), 2.0)) - h - 0.012 * float(i));
	}
	if (occ > 0.015) {
		sh *= 0.65;
	}
	// four steps of light, dithered only right at a step
	float x = clamp((sh - 0.45) / 0.35, 0.0, 3.0);
	float s = floor(x + (bay - 0.5) * 0.5 + 0.5);
	float lv4 = s < 0.5 ? 0.5 : (s < 1.5 ? 0.82 : (s < 2.5 ? 1.15 : 1.5));
	lv4 = mix(lv4, 1.0, w * 0.5);
	vec3 o = void_c + (c - void_c) * lv4;
	// (the shade a little cooler, the lit side a little paler)
	o = s < 1.5 ? mix(o, o * vec3(0.85, 0.9, 1.25), 0.5) : mix(o, vec3(L(o)) * vec3(1.05, 1.03, 1.0), 0.18 * (s - 1.0));
	return clamp(o, 0.0, 1.0);
}

void fragment() {
	ivec2 ip = ivec2(floor(SCREEN_UV / SCREEN_PIXEL_SIZE));
	vec3 c = T(ip);
	vec2 p = vec2(ip);
	// calm: the play below the top band, and the system's star's own patch
	float w = smoothstep(play.x, play.y, p.y);
	if (calm.z > 0.0) {
		w = max(w, 1.0 - smoothstep(calm.z * 0.6, calm.z, length(p - calm.xy)));
	}
	vec3 o = c;
	if (take == 1) {
		o = cel(ip, w);
	} else if (take == 2) {
		o = print_(ip, c, w);
	} else if (take == 3) {
		o = brush(ip, c, w);
	} else if (take == 4) {
		o = through(ip, c, w);
	} else if (take == 5) {
		o = exposure(ip, c, w);
	} else if (take == 6) {
		o = one_light(ip, c, w);
	}
	COLOR = vec4(o, 1.0);
}
