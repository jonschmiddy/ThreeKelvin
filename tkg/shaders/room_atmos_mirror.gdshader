shader_type canvas_item;
render_mode unshaded, blend_add;

// THE ROOMS' AIR, the brushed deck under the stands (RoomAtmos): each post's own pieces drawn again,
// flipped about its feet's row, dim and rough, gone within a few rows. Drawn behind everything that stands
// or walks, so only bare deck ever shows it. One material a stand set, with its feet's row.
// Why: docs/why/RoomAtmos.md#the-brushed-deck

uniform float metal = 0.0;
uniform float feet = 372.0;
uniform float rows = 30.0;
uniform vec3 tint = vec3(0.6);

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

varying vec2 fp;

float hash1(float n) {
	return fract(sin(n * 12.9898 + 78.233) * 43758.5453);
}

void vertex() {
	fp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(fp) + 0.5;
	float dy = p.y - feet;
	vec2 px = TEXTURE_PIXEL_SIZE;
	// a row's grain: each row slips sideways a pixel or not and takes its own sheen
	float slip = (floor(hash1(floor(p.y)) * 3.0) - 1.0) * px.x;
	vec2 uv = UV + vec2(slip, 0.0);
	vec4 c = (texture(TEXTURE, uv - vec2(px.x, 0.0)) + 2.0 * texture(TEXTURE, uv) + texture(TEXTURE, uv + vec2(px.x, 0.0))) * 0.25;
	float k = pow(clamp(1.0 - dy / rows, 0.0, 1.0), 2.0) * (0.65 + 0.35 * hash1(floor(p.y) + 91.0));
	ivec2 b = ivec2(mod(floor(p), 4.0));
	float s6 = clamp(k, 0.0, 1.0) * 6.0;
	float f = floor(s6);
	float u = clamp((s6 - f - 0.36) / 0.28, 0.0, 1.0);
	k = (f + (u > BAYER[b.y * 4 + b.x] / 16.0 ? 1.0 : 0.0)) / 6.0;
	COLOR = vec4(c.rgb * tint * k * metal * c.a, 1.0);
}
