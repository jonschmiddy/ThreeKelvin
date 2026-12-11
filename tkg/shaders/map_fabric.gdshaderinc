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

#ifdef FABRIC_A
// A: the map's picture under the grid, and the field the key lets through it
// (`NavField.picture`, a 2 px block a texel, its top-left at `field_at`)
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D field_tex : filter_nearest;
uniform vec2 field_at = vec2(0.0);
uniform bool field_on = false;
// `nav_key.gdshader`'s band, as it keys the map's picture
const float KEY_LO = 0.046;
const float KEY_HI = 0.085;
const float KEY_DARK = 0.018;
const float KEY_DARK_W = 0.010;
// how much more a line shows on the brightest sky than on the void
const float A_GAIN = 2.2;
#endif

varying vec2 sp;
// where across the segment's two-pixel quad this is: -1 to 1, 0 its middle
varying float across;

// how far a point on the plane sinks into the wells, and the wave's lift
vec2 sink(float x, float z) {
	float r2 = x * x + z * z;
	float d0 = star_d * star_w * star_w / (r2 + star_w * star_w);
	for (int i = 0; i < n_wells; i++) {
		vec4 w = wells[i];
		float dx = x - w.x, dz = z - w.y;
		d0 += w.z * w.w * w.w / (dx * dx + dz * dz + w.w * w.w);
	}
	float d = 45.0 * tanh(d0 / 45.0);
	float gwa = 1.0;
	if (gw.w > 0.0) {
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
	COLOR = vec4(0.62, 0.64, 0.68, a0 * fade * far * dw.y * mix(1.0, fine_k, odd) * ma);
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
	// A: the sky the key will show here (the map's picture, or the field it lets
	// through), the line over it, stronger where that sky is bright, and written
	// whole so the key keeps it (over the void it is the line as before)
	// (a line not yet faded in is left out: written whole, it cut the lines it crossed)
	if (COLOR.a < 0.004) discard;
	vec3 below = texture(screen_tex, SCREEN_UV).rgb;
	float lb = dot(below, vec3(0.299, 0.587, 0.114));
	float ka = max(smoothstep(KEY_LO, KEY_HI, lb), 1.0 - smoothstep(KEY_DARK - KEY_DARK_W, KEY_DARK, lb));
	vec3 sky = below;
	if (field_on) {
		ivec2 fp = clamp(ivec2(floor((FRAGCOORD.xy - field_at) / 2.0)), ivec2(0), textureSize(field_tex, 0) - 1);
		sky = mix(texelFetch(field_tex, fp, 0).rgb, below, ka);
	}
	float ls = dot(sky, vec3(0.299, 0.587, 0.114));
	float a = clamp(COLOR.a * (1.0 + A_GAIN * smoothstep(0.04, 0.2, ls)), 0.0, 1.0);
	COLOR = vec4(mix(sky, COLOR.rgb, a), 1.0);
#endif
}
