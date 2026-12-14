// ONE'S MOTION on the map's cloud (`OneMotion.map`, ONE only; off, nothing here changes a pixel).
// Why: docs/why/OneMotion.md#map-drift and #map-supernova

// THE GAS DRIFTS AND CURLS: its clock, held in its poses (2 a second), and on (1) or off (0)
uniform vec2 one_drift = vec2(0.0);
// ROUND 4's takes (`OneMotion.move`, a harness's `onemove=drift:N`): 0 today's, 1 eddies, 2 depth
// layers, 3 swirls, -1 today's held at one clock. A take's clock is the frame's own (a pose a frame),
// and B's own block drift is off under any of them (`blk_drift`: its layers stepped a block all at
// once every few seconds). Why: docs/why/OneMotion.md#round-4
uniform int one_drift_take = 0;
// take 3's swirls: each one's centre on the gas's sky, its radius (px) and its phase; how many
uniform vec4 one_swirl[3];
uniform int one_swirl_n = 0;

// (a stream function's curl: a field of offsets that never bunches the gas or thins it, so each patch
// turns and slides past its neighbours)
vec2 oneCurl(vec2 q) {
	float e = 0.3;
	float a = kitSnoise2(q + vec2(0.0, e)) - kitSnoise2(q - vec2(0.0, e));
	float b = kitSnoise2(q + vec2(e, 0.0)) - kitSnoise2(q - vec2(e, 0.0));
	return vec2(a, -b) / (2.0 * e);
}

// TAKE 1, EDDIES: many small eddies, each patch of gas turning on its own (two scales of curl, 50 and
// 24 px, each wandering round its own loop), over a slower slide along the current than today's
vec2 oneEddies(vec2 sp, float t) {
	vec2 dir = normalize(vec2(0.55, -0.16));
	float a1 = 6.2831853 * t / 36.0, a2 = 6.2831853 * t / 24.0;
	vec2 w = oneCurl(sp / 50.0 + 0.55 * vec2(cos(a1), sin(a1))) * 5.0
		+ oneCurl(sp / 24.0 + vec2(7.3, 2.1) + 0.5 * vec2(sin(a2), cos(a2))) * 2.2;
	float L = length(w);
	w *= L > 14.0 ? 14.0 / L : 1.0;
	return dir * 48.0 * sin(t / 30.0) + w;
}

// TAKE 3, SWIRLS: the gas turning slowly round a few points (the sun's place, the densest knots), the
// inner gas turning faster than the outer, so it winds into a spiral and, over minutes, back
vec2 oneSwirls(vec2 sp, float t) {
	vec2 q = sp;
	for (int i = 0; i < 3; i++) {
		if (i >= one_swirl_n) {
			break;
		}
		vec4 s = one_swirl[i];
		vec2 d = q - s.xy;
		float r = length(d) / s.z;
		float th = 1.05 * sin(6.2831853 * t / 150.0 + s.w) * exp(-r * r);
		float c = cos(th), sn = sin(th);
		q = s.xy + vec2(c * d.x - sn * d.y, sn * d.x + c * d.y);
	}
	vec2 w = sp - q;
	float L = length(w);
	return w * (L > 70.0 ? 70.0 / L : 1.0);
}

// the cloud's own point `sp` carried along the current and curled, in whole blocks: a slow slide along
// the current (to and fro over minutes, 2 px a second at most) and a smooth curl turning over it
vec2 oneDrifted(vec2 sp) {
	if (one_drift.y < 0.5) {
		return sp;
	}
	float t = one_drift.x;
	if (one_drift_take == 1) {
		return sp - floor(oneEddies(sp, t) / 2.0 + 0.5) * 2.0;
	} else if (one_drift_take == 2) {
		return sp;
	} else if (one_drift_take == 3) {
		return sp - floor(oneSwirls(sp, t) / 2.0 + 0.5) * 2.0;
	}
	vec2 dir = normalize(vec2(0.55, -0.16));
	vec2 q = sp / 150.0;
	vec2 w = vec2(kitSnoise2(q + vec2(t * 0.05, 0.0)), kitSnoise2(q + vec2(4.7, 1.9 - t * 0.05)));
	return sp - floor((dir * 70.0 * sin(t / 35.0) + w * 6.0) / 2.0 + 0.5) * 2.0;
}

// TAKE 2, DEPTH LAYERS: each of the cloud's layers (B's far, mid and near sheets; a shell's far gas,
// body and veil) slides on its own, the far ones slow and the near ones faster, each its own way, so
// gas slides past gas; a slow ripple in each keeps a layer from stepping a block all at once. `speed`
// is the layer's own (`blk_drift`'s: 0.30 far to 1.1 near), `P` where it is read. In whole blocks.
vec2 oneLayer(float speed, vec2 P) {
	if (one_drift_take != 2 || one_drift.y < 0.5) {
		return vec2(0.0);
	}
	float t = one_drift.x;
	float d = clamp((speed - 0.3) / 0.8, 0.0, 1.0);
	float an = mix(0.25, -1.55, d);
	float amp = mix(22.0, 56.0, d);
	float v = mix(0.55, 1.9, d);
	vec2 q = P / 140.0 + vec2(speed * 7.0, speed * 3.0);
	vec2 w = vec2(kitSnoise2(q + vec2(t * 0.04, 0.0)), kitSnoise2(q + vec2(3.1, -t * 0.04))) * 4.0;
	return floor((vec2(cos(an), sin(an)) * amp * sin(t * v / amp + speed * 5.0) + w) / 2.0 + 0.5) * 2.0;
}

// THE SUPERNOVA LIGHTS THE GAS: whole steps up the gas's own ramp round where it went (where it went
// on the gas's sky, how long ago, on (1) or off (0))
uniform vec4 one_nova = vec4(-9999.0, -9999.0, -1.0, 0.0);
// ROUND 4's takes (`onemove=nova:N`): 0 today's, 1 today's bands on the frame's clock, 2 one wash,
// 3 a ring running out (a light echo)
uniform int one_nova_take = 0;

// (a take's light as steps up the gas's ramp: whole steps (1, 3), or a fraction the band memory cuts
// along the gas's own shading (2), so the light's edge follows the gas, not a circle)
float oneNovaTake(vec2 sp) {
	float age = one_nova.z;
	float d = length((sp - one_nova.xy) * vec2(1.0, 1.15));
	if (one_nova_take == 1) {
		// today's falloff, its strength and reach moving every frame: up in half a second, then down
		// smoothly from four steps to none at 12 s, reaching further as it dims
		float I = 4.2 * smoothstep(0.0, 0.5, age) * pow(1.0 - clamp((age - 1.0) / 11.0, 0.0, 1.0), 1.3);
		float r0 = mix(26.0, 84.0, min(age / 12.0, 1.0));
		return floor(I / (1.0 + (d / r0) * (d / r0)));
	} else if (one_nova_take == 2) {
		// all the gas near it up together: two and a half steps in a second, held, then down to none
		// at 12 s
		float W = 2.5 * smoothstep(0.0, 1.0, age) * (1.0 - smoothstep(3.0, 12.0, age));
		float f = 1.0 / (1.0 + pow(d / 130.0, 4.0));
		return W * f;
	} else if (one_nova_take == 3) {
		// a ring running out at 26 px a second, about 30 px wide, four steps up at first, one by 12 s
		float R = 26.0 * age;
		float w = 12.0 + 1.2 * age;
		float I = 4.0 * smoothstep(0.0, 0.4, age) * (1.0 - 0.65 * clamp(age / 12.0, 0.0, 1.0)) * (1.0 - smoothstep(11.0, 13.0, age));
		return floor(I * exp(-pow((d - R) / w, 2.0)) + 0.25);
	}
	return 0.0;
}

// a soft falloff cut in whole steps, wider as it dims: three, two, one, out at 12 s
float oneNovaStep(vec2 sp) {
	if (one_nova.w < 0.5 || one_nova.z < 0.0) {
		return 0.0;
	}
	if (one_nova_take > 0) {
		return oneNovaTake(sp);
	}
	// (the light moves in half-second steps, as the chart's does)
	float age = floor(one_nova.z * 2.0) / 2.0;
	float d = length((sp - one_nova.xy) * vec2(1.0, 1.15));
	float r0 = mix(22.0, 70.0, min(age / 12.0, 1.0));
	float I = age < 3.0 ? 3.4 : (age < 7.0 ? 2.4 : (age < 12.0 ? 1.4 : 0.0));
	return floor(I / (1.0 + (d / r0) * (d / r0)));
}
// (a shell's or strands' gas, not drawn in steps here: light as the weather's, in proportion to the gas
// there (its colour `c0` and its light `Lev`), so the bright gas the brightest and the sky none)
vec3 oneNovaLev(vec2 sp, vec3 c0, vec3 Lev) {
	return 0.35 * oneNovaStep(sp) * (c0 + Lev);
}

// ROUND 4's world shadows, take 3 (`onemove=shadow:3`, `OneShadow`): a soft shade one step down the
// gas's own ramp, set before the band memory so its edge follows the gas's shading, not a line. Each
// caster: its place on the screen, its drawn radius, its shadow's length; and where its light is.
uniform vec4 one_sh[24];
uniform vec2 one_sh_from[24];
uniform int one_sh_n = 0;

// how far down its ramp the gas at screen point `b` is shaded (0 none, 1 a step), smooth at the sides
// and along the length
float oneShade(vec2 b) {
	float k = 0.0;
	for (int i = 0; i < 24; i++) {
		if (i >= one_sh_n) {
			break;
		}
		vec4 c = one_sh[i];
		vec2 away = c.xy - one_sh_from[i];
		if (length(away) < 0.5 || c.z <= 0.0) {
			continue;
		}
		vec2 u = normalize(away);
		vec2 d = b - c.xy;
		float s = dot(d, u);
		float w = abs(d.x * u.y - d.y * u.x) / c.z;
		if (s <= 0.0 || s >= c.w || w >= 1.0) {
			continue;
		}
		float along = 1.0 - smoothstep(0.35 * c.w, c.w, s);
		float across = 1.0 - smoothstep(0.55, 1.0, w);
		k = max(k, along * across);
	}
	return k;
}
