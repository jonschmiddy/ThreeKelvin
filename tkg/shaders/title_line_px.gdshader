// THE TITLE'S LINE IN GAME PIXELS (`TitleGlide`, `-- titleline=3|4|5|6`): each piece of a line drawn
// as game pixels (k screen px square), one wide. UV is where the screen pixel is, in game px; COLOR.a
// carries its piece (n / 255), whose ends are `pieces[n]`. 3: each game pixel lit by how much the line
// covers it. 4: one pixel a column (a row, if steep), whole or none, on the screen's grid. 5: that, on a
// grid that rides with the line; 6: 5 in blocks of `cell` (2). Why: docs/why/TitleRun.md#round-nine
shader_type canvas_item;

uniform int look = 3;
uniform vec4 line_col : source_color;
uniform float gam = 1.8;      // a part-lit pixel's light raised to 1 / this (`TitleGlide.LINE_GAM`)
uniform float k = 2.0;        // screen px a game pixel
uniform float band = 0.2;     // 5: how near a row's edge the line hands over to the next row, game px
uniform float cell = 1.0;     // 5: its pixels' size, game px (6: 2, the sky's blocks)
uniform vec4 pieces[96];      // each piece's ends, game px (x0, y0, x1, y1)
uniform vec4 anchors[96];     // 5: the corner of each piece's grid, game px (a pixel's middle on its line's middle)

// how much of the game pixel with corner c a line 1 game px wide from a to b covers (8 x 8 samples)
float cellCover(vec2 c, vec2 a, vec2 b) {
	vec2 d = b - a;
	float len = length(d);
	vec2 u = d / max(len, 1e-4);
	float sum = 0.0;
	for (int j = 0; j < 8; j++) {
		for (int i = 0; i < 8; i++) {
			vec2 q = c + (vec2(float(i), float(j)) + 0.5) / 8.0 - a;
			float s = dot(q, u);
			float t = abs(q.x * u.y - q.y * u.x);
			sum += (s >= 0.0 && s <= len && t <= 0.5) ? 1.0 : 0.0;
		}
	}
	return sum / 64.0;
}

// how much the game pixel with corner c is the line's on its staircase from a to b: in each column
// (row, if steep) the one pixel the line crosses at the column's middle. `soft` > 0 hands over from
// one pixel to the next within `soft` of a row's edge, and fades the ends over as much; 0: whole or none.
float stair(vec2 c, vec2 a, vec2 b, float soft) {
	bool steep = abs(b.y - a.y) > abs(b.x - a.x);
	vec2 cc = steep ? c.yx : c;
	vec2 aa = steep ? a.yx : a;
	vec2 bb = steep ? b.yx : b;
	float x = cc.x + 0.5;
	float lo = min(aa.x, bb.x);
	float hi = max(aa.x, bb.x);
	if (hi - lo < 1e-4) {
		return 0.0;
	}
	float y = aa.y + (x - aa.x) * (bb.y - aa.y) / (bb.x - aa.x);
	if (soft <= 0.0) {
		return (x >= lo && x <= hi && floor(y) == cc.y) ? 1.0 : 0.0;
	}
	float into = min(y - cc.y, cc.y + 1.0 - y);
	float ends = min(x - lo, hi - x);
	return clamp(0.5 + into / soft, 0.0, 1.0) * clamp(0.5 + ends / soft, 0.0, 1.0);
}

void fragment() {
	int n = int(round(COLOR.a * 255.0));
	vec2 a = pieces[n].xy;
	vec2 b = pieces[n].zw;
	float lit = 0.0;
	if (look == 3) {
		lit = pow(cellCover(floor(UV), a, b), 1.0 / gam);
	} else if (look == 4) {
		lit = stair(floor(UV), a, b, 0.0);
	} else {
		// the grid's corner at the line's middle, a fraction of a screen pixel off the screen's: each
		// screen pixel lit by how much of it the line's pixels cover (4 x 4 samples)
		vec2 o = anchors[n].xy;
		float sum = 0.0;
		for (int j = 0; j < 4; j++) {
			for (int i = 0; i < 4; i++) {
				vec2 q = (UV - o + ((vec2(float(i), float(j)) + 0.5) / 4.0 - 0.5) / k) / cell;
				sum += stair(floor(q), (a - o) / cell, (b - o) / cell, band / cell);
			}
		}
		lit = pow(sum / 16.0, 1.0 / gam);
	}
	COLOR = vec4(line_col.rgb, line_col.a * lit);
}
