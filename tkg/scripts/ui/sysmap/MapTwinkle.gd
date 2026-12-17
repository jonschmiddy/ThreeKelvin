extends Node2D

## The map's twinkling stars, sliding with its sky.

const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")

var stars: Array = []
var t := 0.0
## the sky's slide, so they move with it
var off := Vector2.ZERO


func _draw() -> void:
	for s in stars:
		var I: float = s[2]
		var ph: float = s[4]
		var k := I * (0.55 + 0.45 * sin(t * (0.8 + ph * 0.02) + ph))
		var c: Vector3 = Vector3(0.03, 0.04, 0.07).lerp(s[3], minf(1.0, k * 1.4))
		# wrapping round the bake's whole tile, so a long pan never empties it
		var bw := float(SkyBakeS.BW)
		var bh := float(SkyBakeS.BH)
		var m := float(SkyBakeS.M)
		var p := Vector2(fposmod(roundf(s[0]) + m + off.x, bw) - m, fposmod(roundf(s[1]) + m + off.y, bh) - m)
		draw_rect(Rect2((p / 2.0).floor() * 2.0, Vector2(2, 2)), Color(c.x, c.y, c.z))
