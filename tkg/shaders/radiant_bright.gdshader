shader_type canvas_item;
render_mode unshaded, blend_disabled;

// RADIANT'S GLOW, step one (`RadiantGlow`, direction C of Nov 7: "glow and
// colour"): what of the finished picture is bright enough to glow. One texel a
// 2x2 block. Out: the light above the threshold, in its own colour pushed
// toward its hue (a lamp's spill is the lamp's colour, never grey), stored as a
// square root so the faint tails keep their steps in 8 bits. The glow pass
// reads this through the back buffer's blurred levels (`radiant_glow`).

uniform sampler2D src : filter_nearest;
// where light starts to glow (linear, the brightest channel) and how soft the knee is
uniform float thr = 0.32;
uniform float knee = 0.18;
// how much a saturated light outglows a white one of the same brightness
uniform float hue_k = 1.6;
// ONE (`DisplaySettings.ONE`): no star glows, a lone bright block or its arm, nor a sun's
// disc (centre and radius, canvas px; radius 0 none); the gas and the worlds still do
uniform bool clean_stars = false;
uniform vec2 canvas = vec2(960.0, 540.0);
uniform vec3 sun_cut = vec3(0.0);
uniform vec3 sun2_cut = vec3(0.0);

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float lb(ivec2 b) { return lum(texelFetch(src, b, 0).rgb); }
bool star(ivec2 b) {
	float lc = lb(b);
	float ln = max(max(lb(b + ivec2(1, 0)), lb(b - ivec2(1, 0))), max(lb(b + ivec2(0, 1)), lb(b - ivec2(0, 1))));
	return lc > 0.12 && lc - ln > 0.07;
}
bool point(vec2 uv) {
	ivec2 b = ivec2(floor(uv * vec2(textureSize(src, 0))));
	return star(b) || star(b + ivec2(1, 0)) || star(b - ivec2(1, 0)) || star(b + ivec2(0, 1)) || star(b - ivec2(0, 1));
}

vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }

void fragment() {
	vec3 c = lin(texture(src, UV).rgb);
	float m = max(c.r, max(c.g, c.b));
	float e = max(m - thr, 0.0);
	// a soft knee: the threshold is not a line round every lamp
	e = e * e / (e + knee);
	vec3 hue = c / max(m, 1e-4);
	float sat = 1.0 - min(hue.r, min(hue.g, hue.b));
	// coloured light carries further than white: the spill is the source's colour
	hue = pow(hue, vec3(1.0 + sat * 0.8));
	if (clean_stars) {
		vec2 px = UV * canvas;
		if ((sun_cut.z > 0.0 && length(px - sun_cut.xy) < sun_cut.z) || (sun2_cut.z > 0.0 && length(px - sun2_cut.xy) < sun2_cut.z) || point(UV)) {
			e = 0.0;
		}
	}
	COLOR = vec4(sqrt(clamp(hue * e * (1.0 + hue_k * sat), 0.0, 1.0)), 1.0);
}
