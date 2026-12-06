// THE ROOMS' AIR (RoomAtmos), shared by its passes: the room's lamps, its stands as shadow casters, and
// the pixel rules (light stepped in sixths, an ordered dither only on a band's seam, fixed to the screen).
// A lamp hangs `d` world px in front of the back wall; the deck shows KD rows per px of depth, so a floor
// pixel knows its depth and a lamp's pool and its stands' shadows are worked out in the hall, not on the
// screen. Why: docs/why/RoomAtmos.md#lamps

const int MAX_LAMPS = 12;
const float KD = 0.45;

uniform int n_lamps = 0;
// x, lens row, depth, half angle (rad)
uniform vec4 la[MAX_LAMPS];
// rim half width, height over the deck, the beam's last row, the axis's length to the deck
uniform vec4 lb[MAX_LAMPS];
// colour x strength, this frame's level (multiplied after the stepping)
uniform vec4 lc[MAX_LAMPS];
// tilt toward the camera (rad), edge (rad), centre boost, falloff
uniform vec4 ld[MAX_LAMPS];
// air, pool, the glass's half width, depth where the axis meets the deck
uniform vec4 le[MAX_LAMPS];
// what the lamp can light on screen: x0, y0, x1, y1
uniform vec4 lbox[MAX_LAMPS];
// the wall's foot row: the deck starts under it
uniform float foot = 207.0;
// where the room sits in its viewport (a station's Shipyard is inside its screen, and the cutaway zooms it), the
// room's own size, and the viewport's: a ship-select room fills its 960x540 at its origin
uniform vec2 org = vec2(0.0);
uniform float zm = 1.0;
uniform vec2 room_size = vec2(960.0, 540.0);
uniform vec2 view = vec2(960.0, 540.0);

// a canvas position as the room's own pixel
vec2 room_px(vec2 f) {
	return (f - org) / zm;
}

// the screen's uv for a room pixel, held inside the room
vec2 screen_uv(vec2 p) {
	return (org + clamp(p, vec2(0.5), room_size - 0.5) * zm) / view;
}

// each stand set's silhouette (hull or tarp, and its posts) as alpha, where it sits, and its depth
uniform sampler2D cast0 : filter_linear, repeat_disable;
uniform sampler2D cast1 : filter_linear, repeat_disable;
uniform sampler2D cast2 : filter_linear, repeat_disable;
// x, y, w, h of each set's picture in the frame (w 0: none)
uniform vec4 cr[3];
// its feet's row, its depth, its half thickness
uniform vec4 cd[3];

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(floor(p), 4.0));
	return BAYER[q.y * 4 + q.x] / 16.0;
}

// stepped in sixths; the 4x4 dither only on a narrow seam at each band's edge
float step6(float x, vec2 p) {
	float s = clamp(x, 0.0, 1.0) * 6.0;
	float f = floor(s);
	float u = clamp((s - f - 0.36) / 0.28, 0.0, 1.0);
	return (f + (u > bayer4(p) ? 1.0 : 0.0)) / 6.0;
}

float cast_at(int c, vec2 q) {
	vec4 r = cr[c];
	if (r.z <= 0.0) {
		return 0.0;
	}
	vec2 uv = (q - r.xy) / r.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 0.0;
	}
	if (c == 0) {
		return texture(cast0, uv).a;
	} else if (c == 1) {
		return texture(cast1, uv).a;
	}
	return texture(cast2, uv).a;
}

bool in_box(int i, vec2 p) {
	vec4 b = lbox[i];
	return p.x >= b.x && p.y >= b.y && p.x <= b.z && p.y <= b.w;
}

// how much of the beam between a point in the air (its height and depth) and the lamp a stand blocks:
// only a stand as deep in the hall as the beam is can stand in it
float occ_air(int i, vec2 p, float hp, float zp, int steps) {
	float occ = 0.0;
	for (int c = 0; c < 3; c++) {
		if (cr[c].z <= 0.0) {
			continue;
		}
		for (int k = 1; k <= steps; k++) {
			float s = (float(k) - 0.5) / float(steps);
			float zz = mix(zp, la[i].z, s);
			float w = 1.0 - smoothstep(cd[c].z, cd[c].z + 24.0, abs(zz - cd[c].y));
			if (w <= 0.0) {
				continue;
			}
			vec2 q = vec2(mix(p.x, la[i].x, s), cd[c].x - mix(hp, lb[i].y, s));
			occ = max(occ, cast_at(c, q) * w);
		}
	}
	return occ;
}

// how much of a lamp's light a deck point at depth z misses: each stand's slab (three slices through its
// thickness) between it and the lamp, seen from three points across the glass for a soft edge
float occ_floor(int i, vec2 p, float z) {
	float occ = 0.0;
	float d = la[i].z;
	float h = lb[i].y;
	for (int c = 0; c < 3; c++) {
		if (cr[c].z <= 0.0) {
			continue;
		}
		for (int k = -1; k <= 1; k++) {
			float zs = cd[c].y + float(k) * cd[c].z;
			if ((z - zs) * (d - zs) >= 0.0) {
				continue;
			}
			float s = (zs - z) / (d - z);
			float hq = s * h;
			float sum = 0.0;
			for (int f = -1; f <= 1; f++) {
				float xq = p.x + s * (la[i].x + float(f) * le[i].z - p.x);
				sum += cast_at(c, vec2(xq, cd[c].x - hq));
			}
			occ = max(occ, sum / 3.0);
		}
	}
	return occ;
}

// a lamp's beam in the air at p, stepped, before its level
float air_of(int i, vec2 p, int steps) {
	float y0 = la[i].y;
	float y1 = lb[i].z;
	// an uplight (a capital column's foot lamp) ends its beam above its glass
	float span = y1 - y0;
	float u = (p.y - y0) / (abs(span) < 1.0 ? 1.0 : span);
	if (u < -0.02 || u > 1.08) {
		return 0.0;
	}
	float hw = lb[i].x + max(u, 0.0) * lb[i].w * tan(la[i].w);
	float a = abs(p.x - la[i].x) / hw;
	if (a > 1.25) {
		return 0.0;
	}
	float prof = 1.0 - smoothstep(0.75, 1.25, a);
	float core = 1.0 + 0.5 * (1.0 - clamp(a * a, 0.0, 1.0));
	float along = pow(1.0 - 0.8 * clamp(u, 0.0, 1.0), 1.8) * (1.0 - smoothstep(0.8, 1.04, u)) * smoothstep(-0.02, 0.02, u);
	float v = prof * core * along * le[i].x;
	if (v <= 0.004) {
		return 0.0;
	}
	if (steps > 0) {
		float zp = mix(la[i].z, le[i].w, clamp(u, 0.0, 1.0));
		float hp = lb[i].y * (1.0 - clamp(u, 0.0, 1.0));
		v *= 1.0 - occ_air(i, p, hp, zp, steps);
	}
	return step6(v / 1.5, p) * 1.5;
}

// a lamp's light on the deck at p (a deck pixel), stepped, before its level
float pool_of(int i, vec2 p, bool shadows) {
	float z = (p.y - foot) / KD;
	vec3 v = vec3(p.x - la[i].x, -lb[i].y, z - la[i].z);
	vec3 ax = vec3(0.0, -cos(ld[i].x), sin(ld[i].x));
	float r = length(v);
	float ang = acos(clamp(dot(v, ax) / r, -1.0, 1.0));
	float prof = 1.0 - smoothstep(la[i].w - ld[i].y, la[i].w + ld[i].y, ang);
	if (prof <= 0.0) {
		return 0.0;
	}
	float hot = 1.0 + ld[i].z * (1.0 - smoothstep(0.0, la[i].w * 0.6, ang));
	float e = prof * hot * pow(clamp(lb[i].w / r, 0.0, 1.0), ld[i].w) * le[i].y;
	if (e <= 0.004) {
		return 0.0;
	}
	if (shadows) {
		e *= 1.0 - occ_floor(i, p, z);
	}
	return step6(e / 1.5, p) * 1.5;
}

// every lamp's air at p, coloured, at its level this frame
vec3 air_at(vec2 p, int steps) {
	vec3 o = vec3(0.0);
	for (int i = 0; i < MAX_LAMPS; i++) {
		if (i >= n_lamps) {
			break;
		}
		if (lc[i].a <= 0.0 || !in_box(i, p)) {
			continue;
		}
		o += lc[i].rgb * lc[i].a * air_of(i, p, steps);
	}
	return o;
}
