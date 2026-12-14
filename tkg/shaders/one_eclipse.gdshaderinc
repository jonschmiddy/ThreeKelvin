// ONE'S ECLIPSES AT LOCAL (round 2, Dec 14; `OneShadow`), for a harness's
// `onetake=eclipse:N`: 1 a shadow is night, hard-edged; 2 a dark core and a
// checkered penumbra round it, wider the farther it falls; 3 as 1, but where
// a world's shadow lands on its moon or its rings they glow dim copper, lit by
// the sunlight its air bends in. 0: none of this, the world as before.
// Why: docs/why/OneShadow.md#eclipses

uniform int ecl = 0;
// a moon's world: its centre from the moon's and its radius, in the moon's radii;
// and the world's own light, which casts its shadow
uniform vec4 ecl_host = vec4(0.0);
uniform bool ecl_has_host = false;
uniform vec3 ecl_light = vec3(-0.83, -0.31, 0.47);

// copper's two steps, dark and lit
const vec3 ECL_CU_LO = vec3(0.24, 0.10, 0.08);
const vec3 ECL_CU_HI = vec3(0.47, 0.20, 0.11);

// The sun a point `p` keeps behind a sphere at `c`, `rad` across (any one unit), lit
// along `L`: 1 lit, 0 in its shadow; take 2's penumbra a checker (`chk`), wider the
// farther behind. `umbra` set where it is the dark core.
float ecl_sphere(vec3 p, vec3 c, float rad, vec3 L, bool chk, out bool umbra) {
	umbra = false;
	vec3 d = c - p;
	float t = dot(d, L);
	if (t <= 0.0) {
		return 1.0;
	}
	float perp = length(d - t * L);
	if (ecl == 2) {
		float pen = rad * 0.1 + t * 0.03;
		if (perp < rad - pen) {
			umbra = true;
			return 0.0;
		}
		return perp < rad + pen ? (chk ? 0.0 : 1.0) : 1.0;
	}
	umbra = perp < rad;
	return umbra ? 0.0 : 1.0;
}

// The light a ring's shadow leaves on its world, from how much of the light the
// ring stops there (`cov`, 0 to 1): its thin ringlets and gaps let light through.
float ecl_ring(float cov, bool chk) {
	if (ecl == 2) {
		return cov > 0.6 ? 0.0 : (cov > 0.2 ? (chk ? 0.0 : 1.0) : 1.0);
	}
	return cov > 0.45 ? 0.0 : 1.0;
}

// Copper, stepped by the ground's own value.
vec3 ecl_copper(float v) {
	return v > 0.5 ? ECL_CU_HI : ECL_CU_LO;
}
