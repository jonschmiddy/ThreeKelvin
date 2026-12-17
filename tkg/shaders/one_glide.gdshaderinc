// ONE'S MAP WORLDS GLIDE (Jon, Dec 17, "Can't they glide smoothly?"; `SystemView.fine`): a world, a sun and
// their rings sit at their true place on the map, not on a pixel. Their 2x2 blocks stay fixed to them
// (`half_ph`, the box corner's parity, as the half-size picture had it), so the picture never changes as it
// moves. A game pixel inside one block is that block's colour; a pixel across a seam is the blocks it lies
// across, each by how much of the pixel it covers. Nothing else is mixed. Why: docs/why/OneStyle.md#map-glide
uniform bool half_px = false;
uniform vec2 half_ph = vec2(0.0);
// how far past the whole pixel its node sits on it truly is, 0 to 1 a side (`WorldView.put_at`): the
// map's picture snaps every node to a whole pixel, so the rest is drawn on here
uniform vec2 glide_f = vec2(0.0);

// The shares of the four blocks round a game pixel at `u` (in blocks of the box, `fw` the pixel's width
// in blocks), x then y; `b0` is the first block's index, the others one to the right and one down.
vec4 glide_w(vec2 u, vec2 fw, out vec2 b0) {
	vec2 hi = u + 0.5 * fw;
	vec2 bh = floor(hi);
	// (the share in the far block: all of it when the pixel's near edge is in it too)
	vec2 t = clamp((hi - bh) / max(fw, vec2(1e-4)), 0.0, 1.0);
	b0 = bh - 1.0;
	return vec4((1.0 - t.x) * (1.0 - t.y), t.x * (1.0 - t.y), (1.0 - t.x) * t.y, t.x * t.y);
}
