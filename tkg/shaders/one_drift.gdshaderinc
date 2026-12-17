// ONE'S DRIFT ON THE MAP'S GAS (`OneMotion.map`, ONE only; off, nothing here changes a pixel): the cloud a
// system sits in (`one_map.gdshaderinc`) and the field's far clouds in a clear sky (`field_deep`) move
// the same way. Needs `chart_kit.gdshaderinc`'s `kitSnoise2`. Why: docs/why/OneMotion.md#map-drift

// THE GAS DRIFTS AND SWIRLS (Jon, Dec 14: "a combo of 2 and three"): its clock (the frame's own, s)
// and on (1) or off (0). Every offset is read between blocks (the bake's own filter), so the cloud
// never steps a block at once. Why: docs/why/OneMotion.md#map-drift
uniform vec2 one_drift = vec2(0.0);
// the swirls: each one's centre on the gas's sky, its radius (px) and its phase (0 or a half turn at
// the clock they were found at, so each starts unwound); how many
uniform vec4 one_swirl[3];
uniform int one_swirl_n = 0;
// how much of round 4's movement it moves, its reach and so its speed with it (Jon, Dec 17: "like half to a
// 1/3 as much. Keep the smoothness"; a third, `OneMotion.DRIFT_K`): the offsets scaled, the clock not, so it still
// changes every frame. Why: docs/why/OneMotion.md#less-drift
uniform float one_drift_k = 1.0;
// the most a swirl and a layer's slide carry the gas, px: together inside the bake's margin (96 px)
const float ONE_SWIRL_MOST = 44.0;
const float ONE_SLIDE_MOST = 40.0;

// THE SWIRLS: the gas turning slowly round the sun's place and the two thickest places in view, the
// inner gas faster than the outer, so it winds into a spiral and, over minutes, back
vec2 oneSwirls(vec2 sp, float t) {
	vec2 q = sp;
	for (int i = 0; i < 3; i++) {
		if (i >= one_swirl_n) {
			break;
		}
		vec4 s = one_swirl[i];
		vec2 d = q - s.xy;
		float r = length(d) / s.z;
		float th = 0.9 * sin(6.2831853 * t / 150.0 + s.w) * exp(-r * r);
		float c = cos(th), sn = sin(th);
		q = s.xy + vec2(c * d.x - sn * d.y, sn * d.x + c * d.y);
	}
	vec2 w = sp - q;
	float L = length(w);
	return w * (L > ONE_SWIRL_MOST ? ONE_SWIRL_MOST / L : 1.0);
}

// the cloud's own point `sp` carried round the swirls (every layer alike)
vec2 oneDrifted(vec2 sp) {
	if (one_drift.y < 0.5) {
		return sp;
	}
	return sp - one_drift_k * oneSwirls(sp, one_drift.x);
}

// THE LAYERS: each of the cloud's layers (`flowed`'s `speed`: the far gas 0.35, the body 0.65, the veil
// 1.1) slides its own way over the swirls, the far one slow and the near ones faster, so gas slides past
// gas; a slow ripple in each, so no layer moves as one sheet. `P` is where it is read.
vec2 oneLayer(float speed, vec2 P) {
	if (one_drift.y < 0.5) {
		return vec2(0.0);
	}
	float t = one_drift.x;
	float d = clamp((speed - 0.3) / 0.8, 0.0, 1.0);
	float an = mix(0.25, -1.55, d);
	float amp = mix(18.0, ONE_SLIDE_MOST - 6.0, d);
	float v = mix(0.55, 1.9, d);
	vec2 q = P / 140.0 + vec2(speed * 7.0, speed * 3.0);
	vec2 w = vec2(kitSnoise2(q + vec2(t * 0.04, 0.0)), kitSnoise2(q + vec2(3.1, -t * 0.04))) * 6.0;
	return one_drift_k * (vec2(cos(an), sin(an)) * amp * sin(t * v / amp + speed * 5.0) + w);
}
