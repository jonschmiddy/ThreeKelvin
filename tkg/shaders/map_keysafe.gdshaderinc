// THE SKY THE KEY WILL SHOW, for a mark drawn inside the map's picture: the
// picture under it where the key keeps that, the field (`NavField.picture`, a
// 2 px block a texel, its top-left at `field_at`) where the key lets it
// through. A mark written whole over that sky survives the key on any sky.
// Why: docs/why/SystemMapScreen.md#grid-takes

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D field_tex : filter_nearest;
uniform vec2 field_at = vec2(0.0);
uniform bool field_on = false;
// `nav_key.gdshader`'s band, as it keys the map's picture
const float KEY_LO = 0.046;
const float KEY_HI = 0.085;
const float KEY_DARK = 0.018;
const float KEY_DARK_W = 0.010;
// how much more a mark shows on the brightest sky than on the void
const float A_GAIN = 2.2;

float key_lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// how much of the picture the key keeps at this colour
float key_keeps(vec3 c) {
	float l = key_lum(c);
	return max(smoothstep(KEY_LO, KEY_HI, l), 1.0 - smoothstep(KEY_DARK - KEY_DARK_W, KEY_DARK, l));
}

// the field at a pixel of the map's picture, or `dflt` with no field
vec3 key_field(vec2 fc, vec3 dflt) {
	if (!field_on) {
		return dflt;
	}
	ivec2 fp = clamp(ivec2(floor((fc - field_at) / 2.0)), ivec2(0), textureSize(field_tex, 0) - 1);
	return texelFetch(field_tex, fp, 0).rgb;
}

// what the key will show at this pixel (`fc`, the picture's px; `suv`, its screen uv)
vec3 key_sky(vec2 fc, vec2 suv) {
	vec3 below = texture(screen_tex, suv).rgb;
	return mix(key_field(fc, below), below, key_keeps(below));
}

// a mark of colour `col` and strength `a` over that sky, stronger where it is bright, written whole
vec4 key_over(vec3 sky, vec3 col, float a) {
	float g = 1.0 + A_GAIN * smoothstep(0.04, 0.2, key_lum(sky));
	return vec4(mix(sky, col, clamp(a * g, 0.0, 1.0)), 1.0);
}

// THE KEY RUN BACKWARDS (round 2): the colour to write so that, once keyed over
// the field `f`, the screen shows `t` (in brightness). The key keeps a pixel by
// how bright it is, so a faint mark on the void was mostly swapped for the field;
// this finds, by halving, how much further from the field (or how much darker,
// down into the band the key keeps as shadow) the written colour must go.
vec3 key_write(vec3 t, vec3 f) {
	if (key_keeps(t) > 0.999) {
		return t;
	}
	float lt = key_lum(t);
	float lf = key_lum(f);
	bool up = lt >= lf;
	float a = 0.0;
	float b = 1.0;
	for (int i = 0; i < 12; i++) {
		float m = 0.5 * (a + b);
		vec3 p = up ? clamp(f + (1.0 + 39.0 * m) * (t - f), 0.0, 1.0) : t * (1.0 - m);
		float k = key_keeps(p);
		bool low = k * key_lum(p) + (1.0 - k) * lf < lt;
		if (up == low) {
			a = m;
		} else {
			b = m;
		}
	}
	return up ? clamp(f + (1.0 + 39.0 * b) * (t - f), 0.0, 1.0) : t * (1.0 - b);
}

// a mark the key shows as meant on any sky, the void too: colour `col`, strength
// `a`, stronger where the sky is bright
vec4 key_mark(vec2 fc, vec2 suv, vec3 col, float a) {
	vec3 below = texture(screen_tex, suv).rgb;
	vec3 f = key_field(fc, below);
	vec3 sky = mix(f, below, key_keeps(below));
	float g = 1.0 + A_GAIN * smoothstep(0.04, 0.2, key_lum(sky));
	vec3 t = mix(sky, col, clamp(a * g, 0.0, 1.0));
	return vec4(field_on ? key_write(t, f) : t, 1.0);
}
