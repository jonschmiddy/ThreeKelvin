shader_type canvas_item;
render_mode unshaded, blend_add;

// Meltdown's heat on a hull's own pixels (`MeltdownFx`). TEXTURE is the hull's picture: its alpha
// is the mask, its lightness how much light a pixel takes. The level falls in 4x4 Bayer steps
// down the warm ramp, the grain changes with `tick` (about ten a second). Added, never mixed.
// Why: docs/why/MeltdownFx.md#meltdown-takes

uniform float level = 0.0;
// where the heat comes from and how far it has reached, local px; it builds over `soak` px
uniform vec2 origin = vec2(0.0);
uniform float front = 100000.0;
uniform float soak = 24.0;
// 0 round `origin`, 1 a wall along x (`dir` its way), 2 from inside, brightest at `mid`
uniform int shape = 0;
uniform float dir = 1.0;
uniform vec2 mid = vec2(0.0);
uniform vec2 half_size = vec2(40.0, 20.0);
uniform float tick = 0.0;

varying vec2 lp;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec4 s = texture(TEXTURE, UV);
	if (s.a < 0.5) {
		discard;
	}
	vec2 p = floor(lp);
	float d = shape == 1 ? (p.x - origin.x) * dir : length(p - origin);
	float m = clamp((front - d) / soak, 0.0, 1.0);
	vec2 q = (p - mid) / max(half_size, vec2(1.0));
	if (shape == 1) {
		// the side it hit stays hottest
		m *= mix(1.0, 0.45, clamp(q.x * dir * 0.5 + 0.5, 0.0, 1.0));
	} else if (shape == 2) {
		m *= mix(1.0, 0.15, clamp(length(q), 0.0, 1.0));
	}
	float n = grain(floor(p / 2.0) + vec2(tick * 3.1, tick * 1.7));
	float lum = dot(s.rgb, vec3(0.299, 0.587, 0.114));
	float h = level * m * (0.65 + 0.7 * n) * (0.55 + 0.9 * lum);
	float b = BAYER[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))] / 16.0;
	float k = floor(h * 5.0 + b);
	vec3 c = vec3(0.0);
	if (k >= 5.0) {
		c = vec3(1.0, 0.965, 0.886);
	} else if (k >= 4.0) {
		c = vec3(1.0, 0.863, 0.627);
	} else if (k >= 3.0) {
		c = vec3(1.0, 0.651, 0.235);
	} else if (k >= 2.0) {
		c = vec3(0.8, 0.392, 0.11);
	} else if (k >= 1.0) {
		c = vec3(0.588, 0.259, 0.078);
	}
	COLOR = vec4(c * 0.75, 1.0);
}
