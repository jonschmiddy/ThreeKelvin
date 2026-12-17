// LOCAL'S DUST, A MOTE'S PIXELS (`local_dust.gdshader`): what one pixel of a
// mote adds, from its whole offset `d` from the mote's middle. Returns (light,
// how much of it is the core's colour, how much of what is behind it the mote
// covers). Light in 0..~0.45, added. Every level is a step (smooth fills too,
// finely): a level that crept by a hair between two frames must not tip a pixel
// one way and back.
//   GRAIN (0)  one pixel, or a pair along the drift; a sparkle brightens it to the
//              star's colour, and seen closer under a zoom it is a short streak
//   CHIP (1)   a shard of five corners, turned and seen end over end (`pose`), lit
//              on its edges that face the star, dark and a little solid on the far
//              side; a flash of short spikes when its broad face is square to the star

// the brightest a mote's core adds (a channel, before its colour)
const float DUST_PEAK = 0.36;

float dust_bayer4(ivec2 b) {
	const float B[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 q = b & ivec2(3);
	return (B[q.y * 4 + q.x] + 0.5) / 16.0;
}

float dust_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// a light level in steps: dithered between them (an ordered pattern anchored to
// the mote), or, PAINTED, flat steps a pixel artist would pick
float dust_steps(float v, float th, int style) {
	if (v <= 0.0) {
		return 0.0;
	}
	if (style == 1) {
		return floor(v * 3.0 + 0.35) / 3.0;
	}
	return floor(v * 4.0 + th) / 4.0;
}

vec2 dust_rot(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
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
