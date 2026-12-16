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
// A TEST RUN'S TAKE on the map's moon shadows (`onemoon=N`, ONE only; Jon, Dec 16: "the moon's shadow is
// big"): 0 today's, 1 the moon's own size, hard, 2 a dark middle the moon's size in a dithered edge, 3 the
// shadow's cone, its dark middle shrinking and its dithered edge widening with the moon's distance. None is
// ever smaller than what the world can draw. Why: docs/why/OneShadow.md#moon-shadow-takes
uniform int ecl_moon_take = 0;
// take 3's cone: how much the dark middle shrinks and the edge widens, per px of the moon's distance
const float ECL_CONE = 0.08;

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

// The light a moon's shadow leaves at `p` (world px about its centre, `rad` its radius) under
// `ecl_moon_take`, for a moon at `M` (xyz, its drawn radius w) lit along `L`; `blk` a block across, `chk`
// this block's half of a checker.
float ecl_moon_lit(vec3 p, vec4 M, vec3 L, float rad, float blk, bool chk) {
	vec3 d = M.xyz - p;
	float t = dot(d, L);
	if (t <= 0.0) {
		return 1.0;
	}
	float perp = length(d - t * L);
	// (the block where the shadow's middle meets the face: night, so a moon a pixel across still shows)
	bool mid = false;
	float b = dot(M.xyz, L), c = dot(M.xyz, M.xyz) - rad * rad;
	if (b * b - c >= 0.0 && b - sqrt(b * b - c) > 0.0) {
		vec3 h = M.xyz - L * (b - sqrt(b * b - c));
		mid = abs(h.x - p.x) < 0.5 * blk && abs(h.y - p.y) < 0.5 * blk;
	}
	// (the smallest spot the world can show: one of its blocks, at least a px)
	float lo = max(blk, 1.0);
	float core = M.w, edge = M.w;
	if (ecl_moon_take == 1) {
		core = max(M.w, 1.1 * lo);
		edge = core;
	} else if (ecl_moon_take == 2) {
		edge = max(M.w, lo) + 1.5 * lo;
	} else if (ecl_moon_take == 3) {
		core = M.w - t * ECL_CONE;
		edge = M.w + t * ECL_CONE + 0.5 * lo;
		if (mid && core <= 0.0) {
			return 0.5;
		}
	}
	if (perp < core || mid) {
		return 0.0;
	}
	if (perp < edge) {
		return chk ? 0.0 : 1.0;
	}
	return 1.0;
}

// How wide a moon's shadow is where it falls `tm` from the moon, for a moon whose own spot is `um`
// wide: on the map PAINTED's spot and its half-dark ring (`planet`'s `pen`), elsewhere `um`.
float ecl_moon_r(float um, float tm) {
	return ecl_map ? um + 0.6 * (um * 0.9 + max(tm, 0.0) * 0.02) : um;
}
