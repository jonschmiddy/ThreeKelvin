shader_type canvas_item;
render_mode unshaded, blend_add;

// THE ROOMS' AIR, what the work throws (RoomAtmos): each instance a spark or an ember born on the CPU when
// a welder or a grinder really burns (its row in `data`: x0, y0, vx, vy | birth, life, kind, floor). The GPU
// flies it from its birth on the room's clock, so nothing is stepped per frame on the CPU.
//   kind 0, a spark: under gravity, a 1 px head and a stepped tail, gone where it meets the deck
//   kind 1, an ember: drifting slowly off the weld, cooling from yellow to a dull red
// Why: docs/why/RoomAtmos.md#work

uniform sampler2D data : filter_nearest, repeat_disable;
uniform float t = 0.0;
uniform vec3 spark = vec3(1.0, 0.86, 0.56);
uniform vec3 ember = vec3(1.0, 0.72, 0.38);
uniform float gain = 1.0;

const float G = 320.0;
const float HALF = 8.0;

varying vec4 a;
varying vec4 b;

vec2 head_at(float age) {
	vec2 g = b.z < 0.5 ? vec2(0.0, 0.5 * G * age * age) : vec2(0.0);
	return floor(a.xy + a.zw * age + g);
}

void vertex() {
	a = texelFetch(data, ivec2(0, INSTANCE_ID), 0);
	b = texelFetch(data, ivec2(1, INSTANCE_ID), 0);
	float age = t - b.x;
	vec2 head = age >= 0.0 && age <= b.y ? head_at(age) : vec2(-100.0);
	VERTEX = head - vec2(HALF) + VERTEX * (2.0 * HALF + 1.0);
}

void fragment() {
	float age = t - b.x;
	if (age < 0.0 || age > b.y) {
		discard;
	}
	vec2 q = head_at(age) - vec2(HALF) + floor(UV * (2.0 * HALF + 1.0));
	float fade = 1.0 - age / b.y;
	float lv = 0.0;
	vec3 c = spark;
	if (b.z < 0.5) {
		float head = ceil(fade * 3.0);
		// the head, then its tail a little behind it in time, each a level dimmer
		for (int k = 0; k < 4; k++) {
			float ak = age - float(k) * 0.02;
			if (ak < 0.0) {
				break;
			}
			vec2 s = head_at(ak);
			if (s.y >= b.w) {
				continue;
			}
			float dl = k == 0 ? 0.0 : (k < 3 ? 1.0 : 2.0);
			if (s == q) {
				lv = max(lv, head - dl);
			}
		}
	} else {
		if (head_at(age) == q) {
			lv = ceil(fade * 3.0);
		}
		c = mix(vec3(ember.r * 0.55, ember.g * 0.18, ember.b * 0.1), ember, fade);
	}
	if (lv <= 0.0) {
		discard;
	}
	COLOR = vec4(c * lv / 3.0 * gain, 1.0);
}
