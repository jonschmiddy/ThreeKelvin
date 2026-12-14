shader_type canvas_item;
render_mode unshaded;

// THE MOON OVER THE SUN (`LocalLifeTakes`, Jon's Dec 14 idea): drawn over LOCAL's finished sky,
// a block a pixel of its 480 x 270, in three takes. 1 the diamond ring and a thin pearly ring;
// 2 the corona's streamers, prominences and Baily's beads; 3 a thin ring, the sky deeper.
// Why: docs/why/LocalLifeTakes.md#eclipse

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform int take = 1;
// the sun and the moon in the sky's px, and their radii
uniform vec2 sun = vec2(-99.0);
uniform float sun_r = 6.0;
uniform vec2 moon = vec2(-99.0);
uniform float moon_r = 7.0;
// the share of the sun covered; totality (eased); the sky's dimming
uniform float cover = 0.0;
uniform float tot = 0.0;
uniform float dim = 0.0;
// the world you orbit (left to its own light)
uniform vec2 world_c = vec2(-999.0);
uniform float world_r = 0.0;
// the diamond ring's bead and its strength
uniform vec2 ring_at = vec2(-99.0);
uniform float ring_k = 0.0;
// how many stars are out (0-1)
uniform float stars_k = 0.0;
// the corona's long axis (radians), a seed, the star's colour
uniform float eq = 0.0;
uniform float seed = 0.0;
uniform vec3 tint = vec3(1.0);

const vec3 PEARL = vec3(0.93, 0.95, 1.0);
const vec3 PINK = vec3(1.0, 0.36, 0.48);
const vec3 NIGHT = vec3(0.035, 0.04, 0.055);
const vec3 SHINE = vec3(0.075, 0.085, 0.11);

// h21 lines up in columns at this rate; the stars take their own hash
float h_star(vec2 p) {
	return fract(sin(dot(p + seed, vec2(12.9898, 78.233))) * 43758.5453);
}

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed * 0.013);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// 4 x 4 ordered dither, 0-1
float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

// The moon's edge dips into valleys a block deep (take 2: Baily's beads shine through them).
float valley(float a) {
	float k = floor((a + 3.1416) / 6.2832 * 48.0);
	return h21(vec2(k, 7.0)) < 0.3 ? 0.9 : 0.0;
}

// The corona round the moon at `p`, 0-1, as each take draws it.
float corona(vec2 p, float rm) {
	float r = rm - moon_r;
	if (take != 2) {
		// a thin pearly ring, a block or two, its outer step broken
		float I = r < 1.0 ? 1.0 : (r < 2.0 ? 0.6 : 0.0);
		if (take == 1 && r >= 2.0 && r < 4.0 && bayer(p) < 0.35) I = 0.35;
		if (take == 3 && r >= 1.0) I = (r < 2.0 && bayer(p) < 0.5) ? 0.45 : 0.0;
		return I;
	}
	// streamers along the equator, tapering to points; brushes at the poles
	float rn = r / sun_r;
	float th = atan(p.y - moon.y, p.x - moon.x);
	float base = exp(-rn * 2.8);
	float len = 3.4;
	float w = 0.5 * max(0.0, 1.0 - rn / len);
	float s1 = max(0.0, 1.0 - abs(sin(th - eq)) / max(w, 0.001)) * (1.0 - rn / len);
	float len2 = 2.0;
	float w2 = 0.32 * max(0.0, 1.0 - rn / len2);
	float s2 = max(0.0, 1.0 - abs(sin(th - eq - 1.05)) / max(w2, 0.001)) * max(0.0, 1.0 - rn / len2);
	float brush = (fract(th * 30.0 / 6.2832 + seed) < 0.3 && abs(cos(th - eq)) < 0.38 && rn < 1.1) ? 0.4 * (1.0 - rn / 1.1) : 0.0;
	float I = 0.9 * base + 0.55 * s1 + 0.4 * s2 + brush;
	return clamp(floor(I * 4.0 + bayer(p)) / 4.0, 0.0, 1.0);
}

// Pink prominences at the limb, three of them (take 2).
bool prominence(vec2 p, float rm) {
	float r = rm - moon_r;
	if (r < -0.5 || r > 1.8) return false;
	float th = atan(p.y - moon.y, p.x - moon.x);
	for (int k = 0; k < 3; k++) {
		float a = h21(vec2(float(k), 3.0)) * 6.2832;
		float d = abs(mod(th - a + 3.1416, 6.2832) - 3.1416) * moon_r;
		if (d < (k == 0 ? 1.6 : 1.0) && r < (k == 0 ? 1.8 : 1.0)) return true;
	}
	return false;
}

vec3 lit_sky(vec2 px, vec3 c, float rm, float rs, bool in_world) {
	bool sun_px = rs < sun_r + 0.5;
	if (sun_px && rm < moon_r + 1.0 && cover > 0.9) {
		// the last of the sun at the moon's edge burns white
		c = mix(c, vec3(1.0), 0.7);
	}
	if (!in_world && !sun_px) {
		// the sky dims, and close round the sun its own glare goes
		float near = tot * 0.8 * (1.0 - smoothstep(sun_r * 2.0, sun_r * 5.0, rs));
		// in four flat bands, not dithered: a dither reads as dots on the dark sky
		near = floor(near * 4.0) / 4.0;
		c *= 1.0 - clamp(dim + near, 0.0, 0.92);
		c = mix(c, c * vec3(0.78, 0.84, 1.12), clamp(dim * 1.4, 0.0, 1.0));
		// stars come out where the sky is dark, one by one
		if (stars_k > 0.0 && rs > sun_r * 5.0 && dot(c, vec3(0.3, 0.59, 0.11)) < 0.1 && h_star(px) < 0.003) {
			float h2 = h21(px + 17.0);
			if (h2 < stars_k) {
				float lv = h2 < 0.3 ? 0.85 : (h2 < 0.7 ? 0.6 : 0.4);
				float hc = h21(px + 5.0);
				vec3 sc = hc < 0.3 ? vec3(0.75, 0.85, 1.0) : (hc > 0.85 ? vec3(1.0, 0.88, 0.7) : vec3(0.95));
				c = max(c, sc * lv);
			}
		}
	}
	if (!in_world && tot > 0.0 && rm >= moon_r) {
		vec3 pearl = mix(PEARL, tint, 0.15);
		c = mix(c, pearl, corona(px, rm) * tot);
		if (take == 2 && prominence(px, rm)) c = mix(c, PINK, tot);
	}
	if (ring_k > 0.0) {
		// the diamond ring: a bead, and (take 1) a cross of light from it in steps
		vec2 d = abs(px - ring_at);
		float arm = take == 1 ? floor(2.0 + 5.0 * ring_k) : 1.0;
		float I = 0.0;
		if (d.x + d.y < 1.5) I = 1.0;
		else if ((d.x < 0.5 && d.y <= arm) || (d.y < 0.5 && d.x <= arm)) I = 1.0 - floor(max(d.x, d.y) - 1.0) / arm;
		c = mix(c, vec3(1.0, 0.99, 0.95), clamp(I, 0.0, 1.0) * ring_k);
	}
	return c;
}

void fragment() {
	vec2 px = floor(UV * vec2(480.0, 270.0)) + 0.5;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec2 dm = px - moon;
	float rm = length(dm);
	float rs = length(px - sun);
	bool in_world = length(px - world_c) < world_r + 1.0;
	float edge = moon_r - (take == 2 && cover > 0.9 ? valley(atan(dm.y, dm.x)) : 0.0);
	if (rm < edge) {
		// its night side, a crescent of light off the world on the side toward it
		vec2 tw = normalize(world_c - moon);
		bool shine = dot(dm / moon_r, tw) > 0.55 && rm > moon_r * 0.6;
		COLOR = vec4(shine ? SHINE : NIGHT, 1.0);
	} else {
		COLOR = vec4(lit_sky(px, c, rm, rs, in_world), 1.0);
	}
}
