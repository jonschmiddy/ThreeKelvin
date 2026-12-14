shader_type canvas_item;
render_mode unshaded, blend_mix;

// ONE'S WORLD SHADOWS ON THE MAP'S GAS (round 2, Dec 14; `OneShadow`): drawn over
// the paint and under the suns and worlds, so it lands only on what is behind a
// world from its light -- the lit gas and dust -- and never on a world, a sun or
// anything in front. Each caster's shadow is its sphere's cylinder seen on the
// screen: as wide as its disc, as long as the cylinder's length foreshortened by
// the plane's tilt. Its gas multiplied in flat steps, as ONE's one light is.
// Why: docs/why/OneShadow.md#world-shadows

#include "res://shaders/one_shadow.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
// each caster: x, y on the screen as drawn, its drawn radius, its shadow's length
// on the screen; its rings' outer edge in its radii (0: none)
uniform vec4 bodies[24];
uniform float rings[24];
uniform int n_bodies = 0;
uniform vec2 star_at = vec2(480.0, 270.0);
uniform vec2 cast_from[24];
uniform bool per_body = false;
// how much brighter take 3's lit rim leaves the gas
const float RIM_LIFT = 0.8;

float bay2(vec2 q) {
	int x = int(mod(q.x, 2.0)), y = int(mod(q.y, 2.0));
	return (x == 0 ? (y == 0 ? 0.0 : 2.0) : (y == 0 ? 3.0 : 1.0)) / 4.0 + 0.125;
}

void fragment() {
	vec4 below = texture(screen_tex, SCREEN_UV);
	// (the half-size picture: a pixel here is a 2x2 block of the map)
	vec2 gp = floor(SCREEN_UV / SCREEN_PIXEL_SIZE);
	vec2 px = (gp + 0.5) * 2.0;
	float bay = bay2(gp);
	float k = 1.0;
	float lift = 0.0;
	for (int i = 0; i < 24; i++) {
		if (i >= n_bodies) {
			break;
		}
		vec4 b = bodies[i];
		vec2 away = b.xy - (per_body ? cast_from[i] : star_at);
		if (length(away) < 0.5) {
			continue;
		}
		vec2 u = normalize(away);
		vec2 d = px - b.xy;
		float s = dot(d, u);
		float w = abs(d.x * u.y - d.y * u.x);
		float rim;
		float dk = sh_shape(s, w, b.z, b.w, bay, rim);
		if (rings[i] > 0.0 && dk <= 0.0) {
			// its rings' shadow: a fainter wedge as wide as their outer edge
			float rr;
			dk = 0.5 * sh_shape(s, w, b.z * rings[i], b.w * 0.7, bay, rr);
		}
		k *= 1.0 - dk;
		lift = max(lift, rim);
	}
	// (the rim lifts only gas the key keeps: on the void it would set the field's
	// stars a line of the picture's own void)
	float keep = step(0.05, dot(below.rgb, vec3(0.299, 0.587, 0.114)));
	float lit = k < 0.999 ? k : 1.0 + keep * RIM_LIFT * ceil(lift * 2.0) / 2.0;
	COLOR = vec4(below.rgb * lit, 1.0);
}
