// THE TITLE'S LINE (`TitleGlide.put_line`): each piece a staircase of the sky's blocks (`cell` game px
// square), one block in each column (row, if steep), on a grid that rides with the line, each canvas
// pixel lit by how much of it the blocks cover. UV is where the pixel is, in game px; COLOR.a carries its
// piece (n / 255), whose ends are `pieces[n]` and grid's corner `anchors[n]`.
// Why: docs/why/TitleRun.md#the-line
shader_type canvas_item;

uniform vec4 line_col : source_color;
uniform float gam = 1.8;      // a part-lit pixel's light raised to 1 / this (`TitleGlide.LINE_GAM`)
uniform float k = 2.0;        // canvas px a game pixel
uniform float band = 0.2;     // how near a row's edge the line hands over to the next row, game px
uniform float cell = 2.0;     // the blocks' size, game px (`TitleGlide.CELL`)
uniform vec4 pieces[96];      // each piece's ends, game px (x0, y0, x1, y1)
uniform vec4 anchors[96];     // the corner of each piece's grid, game px (a block's middle on its line's middle)

// how much the block with corner c (in blocks) is the line's, on its staircase from a to b: in each
// column (row, if steep) the one block the line crosses at the column's middle, handed over to the next
// within `soft` of a row's edge, the ends faded over as much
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
	float into = min(y - cc.y, cc.y + 1.0 - y);
	float ends = min(x - lo, hi - x);
	return clamp(0.5 + into / soft, 0.0, 1.0) * clamp(0.5 + ends / soft, 0.0, 1.0);
}

void fragment() {
	int n = int(round(COLOR.a * 255.0));
	vec2 a = pieces[n].xy;
	vec2 b = pieces[n].zw;
	vec2 o = anchors[n].xy;
	float sum = 0.0;
	for (int j = 0; j < 4; j++) {
		for (int i = 0; i < 4; i++) {
			vec2 q = (UV - o + ((vec2(float(i), float(j)) + 0.5) / 4.0 - 0.5) / k) / cell;
			sum += stair(floor(q), (a - o) / cell, (b - o) / cell, band / cell);
		}
	}
	float lit = pow(sum / 16.0, 1.0 / gam);
	COLOR = vec4(line_col.rgb, line_col.a * lit);
}
