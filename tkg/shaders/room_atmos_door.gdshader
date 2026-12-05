shader_type canvas_item;
render_mode unshaded;

// THE ROOMS' AIR, a back door cycling (RoomAtmos): its leaf, as the room painted it, rolls up into its head (or
// slides apart, a double door), and the lit room behind shows from the floor up, warm and brightest at the sill.
// Read off the bare wall on the screen, in whole pixels, stepped in sixths.
// Why: docs/why/RoomAtmos.md#round-2

#include "res://shaders/room_atmos.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, filter_nearest;
// x, y, w, h of the opening
uniform vec4 rect = vec4(0.0);
uniform float open = 0.0;
uniform float split = 0.0;

varying vec2 fp;

void vertex() {
	fp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec3 at(vec2 p) {
	return texture(screen, clamp(p, vec2(0.5), vec2(959.5, 539.5)) / vec2(960.0, 540.0)).rgb;
}

// the room behind: dark under its head, warm light pooling toward the sill, the jambs in shadow, and its floor
// a lit strip at the sill
vec3 inside(vec2 p) {
	float u = clamp((p.y - rect.y) / rect.w, 0.0, 1.0);
	float x = abs((p.x - rect.x) / rect.z - 0.5) * 2.0;
	float side = 1.0 - 0.55 * smoothstep(0.55, 1.0, x);
	float l = step6((0.12 + 0.6 * u * u) * side, p);
	if (p.y >= rect.y + rect.w - 2.0) {
		l = step6(0.8 * side, p);
	}
	return vec3(1.0, 0.72, 0.4) * l * 0.8;
}

void fragment() {
	vec2 p = floor(fp) + 0.5;
	vec3 o = at(p);
	if (open <= 0.0 || p.x < rect.x || p.x >= rect.x + rect.z || p.y < rect.y || p.y >= rect.y + rect.w) {
		discard;
	}
	if (split > 0.5) {
		// two leaves sliding apart behind the frame
		float half_w = rect.z * 0.5;
		float gap = floor(half_w * open);
		float dx = p.x - (rect.x + half_w);
		if (abs(dx) < gap) {
			o = inside(p);
		} else {
			o = at(vec2(p.x - sign(dx) * gap, p.y));
		}
	} else {
		// the leaf rolls up: its foot rises, and above it the leaf as painted, moved up
		float lift = floor(rect.w * open);
		float sill = rect.y + rect.w - lift;
		if (p.y >= sill) {
			o = inside(p);
		} else if (p.y >= sill - 1.0) {
			o = at(vec2(p.x, rect.y + rect.w - 1.0)) * 0.6;
		} else {
			o = at(vec2(p.x, p.y + lift));
		}
	}
	COLOR = vec4(o, 1.0);
}
