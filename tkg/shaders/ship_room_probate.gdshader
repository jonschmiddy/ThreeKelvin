shader_type canvas_item;
render_mode unshaded;

// PROBATE'S HOOK LINE, lit as the mock's compose() lights it: a light map at half resolution (one value a
// 2 x 2 cell, at the cell's centre), stepped 0.2 a step with a 2 x 2 ordered dither; haze stepped 18.
//   mode 0  the hall: albedo x (L - cast shadows) + the wall's haze + front haze, then the wall lamps' glass
//   1  anything over the hall (wrecks, parts, belt, lift, crew, posts): its own colour x L + front haze
//   2  a hull: its own even key light, graded from its top to its belly (`rows`), the cones and the moving lights
//      only faint on it, capped short of white and rolled off (Jon, Dec 3: "the korvan/solari ships are evenly lit
//      all over, but the probate's ships are unevenly lit"). Why: docs/why/ShipRoomProbate.md#drama
// The steady light is baked (light_hi/lo, haze_hi/lo: 16 bits over two pictures); the moving lights are added
// here before the step. Why: docs/why/ShipRoomProbate.md#light

uniform int mode = 0;
uniform sampler2D albedo : filter_nearest, repeat_disable;
uniform sampler2D light_hi : filter_nearest, repeat_disable;
uniform sampler2D light_lo : filter_nearest, repeat_disable;
uniform sampler2D haze_hi : filter_nearest, repeat_disable;
uniform sampler2D haze_lo : filter_nearest, repeat_disable;
uniform sampler2D lamp0 : filter_nearest, repeat_disable;
uniform sampler2D glass : filter_nearest, repeat_disable;
// what the hook line covers this frame (960 x 208), and the hulls and posts (960 x 540): what lights throw
uniform sampler2D line_mask : filter_nearest, repeat_disable;
uniform sampler2D hull_mask : filter_nearest, repeat_disable;
uniform float l_scale = 10000.0;
uniform float h_scale = 100.0;
// a launch's stutter (scales the light, never the glass) and the tired wall lamp's beat
uniform float lamp_k = 1.0;
uniform float tired = 1.0;
// moving point lights: (x, y, radius, intensity) and colour
uniform int n_pt = 0;
uniform vec4 pt_a[24];
uniform vec4 pt_c[24];
// moving pools: (x, y, rx, ry) and (r, g, b, intensity)
uniform int n_pool = 0;
uniform vec4 pool_a[8];
uniform vec4 pool_c[8];
// front haze, added everywhere: (x, y, radius, intensity) and colour (0-255)
uniform int n_front = 0;
uniform vec4 front_a[4];
uniform vec4 front_c[4];
// lights that throw a mask onto the hall (api.shade): (x, y, radius, intensity), colour and k,
// and (q, soft, first row, last row) with the mask in sh_m (0 the line, 1 the hulls)
uniform int n_sh = 0;
uniform vec4 sh_a[10];
uniform vec4 sh_c[10];
uniform vec4 sh_p[10];
uniform int sh_m[10];
// the roof lamps' cones (Jon, Dec 3: "what happened to the dramatic lighting and shadows?"): each (x, y of the
// lamp, half-width per row down, intensity), colour and reach (px); the hulls and posts block them, so each hull
// is lit from above, dark under its belly, and throws its shadow on the floor and the wall. amb_cut takes that
// much off the baked ambient, so the room between the cones goes dark. Why: docs/why/ShipRoomProbate.md#drama
uniform int n_cone = 0;
uniform vec4 cone_a[8];
uniform vec4 cone_c[8];
// the floods' faint beams, after the lamps' cones in the same lists (Jon, Dec 3: "yes a beam is good"): no halo,
// and never on a hull, whose even key is the floods' light already
uniform int n_beam = 0;
// each light's half-width where it leaves its lamp (its glowing rim, or the work lamp's face): a cone is a
// trapezoid, as wide as its lamp at the top (Jon, Dec 3: "Why is the beam of light SO SMALL compared to the lamp?")
uniform float cone_r[8];
uniform float amb_cut = 0.0;
// the rows over which the cut fades out toward the viewer: the near floor keeps the baked ambient, so its tiles
// read down to the frame's bottom
uniform vec2 amb_rows = vec2(400.0, 470.0);
// each cone's soft halo: this much of its strength, out to this many times its width
uniform vec2 halo = vec2(0.0, 2.0);
// a hull's key (rgb, strength), how far it grades down to the belly, how much of the cones and of the moving
// lights reach a hull, and its top and bottom rows (set on each hull by YardStandSet)
uniform vec4 hull_key = vec4(1.0, 0.92, 0.78, 1.0);
uniform float hull_grade = 0.45;
uniform float hull_cone = 0.12;
uniform float hull_moving = 0.5;
// the most a hull's light may reach (above 1 the paint is lifted, and the roll-off keeps it short of white)
uniform float hull_cap = 0.95;
instance uniform vec2 rows = vec2(0.0, 1.0);

varying vec2 fp;

void vertex() {
	fp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec3 dec(sampler2D hi, sampler2D lo, vec2 uv, float s) {
	vec3 h = floor(texture(hi, uv).rgb * 255.0 + 0.5);
	vec3 l = floor(texture(lo, uv).rgb * 255.0 + 0.5);
	return (h * 256.0 + l) / s;
}

float covered(int m, vec2 o) {
	if (o.x < 0.0 || o.y < 0.0 || o.x >= 960.0) {
		return 0.0;
	}
	if (m == 0) {
		return o.y < 208.0 ? step(0.5, texture(line_mask, (o + 0.5) / vec2(960.0, 208.0)).a) : 0.0;
	}
	return o.y < 540.0 ? step(0.5, texture(hull_mask, (o + 0.5) / vec2(960.0, 540.0)).a) : 0.0;
}

// a roof lamp's cone at p; on the hall, blocked by the hulls and posts between p and the lamp (five points up the
// ray), so they throw their shadows; what stands in it (mode 1) takes it whole
vec3 cones(vec2 p, bool blocked, int count, bool rim, float dith) {
	vec3 L = vec3(0.0);
	for (int i = 0; i < count; i++) {
		vec4 a = cone_a[i];
		vec2 v = p - a.xy;
		if (v.y < 4.0) {
			continue;
		}
		float r = abs(v.x) / ((rim ? cone_r[i] : 0.0) + v.y * a.z);
		float d = length(v) / cone_c[i].a;
		float hy = i < n_cone ? halo.y : 1.0;
		if (r >= hy || d >= 1.0) {
			continue;
		}
		float k = (r < 1.0 ? a.w * pow(1.0 - r, 0.6) : 0.0) + (i < n_cone ? a.w * halo.x * (1.0 - r / halo.y) : 0.0);
		k *= 1.0 - d * d;
		vec2 u = -normalize(v);
		// what stands between: three rays a little apart (across and along), spreading with distance, and a far
		// blocker counting for less, so a shadow is darkest at a post's foot and soft at its edges and its end, never a
		// hard wedge (Jon, Dec 5: "weird shadow on probate"); stepped in quarters on the cell's dither
		vec2 side = vec2(-u.y, u.x);
		float n = 0.0;
		float wsum = 0.0;
		for (int s = 0; s < 5; s++) {
			float t = s == 0 ? 7.0 : (s == 1 ? 16.0 : (s == 2 ? 30.0 : (s == 3 ? 50.0 : 80.0)));
			float w = 1.0 - t / 110.0;
			for (int j = -1; j <= 1; j++) {
				wsum += w;
				if (blocked && t < length(v) - 8.0) {
					float sp = 1.5 + t * 0.08;
					n += w * covered(1, floor(p + u * (t + float(j) * sp) + side * float(j) * sp + 0.5));
				}
			}
		}
		float occ = floor(n / wsum * 4.0 + dith) / 4.0;
		L += cone_c[i].rgb * k * (1.0 - occ);
	}
	return L;
}

// the light the masks take off this cell (the mock's shade buffer S): five points across each light
vec3 shadows(vec2 p) {
	vec3 S = vec3(0.0);
	for (int i = 0; i < n_sh; i++) {
		vec4 a = sh_a[i];
		vec4 q = sh_p[i];
		if (p.y < q.z || p.y > q.w + 1.0) {
			continue;
		}
		float d = length(p - a.xy) / a.z;
		if (d >= 1.0) {
			continue;
		}
		float n = 0.0;
		for (int s = 0; s < 5; s++) {
			vec2 j = s == 1 ? vec2(-1.0, 0.0) : (s == 2 ? vec2(1.0, 0.0) : (s == 3 ? vec2(0.0, -1.0) : (s == 4 ? vec2(0.0, 1.0) : vec2(0.0))));
			vec2 l = a.xy + j * q.y;
			n += covered(sh_m[i], floor(l + (p - l) * q.x + 0.5));
		}
		S += sh_c[i].rgb * a.w * (1.0 - d) * (1.0 - d) * (n / 5.0) * sh_c[i].a;
	}
	return S;
}

void fragment() {
	vec2 px = floor(fp);
	vec2 cell = clamp(floor(px * 0.5), vec2(0.0), vec2(479.0, 269.0));
	vec2 uv = (cell + 0.5) / vec2(480.0, 270.0);
	vec2 p = cell * 2.0 + 1.0;
	int bi = (int(px.y) & 1) * 2 + (int(px.x) & 1);
	float b = bi == 0 ? 0.0 : (bi == 1 ? 0.5 : (bi == 2 ? 0.75 : 0.25));
	vec3 M = vec3(0.0);
	for (int i = 0; i < n_pt; i++) {
		float d = length(p - pt_a[i].xy) / pt_a[i].z;
		if (d < 1.0) {
			M += pt_c[i].rgb * pt_a[i].w * (1.0 - d) * (1.0 - d);
		}
	}
	vec3 F = vec3(0.0);
	for (int i = 0; i < n_front; i++) {
		float d = length(p - front_a[i].xy) / front_a[i].z;
		if (d < 1.0) {
			F += front_c[i].rgb * front_a[i].w * pow(1.0 - d, 3.0);
		}
	}
	F = floor(F / 18.0 + b) * 18.0 / 255.0;
	if (mode == 2) {
		float u = clamp((px.y - rows.x) / max(1.0, rows.y - rows.x), 0.0, 1.0);
		float g = 1.0 - hull_grade * smoothstep(0.3, 1.0, u);
		vec3 K = hull_key.rgb * hull_key.a * g + cones(p, false, n_cone, false, b) * hull_cone + M * hull_moving;
		K *= lamp_k;
		float km = max(K.r, max(K.g, K.b));
		K *= min(1.0, hull_cap / max(km, 1e-6));
		vec3 Ks = floor(K / 0.1 + b) * 0.1;
		vec4 hc = COLOR;
		vec3 h = hc.rgb * Ks;
		vec3 kk = vec3(0.82);
		h = mix(h, kk + (1.0 - kk) * (1.0 - exp(-(h - kk) / (1.0 - kk))), step(kk, h));
		COLOR = vec4(h + F, hc.a);
	} else {
		float cut = amb_cut * clamp((amb_rows.y - p.y) / (amb_rows.y - amb_rows.x), 0.0, 1.0);
		vec3 L = max(dec(light_hi, light_lo, uv, l_scale) - vec3(cut), vec3(0.0)) + cones(p, mode == 0, n_cone + n_beam, true, b) + M;
		for (int i = 0; i < n_pool; i++) {
			float d = length((p - pool_a[i].xy) / pool_a[i].zw);
			if (d < 1.0) {
				L += pool_c[i].rgb * pool_c[i].a * pow(1.0 - d, 1.3);
			}
		}
		if (mode == 0) {
			L -= shadows(p);
		}
		L *= lamp_k;
		vec4 share = texture(lamp0, uv);
		vec3 Ls = floor(L / 0.2 + b) * 0.2 * (1.0 - (1.0 - tired) * share.r);
		if (mode == 0) {
			vec2 fuv = (px + 0.5) / vec2(960.0, 540.0);
			vec3 a = texture(albedo, fuv).rgb;
			vec3 H = floor(dec(haze_hi, haze_lo, uv, h_scale) / 18.0 + b) * 18.0 * (1.0 - (1.0 - tired) * share.g);
			vec3 rgb = a * Ls + H / 255.0 + F;
			vec4 e = texture(glass, fuv);
			float f = e.a * (px.x < 110.0 ? tired : 1.0);
			COLOR = vec4(mix(rgb, e.rgb, f), 1.0);
		} else {
			vec4 c = COLOR;
			COLOR = vec4(c.rgb * Ls + F, c.a);
		}
	}
}
