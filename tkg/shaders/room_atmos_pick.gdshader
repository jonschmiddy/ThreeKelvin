shader_type canvas_item;
render_mode unshaded, blend_add;

// THE ROOMS' AIR, light on your pick (RoomAtmos): the ship pointed at gets a soft light from above, its own
// colours lit (light on paint), strongest at its top and gone by its belly, stepped in thirds with the dither
// only on a step's seam. Drawn from the set's caster (its hull, guns and posts), only on the hull's rows.
// Why: docs/why/RoomAtmos.md#light-on-your-pick

uniform float k = 0.0;
// the hull's top and bottom rows in the frame
uniform vec2 rows = vec2(0.0, 1.0);
uniform vec3 tint = vec3(1.0);

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

varying vec2 fp;

void vertex() {
	fp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = floor(fp);
	if (c.a < 0.5 || k <= 0.0 || p.y < rows.x || p.y > rows.y) {
		discard;
	}
	float u = (p.y - rows.x) / max(1.0, rows.y - rows.x);
	float l = pow(1.0 - u, 1.3) * k;
	ivec2 b = ivec2(mod(p, 4.0));
	float s = clamp(l, 0.0, 1.0) * 3.0;
	float f = floor(s);
	float w = clamp((s - f - 0.36) / 0.28, 0.0, 1.0);
	l = (f + (w > BAYER[b.y * 4 + b.x] / 16.0 ? 1.0 : 0.0)) / 3.0;
	if (l <= 0.0) {
		discard;
	}
	COLOR = vec4(c.rgb * tint * l * 0.5, 1.0);
}
