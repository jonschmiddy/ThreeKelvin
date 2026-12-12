// THE BANNERS' CLOTH (`YardCloth`, docs/why/YardBanner.md#gpu): the state texture's layout and the grid.
// Texel (i + 13 k, j + 25 b) holds value k (Px Py Pz Ox Oy Oz) of node (i, j) of banner b as 24-bit fixed
// point, q = (v + 256) x 32768 in RGB, alpha 165 marking it written; texel (0, 25 b) is the rod's swing.
// A shader that reads the state defines STATE (its sampler) before including this: samplers are not passed on.

const int NX = 13;
const int NY = 25;
// the cloth's width and rows (`YardBanner.BW`, `CLOTH`, docs/why/YardBanner.md#size): the grid's nodes spread over it
uniform vec2 cloth = vec2(60.0, 88.0);
#define CW cloth.x
#define CH cloth.y
const float CT = 38.0;
const float HS = 1.0 / 120.0;
const float BAY[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float tk_dec(vec4 c) {
	vec3 b = floor(c.rgb * 255.0 + 0.5);
	return (b.r * 65536.0 + b.g * 256.0 + b.b) / 32768.0 - 256.0;
}

// rounded half to even before the offset: v + 256 first would round the negatives to a finer grid, then up
vec4 tk_enc(float v) {
	float q = clamp(roundEven(v * 32768.0) + 8388608.0, 0.0, 16777215.0);
	float r = floor(q / 65536.0);
	float g = floor((q - r * 65536.0) / 256.0);
	float b = q - r * 65536.0 - g * 256.0;
	return vec4(r, g, b, 165.0) / 255.0;
}

float tk_u(int i) {
	return float(i) * CW / 12.0;
}

float tk_v(int j) {
	return float(j) * CH / 24.0;
}

// The page's 4x4 dither, offset half a level: (v + 0.5) / 16 at a frame pixel.
float tk_bay(ivec2 p) {
	return (BAY[(p.y & 3) * 4 + (p.x & 3)] + 0.5) / 16.0;
}

float tk_sstep(float a, float b, float v) {
	float u = clamp((v - a) / (b - a), 0.0, 1.0);
	return u * u * (3.0 - 2.0 * u);
}

// Each banner's foot (`YardFeet`, docs/why/YardBanner.md#feet): up to three cuts, (node column, first node row),
// column 0 none. From that row down no link crosses the column, whose own nodes hang alone (a strand).
uniform vec2 cuts[21];

bool tk_strand(int i, int j, int b) {
	for (int k = 0; k < 3; k++) {
		vec2 C = cuts[b * 3 + k];
		if (C.x > 0.5 && i == int(C.x + 0.5) && j >= int(C.y + 0.5)) {
			return true;
		}
	}
	return false;
}

// Does the link between nodes (i, j) and (i2, j2) cross one of banner b's cuts?
bool tk_cross(int b, int i, int j, int i2, int j2) {
	for (int k = 0; k < 3; k++) {
		vec2 C = cuts[b * 3 + k];
		if (C.x < 0.5) {
			continue;
		}
		int c = int(C.x + 0.5);
		int j0 = int(C.y + 0.5);
		if (min(j, j2) >= j0 && ((i < c && i2 > c) || (i > c && i2 < c))) {
			return true;
		}
		if ((i == c && j >= j0) != (i2 == c && j2 >= j0) && i != i2) {
			return true;
		}
	}
	return false;
}

// Is node (i, j) within two columns of one of banner b's cuts, at or past its first row (a stop's candidate)?
bool tk_near_cut(int b, int i, int j) {
	for (int k = 0; k < 3; k++) {
		vec2 C = cuts[b * 3 + k];
		if (C.x > 0.5 && abs(i - int(C.x + 0.5)) <= 2 && j >= int(C.y + 0.5) - 1) {
			return true;
		}
	}
	return false;
}

// Two nodes either side of a cut, each within two columns of it, a row apart at most: a stop keeps them apart.
bool tk_stop(int b, int i, int j, int i2, int j2) {
	if (abs(j - j2) > 1 || tk_strand(i, j, b) || tk_strand(i2, j2, b)) {
		return false;
	}
	for (int k = 0; k < 3; k++) {
		vec2 C = cuts[b * 3 + k];
		int c = int(C.x + 0.5);
		if (C.x > 0.5 && min(j, j2) >= int(C.y + 0.5) && min(i, i2) < c && max(i, i2) > c && abs(i - c) <= 2
				&& abs(i2 - c) <= 2) {
			return true;
		}
	}
	return false;
}

#ifdef STATE
float tk_rod(int b) {
	return tk_dec(texelFetch(STATE, ivec2(0, NY * b), 0));
}

// A node's place in its cloth: the rod's row hangs where the rod has swung.
vec3 tk_node(int i, int j, int b, float rod) {
	if (j == 0) {
		return vec3(tk_u(i) + rod, 0.0, 0.0);
	}
	int y = j + NY * b;
	return vec3(tk_dec(texelFetch(STATE, ivec2(i, y), 0)), tk_dec(texelFetch(STATE, ivec2(i + NX, y), 0)),
		tk_dec(texelFetch(STATE, ivec2(i + 2 * NX, y), 0)));
}

// The cloth's normal at a node: across the row cross down the column, as the page projects it; a tail's edge
// beside a cut takes its own side only.
vec3 tk_normal(int i, int j, int b, float rod) {
	int il = max(0, i - 1);
	int ir = min(NX - 1, i + 1);
	il = tk_strand(il, j, b) ? i : il;
	ir = tk_strand(ir, j, b) ? i : ir;
	vec3 t = tk_node(ir, j, b, rod) - tk_node(il, j, b, rod);
	vec3 d = tk_node(i, min(NY - 1, j + 1), b, rod) - tk_node(i, max(0, j - 1), b, rod);
	vec3 n = cross(t, d);
	float l = length(n);
	return l > 0.0 ? n / l : n;
}

// A mesh vertex's place (`YardClothMesh`): UV.x is its node's column, plus 16 where it stands for a cut's column
// seen from the tail on its left, 32 from the right. That tail's own edge carries on past its last node by as
// much again (or, a tail one node wide, flat), so each tail is whole to the cut and no triangle spans it.
// Why: docs/why/YardBanner.md#feet
int tk_anchor(int i, int side) {
	return side == 0 ? i : (side == 1 ? i - 1 : i + 1);
}

vec3 tk_place(int i, int j, int b, float rod, int side) {
	if (side == 0) {
		return tk_node(i, j, b, rod);
	}
	int a = tk_anchor(i, side);
	int a2 = side == 1 ? i - 2 : i + 2;
	vec3 A = tk_node(a, j, b, rod);
	if (a2 >= 0 && a2 < NX && !tk_strand(a2, j, b)) {
		return 2.0 * A - tk_node(a2, j, b, rod);
	}
	return A + vec3(tk_u(i) - tk_u(a), 0.0, 0.0);
}
#endif
