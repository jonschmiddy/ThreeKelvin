shader_type canvas_item;
render_mode unshaded, blend_mix;

// ONE'S WORLD SHADOWS ON THE MAP'S GAS (Jon's round 2 pick, Dec 14; `OneShadow`): drawn over
// the paint and under the suns and worlds, so it lands only on what is behind a
// world from its light -- the lit gas and dust -- and never on a world, a sun or
// anything in front. Each caster's shadow is its sphere's cylinder seen on the
// screen: as wide as its disc, as long as the cylinder's length foreshortened by
// the plane's tilt. Its gas multiplied in flat steps, as ONE's one light is.
// Why: docs/why/OneShadow.md#world-shadows

#include "res://shaders/one_shadow.gdshaderinc"
// (the picture under it, `screen_tex`, and the field the key lets through, `key_field`)
#include "res://shaders/map_keysafe.gdshaderinc"
#include "res://shaders/chart_kit.gdshaderinc"
#include "res://shaders/one_drift.gdshaderinc"
#include "res://shaders/one_dust.gdshaderinc"
// each caster: x, y on the screen as drawn, its drawn radius, its shadow's length
// on the screen; its rings' outer edge in its radii (0: none)
uniform vec4 bodies[24];
uniform float rings[24];
uniform int n_bodies = 0;
uniform vec2 star_at = vec2(480.0, 270.0);
uniform vec2 cast_from[24];
uniform bool per_body = false;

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
		// (its sides by how much of the block the band covers, so they glide with the world:
		// `hb` the block's half-width across the band. Why: docs/why/OneStyle.md#map-glide)
		float hb = abs(u.x) + abs(u.y);
		float dk = sh_shape(s, 0.0, b.z, b.w, bay) * clamp((b.z - w) / (2.0 * hb) + 0.5, 0.0, 1.0);
		if (rings[i] > 0.0) {
			// its rings' shadow: a fainter band as wide as their outer edge
			float rk = 0.5 * sh_shape(s, 0.0, b.z * rings[i], b.w * 0.7, bay) * clamp((b.z * rings[i] - w) / (2.0 * hb) + 0.5, 0.0, 1.0);
			dk = max(dk, rk);
		}
		k *= 1.0 - dk;
	}
	vec3 dl = dust_light(px, bay);
	if (!dust_on || (k > 0.999 && dot(dl, vec3(1.0)) <= 0.0)) {
		// (where there is no dust and no shadow, the picture as before: the key lets the field through
		// untouched, and the glow never regrades it)
		COLOR = vec4(below.rgb * k, 1.0);
	} else {
		// A CLEAR SKY'S DUST (`one_dust`): the sky the key would show, the dust's light on it, and the
		// shadow over both, as a nebula's gas and what shows through it are shaded; written so the key
		// shows it as meant (`key_write`). Why: docs/why/OneShadow.md#lit-dust
		vec3 f = key_field(px, below.rgb);
		vec3 sky = mix(f, below.rgb, key_keeps(below.rgb));
		vec3 t = (sky + dl) * k;
		COLOR = vec4(field_on ? key_write(t, f) : t, 1.0);
	}
}
