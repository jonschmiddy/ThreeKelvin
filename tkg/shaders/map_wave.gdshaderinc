// TAKE I'S WAVE (`-- mapgrid=I`): a slow ring rolling out of each sun and world,
// the same in the grid's lit lines (`map_fabric_a`) and the soft ring drawn
// round each world (`map_grid_sky`). A world's own beat, reach and brightness.
// Why: docs/why/SystemMapScreen.md#grid-takes-round-2

// body `i` is a sun: the one at the origin (-1), or either of a twin pair (the first two wells)
bool wave_star(int i, float sd) {
	return i < 0 || (sd <= 0.0 && i < 2);
}

// a body with a wave: every sun, and the worlds heavy enough (not stations or wrecks)
bool wave_on(vec4 w, bool star) {
	return w.z > (star ? 0.0 : 2.0);
}

// where body i's wave is now, 0 to 1: a sun every 6 s, a world every 7 to 10, each on its own beat
float wave_ph(int i, bool star, float clock) {
	float period = star ? 6.0 : 7.0 + 3.0 * fract(float(i + 1) * 0.618);
	return fract(clock / period + fract(float(i + 1) * 0.381));
}

// how far out on the plane it rolls: a sun five well widths; a world by its pull with
// a floor, all worlds alike grown when the map is far out so a rock's still reads,
// and never as far as the sun's (`sw` the sun's well width, `zm` the map's zoom)
float wave_reach(vec4 w, bool star, float sw, float zm) {
	return star ? 5.0 * w.w : min(max(110.0, 4.5 * w.w) * max(1.0, 0.5 / zm), 3.75 * sw);
}

// its brightness as it goes: in quickly, gone by the time it is all the way out
float wave_amp(float ph) {
	return pow(1.0 - ph, 1.5) * smoothstep(0.0, 0.1, ph);
}
