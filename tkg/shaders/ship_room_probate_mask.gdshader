shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The hook line as a mask for the lights that throw it on the wall (ship_room_probate.gdshader's line_mask):
// every pixel the line draws, solid. Why: docs/why/ShipRoomProbate.md#cast-shadows

void fragment() {
	COLOR = vec4(1.0, 1.0, 1.0, step(0.001, COLOR.a));
}
