// ONE'S WORLD SHADOWS ON THE MAP (Jon's round 2 pick, Dec 14; `OneShadow`): the shape
// of a caster's shadow, and the same shadow where it falls on the orbital plane (the
// grid and the orbits). Why: docs/why/OneShadow.md#world-shadows

// on in ONE only
uniform bool sh_on = false;
// ON THE PLANE: each world's place (x, z), its drawn radius and its shadow's
// length (plane units), and the way its shadow runs (unit, away from its light)
uniform vec4 sh_pl[16];
uniform vec2 sh_dir[16];
uniform int sh_n = 0;
// how much of the light each of the four steps takes (`OneShadow.STEP`; Jon, Dec 14: "maybe even more
// bold?"). Why: docs/why/OneShadow.md#bolder
uniform float sh_step = 0.18;

// How dark a caster's shadow is `s` along and `w` across (any unit), for a caster
// `r` wide whose shadow runs `len`: a band as wide as the world, fading along its
// length in four flat steps, each step's seam a checker (`bay`, the 2x2 order):
// darkest by the world, gone at its end. Its darkest step runs a third of its length and
// the checker at a seam is narrower (Jon, Dec 17: "a bit more dramatic").
// Why: docs/why/OneShadow.md#more-dramatic
float sh_shape(float s, float w, float r, float len, float bay) {
	if (s <= 0.0 || s >= len || r <= 0.0 || w >= r) {
		return 0.0;
	}
	float f = s / len;
	float q = (1.0 - f * f) * 4.0;
	float lv = floor(q + (bay - 0.5) * 0.3 + 0.5);
	return sh_step * clamp(lv, 0.0, 4.0);
}

// What of the light is left at a point `p` on the plane (1: none of it shaded).
float sh_plane(vec2 p) {
	float k = 1.0;
	for (int i = 0; i < 16; i++) {
		if (i >= sh_n) {
			break;
		}
		vec4 b = sh_pl[i];
		vec2 d = p - b.xy;
		float s = dot(d, sh_dir[i]);
		float w = abs(d.x * sh_dir[i].y - d.y * sh_dir[i].x);
		k *= 1.0 - sh_shape(s, w, b.z, b.w, 0.5);
	}
	return k;
}
