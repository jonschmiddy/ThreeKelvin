shader_type canvas_item;
render_mode unshaded;

// THE LIGHT GOES AS THE MOON COVERS THE SUN (`LocalLifeOrbit`, `LocalEclipse.dark_of`; Jon, Dec 16: "The sky
// should darken? Like in smooth steps."): LOCAL's finished sky read back once and darkened by `dark`, already
// stepped. The lit faces of the world and its moons go most, by how square they face the sun (their night
// sides keep what they have); the rest of the sky goes toward the void, its stars kept; the sun's own disc
// is left. A block a pixel of the sky's 480 x 270. Why: docs/why/LocalEclipse.md#the-light-goes

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
// 0 (no eclipse) to 1 (totality), in held steps
uniform float dark = 0.0;
// the world you orbit and its moons (centre, radius, sky px), nearest you first, all lit along `light`
uniform vec3 bodies[8];
uniform int n_bodies = 0;
uniform vec3 light = vec3(-0.8, -0.3, 0.5);
// the sun (left as it is: it is the light)
uniform vec2 sun = vec2(-99.0);
uniform float sun_r = 6.0;
// how much of a lit face's light and of the sky's glow is left in totality
uniform float lit_low = 0.48;
uniform float sky_low = 0.5;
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

// how square the face of the body at `b` (centre, radius) faces the sun at `p`: -1 off it
float face(vec2 p, vec3 b) {
	vec2 q = (p - b.xy) / max(b.z, 0.5);
	float q2 = dot(q, q);
	if (q2 >= 1.0) return -1.0;
	vec3 n = vec3(q, sqrt(1.0 - q2));
	return smoothstep(-0.3, 0.1, dot(n, normalize(light)));
}

void fragment() {
	vec2 px = floor(SCREEN_UV * vec2(480.0, 270.0)) + 0.5;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	if (dark > 0.0 && length(px - sun) > sun_r + 0.5) {
		float f = -1.0;
		for (int i = 0; i < 8; i++) {
			if (i < n_bodies && f < 0.0) f = face(px, bodies[i]);
		}
		vec3 tone = mix(vec3(1.0), cold, dark);
		if (f >= 0.0) {
			// a lit face: its sunlight goes, its night side keeps its own (city lights, the shadow)
			c *= mix(1.0, lit_low, dark * f) * mix(vec3(1.0), tone, f);
		} else {
			// the sky: its glow goes toward the void; a star, a block well over its neighbours, stays
			float nb = 0.25 * (lum(at(px + vec2(1.0, 0.0))) + lum(at(px - vec2(1.0, 0.0)))
				+ lum(at(px + vec2(0.0, 1.0))) + lum(at(px - vec2(0.0, 1.0))));
			if (lum(c) - nb < 0.1) {
				c = void_c + (c - void_c) * mix(1.0, sky_low, dark) * tone;
			}
		}
	}
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
