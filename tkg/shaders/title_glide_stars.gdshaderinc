// THE TITLE'S GLIDE (`TitleGlide`, `-- titlefix=5`): the sparkles drawn again over the game's frame,
// in the screen-size canvas: 1 each star's own blocks covered with the sky round them, 2 each star
// where it truly sits in its block, its edges lit by how much of a screen pixel they cover. Its
// colours are the frame's own. 0: the sparkles' own pass. Why: docs/why/TitleRun.md#round-seven
uniform int glide = 0;
uniform sampler2D glide_frame : filter_nearest;   // the game's frame
uniform vec2 glide_org = vec2(0.0);               // the sky's first block's corner in it, px
uniform vec4 glide_keep[4];                       // the wordmark and the menu (x, y, w, h px): none there

const ivec2 GLIDE_RING[8] = ivec2[](ivec2(2, 1), ivec2(1, 2), ivec2(-1, 2), ivec2(-2, 1),
	ivec2(-2, -1), ivec2(-1, -2), ivec2(1, -2), ivec2(2, -1));

float glideLum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// the frame at block b of the sky's picture
vec3 glideAt(vec2 b) {
	return texelFetch(glide_frame, ivec2(glide_org + b * 2.0), 0).rgb;
}

// how bright the sky round a star at blk is: the eight blocks a knight's move off (no sprite reaches one)
float glideRing(vec2 blk) {
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		sum += glideLum(glideAt(blk + vec2(GLIDE_RING[i])));
	}
	return sum / 8.0;
}

// a star the frame shows clear of the sky round it (the brightest of its block and the four beside
// it), not under the wordmark or the menu
bool glideClear(vec2 blk, float ring) {
	vec2 p = glide_org + blk * 2.0;
	for (int i = 0; i < 4; i++) {
		vec4 r = glide_keep[i];
		if (r.z > 0.0 && p.x >= r.x - 4.0 && p.y >= r.y - 4.0 && p.x < r.x + r.z + 4.0 && p.y < r.y + r.w + 4.0) {
			return false;
		}
	}
	float l = glideLum(glideAt(blk));
	bool peak = l >= glideLum(glideAt(blk + vec2(1.0, 0.0))) && l >= glideLum(glideAt(blk - vec2(1.0, 0.0)))
		&& l >= glideLum(glideAt(blk + vec2(0.0, 1.0))) && l >= glideLum(glideAt(blk - vec2(0.0, 1.0)));
	return peak && l > ring + 0.07;
}

// a part of it the frame shows, at d blocks from its middle
bool glideShown(vec2 blk, ivec2 d, int sprite, float ring) {
	return partOf(d, sprite) >= 0.0 && glideLum(glideAt(blk + vec2(d))) > ring + 0.03;
}

// the sky under a part at d with the star gone: the darkest block beside it that is no part, then
// the darkest diagonal one
vec3 glideUnder(vec2 blk, ivec2 d, int sprite) {
	vec3 best = vec3(0.0);
	float bl = 1e3;
	for (int pass_no = 0; pass_no < 2 && bl > 1e2; pass_no++) {
		for (int i = 0; i < 4; i++) {
			ivec2 e = pass_no == 0 ? (i == 0 ? ivec2(1, 0) : (i == 1 ? ivec2(-1, 0) : (i == 2 ? ivec2(0, 1) : ivec2(0, -1))))
				: (i == 0 ? ivec2(1, 1) : (i == 1 ? ivec2(-1, 1) : (i == 2 ? ivec2(1, -1) : ivec2(-1, -1))));
			if (partOf(d + e, sprite) >= 0.0) {
				continue;
			}
			vec3 c = glideAt(blk + vec2(d + e));
			float l = glideLum(c);
			if (l < bl) {
				bl = l;
				best = c;
			}
		}
	}
	return best;
}

// this fragment at loc (blocks from the star's block's corner, fw a screen pixel's size in blocks)
vec4 glideFragment(vec2 loc, vec2 blk, vec2 at, int sprite, vec2 fw) {
	float ring = glideRing(blk);
	if (!glideClear(blk, ring)) {
		return vec4(0.0);
	}
	if (glide == 1) {
		ivec2 d = ivec2(floor(loc));
		return glideShown(blk, d, sprite, ring) ? vec4(glideUnder(blk, d, sprite), 1.0) : vec4(0.0);
	}
	// the sprite moved from its block's middle to where the star is
	vec2 x = loc - (at - 0.5);
	vec2 h = fw * 0.5;
	vec2 c0 = floor(x - h);
	vec2 c1 = floor(x + h);
	vec3 acc = vec3(0.0);
	float cov = 0.0;
	for (int j = 0; j < 2; j++) {
		for (int i = 0; i < 2; i++) {
			vec2 c = c0 + vec2(float(i), float(j));
			if (c.x > c1.x || c.y > c1.y) {
				continue;
			}
			vec2 o = max(min(c + 1.0, x + h) - max(c, x - h), vec2(0.0)) / max(h * 2.0, vec2(1e-6));
			float w = o.x * o.y;
			if (w > 0.0 && glideShown(blk, ivec2(c), sprite, ring)) {
				acc += glideAt(blk + c) * w;
				cov += w;
			}
		}
	}
	return cov > 0.0 ? vec4(acc / cov, min(cov, 1.0)) : vec4(0.0);
}
