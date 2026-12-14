shader_type canvas_item;
render_mode unshaded;

// ONE's stars over the paint (`DisplaySettings.ONE`): the far picture's own star blocks and
// their plus arms, as SIMPLIFIED draws them; everything else is the paint's. Why: docs/why/OneStyle.md#stars

uniform sampler2D src : filter_nearest;
uniform vec2 blocks = vec2(480.0, 270.0);

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float lb(ivec2 b) { return lum(texelFetch(src, b, 0).rgb); }

// the band memory's own test (`sector_b_state`): a block much brighter than all four round it
bool star(ivec2 b) {
	float lc = lb(b);
	float ln = max(max(lb(b + ivec2(1, 0)), lb(b - ivec2(1, 0))), max(lb(b + ivec2(0, 1)), lb(b - ivec2(0, 1))));
	return lc > 0.12 && lc - ln > 0.07;
}

void fragment() {
	ivec2 b = ivec2(floor(UV * blocks));
	vec3 c = texelFetch(src, b, 0).rgb;
	bool on = star(b);
	// (an arm: beside a star, brighter than the block past it)
	for (int i = 0; i < 4 && !on; i++) {
		ivec2 d = i == 0 ? ivec2(1, 0) : (i == 1 ? ivec2(-1, 0) : (i == 2 ? ivec2(0, 1) : ivec2(0, -1)));
		on = star(b + d) && lb(b) - lb(b - d) > 0.04;
	}
	if (!on) discard;
	COLOR = vec4(c, 1.0);
}
