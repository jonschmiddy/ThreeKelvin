shader_type canvas_item;
render_mode unshaded;

// THE FRONT DOOR'S HOVER: everything under this rect goes soft and a little
// dark, but the ship pointed at stays as the room drew it: its own pixels and
// whatever stands in front of them, a crew member on a ladder included
// (`YardFront`, Jon, Dec 10: "the people get covered up"). A box blur of
// `radius` game pixels (`zoom` game pixels to a screen pixel), its strength `k`
// from 0 (off) to 1; the mockup's BoxBlur(1.8) and 13% dimming. `focus` is the
// ship's silhouette (its hull and guns, alpha), laid over `focus_rect` in this
// rect's own pixels (`frame`).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D focus : filter_nearest;
uniform vec4 focus_rect = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec2 frame = vec2(960.0, 540.0);
uniform float k = 0.0;
uniform float radius = 1.8;
uniform float zoom = 1.0;

void fragment() {
	vec2 at = UV * frame;
	vec2 q = (at - focus_rect.xy) / max(focus_rect.zw, vec2(1.0));
	if (focus_rect.z > 0.0 && q.x >= 0.0 && q.y >= 0.0 && q.x < 1.0 && q.y < 1.0 && texture(focus, q).a >= 0.5) {
		COLOR = vec4(texture(screen_tex, SCREEN_UV).rgb, 1.0);
	} else {
		vec2 px = SCREEN_PIXEL_SIZE * zoom;
		float r = radius * k;
		vec3 acc = vec3(0.0);
		for (int i = -2; i <= 2; i++) {
			for (int j = -2; j <= 2; j++) {
				vec2 o = vec2(float(i), float(j)) * (r * 0.5) * px;
				acc += texture(screen_tex, SCREEN_UV + o).rgb;
			}
		}
		COLOR = vec4(acc / 25.0 * (1.0 - 0.13 * k), 1.0);
	}
}
