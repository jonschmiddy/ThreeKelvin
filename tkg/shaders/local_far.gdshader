shader_type canvas_item;
render_mode unshaded, blend_disabled;

// LOCAL'S FAR SKY (`LocalSky`): what is behind the system seen side on, at
// infinity -- the distant galaxies and three depths of stars every chart style
// keeps (`chart_bg.gdshaderinc`), sliding on the LOCAL camera's moves each by
// its own depth (`u_skyPan`: the camera's travel in game px, never anything
// else); in a clear sky the system's own star's light round it, breathing, and
// the galaxy's band as a crowd of faint stars (the sector map's clear sky).
// Drawn in 2x2 blocks: one fragment a block, its centre in game px.

#include "res://shaders/chart_kit.gdshaderinc"
#include "res://shaders/chart_bg.gdshaderinc"
#include "res://shaders/field_zoom.gdshaderinc"

// the frame's centre in game px (the sky's own origin)
uniform vec2 centre = vec2(480.0, 270.0);
uniform vec3 void_lin = vec3(0.0018, 0.0022, 0.0042);
uniform float expo = 1.0;
// stars at all (a thick cloud in front hides them anyway; it is drawn over this)
uniform float stars_seen = 1.0;
// A CLEAR SKY'S SUN: its light round it (linear colour, brightest channel 1),
// where it is (game px), how strong and how far, its breath
uniform vec3 star_light = vec3(1.0, 0.72, 0.36);
uniform vec2 star_at = vec2(480.0, 80.0);
uniform float glow_k = 0.0;
uniform float glow_r = 90.0;
uniform float breath = 1.0;
// THE GALAXY'S BAND, a crowd of faint stars along a line through the frame:
// its direction, its distance from the centre, its half width (px); 0: none
uniform vec2 band_n = vec2(0.2, 0.98);
uniform float band_off = 0.0;
uniform float band_w = 0.0;
// the grid in blocks and a block's game px: LOCAL's 480 x 270 of 2 (an Exchange window's, its room's pixels of 1)
uniform vec2 blocks = vec2(480.0, 270.0);
uniform float block_px = 2.0;

void fragment() {
	vec2 g = (floor(SCREEN_UV * blocks) + 0.5) * block_px;
	vec2 sp = g - centre;
	// (zoomed a step a distance: `field_zoom.gdshaderinc`)
	vec3 c = void_lin + (fz_on ? fzLight(sp, stars_seen) : bgLight(sp, stars_seen)) * expo;
	// (zoomed, the band is the neighbourhood's: gone by the chart, or off by `fz_band`)
	float bk = fz_on ? fz_band * fzNear() : 1.0;
	if (band_w > 0.0 && bk > 0.0) {
		// (sliding with the mid stars' depth; zoomed, its stars fade as the deep ones do)
		vec2 q = fz_on ? fzAtL(sp, fzF(0.10, 0.08, 0.3), -0.1) - vec2(u_skySeed * 37.0, u_skySeed * 11.0) : sp - u_skyPan * 0.10;
		// (zoomed, each system's band its own in a run: its own lie and brightness)
		vec3 bv = fz_on ? fzSys(37) : vec3(0.5, 0.5, 0.5);
		float ba = (bv.x - 0.5) * 2.4;
		vec2 bn = fz_on ? mat2(vec2(cos(ba), sin(ba)), vec2(-sin(ba), cos(ba))) * band_n : band_n;
		bk *= fz_on ? mix(0.45, 1.25, bv.y) : 1.0;
		float d = dot(q, bn) - band_off;
		float w = exp(-d * d / (band_w * band_w));
		float lump = 0.6 + 0.4 * kitFbm2(q / 260.0 + vec2(u_skySeed, 3.0), 3);
		float bsl = fz_on ? fzSL(-0.1) * fzM(fzF(0.10, 0.08, 0.3)) : 1.0;
		float bw = fz_on ? smoothstep(-FZ_FADE, 0.0, -log(bsl) / log(FZ_Q)) : 1.0;
		vec4 s = bw > 0.0 ? kitStar(fz_on ? fzAtL(sp, fzF(0.10, 0.08, 0.3), -0.1) : bgAt(sp, 0.10), 2.0 * bsl, 6.0, 0.28 * w * lump, 97) : vec4(0.0);
		if (s.x > 0.5) {
			c += kitStarTint(s.z) * (0.006 + 0.02 * s.y * s.y) * bw * bk;
		}
		c += vec3(0.0016, 0.0016, 0.0024) * w * lump * bk;
	}
	float gf = 0.0;
	if (glow_k > 0.0) {
		// (gone to nothing at its edge: a long faint tail was set by the palette
		// into flat plates of the star's darkest step)
		float r = length(g - star_at) / (glow_r * breath);
		float f = max(1.0 - r, 0.0);
		c += star_light * glow_k * f * f * 0.05;
		gf = glow_k * smoothstep(0.0, 0.2, f);
	}
	vec3 o = kitToSrgb(kitTone(c * 1.0, 3.0));
	if (gf > 0.0) {
		// THE GLOW'S STEPS DITHERED: the palette cut after this keeps its dark
		// steps flat, so the star's glow came out as three hard-edged plates
		// round it (a red star's most of all, read as a flat red disc). A step's
		// worth of ordered dither across it, in the star's own colour, lets the
		// palette fall from one plate to the next in a pattern (only in the glow:
		// the void round it stays clean)
		float th = kitBayer4(ivec2(floor(SCREEN_UV * blocks)));
		o += (th - 0.5) * 0.045 * gf * (star_light / max(star_light.r, max(star_light.g, star_light.b)));
	}
	COLOR = vec4(o, 1.0);
}
