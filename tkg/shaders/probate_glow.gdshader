shader_type canvas_item;
render_mode unshaded;

// Probate's lights. TEXTURE is the hull's light map from ProbateGlow: g which light, b the art's
// own lightness. A light on is a step brighter than drawn (a lens, drawn unlit, well brighter),
// off is darker; each lit pixel takes a colour off the ramp of the hull's own warm colours at
// that lightness, stepped with a 4x4 Bayer dither. Why: docs/why/ProbateGlow.md#hull-lights

uniform sampler2D ramps : filter_nearest;
uniform int ramp_n = 1;
uniform vec2 size = vec2(1.0);
uniform float levels[32];
uniform float lens[32];

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 px = floor(UV * size);
	vec4 d = texture(TEXTURE, (px + 0.5) / size);
	if (d.a < 0.5) {
		discard;
	}
	int i = int(round(d.g * 255.0));
	float on = levels[i];
	// off: 0.55 of drawn; on: a fifth brighter, a lens nearly twice its drawn copper
	float hi = lens[i] > 0.5 ? 1.9 : 1.2;
	float lvl = mix(0.55, hi, on);
	float want = clamp(d.b * lvl, 0.0, 1.0);
	float idx = 0.0;
	float prev = texelFetch(ramps, ivec2(0, 1), 0).r;
	if (want > prev) {
		idx = float(ramp_n - 1);
		for (int k = 1; k < 32; k++) {
			if (k >= ramp_n) {
				break;
			}
			float lk = texelFetch(ramps, ivec2(k, 1), 0).r;
			if (want <= lk) {
				idx = float(k - 1) + (want - prev) / max(lk - prev, 0.0001);
				break;
			}
			prev = lk;
		}
	}
	int lo = int(floor(idx));
	ivec2 q = ivec2(int(mod(px.x, 4.0)), int(mod(px.y, 4.0)));
	float th = (BAYER[q.y * 4 + q.x] + 0.5) / 16.0;
	int pick = clamp(lo + ((idx - float(lo)) > th ? 1 : 0), 0, ramp_n - 1);
	COLOR = vec4(texelFetch(ramps, ivec2(pick, 0), 0).rgb, 1.0);
}
