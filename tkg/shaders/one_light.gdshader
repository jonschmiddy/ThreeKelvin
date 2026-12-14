shader_type canvas_item;
render_mode unshaded, blend_disabled;

// ONE'S ROUND 2 LIGHT TAKES (`OneStyle`, `-- onetake=...`), each 1-3 or 0 off: the sky drawn so far
// (after the one light) read back once more and lit by the system's own sun. One fragment a block.
// Why: docs/why/OneStyle.md#round-2-light-takes

uniform sampler2D sky : hint_screen_texture, filter_nearest;
// (its mipmaps: the gas's broad shapes, for the side a cloud turns to the sun)
uniform sampler2D skym : hint_screen_texture, filter_linear_mipmap;
// B's void (#070a12)
uniform vec3 void_c = vec3(0.027451, 0.039216, 0.070588);
// the sun: where (game px), its drawn radius, its colour (linear, brightest channel 1)
uniform vec2 sun_at = vec2(-9999.0);
uniform float sun_r = 8.0;
uniform vec3 sun_col = vec3(1.0, 0.72, 0.36);
// how far its light reaches into the gas, in its radii
uniform float reach_r = 14.0;
// SUN LIGHTS ITS OWN CLOUD: 1 a warm wash in steps, 2 a lit rim on the edges facing it, 3 the lit
// side and the far side in shade
uniform int sunlit = 0;
// THE SUN'S OWN GLOW on the sky, soft, no rays and no rings: 1 to 3 stronger and wider
uniform int sunglow = 0;
// DEEPER NEBULAS: RADIANT's own light on its cloud (`rad`, the far picture B paints, one texel a
// block) taken as the billows' height and lit from the core over the paint's colours: 1 to 3 deeper
uniform int nebdepth = 0;
uniform sampler2D rad : filter_nearest;
// the galaxy's core, game px, as the one light's (`sky_repaint`'s `core_at`)
uniform vec2 core_at = vec2(-3000.0, -1500.0);

vec3 T(ivec2 p) {
	ivec2 s = textureSize(sky, 0);
	return texelFetch(sky, clamp(p, ivec2(0), s - ivec2(1)), 0).rgb;
}

float L(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

vec3 M(vec2 p, float lod) {
	return textureLod(skym, (p + 0.5) / vec2(textureSize(sky, 0)), lod).rgb;
}

// how much there is over the void
float D(vec3 c) {
	return max(L(c) - L(void_c), 0.0);
}

float R(ivec2 b) {
	ivec2 s = textureSize(rad, 0);
	return L(texelFetch(rad, clamp(b, ivec2(0), s - ivec2(1)), 0).rgb);
}

// the sun's hue in sRGB, its brightest channel 1
vec3 sun_hue() {
	vec3 s = pow(max(sun_col, vec3(0.0)), vec3(1.0 / 2.2));
	return s / max(s.r, max(s.g, s.b));
}

// a lit block is a brighter block: the art's own colour carried up by `gain`, and a little of the sun's
// hue mixed in (`tint`), its brightness kept
vec3 lit(vec3 c, float gain, float tint) {
	vec3 o = void_c + (c - void_c) * gain;
	float l = L(o - void_c);
	vec3 h = sun_hue();
	return mix(o, void_c + h * (l / max(L(h), 1e-3)), tint);
}

// a step of 0..n from x in 0..n, the step's edge a one-block checker half a step wide (PAINTED's
// transitions)
float stepped(float x, ivec2 ip, float n) {
	float chk = ((ip.x + ip.y) & 1) == 1 ? 0.25 : -0.25;
	return clamp(floor(x + chk + 0.5 - 0.25), 0.0, n);
}

vec3 sun_light(ivec2 ip, vec3 c) {
	vec2 p = vec2(ip);
	float d0 = D(c);
	if (d0 < 0.008) {
		return c;
	}
	float reach = max(reach_r * sun_r, 60.0);
	float dist = length(p - sun_at);
	float f = clamp(1.0 - dist / reach, 0.0, 1.0);
	if (f <= 0.0) {
		return c;
	}
	f = pow(f, 1.4);
	vec2 u = normalize(sun_at - p + vec2(1e-3));
	if (sunlit == 1) {
		// a warm wash, three steps out from the sun
		float s = stepped(f * 3.0, ip, 3.0) / 3.0;
		return lit(c, 1.0 + 0.75 * s, 0.5 * s);
	}
	if (sunlit == 2) {
		// the edge facing the sun: the gas thins toward it (read on its broad shape, so a checker in
		// the paint is no edge)
		float dh = D(M(p, 1.0));
		float dn = D(M(p + u * 2.0, 1.0));
		if (dn < dh * 0.72 && d0 > 0.02) {
			float s = f > 0.45 ? 2.0 : (f > 0.1 ? 1.0 : 0.0);
			return lit(c, 1.0 + 0.32 * s, 0.4 * s);
		}
		return c;
	}
	// the side turned to the sun lit, the far side in its shade
	vec2 g = vec2(D(M(p + vec2(2.0, 0.0), 2.0)) - D(M(p - vec2(2.0, 0.0), 2.0)),
		D(M(p + vec2(0.0, 2.0), 2.0)) - D(M(p - vec2(0.0, 2.0), 2.0)));
	vec3 n = normalize(vec3(-g * 30.0, 1.0));
	vec3 lv = normalize(vec3(u, 0.55));
	float sh = dot(n, lv) / lv.z;
	float s = stepped(clamp((sh - 0.75) / 0.35, 0.0, 2.0), ip, 2.0);
	if (s > 1.5) {
		return lit(c, 1.0 + 0.95 * f, 0.5 * f);
	}
	if (s > 0.5) {
		return lit(c, 1.0 + 0.3 * f, 0.25 * f);
	}
	vec3 o = void_c + (c - void_c) * (1.0 - 0.5 * f);
	return mix(o, o * vec3(0.85, 0.9, 1.2), 0.5 * f);
}

vec3 sun_glow(ivec2 ip, vec3 c) {
	float rr = sunglow == 1 ? 2.6 : (sunglow == 2 ? 3.6 : 5.0);
	float k = sunglow == 1 ? 0.07 : (sunglow == 2 ? 0.11 : 0.16);
	float d = length(vec2(ip) - sun_at) / max(sun_r, 1.0);
	float g = clamp(1.0 - (d - 0.8) / (rr - 0.8), 0.0, 1.0);
	g = g * g;
	if (g <= 0.0) {
		return c;
	}
	// (added light in the sun's colour; the gas or band under it a little brighter too, never so much
	// that the glow reads as the band's blue on one side and the sun's on the other)
	return clamp(c + sun_hue() * k * g + (c - void_c) * g * 0.4, 0.0, 1.0);
}

// RADIANT's light a block round p (its billows' broad shapes)
float Rb(vec2 p) {
	ivec2 b = ivec2(round(p));
	return (R(b) * 4.0 + R(b + ivec2(1, 0)) + R(b - ivec2(1, 0)) + R(b + ivec2(0, 1)) + R(b - ivec2(0, 1))) / 8.0;
}

vec3 neb_depth(ivec2 ip, vec3 c) {
	if (D(c) < 0.008) {
		return c;
	}
	// every billow a body: its height RADIANT's own light, its side toward the core lit and its far
	// side in shade, in the one light's four flat steps
	vec2 p = vec2(ip);
	vec2 g = vec2(Rb(p + vec2(2.0, 0.0)) - Rb(p - vec2(2.0, 0.0)), Rb(p + vec2(0.0, 2.0)) - Rb(p - vec2(0.0, 2.0)));
	float k = nebdepth == 1 ? 16.0 : (nebdepth == 2 ? 28.0 : 40.0);
	vec3 n = normalize(vec3(-g * k, 1.0));
	vec2 u = normalize(core_at - p + vec2(1e-3));
	vec3 lv = normalize(vec3(u, 0.6));
	float sh = dot(n, lv) / lv.z;
	float s = stepped(clamp((sh - 0.45) / 0.35, 0.0, 3.0), ip, 3.0);
	float q = s < 0.5 ? 0.38 : (s < 1.5 ? 0.72 : (s < 2.5 ? 1.2 : 1.75));
	if (nebdepth == 1) {
		q = mix(q, 1.0, 0.5);
	}
	if (nebdepth == 3) {
		// the folds: where RADIANT's light dips under its surroundings, deep
		float near = Rb(p);
		float far = (Rb(p + vec2(5.0, 0.0)) + Rb(p - vec2(5.0, 0.0)) + Rb(p + vec2(0.0, 5.0)) + Rb(p - vec2(0.0, 5.0))) / 4.0;
		float r = (near + 0.01) / (far + 0.01);
		q *= r < 0.6 ? 0.45 : (r < 0.8 && ((ip.x + ip.y) & 1) == 1 ? 0.45 : 1.0);
	}
	vec3 o = void_c + (c - void_c) * q;
	// (the shade a little cooler, the lit side a little paler)
	o = s < 1.5 ? mix(o, o * vec3(0.85, 0.9, 1.25), 0.5) : mix(o, vec3(L(o)) * vec3(1.05, 1.03, 1.0), 0.18 * (s - 1.0));
	return clamp(o, 0.0, 1.0);
}

void fragment() {
	ivec2 ip = ivec2(floor(SCREEN_UV / SCREEN_PIXEL_SIZE));
	vec3 c = T(ip);
	if (nebdepth > 0) {
		c = neb_depth(ip, c);
	}
	if (sunlit > 0) {
		c = sun_light(ip, c);
	}
	if (sunglow > 0) {
		c = sun_glow(ip, c);
	}
	COLOR = vec4(c, 1.0);
}
