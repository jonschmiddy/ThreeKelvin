// ONE'S ECLIPSES (Jon's round 2 pick, Dec 14; `OneShadow`): a shadow is night,
// hard-edged, and where a world's shadow lands on its moon or its rings they glow
// dim copper, lit by the sunlight its air bends in. Off: the world as before.
// Why: docs/why/OneShadow.md#eclipses

uniform bool ecl = false;
// a moon's world: its centre from the moon's and its radius, in the moon's radii;
// and the world's own light, which casts its shadow
uniform vec4 ecl_host = vec4(0.0);
uniform bool ecl_has_host = false;
uniform vec3 ecl_light = vec3(-0.83, -0.31, 0.47);

// ON THE MAP (`OneShadow.dress_map`): a moon's shadow on its world as wide as PAINTED's whole spot,
// its half-dark ring too, all of it night (Jon, Dec 14: "make them show more"; LOCAL's stay as they
// were). Why: docs/why/OneShadow.md#map-eclipses
uniform bool ecl_map = false;

// copper's two steps, dark and lit
const vec3 ECL_CU_LO = vec3(0.24, 0.10, 0.08);
const vec3 ECL_CU_HI = vec3(0.47, 0.20, 0.11);

// The sun a point `p` keeps behind a sphere at `c`, `rad` across (any one unit), lit
// along `L`: 1 lit, 0 in its shadow (`umbra` set there).
float ecl_sphere(vec3 p, vec3 c, float rad, vec3 L, out bool umbra) {
	umbra = false;
	vec3 d = c - p;
	float t = dot(d, L);
	if (t <= 0.0) {
		return 1.0;
	}
	umbra = length(d - t * L) < rad;
	return umbra ? 0.0 : 1.0;
}

// The light a ring's shadow leaves on its world, from how much of the light the
// ring stops there (`cov`, 0 to 1): its thin ringlets and gaps let light through.
float ecl_ring(float cov) {
	return cov > 0.45 ? 0.0 : 1.0;
}

// Copper, stepped by the ground's own value.
vec3 ecl_copper(float v) {
	return v > 0.5 ? ECL_CU_HI : ECL_CU_LO;
}

// How wide a moon's shadow is where it falls `tm` from the moon, for a moon whose own spot is `um`
// wide: on the map PAINTED's spot and its half-dark ring (`planet`'s `pen`), elsewhere `um`.
float ecl_moon_r(float um, float tm) {
	return ecl_map ? um + 0.6 * (um * 0.9 + max(tm, 0.0) * 0.02) : um;
}
