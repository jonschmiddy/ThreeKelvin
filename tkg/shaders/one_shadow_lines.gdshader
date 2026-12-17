shader_type canvas_item;
render_mode unshaded, blend_mix;

// ONE'S WORLD SHADOWS ON THE ORBITS (Jon's round 2 pick, Dec 14; `OneShadow`): an orbit line
// is on the plane, so it is shaded where the plane is -- in the strip each world's
// shadow cuts through the plane behind it, not across the whole of its shaft as
// the screen shows it. The line fades there. Why: docs/why/OneShadow.md#world-shadows

#include "res://shaders/one_shadow.gdshaderinc"

// the map's projection (`SystemView.screen`): the star's place, the zoom, the tilt
uniform vec2 origin = vec2(480.0, 270.0);
uniform float zoom = 1.0;
uniform float tilt = 0.38;

varying vec2 pl;

void vertex() {
	pl = (VERTEX - origin) / max(zoom, 1e-4);
	pl.y /= tilt;
}

void fragment() {
	COLOR.a *= sh_plane(pl);
}
