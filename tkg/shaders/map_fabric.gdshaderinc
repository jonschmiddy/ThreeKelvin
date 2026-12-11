// THE FABRIC'S GRID, shared by `map_fabric.gdshader` and take A's
// `map_fabric_a.gdshader` (`-- mapgrid=A`, FABRIC_A: it reads the screen).
// Why: docs/why/SystemMapScreen.md#grid-takes

uniform vec2 origin = vec2(480.0, 270.0);
uniform float zoom = 1.0;
uniform float tilt = 0.38;
uniform float edge = 350.0;
uniform float star_d = 36.8;
uniform float star_w = 68.4;
// each body's well: x, z on the plane, depth, width
uniform vec4 wells[16];
uniform int n_wells = 0;
// the star's clear ellipse on screen, half-widths
uniform vec2 hole = vec2(18.0);
// each world's clear disc on screen: x, y, radius
uniform vec3 worlds[16];
uniform int n_worlds = 0;
// A GRAVITATIONAL WAVE (`SkyWeather` `gwave`, very rare): a chirp rolling
// across the grid -- its direction on the plane (x, z), its clock, and its
// height in plane units. Only the grid moves, never the worlds or the orbits.
uniform vec4 gw = vec4(0.0);
// how far the finer grid's own lines (a corner's COLOR.g 1) have faded in
uniform float fine_k = 1.0;
// the drawn grid's spacing on the plane (`SystemView._Fabric`: 30 / 2^level)
uniform float gap = 30.0;
// C (`-- mapgrid=C`): a line as strong as the plane is steep there, the wells
// clear and the flat sheet fainter than before
uniform bool wells_lit = false;

// D: the wells deeper (x) and wider (y) than the bodies make them
uniform vec2 well_k = vec2(1.0);

#ifdef FABRIC_A
#include "res://shaders/map_keysafe.gdshaderinc"
#include "res://shaders/map_wave.gdshaderinc"
// the take drawn over the sky the key shows: A 0, D 1 (large and faint), E 2
// (dots at the grid's points), I 3 (a slow pulse out of each body), K 4 (tinted
// by depth), L 5 (lit evenly), M 6 (swells as one), N 7 (lit where it bends),
// M2 8 (M on a still sheet: no gravitational wave rolls across it)
uniform int look = 0;
// I and M: the map's own clock, s
uniform float clock = 0.0;
// K: the flat sheet's steel, a well's amber, its hot bottom
const vec3 K_FLAT = vec3(0.46, 0.6, 0.78);
const vec3 K_WELL = vec3(0.95, 0.66, 0.3);
const vec3 K_DEEP = vec3(1.0, 0.4, 0.2);
varying float along;
varying float pxu;
#endif

varying vec2 sp;
// where across the segment's two-pixel quad this is: -1 to 1, 0 its middle
varying float across;

// how far a point on the plane sinks into the wells, and the wave's lift
vec2 sink(float x, float z) {
	float r2 = x * x + z * z;
	float sw = star_w * well_k.y;
	float d0 = star_d * well_k.x * sw * sw / (r2 + sw * sw);
	for (int i = 0; i < n_wells; i++) {
		vec4 w = wells[i];
		float dx = x - w.x, dz = z - w.y;
		float ww = w.w * well_k.y;
		d0 += w.z * well_k.x * ww * ww / (dx * dx + dz * dz + ww * ww);
	}
	float d = 45.0 * well_k.x * tanh(d0 / (45.0 * well_k.x));
	float gwa = 1.0;
#ifdef FABRIC_A
	// (M2: its sheet still, no wave rolls across it)
	bool waves = look != 8;
#else
	bool waves = true;
#endif
	if (gw.w > 0.0 && waves) {
		float tau = gw.z - dot(vec2(x, z), gw.xy) / 160.0;
		if (tau > 0.0 && tau < 3.4) {
			float A = gw.w * smoothstep(0.0, 2.5, tau) * (1.0 - smoothstep(3.0, 3.4, tau));
			// 0.5 Hz rising to 2 Hz, and held there for its last ripple
			float tc = min(tau, 3.0);
			float ph = 0.5 * tc + tc * tc * tc / 18.0 + 2.0 * max(tau - 3.0, 0.0);
			float h = A * sin(6.2831853 * ph);
			d += h;
			gwa = 1.0 + 0.8 * abs(h) / max(gw.w, 1e-3);
		}
	}
	return vec2(d, gwa);
}

#ifdef FABRIC_A
// I: how bright a slow ring rolling out of each body is here, 0 to 1
float pulse(float x, float z) {
	float best = 0.0;
	for (int i = -1; i < n_wells; i++) {
		vec4 w = i < 0 ? vec4(0.0, 0.0, star_d, star_w) : wells[i];
		bool star = wave_star(i, star_d);
		if (!wave_on(w, star)) {
			continue;
		}
		float ph = wave_ph(i, star, clock);
		float R = wave_reach(w, star, star_w, zoom);
		float r = length(vec2(x, z) - w.xy);
		float ring = exp(-pow((r - ph * R) / (0.09 * R), 2.0));
		best = max(best, ring * wave_amp(ph));
	}
	return best;
}
#endif

void vertex() {
	// (the corner's side, its line's oddness and whether it is the segment's
	// start ride in its colour; its partner's point in its UV)
	float side = COLOR.r > 0.5 ? 1.0 : -1.0;
	float odd = COLOR.g;
	bool start = COLOR.b > 0.5;
	// (and the item's own fade, which the zoom ladder sets as LOCAL comes close)
	float ma = COLOR.a;
	float x = VERTEX.x, z = VERTEX.y;
	vec2 dw = sink(x, z);
	vec2 dp = sink(UV.x, UV.y);
	vec2 s = origin + vec2(x, z * tilt + dw.x * 2.2) * zoom;
	vec2 sq = origin + vec2(UV.x, UV.y * tilt + dp.x * 2.2) * zoom;
	vec2 dir = start ? sq - s : s - sq;
	float dl = length(dir);
	vec2 nrm = dl > 1e-4 ? vec2(-dir.y, dir.x) / dl : vec2(0.0, 1.0);
	// TOO TIGHT TO DRAW: where the plane falls steeply into a well, or lies far
	// off, the next line of the grid comes within a few pixels of this one on
	// screen; packed that tight the lines beat against the pixels in moire bands
	// that crawl at every sliver of zoom. Its neighbour's distance, a grid step
	// across on the plane, measured on screen, fades it out below six pixels.
	vec2 pd = vec2(UV.x - x, UV.y - z);
	vec2 pn = length(pd) > 1e-5 ? vec2(-pd.y, pd.x) / length(pd) : vec2(1.0, 0.0);
	// (an even line's nearest drawn neighbour is two steps off until the odd ones
	// between have faded in)
	vec2 nb = vec2(x, z) + pn * (odd > 0.5 ? gap : gap * mix(2.0, 1.0, fine_k));
	vec2 dn = sink(nb.x, nb.y);
	vec2 sn = origin + vec2(nb.x, nb.y * tilt + dn.x * 2.2) * zoom;
	vec2 ld = dl > 1e-4 ? dir / dl : vec2(1.0, 0.0);
	float spacing = abs((sn - s).x * ld.y - (sn - s).y * ld.x);
	float tight = smoothstep(2.5, 6.0, spacing);
	float r2 = x * x + z * z;
	float fade = max(0.0, 1.0 - pow(sqrt(r2) / edge, 2.0)) * tight;
	float far = 0.6 + 0.4 * (z + edge) / (2.0 * edge);
	float deep = min(1.0, dw.x / 40.0);
	float a0 = 0.06 + deep * 0.1;
	if (wells_lit) {
		// (C: how steeply the plane falls here, along the line and across it; a
		// world's small dent is as steep as a sun's wide one, the sheet near flat)
		float slope = length(vec2((dp.x - dw.x) / max(length(pd), 1e-3), (dn.x - dw.x) / max(length(nb - vec2(x, z)), 1e-3)));
		a0 = mix(0.035, 0.22, max(smoothstep(0.012, 0.12, slope), deep));
	}
	vec3 col = vec3(0.62, 0.64, 0.68);
#ifdef FABRIC_A
	// (E: where along its line this is, on the plane, and screen px a plane unit)
	vec2 uv0 = vec2(x + z, z - x) * 0.70710678;
	vec2 uv1 = vec2(UV.x + UV.y, UV.y - UV.x) * 0.70710678;
	along = abs(uv1.x - uv0.x) > abs(uv1.y - uv0.y) ? uv0.x : uv0.y;
	pxu = dl / max(length(pd), 1e-3);
	if (look == 1) {
		a0 = 0.06 + deep * 0.08;
	} else if (look == 2) {
		a0 = 0.6 + deep * 0.3;
	} else if (look == 3) {
		a0 = 0.03 + 0.4 * pulse(x, z);
	} else if (look == 4) {
		a0 = 0.075 + deep * 0.12;
		col = deep < 0.55 ? mix(K_FLAT, K_WELL, smoothstep(0.03, 0.55, deep)) : mix(K_WELL, K_DEEP, (deep - 0.55) / 0.45);
	} else if (look == 5) {
		// L: the whole sheet lit evenly, all the time
		a0 = 0.08;
	} else if (look == 6 || look == 8) {
		// M and M2: the whole sheet swells and fades together, once every 7 s, no edge to it
		float b = 0.5 - 0.5 * cos(6.2831853 * clock / 7.0);
		a0 = mix(0.03, 0.2, b * b * (3.0 - 2.0 * b));
	} else if (look == 7) {
		// N: lit where the sheet bends, round the sun and each world, dark on the flat
		float slope = length(vec2((dp.x - dw.x) / max(length(pd), 1e-3), (dn.x - dw.x) / max(length(nb - vec2(x, z)), 1e-3)));
		a0 = mix(0.012, 0.34, max(smoothstep(0.01, 0.1, slope), deep));
	}
#endif
	COLOR = vec4(col, a0 * fade * far * dw.y * mix(1.0, fine_k, odd) * ma);
	sp = s;
	across = side;
	// (not snapped: its short segments, each end snapped apart, stair-stepped
	// the grid's long lines into wobbles)
	VERTEX = s + nrm * side;
}

void fragment() {
	// the line's coverage of this pixel: a tent a pixel either side of its middle
	COLOR.a *= clamp(1.0 - abs(across), 0.0, 1.0);
	vec2 q = (sp - origin) / hole;
	if (dot(q, q) < 1.0) discard;
	for (int i = 0; i < n_worlds; i++) {
		vec3 w = worlds[i];
		vec2 e = sp - w.xy;
		if (dot(e, e) < w.z * w.z) discard;
	}
#ifdef FABRIC_A
	if (look == 2) {
		// E: only the grid's points, a pixel and a short arm each way along its lines
		float k = round(along / gap);
		float fd = abs(along - k * gap) * pxu;
		float on = (fd < 0.5 ? 1.0 : (fd < 1.6 ? 0.55 : 0.0)) * (abs(mod(k, 2.0)) > 0.5 ? fine_k : 1.0);
		COLOR.a *= on;
	}
	// A and the rest: the line over the sky the key will show here, written whole
	// so the key keeps it (over the void it is the line as before); a line not yet
	// faded in is left out, as written whole it cut the lines it crossed
	if (COLOR.a < 0.004) discard;
	// (A as Jon saw it in round 1; round 2 shows its mark as meant on the void too)
	COLOR = look == 0 ? key_over(key_sky(FRAGCOORD.xy, SCREEN_UV), COLOR.rgb, COLOR.a) : key_mark(FRAGCOORD.xy, SCREEN_UV, COLOR.rgb, COLOR.a);
#endif
}
