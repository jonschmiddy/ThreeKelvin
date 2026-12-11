shader_type canvas_item;
render_mode unshaded, blend_mix;

// THE FABRIC, TAKE A (`-- mapgrid=A`, Jon to pick): the grid drawn over the sky
// the key will show under it, so it reads on a cloud as on the void. Its own
// shader as it reads the screen, which the grid of the other takes never pays for.
// Why: docs/why/SystemMapScreen.md#grid-takes

#define FABRIC_A
#include "res://shaders/map_fabric.gdshaderinc"
