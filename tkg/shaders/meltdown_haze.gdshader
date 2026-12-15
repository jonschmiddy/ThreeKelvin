shader_type canvas_item;
render_mode unshaded;

// Meltdown's wall of heat over the sky behind the ships (`MeltdownFx`): a band behind a front going
// `dir`, its rows a cell ahead or behind, where the sky drawn before it is read back and shifted
// sideways in whole steps of the sky's two-pixel grid, row by row, with a warm rim in Bayer steps.
// Outside the band nothing is written. Why: docs/why/MeltdownFx.md#meltdown-heat

uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
// where the wall started and how far it has gone, local px
uniform vec2 origin = vec2(0.0);
uniform float dir = 1.0;
uniform float front = 0.0;
uniform float band = 40.0;
// how far the rows shift, in steps of two pixels, and the rim's level
uniform float amp = 1.0;
uniform float glow = 1.0;
uniform float tick = 0.0;

varying vec2 lp;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 cell = floor(floor(lp) / 2.0);
	vec2 c2 = cell * 2.0 + 1.0;
	// the wall's edge rolls: each row a little ahead or behind, in whole cells
	float wob = 2.0 * round(sin(cell.y * 0.31 + tick * 0.9) * 1.5 + sin(cell.y * 0.11 - tick * 0.6));
	float d = front + wob - (c2.x - origin.x) * dir;
	if (d < 0.0 || d > band) {
		discard;
	}
	float k = 1.0 - d / band;
	float sh = 2.0 * round(sin(cell.y * 1.3 + tick * 2.1) * amp * (0.4 + k));
	vec3 c = textureLod(screen, SCREEN_UV + vec2(sh, 0.0) * SCREEN_PIXEL_SIZE, 0.0).rgb;
	float b = BAYER[int(mod(cell.y, 4.0)) * 4 + int(mod(cell.x, 4.0))] / 16.0;
	float g = floor(glow * k * k * 4.0 + b) / 4.0;
	c += vec3(0.8, 0.392, 0.11) * g * 0.45;
	COLOR = vec4(c, 1.0);
}
