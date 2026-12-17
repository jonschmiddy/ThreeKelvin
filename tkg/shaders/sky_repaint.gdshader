shader_type canvas_item;
render_mode unshaded, blend_disabled;

// RADIANT'S SKY IN ONE LIGHT (Jon, Dec 12: "R3. oh my god"): the sky so far, before the sun and worlds,
// lit again from the galaxy's core, every step read from the sky itself. Why: docs/why/NavField.md#one-light

uniform sampler2D sky : hint_screen_texture, filter_nearest;
// (its mipmaps: the sky's broad shapes, for the slope and the shade)
uniform sampler2D skym : hint_screen_texture, filter_linear_mipmap;
// RADIANT's void as its sky leaves it, (4, 4, 6) (sRGB)
uniform vec3 void_c = vec3(0.015686, 0.015686, 0.023529);
// the galaxy's core, game px from the top-left
uniform vec2 core_at = vec2(-3000.0, -1500.0);
// the play (game px down: from x, whole by y) and the system's star's own patch (x, y, r): kept calm
uniform vec2 play = vec2(9000.0, 9001.0);
uniform vec3 calm = vec3(0.0);
// how far the chart's deep field of galaxies is in: 0 on LOCAL and the map, 1 on the chart and the title
uniform float deep_k = 0.0;
// the screen's middle, game px (an Exchange window's, in its room's pixels)
uniform vec2 mid = vec2(240.0, 135.0);
// ONE (`OneStyle.dress_local`): the paint's dark dither (the galaxy band's edge) read as one flat tone,
// not as stars. Why: docs/why/OneStyle.md#band-edge
uniform bool one_band = false;
// ONE, an emission cloud round LOCAL (`OneStyle._bright_cloud`): the lit side keeps its colour, rolled
// off short of white, not paled and clipped. Why: docs/why/OneStyle.md#bright-cloud
uniform bool keep_col = false;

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

// a star in the one light: toward it paler and brighter, away from it dimmer and cooler (a core far
// off lights the screen from its side; a core on it, round itself)
vec3 key_star(vec2 p, vec3 c) {
	float dc = length(core_at - mid);
	float lit = 1.0 - smoothstep(max(dc - 150.0, 40.0), max(dc + 150.0, 300.0), length(core_at - p));
	vec3 b = max(c - void_c, vec3(0.0));
	float l = L(b);
	vec3 key = mix(vec3(0.45, 0.5, 1.0), vec3(1.0, 0.92, 0.74), lit);
	vec3 hue = mix(b / max(l, 1e-3), key / L(key), 0.9);
	// (bright on its lit side, never past the ships and the sun)
	return clamp(void_c + hue * min(l * mix(0.35, 2.6, lit), 0.6), 0.0, 1.0);
}

// ONE's band edge: in the dark, the paint's dither (a checker, or a sparser lattice of dots) read as the
// flat tone it stands for, the mean of the 4 x 4 blocks round it
vec3 one_unchecker(ivec2 ip, vec3 c) {
	if (L(c) > 0.075) {
		return c;
	}
	float lv[16];
	vec3 sum = vec3(0.0);
	int n = 0;
	float lo = 1.0;
	for (int k = 0; k < 16; k++) {
		vec3 t = T(ip + ivec2(k % 4 - 1, k / 4 - 1));
		lv[k] = L(t);
		if (lv[k] > 0.075) {
			lv[k] = -1.0;
			continue;
		}
		sum += t;
		n++;
		lo = min(lo, lv[k]);
	}
	if (n < 12) {
		return c;
	}
	// (dither: two lit blocks or more with no lit block beside them side on; a solid edge has none)
	int lone = 0;
	for (int k = 0; k < 16; k++) {
		if (lv[k] <= lo + 0.003) {
			continue;
		}
		bool side = (k % 4 < 3 && lv[k + 1] > lo + 0.003) || (k % 4 > 0 && lv[k - 1] > lo + 0.003)
			|| (k < 12 && lv[k + 4] > lo + 0.003) || (k > 3 && lv[k - 4] > lo + 0.003);
		lone += side ? 0 : 1;
	}
	return lone >= 2 ? sum / float(n) : c;
}

// every cloud a body with a side lit toward the core and a side in shade, a cloud nearer the core
// shading the one behind it; four flat steps of light
vec3 one_light(ivec2 ip, vec3 c, float w) {
	vec2 p = vec2(ip);
	// (ONE: no star lifted off the paint, as its stars are drawn over it after; its dark dither flat)
	bool one_flat = one_band && deep_k < 0.5;
	if (one_flat) {
		c = one_unchecker(ip, c);
	}
	float d0 = D(c);
	float nm = max(max(L(T(ip + ivec2(1, 0))), L(T(ip - ivec2(1, 0)))), max(L(T(ip + ivec2(0, 1))), L(T(ip - ivec2(0, 1)))));
	// (a faint one too where there is no gas round it)
	if (!one_flat && (L(c) - nm > 0.03 || (L(c) - nm > 0.006 && D(M(p, 3.0)) < 0.01))) {
		return key_star(p, c);
	}
	if (d0 < 0.006) {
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
	float x = clamp((sh - 0.45) / 0.35, 0.0, 3.0);
	float s = floor(x + 0.5);
	float lv4 = s < 0.5 ? 0.38 : (s < 1.5 ? 0.72 : (s < 2.5 ? 1.2 : 1.75));
	lv4 = mix(lv4, 1.0, w * 0.5);
	vec3 o = void_c + (c - void_c) * lv4;
	// (the shade a little cooler, the lit side a little paler)
	o = s < 1.5 ? mix(o, o * vec3(0.85, 0.9, 1.25), 0.5) : mix(o, vec3(L(o)) * vec3(1.05, 1.03, 1.0), keep_col ? 0.0 : 0.18 * (s - 1.0));
	if (keep_col) {
		float m = max(o.r, max(o.g, o.b));
		float k = max(0.62, max(c.r, max(c.g, c.b)));
		o = m > k ? o * ((k + (1.0 - k) * (1.0 - exp(-(m - k) / max(1.0 - k, 1e-3)))) / m) : o;
	}
	return clamp(o, 0.0, 1.0);
}

// THE CHART'S GALAXIES (its and the title's sky), each read from the pixels round it
struct Gal {
	bool on;
	bool core;
	vec2 out_;
	float rr;
};

const float G_LIT = 0.012;

// a lit pixel's galaxy from the 7 px round it: `on` not a lone star, `core` its brightest, `out_` from
// its middle out through ip, `rr` how far out (0 middle, 1 edge)
Gal gal_scan(ivec2 ip, vec3 c) {
	Gal g;
	float lv = L(void_c);
	float dc = L(c) - lv;
	vec2 cm = vec2(0.0);
	float sw = dc;
	int n8 = 0;
	float e2 = 99.0;
	float lmax = L(c);
	for (int j = -3; j <= 3; j++) {
		for (int i = -3; i <= 3; i++) {
			int r2 = i * i + j * j;
			if (r2 > 13 || r2 == 0) {
				continue;
			}
			float d = L(T(ip + ivec2(i, j))) - lv;
			if (d > G_LIT) {
				cm += d * vec2(float(i), float(j));
				sw += d;
				n8 += r2 <= 2 ? 1 : 0;
				lmax = max(lmax, d + lv);
			} else {
				e2 = min(e2, float(r2));
			}
		}
	}
	float edge = e2 < 98.0 ? sqrt(e2) : 9.0;
	g.on = n8 >= 3;
	g.core = g.on && dc > 0.25 && L(c) >= lmax - 0.02;
	vec2 ctr = cm / max(sw, 1e-4);
	float lc = length(ctr);
	g.out_ = lc > 0.3 ? -ctr / lc : vec2(0.0);
	g.rr = lc / (lc + min(edge, 4.0));
	return g;
}

// a galaxy's colour kept clear of the chart's own: its blue drawn toward slate and its gold toward
// cream, so a far one never reads as the arm's blue or the bulge's gold
vec3 far_hue(vec3 c) {
	vec3 b = max(c - void_c, vec3(0.0));
	vec3 h = b / max(L(b), 1e-3);
	h = mix(vec3(1.0), h, 0.5) * vec3(1.04, 0.97, 1.03);
	return h / L(h);
}

// lit on its side toward the core and dark on the other, as a moon in its phase: three flat steps
vec3 one_light_gal(Gal g, vec2 p, vec3 c) {
	vec2 u = normalize(core_at - p + vec2(1e-3));
	float s = dot(g.out_, u) * smoothstep(0.05, 0.3, g.rr);
	vec3 h = far_hue(c);
	float d = D(c);
	// (lit in the stars' key light, a warm cream; the shade a deep violet)
	vec3 o = s > 0.1 ? void_c + mix(h, vec3(1.13, 1.04, 0.84), 0.6) * max(d * 1.9, 0.16) : (s > -0.2 ? void_c + h * d * 0.85 : void_c + h * vec3(0.7, 0.74, 1.3) * d * 0.28);
	if (g.core) {
		o = void_c + mix(h, vec3(1.0), 0.4) * max(d, 0.35);
	}
	// (never as bright as the chart's own galaxy and its marks)
	return clamp(o * min(1.0, 0.75 / max(L(o), 1e-3)), 0.0, 1.0);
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
	// the chart's galaxies as its deep field comes in; all in, a galaxy's pixel is its own hand alone
	vec3 gh = vec3(-1.0);
	if (deep_k > 0.0 && D(c) > G_LIT) {
		Gal g = gal_scan(ip, c);
		if (g.on) {
			gh = one_light_gal(g, p, c);
		}
	}
	vec3 o = gh.r >= 0.0 && deep_k > 0.999 ? gh : one_light(ip, c, w);
	if (gh.r >= 0.0 && deep_k <= 0.999) {
		o = mix(o, gh, deep_k);
	}
	COLOR = vec4(o, 1.0);
}
