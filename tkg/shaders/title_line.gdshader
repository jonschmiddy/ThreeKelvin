// THE TITLE'S LINE (`TitleGlide`, `-- titleline=1|2`): each piece of a line a strip at the screen's
// pixels, each pixel lit by how much of it the line covers. UV.x is how far to the piece's nearer end
// and UV.y how far across from its middle, both px. Why: docs/why/TitleRun.md#round-eight
shader_type canvas_item;

uniform float width = 1.0;   // screen px
// a part-covered pixel's light raised to 1 / this: the canvas blends in sRGB, where two half-lit
// pixels show less light than one whole one, so a line between pixels would dim (`TitleGlide.LINE_GAM`)
uniform float gam = 1.0;

void fragment() {
	float along = clamp(UV.x + 0.5, 0.0, 1.0);
	float across = clamp(width * 0.5 + 0.5 - abs(UV.y), 0.0, 1.0);
	COLOR = vec4(COLOR.rgb, COLOR.a * pow(along * across, 1.0 / gam));
}
