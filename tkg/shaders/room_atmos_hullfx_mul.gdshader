shader_type canvas_item;
render_mode unshaded, blend_mul;

// THE ROOMS' AIR, the crane's shadow on the hulls (RoomAtmos): under the crane's load, a hull's top a step darker,
// soft at the load's edges and gone a third of the way down the hull. Drawn from the set's caster.
// Why: docs/why/RoomAtmos.md#round-2

uniform float k = 1.0;
// the load's left and right, its strength, its foot row
uniform vec4 crane = vec4(-99.0, -99.0, 0.0, 0.0);

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

varying vec2 fp;

void vertex() {
	fp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = floor(fp) + 0.5;
	if (c.a < 0.5 || crane.z <= 0.0) {
		discard;
	}
	float across = smoothstep(crane.x - 10.0, crane.x + 4.0, p.x) * (1.0 - smoothstep(crane.y - 4.0, crane.y + 10.0, p.x));
	// a hull's top rows are where the light from above lands; UV.y is down the set's picture
	float down = 1.0 - smoothstep(0.05, 0.4, UV.y);
	float d = across * down * crane.z * 0.35;
	ivec2 b = ivec2(mod(floor(p), 4.0));
	float s = clamp(d, 0.0, 1.0) * 6.0;
	float f = floor(s);
	float w = clamp((s - f - 0.36) / 0.28, 0.0, 1.0);
	d = (f + (w > BAYER[b.y * 4 + b.x] / 16.0 ? 1.0 : 0.0)) / 6.0;
	if (d <= 0.0) {
		discard;
	}
	COLOR = vec4(vec3(1.0 - d), 1.0);
}
