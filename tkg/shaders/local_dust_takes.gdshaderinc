// LOCAL'S DUST TAKES (`LocalDustTakes`, `-- localdust=1|2|3`): what one pixel of a take's mote
// adds, from its whole offset `d` from the mote's middle. Returns (light, how much of it is the
// core's colour, how much of what is behind it the mote covers). Needs local_dust_kit first.
//   5 GRAIN  one pixel, or a pair along the drift; a sparkle brightens it to the star's colour
//   6 CHIP   a shard of five corners, turned and seen end over end (`pose`), lit on its edges that
//            face the star, dark and a little solid on the far side; a flash when its face is square
//   7 VEIL   a thin streamer along the drift, its middle line and thickness slowly changing and
//            thicker parts flowing along it (`pose` is its clock), lit on the edge toward the star

vec2 dust_rot(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
}

// a level in steps for the faint, wide veils: SIMPLIFIED dithered in eighths, PAINTED flat sixths
// with a checker between two, RADIANT fine
float dust_veil_steps(float v, float th, ivec2 rel, int style) {
	if (v <= 0.0) {
		return 0.0;
	}
	if (style == 1) {
		float f = v * 6.0;
		float lo = floor(f);
		bool up = fract(f) > 0.5 && ((rel.x + rel.y) & 1) == 0;
		return (lo + (up ? 1.0 : 0.0)) / 6.0;
	}
	if (style == 2) {
		return floor(v * 32.0 + th) / 32.0;
	}
	return floor(v * 8.0 + th) / 8.0;
}

vec3 dust_grain(vec2 d, float R, float seed, float inten, float gl, float vis, float th, int style) {
	float v = 0.0;
	float core = 0.0;
	float dist = length(d);
	if (R <= 1.2) {
		// (a pair lies along the drift, its second pixel dimmer)
		float side = seed < 0.5 ? -1.0 : 1.0;
		if (d.y == 0.0 && d.x == 0.0) {
			v = inten * (1.0 + 1.1 * gl);
			core = 0.3 + 0.7 * gl;
		} else if (R >= 0.9 && d.y == 0.0 && d.x == side) {
			v = inten * 0.55 * (1.0 + 0.8 * gl);
		} else if (gl > 0.5 && inten > 0.45 && abs(d.x) + abs(d.y) == 1.0) {
			// at its sparkle's height a bright grain shows a faint cross
			v = (gl - 0.5) * 0.9 * inten;
			core = 1.0;
		}
	} else {
		// seen closer (a zoom): a short streak along the drift, never a round dot
		float e = length(vec2(d.x / R, d.y / max(R * 0.3, 0.5)));
		v = e <= 0.45 ? 1.0 : pow(clamp(1.0 - (e - 0.45) / 0.55, 0.0, 1.0), 1.5) * 0.6;
		v *= inten * (1.0 + 0.8 * gl);
		core = e <= 0.45 ? 0.4 + 0.6 * gl : 0.0;
	}
	float q = dust_steps(min(v, 1.3) * vis, th, style);
	float soft = 0.0;
	if (style == 2 && dist < 2.5) {
		// RADIANT: the light it catches spills a little round it
		soft = floor(0.05 * inten * vis * (1.0 + gl) * exp(-dist * dist * 0.6) * 48.0 + 0.5) / 48.0;
	}
	return vec3((q + soft) * DUST_PEAK, core, 0.0);
}

vec3 dust_chip(vec2 d, float R, float seed, vec2 to_star, float inten, float fl, float vis, float pose, float th, int style) {
	float a = floor(pose) * (6.2831853 / 16.0);
	float fz = fract(pose);
	vec2 q = dust_rot(d, -a);
	// its five corners round its middle: a shard, long along x, foreshortened as it tumbles
	float wide = 0.42 + 0.2 * dust_hash(vec2(seed * 71.0, 3.0));
	vec2 P[5];
	for (int k = 0; k < 5; k++) {
		float ang = (float(k) + 0.6 * (dust_hash(vec2(seed * 13.0, float(k))) - 0.5)) * 1.2566371;
		float rad = (k == 0 || k == 3 ? 1.0 : 0.55 + 0.45 * dust_hash(vec2(seed * 29.0, float(k) + 7.0))) * R;
		P[k] = vec2(cos(ang) * rad * fz, sin(ang) * rad * wide);
	}
	bool inside = true;
	float near_d = 99.0;
	vec2 near_n = vec2(0.0);
	for (int k = 0; k < 5; k++) {
		vec2 p0 = P[k];
		vec2 e = P[(k + 1) % 5] - p0;
		float el = max(length(e), 0.001);
		float s = (e.x * (q.y - p0.y) - e.y * (q.x - p0.x)) / el;
		float s0 = (e.x * (-p0.y) - e.y * (-p0.x)) / el;
		if (s * s0 < 0.0 && abs(s) > 0.35) {
			inside = false;
		}
		float dd = abs(s);
		if (dd < near_d) {
			near_d = dd;
			vec2 n = vec2(e.y, -e.x) / el;
			near_n = dot(n, p0) < 0.0 ? -n : n;
		}
	}
	if (!inside) {
		// ITS FLASH: short spikes of the star's light from its middle while its face is square
		float along = abs(d.x) + abs(d.y);
		if (fl > 0.55 && (abs(d.x) < 0.5 || abs(d.y) < 0.5) && along >= 1.0) {
			float len = R + 1.0 + 2.0 * fl;
			if (along < len) {
				float sv = dust_steps((fl - 0.55) * 2.0 * inten * (1.0 - along / len) * vis, th, style);
				return vec3(sv * DUST_PEAK, 1.0, 0.0);
			}
		}
		return vec3(0.0);
	}
	// THREE TONES: the side toward the star bright, its middle grey, the far side dark and a little
	// solid (a pixel's way out: its nearest edge's, leaned toward its way from the middle)
	float lit = 0.0;
	if (length(d) > 0.5) {
		vec2 out_n = normalize(dust_rot(near_n, a) + 0.7 * normalize(d));
		lit = dot(out_n, to_star);
	}
	float L;
	float core = 0.0;
	float cover;
	if (lit > 0.3) {
		L = 0.9 + 0.35 * lit;
		core = 0.6 * smoothstep(0.3, 1.0, lit);
		cover = 0.25;
	} else if (lit > -0.35) {
		// (its broad face, lighter the squarer it turns to you)
		L = 0.45 + 0.3 * (fz - 0.45);
		cover = 0.45;
	} else {
		L = 0.12;
		cover = 0.65;
	}
	L = max(L, fl * 1.15);
	core = max(core, fl);
	float qv = dust_steps(L * inten * vis, th, style);
	if (style == 2) {
		qv += floor(0.06 * inten * vis * max(lit, 0.0) * 32.0 + 0.5) / 32.0;
	}
	return vec3(qv * DUST_PEAK, core, cover * vis);
}

vec3 dust_veil(vec2 d, float R, float seed, vec2 to_star, float inten, float aux, float vis, float t, float th, ivec2 rel, int style) {
	float L = max(R, 1.0);
	float H = max(aux, 1.0) * 0.72;
	float u = d.x / L;
	if (abs(u) > 1.0) {
		return vec3(0.0);
	}
	float taper = pow(1.0 - u * u, 1.4);
	// its middle line and thickness changing slowly, and thicker parts flowing along it a few px a
	// second -- all of it travelling the way the veil drifts (`t` carries the drift's sign: a ripple
	// against it, over the veil's whole-pixel steps, sawed its dither back and forth)
	float yc = H * 0.5 * sin(u * 2.1 + seed * 6.283 - t * 0.19) * (0.7 + 0.3 * cos(u * 3.3 + seed * 2.0 - t * 0.12));
	float w = H * (0.42 + 0.22 * sin(u * 3.6 + seed * 9.0 - t * 0.15)) * taper + 0.8;
	float dy = d.y - yc;
	float flow = 2.0 + 3.0 * fract(seed * 7.31);
	float s = d.x - flow * t;
	float lump = 0.55 + 0.45 * sin(s * 0.09 + seed * 13.0) * sin(s * 0.041 + seed * 5.0);
	float body = exp(-(dy * dy) / (w * w)) * taper * lump;
	// lit on the edge toward the star, and toward the star's end
	float lit = 1.0 + 0.6 * clamp(-dy * to_star.y / w, -1.0, 1.0) + 0.25 * u * to_star.x;
	float v = body * 0.9 * lit * inten * vis;
	float q = dust_veil_steps(v, th, rel, style);
	return vec3(q * DUST_PEAK, clamp((lit - 1.0) * 0.8, 0.0, 0.5) * step(0.2, q), 0.0);
}

vec3 dust_take_pixel(int kind, vec2 d, float R, float seed, vec2 to_star, float inten, float aux, float vis, float pose, float th, ivec2 rel, int style) {
	if (kind == 5) {
		return dust_grain(d, R, seed, inten, aux, vis, th, style);
	}
	if (kind == 6) {
		return dust_chip(d, R, seed, to_star, inten, aux, vis, pose, th, style);
	}
	return dust_veil(d, R, seed, to_star, inten, aux, vis, pose, th, rel, style);
}
