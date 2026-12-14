// ONE'S WORLD SHADOWS ON THE MAP (round 2, Dec 14; `OneShadow`), for a harness's
// `onetake=worldshadow:N`: the shape of a caster's shadow, and the same shadow
// where it falls on the orbital plane (the grid and the orbits).
// Why: docs/why/OneShadow.md#world-shadows

// the take: 1 a hard dark wedge, 2 a dithered shadow that fades with its length,
// 3 the hard wedge with a lit rim along its edges
uniform int sh_take = 0;
// ON THE PLANE: each world's place (x, z), its drawn radius and its shadow's
// length (plane units), and the way its shadow runs (unit, away from its light)
uniform vec4 sh_pl[16];
uniform vec2 sh_dir[16];
uniform int sh_n = 0;

const float SH_DARK = 0.62;

// How dark a caster's shadow is `s` along and `w` across (any unit), for a caster
// `r` wide whose shadow runs `len`; `rim` set to 1 just outside take 3's edge.
float sh_shape(float s, float w, float r, float len, float bay, out float rim) {
	rim = 0.0;
	if (s <= 0.0 || s >= len || r <= 0.0) {
		return 0.0;
	}
	float u = s / len;
	if (sh_take == 2) {
		// a band as wide as the world, fading along its length in four flat steps, each
		// step's seam a checker (`bay`, the 2x2 order): darkest by the world, gone at its end
		if (w >= r) {
			return 0.0;
		}
		float q = (1.0 - u) * 4.0;
		float lv = floor(q + (bay - 0.5) * 0.5 + 0.5);
		return 0.18 * clamp(lv, 0.0, 4.0);
	}
	// a wedge as wide as the world where it leaves it, to a point at its end
	float half = r * (1.0 - u);
	if (w < half) {
		return SH_DARK;
	}
	if (sh_take == 3 && w < half + 2.0 * max(1.0, r * 0.15) && u < 0.85) {
		rim = 1.0 - u / 0.85;
	}
	return 0.0;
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
		float rim;
		k *= 1.0 - sh_shape(s, w, b.z, b.w, 0.5, rim);
	}
	return k;
}
