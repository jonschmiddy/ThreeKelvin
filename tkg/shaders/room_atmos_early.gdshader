shader_type canvas_item;
render_mode unshaded;

// THE ROOMS' AIR, first (RoomAtmos): drawn straight after the room's picture, before any life or stand, so
// the screen it reads holds the bare room and nothing else. Two things only read it:
//   the heat shimmer: over a furnace, a lamp's hot housing or a burning weld, a pixel takes its neighbour
//   a whole pixel across where a rising wave clears the dial (only bare air: nothing standing is drawn yet);
//   the brushed deck: under the wall's foot, the wall mirrored, dim, rough and gone within a few rows.
// Why: docs/why/RoomAtmos.md#the-early-pass

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float foot = 207.0;
// the brushed deck: strength, rows it lasts, the deck's colour
uniform float metal = 0.0;
uniform float metal_rows = 16.0;
uniform vec3 tint = vec3(0.6);
// the shimmer's dial (0..1) and the room clock
uniform float shimmer = 0.0;
uniform float t = 0.0;
// heat: x, y, w, h, each
uniform vec4 heat[12];
uniform int n_heat = 0;

varying vec2 fp;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void vertex() {
	fp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash1(float n) {
	return fract(sin(n * 12.9898 + 78.233) * 43758.5453);
}

vec3 at(vec2 p) {
	return texture(screen, (clamp(p, vec2(0.5), vec2(959.5, 539.5))) / vec2(960.0, 540.0)).rgb;
}

// the wave's whole-pixel shift at p: -1, 0 or 1
float shift_at(vec2 p) {
	float amp = 0.0;
	for (int i = 0; i < 12; i++) {
		if (i >= n_heat) {
			break;
		}
		vec4 r = heat[i];
		float cx = r.x + r.z * 0.5;
		float across = 1.0 - smoothstep(r.z * 0.25, r.z * 0.6, abs(p.x - cx));
		float up = smoothstep(r.y - 6.0, r.y + 6.0, p.y) * (1.0 - smoothstep(r.y + r.w - 4.0, r.y + r.w + 2.0, p.y));
		float rise = 0.35 + 0.65 * smoothstep(r.y, r.y + r.w, p.y);
		amp = max(amp, across * up * rise);
	}
	if (amp <= 0.0) {
		return 0.0;
	}
	// waves rising two a second, a crest every 7 rows, wavering across; the field changes 12 times a second
	float tq = floor(t * 12.0) / 12.0;
	float wob = sin(p.x / 6.0 + hash1(floor(p.x / 9.0)) * 6.28) * 1.7;
	float v = sin(6.2832 * (2.0 * tq + p.y / 7.0) + wob) * amp * 3.0;
	float lv = clamp(round(v), -3.0, 3.0);
	float thr = clamp(ceil((1.0 - shimmer) * 3.0 + 0.001), 1.0, 3.0);
	return abs(lv) >= thr ? sign(lv) : 0.0;
}

void fragment() {
	vec2 p = floor(fp) + 0.5;
	vec3 o = at(p);
	if (shimmer > 0.0) {
		float s = shift_at(p);
		if (s != 0.0) {
			o = at(p + vec2(s, 0.0));
		}
	}
	float dy = p.y - foot;
	if (metal > 0.0 && dy > 0.0 && dy < metal_rows) {
		// a row's grain: brushed streaks, each row its own sideways slip and sheen
		float row = floor(p.y);
		float slip = floor(hash1(row) * 3.0) - 1.0;
		float grain = 0.65 + 0.35 * hash1(row + 91.0);
		vec2 q = vec2(p.x + slip, foot - dy + 1.0);
		vec3 r = (at(q + vec2(-1.0, 0.0)) + 2.0 * at(q) + at(q + vec2(1.0, 0.0))) * 0.25;
		float k = pow(1.0 - dy / metal_rows, 2.0) * grain;
		ivec2 b = ivec2(mod(floor(p), 4.0));
		float s6 = clamp(k, 0.0, 1.0) * 6.0;
		float f = floor(s6);
		float u = clamp((s6 - f - 0.36) / 0.28, 0.0, 1.0);
		k = (f + (u > BAYER[b.y * 4 + b.x] / 16.0 ? 1.0 : 0.0)) / 6.0;
		o += r * tint * k * metal;
	}
	COLOR = vec4(o, 1.0);
}
