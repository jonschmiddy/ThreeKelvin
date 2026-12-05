shader_type canvas_item;
render_mode unshaded, blend_mul;

// THE ROOMS' AIR, light on your pick (RoomAtmos): the ships not pointed at dim a little, a flat step over
// their caster's pixels (hull, guns, posts).
// Why: docs/why/RoomAtmos.md#light-on-your-pick

uniform float k = 0.0;

void fragment() {
	if (texture(TEXTURE, UV).a < 0.5 || k <= 0.0) {
		discard;
	}
	COLOR = vec4(vec3(1.0 - 0.1 * k), 1.0);
}
