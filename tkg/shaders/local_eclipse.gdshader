shader_type canvas_item;
render_mode unshaded;

// THE MOON OVER THE SUN (`LocalLifeOrbit`, `LocalEclipse`; Jon's pick, the corona): drawn over LOCAL's
// finished sky round the sun while the system's own moon crosses it, a block a pixel of the sky's
// 480 x 270. The moon's disc is its own, drawn where it is; this darkens it to its night side, takes the
// sun's glare away in totality and draws the corona, pink prominences and Baily's beads.
// Why: docs/why/LocalEclipse.md#the-corona

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
// the sun and the moon in the sky's px (the moon's true place, between blocks), and their radii
uniform vec2 sun = vec2(-99.0);
uniform float sun_r = 6.0;
uniform vec2 moon = vec2(-99.0);
uniform float moon_r = 7.0;
// the share of the sun covered; totality (eased); how much the moon shows as a silhouette
uniform float cover = 0.0;
uniform float tot = 0.0;
uniform float near_k = 0.0;
// the world you orbit, for the moon's earthshine
uniform vec2 world_c = vec2(-999.0);
// how far the sun's glare reaches (sky px): its far sky is read just past it
uniform float glare_r = 40.0;
// the diamond ring's bead and its strength
uniform vec2 ring_at = vec2(-99.0);
uniform float ring_k = 0.0;
// the corona's long axis (radians), a seed, the star's colour
uniform float eq = 0.0;
uniform float seed = 0.0;
uniform vec3 tint = vec3(1.0);
// BEFORE AND AFTER (Jon, Dec 16: "the black outline around the moon before and after it crosses is ...
// weird"): how much this draws the moon's own look as it nears the sun (0..1), and the light its thin
// crescent is lit by (screen x, y, z toward you: from the sun, behind it). Why: docs/why/LocalEclipse.md#near-the-sun
uniform float look_k = 0.0;
uniform vec3 moon_light = vec3(0.0, 0.0, -1.0);

const vec3 PEARL = vec3(0.93, 0.95, 1.0);
const vec3 PINK = vec3(1.0, 0.36, 0.48);
const vec3 BEAD = vec3(1.0, 0.98, 0.9);
const vec3 NIGHT = vec3(0.035, 0.04, 0.055);
const vec3 SHINE = vec3(0.075, 0.085, 0.11);
// its night side before it reaches the sun, as the other moons' night sides; with the world's light on it;
// its crescent
const vec3 TONE = vec3(0.115, 0.13, 0.18);
const vec3 TONE_SHINE = vec3(0.15, 0.17, 0.22);
const vec3 CRESCENT = vec3(0.7, 0.71, 0.72);
const vec3 CRESCENT_HI = vec3(1.0, 0.98, 0.94);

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

// The moon's edge dips into valleys a block deep: Baily's beads shine through them.
float valley(float a) {
	float k = floor((a + 3.1416) / 6.2832 * 48.0);
	return h21(vec2(k, 7.0)) < 0.3 ? 0.9 : 0.0;
}

float lum(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

vec3 at_sky(vec2 p) {
	return texture(screen_tex, p / vec2(480.0, 270.0)).rgb;
}

// The sky's mean colour on a ring `r` round the sun, leaving out the moon.
vec3 ring_mean(float r) {
	vec3 acc = vec3(0.0);
	float n = 0.0;
	for (int k = 0; k < 12; k++) {
		float a = float(k) * 0.5236 + 0.26;
		vec2 p = floor(sun + r * vec2(cos(a), sin(a))) + 0.5;
		if (length(p - moon) < moon_r + 1.0) continue;
		acc += at_sky(p);
		n += 1.0;
	}
	return n > 0.0 ? acc / n : vec3(0.0);
}

// The corona's light at `p` (outside the moon), 0-1: a thin bright ring at the limb, long streamers along
// the sun's equator tapering to points, short brushes at its poles.
float corona_at(vec2 p) {
	float r = length(p - moon) - moon_r;
	if (r < 0.0) return 0.0;
	float rn = r / sun_r;
	float th = atan(p.y - moon.y, p.x - moon.x);
	float inner = r < 1.3 ? 1.0 : 0.0;
	float base = exp(-rn * 2.8);
	float len = 3.4;
	float w = 0.5 * max(0.0, 1.0 - rn / len);
	float s1 = max(0.0, 1.0 - abs(sin(th - eq)) / max(w, 0.001)) * (1.0 - rn / len);
	float len2 = 2.0;
	float w2 = 0.32 * max(0.0, 1.0 - rn / len2);
	float s2 = max(0.0, 1.0 - abs(sin(th - eq - 1.05)) / max(w2, 0.001)) * max(0.0, 1.0 - rn / len2);
	float brush = (fract(th * 30.0 / 6.2832 + seed) < 0.3 && abs(cos(th - eq)) < 0.38 && rn < 1.1) ? 0.4 * (1.0 - rn / 1.1) : 0.0;
	return max(inner, clamp(0.9 * base + 0.55 * s1 + 0.4 * s2 + brush, 0.0, 1.0));
}

// Pink prominences at the limb, three of them.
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

void fragment() {
	vec2 px = floor(SCREEN_UV * vec2(480.0, 270.0)) + 0.5;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec2 dm = px - moon;
	float rm = length(dm);
	float rs = length(px - sun);
	if (tot > 0.0 && rs > moon_r && rs < glare_r) {
		// the sun's glare goes in totality: what of this ring's light is more than the far sky's
		vec3 ring = ring_mean(rs);
		vec3 far = ring_mean(glare_r);
		float lr = dot(ring, vec3(0.3, 0.59, 0.11));
		float share = lr > 0.001 ? clamp((lr - dot(far, vec3(0.3, 0.59, 0.11))) / lr, 0.0, 1.0) : 0.0;
		c = mix(c, far, share * tot);
	}
	if (rm < moon_r) {
		// its night side, a crescent of light off the world on the side toward it: the other moons' night
		// tone on its way in, going down to a silhouette as it covers the sun (black by 60% covered)
		vec2 tw = normalize(world_c - moon);
		bool shine = dot(dm / moon_r, tw) > 0.55 && rm > moon_r * 0.6;
		float deep = smoothstep(0.0, 0.6, cover);
		vec3 night = mix(shine ? TONE_SHINE : TONE, shine ? SHINE : NIGHT, deep);
		// its thin crescent on the side toward the sun, gone at first contact
		vec2 q = dm / moon_r;
		vec3 n = vec3(q, sqrt(max(0.0, 1.0 - dot(q, q))));
		if (cover <= 0.0 && dot(n, moon_light) > 0.0) {
			// whiter against a bright sky (RADIANT's glow round the sun), so it still shows
			float bg = lum(at_sky(moon + normalize(dm) * (moon_r + 2.0)));
			night = mix(CRESCENT, CRESCENT_HI, smoothstep(0.25, 0.55, bg)) * mix(vec3(1.0), tint, 0.3);
		}
		if (cover > 0.85 && tot < 1.0 && rs < sun_r && rm > moon_r - valley(atan(dm.y, dm.x))) {
			// Baily's beads: the last of the sun through the valleys of the moon's edge
			night = BEAD;
		}
		c = mix(c, night, max(near_k, look_k));
	} else if (look_k > 0.0 && rm < moon_r + 1.5 && (cover <= 0.0 || rs > sun_r + 0.5)) {
		// no dark ring round it, on its way in, across the sun and on its way out: a block of its outline
		// darker than the sky past it is that sky (not in totality, where the corona's ring is there)
		vec3 past = at_sky(px + normalize(dm));
		if (lum(c) < lum(past) - 0.02) c = mix(c, past, look_k * (1.0 - tot));
	} else if (rs < sun_r + 0.5 && rm < moon_r + 1.0 && cover > 0.9) {
		// the last of the sun at the moon's edge burns white
		c = mix(c, vec3(1.0), 0.7);
	}
	if (tot > 0.0 && rm >= moon_r) {
		// the corona, its four quarter-blocks averaged so the ring reads round, in six steps
		float I = 0.25 * (corona_at(px + vec2(-0.25, -0.25)) + corona_at(px + vec2(0.25, -0.25))
			+ corona_at(px + vec2(-0.25, 0.25)) + corona_at(px + vec2(0.25, 0.25)));
		float steps = I > 0.45 ? floor(I * 6.0 + 0.5) / 6.0 : floor(I * 6.0 + bayer(px)) / 6.0;
		c = mix(c, mix(PEARL, tint, 0.15), clamp(steps, 0.0, 1.0) * tot);
		if (prominence(px, rm)) c = mix(c, PINK, tot);
	}
	if (ring_k > 0.0) {
		// the diamond ring: a bead of the sun's last light and a short cross from it
		vec2 d = abs(px - ring_at);
		float I = 0.0;
		if (d.x + d.y < 1.5) I = 1.0;
		else if ((d.x < 0.5 && d.y <= 2.0) || (d.y < 0.5 && d.x <= 2.0)) I = 0.5;
		c = mix(c, BEAD, clamp(I, 0.0, 1.0) * ring_k);
	}
	COLOR = vec4(c, 1.0);
}
