shader_type canvas_item;
render_mode unshaded;

// THE LIGHT GOES AS THE MOON COVERS THE SUN (`LocalLifeOrbit`, `LocalEclipse.dark_of`; Jon, Dec 16: "The sky
// should darken?", then "darker", "have the stars come out a bit more", "smoother.. not so stepped"):
// LOCAL's finished sky read back once and darkened by `dark`, a smooth ramp. The world and its moons go down
// a curve that takes the bright day side down most and the night side less, never one past the other;
// the rest of the sky goes toward the void and its stars come out; the sun's own disc, city lights,
// beacons and glints are left. A block a pixel of the sky's 480 x 270.
// Why: docs/why/LocalEclipse.md#the-light-goes

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
// 0 (no eclipse) to 1 (totality)
uniform float dark = 0.0;
// the world you orbit and its moons (centre, radius, sky px)
uniform vec3 bodies[8];
uniform int n_bodies = 0;
// the sun (left as it is: it is the light)
uniform vec2 sun = vec2(-99.0);
uniform float sun_r = 6.0;
// a body in totality, set from `LocalEclipse.KNEE`, `LOW_K`, `LIT_K` (`body_light`): light up to `knee`
// kept at `low_k` (the night side), past it at `lit_k` (the day side), one rising curve
uniform float knee = 0.1;
uniform float low_k = 0.6;
uniform float lit_k = 0.2;
// the sky's glow left in totality, and how much brighter a star comes out
uniform float sky_low = 0.4;
uniform float star_up = 1.1;
// B's void (#070a12): the sky goes toward it, not to black
uniform vec3 void_c = vec3(0.027451, 0.039216, 0.070588);
// totality's light leans a little cold (no blue sky in space: the corona's pearl)
uniform vec3 cold = vec3(0.92, 0.96, 1.08);

float lum(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

vec3 at(vec2 p) {
	return texture(screen_tex, p / vec2(480.0, 270.0)).rgb;
}

bool on_body(vec2 p) {
	for (int i = 0; i < 8; i++) {
		if (i < n_bodies && length(p - bodies[i].xy) < bodies[i].z) return true;
	}
	return false;
}

// a body's light in totality: rising everywhere, steep up to the knee and shallow past it
float body_curve(float x) {
	return x <= knee ? x * low_k : knee * low_k + (x - knee) * lit_k;
}

void fragment() {
	vec2 px = floor(SCREEN_UV * vec2(480.0, 270.0)) + 0.5;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	if (dark > 0.0 && length(px - sun) > sun_r + 0.5) {
		// a point of light: over all eight neighbours but one (a star a block or two across; an edge, a
		// line or a checkered ring has two or more as bright)
		vec3 n4 = vec3(0.0);
		float m1 = 0.0;
		float m2 = 0.0;
		float l = lum(c);
		int near_as = 0;
		for (int k = 0; k < 8; k++) {
			vec2 o = vec2(float(k == 0 || k == 4 || k == 5) - float(k == 1 || k == 6 || k == 7),
				float(k == 2 || k == 4 || k == 6) - float(k == 3 || k == 5 || k == 7));
			vec3 q = at(px + o);
			if (k < 4) n4 += 0.25 * q;
			float lq = lum(q);
			m2 = max(m2, min(m1, lq));
			m1 = max(m1, lq);
			near_as += lq > 0.7 * l ? 1 : 0;
		}
		bool point = l - m2 > 0.03;
		vec3 tone = mix(vec3(1.0), cold, dark);
		if (on_body(px)) {
			// its lights stay (city lights: bright, warm, two neighbours at most nearly as bright; an edge has
			// three or more, the ground is not so coloured); the rest goes down the curve
			float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
			if (!(l > 0.25 && sat > 0.3 && near_as <= 2)) {
				float x = max(l, 1e-4);
				c *= mix(1.0, body_curve(x) / x, dark) * tone;
			}
		} else {
			// the sky's glow goes toward the void
			vec3 sky = void_c + (c - void_c) * mix(1.0, sky_low, dark) * tone;
			if (point) {
				// a star comes out; beacons (coloured) and glints (bright) stay as they are; a faint dither
				// block of the glow, or one in the sun's glare, goes with the sky
				float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
				float clear = smoothstep(0.04, 0.1, l - m2) * smoothstep(sun_r * 3.0, sun_r * 6.0, length(px - sun));
				float k = star_up * dark * (1.0 - smoothstep(0.45, 0.75, l)) * (1.0 - smoothstep(0.25, 0.45, sat));
				sky = mix(sky, c + (c - n4) * k, clear);
			}
			c = sky;
		}
	}
	COLOR = vec4(clamp(c, vec3(0.0), vec3(1.0)), 1.0);
}
