shader_type canvas_item;
render_mode unshaded, blend_add;

// THE ROOMS' AIR, an arc's flash on the hulls (RoomAtmos): round each burning weld, the hull's own colours lit
// blue-white, falling off over 40 px, at the arc's flicker this frame, stepped in thirds. Drawn from the set's
// caster where it stands.
// Why: docs/why/RoomAtmos.md#round-2

uniform int mode = 0;
uniform float k = 1.0;
// x, y of each arc, its deck row, its level this frame
uniform vec4 arcs[4];
uniform int n_arcs = 0;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

varying vec2 fp;

void vertex() {
	fp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = floor(fp) + 0.5;
	if (c.a < 0.5 || n_arcs == 0) {
		discard;
	}
	float l = 0.0;
	for (int i = 0; i < 4; i++) {
		if (i >= n_arcs) {
			break;
		}
		float d = length(p - arcs[i].xy);
		l = max(l, arcs[i].w * pow(clamp(1.0 - d / 40.0, 0.0, 1.0), 1.5));
	}
	ivec2 b = ivec2(mod(floor(p), 4.0));
	float s = clamp(l, 0.0, 1.0) * 3.0;
	float f = floor(s);
	float w = clamp((s - f - 0.36) / 0.28, 0.0, 1.0);
	l = (f + (w > BAYER[b.y * 4 + b.x] / 16.0 ? 1.0 : 0.0)) / 3.0;
	if (l <= 0.0) {
		discard;
	}
	COLOR = vec4(c.rgb * vec3(0.75, 0.88, 1.15) * l * 0.55, 1.0);
}
