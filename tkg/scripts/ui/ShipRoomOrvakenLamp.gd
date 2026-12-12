class_name ShipRoomOrvakenLamp
extends RefCounted

## The lamp tech's flashlight (Jon, Dec 1: "What about the flash light guy?"): Graevor's approved treatment on
## the look_rigger figure, as Pyrath's lamp tech carries it (ShipRoomPyrathCrew._beam, beam_geom): the arm raised
## along a stepped aim (mix18.tech_pose: 42, 57 or 72 degrees), the lamp's barrel and lens, the beam widening to
## the belly and the lens's glow (ShipRoomGraevorFront._lamp_tech, _glow). The beam ends column by column at the
## plating (or a belly gun's), fading into it. Why: docs/why/ShipRoomOrvaken.md#the-flashlight

const SLEEVE_INK := Color8(18, 14, 16)
const SLEEVE := Color8(106, 96, 94)
const SLEEVE_DARK := Color8(70, 62, 62)
const SKIN := Color8(236, 170, 130)
const BARREL := Color8(40, 40, 46)
const LENS := Color8(255, 248, 222)
## The beam's colour at full (Graevor's tech_beam: 255, 214, 150), and the rows over which it fades into the plating.
const BEAM := Color(1.0, 214.0 / 255.0, 150.0 / 255.0)
const FADE := 5.0
## The spot and the lens glow (Graevor's _glow colours and falloffs).
const SPOT_C := Color(150 / 255.0, 125 / 255.0, 88 / 255.0)
const LENS_C := Color(120 / 255.0, 100 / 255.0, 70 / 255.0)
## How far either side of the spot the cone reaches at the plating, plus a column to spare.
const REACH := 7

## The belly spot he checks (-1: none clear on this hull), where he stands to light it, and where he logs.
var spot := -1
var look_x := 60
var log_x := 85
## The plating's lowest row by column round the spot, and what the beam must never cross (posts, guns).
var plate: Dictionary[int, int] = {}
var blocked: Array[Rect2i] = []
## This frame: shining, the shoulder, the aim's unit vector, the lens, and the beam's pixels with their strength.
var on := false
var shoulder := Vector2.ZERO
var aim := Vector2.ZERO
var lens := Vector2i.ZERO
var beam: Array[Vector3] = []
## Pixels the beam would have put on a post or a gun and did not (the test wants none).
var clipped := 0


## The longest beam, lens to plating (Graevor's run 30-40 px).
const MAX_RUN := 50
## What is solid (hulls, their guns, posts) as placed: a beam ends on it and never crosses it.
var solid: Image


## Choose the spot under the light hull nearest the mock's first (x 98): the lowest solid pixel of a column (the
## hull's plating, or a belly gun's), every cone column clear of the posts, the whole cone touching nothing on its
## way and no longer than MAX_RUN. He stands 26 px to one side of it, and logs 12 px left of the post screen.
func place(mask: Image, x0: int, x1: int, posts: Array[Rect2i], screen_x: int) -> void:
	blocked.assign(posts)
	solid = mask
	plate.clear()
	spot = -1
	log_x = screen_x - 12
	if mask == null:
		return
	var low: Dictionary[int, int] = {}
	for x in range(maxi(0, x0), mini(mask.get_width(), x1)):
		if _blocked_col(x):
			continue
		for y in range(371, 150, -1):
			if mask.get_pixel(x, y).a > 0.0:
				low[x] = y
				break
	var cands: Array[int] = []
	for x: int in low:
		var clear := true
		for c in range(x - REACH, x + REACH + 1):
			if not low.has(c):
				clear = false
				break
		if clear:
			cands.append(x)
	cands.sort_custom(func(p: int, q: int) -> bool: return absi(p - 98) < absi(q - 98))
	for x in cands:
		for side: int in [-1, 1]:
			if _try(x, x + side * 26, side > 0, low):
				return
	plate.clear()
	spot = -1


## Light spot x from standing at sx: true (and kept) when the whole cone draws and touches nothing.
func _try(x: int, sx: int, left: bool, low: Dictionary[int, int]) -> bool:
	spot = x
	plate.clear()
	for c in range(x - REACH, x + REACH + 1):
		plate[c] = low[c]
	at(sx, 376, left, true, 21)
	if clipped == 0 and not beam.is_empty() and lens.y - int(plate[x]) <= MAX_RUN:
		look_x = sx
		on = false
		beam.clear()
		return true
	return false


func _blocked_col(c: int) -> bool:
	for r in blocked:
		if c >= r.position.x and c < r.end.x:
			return true
	return false


## The route he walks: the lamp up on the spot most of his loop (Jon, Dec 2: "give them real jobs"), then a short
## beat logging it at the post screen; no spot, no look.
func legs() -> Array[Array]:
	var out: Array[Array] = []
	if spot >= 0:
		out.append([look_x, 14.0, &"look"])
	out.append([log_x, 2.5, &"log"])
	return out


## This frame, with him at x (feet `feet`), facing left or right, shining or not.
func at(x: float, feet: int, left: bool, shining: bool, fw: int) -> void:
	on = shining and spot >= 0
	beam.clear()
	clipped = 0
	if not on:
		return
	var x0 := ShipRoomOrvakenLine.jsround(x - fw / 2.0)
	shoulder = Vector2(x0 + (11 if left else 9), feet - 41 + 14)
	var spy := int(plate.get(spot, 0))
	var a := rad_to_deg(atan2(shoulder.y - spy, absf(spot - shoulder.x)))
	var r := deg_to_rad(72.0 if a > 64.0 else (57.0 if a > 48.0 else 42.0))
	aim = Vector2((-1.0 if left else 1.0) * cos(r), -sin(r))
	lens = Vector2i(ShipRoomOrvakenLine.jsround(shoulder.x + aim.x * 15.0), ShipRoomOrvakenLine.jsround(shoulder.y + aim.y * 15.0))
	_cone()


## Graevor's cone (tech_beam): from the lens to the spot, half 0.5 + 5u wide, a core and a dithered rim, dimming
## 35 % on the way; here it ends at each column's plating, fading over its last FADE rows so it never ends hard.
func _cone() -> void:
	var top := spy_min()
	var n := maxi(1, lens.y - top)
	for i in n:
		var u := float(i) / n
		var y := lens.y - i
		var cx := lens.x + (spot - lens.x) * u
		var hw := 0.5 + 5.0 * u
		for x in range(int(cx - hw - 1), int(cx + hw + 2)):
			var dd := absf(x - cx) / hw
			var k := 0.0
			if dd < 0.45:
				k = 0.34
			elif dd < 1.0 and ShipRoom.bayer4(x, y) < 0.5:
				k = 0.17
			if k <= 0.0:
				continue
			var pl := int(plate.get(x, top))
			if y <= pl:
				continue
			k *= (1.0 - 0.35 * u) * clampf((y - pl) / FADE, 0.0, 1.0)
			if k <= 0.0:
				continue
			if _hits(x, y):
				clipped += 1
				continue
			beam.append(Vector3(x, y, k))


func spy_min() -> int:
	var m := 1 << 20
	for c: int in plate:
		m = mini(m, plate[c])
	return m


func _hits(x: int, y: int) -> bool:
	for r in blocked:
		if r.has_point(Vector2i(x, y)):
			return true
	return solid != null and x >= 0 and y >= 0 and x < solid.get_width() and y < solid.get_height() 		and solid.get_pixel(x, y).a > 0.0


# ------------------------------------------------------------------ drawing
## The raised arm along the aim, the hand, the lamp's barrel and lens (lit with the figure).
func draw_arm(ci: CanvasItem) -> void:
	if not on:
		return
	var k := 1.0
	while k < 10.5:
		var p := _along(k)
		ci.draw_rect(Rect2(p.x - 1, p.y - 1, 3, 3), SLEEVE_INK)
		k += 0.5
	k = 1.0
	while k < 10.5:
		var p := _along(k)
		ci.draw_rect(Rect2(p.x, p.y, 1, 1), SLEEVE)
		ci.draw_rect(Rect2(p.x, p.y + 1, 1, 1), SLEEVE_DARK)
		k += 0.5
	var hnd := _along(10.5)
	ci.draw_rect(Rect2(hnd.x, hnd.y, 1, 2), SKIN)
	k = 11.5
	while k < 14.5:
		var p := _along(k)
		ci.draw_rect(Rect2(p.x, p.y, 1, 1), BARREL)
		k += 0.5


func _along(s: float) -> Vector2i:
	return Vector2i(ShipRoomOrvakenLine.jsround(shoulder.x + aim.x * s), ShipRoomOrvakenLine.jsround(shoulder.y + aim.y * s))


## Added light: the cone, the soft spot it lays on the plating, the lens's glow and the lens itself.
func paint_beam(ci: CanvasItem) -> void:
	if not on:
		return
	for b in beam:
		ci.draw_rect(Rect2(b.x, b.y, 1, 1), Color(BEAM.r * b.z, BEAM.g * b.z, BEAM.b * b.z))
	var sp := Vector2i(spot, int(plate.get(spot, 0)))
	glow(ci, sp, 6, 1.6, 0.7, SPOT_C, plate)
	glow(ci, lens, 3, 1.4, 0.9, LENS_C, {})
	ci.draw_rect(Rect2(lens.x, lens.y, 1, 1), LENS)


## Graevor's _glow (core.glow_local): falloff to radius r, stepped in sixths on the frame's grid with a dithered
## edge, added in colour c. With `only`, it lights only the plating (rows at or above each column's lowest).
static func glow(ci: CanvasItem, c0: Vector2i, r: int, fall: float, s: float, c: Color, only: Dictionary) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var x := c0.x + dx
			var y := c0.y + dy
			if not only.is_empty() and (not only.has(x) or y > int(only[x])):
				continue
			var g := pow(maxf(1.0 - Vector2(dx, dy).length() / r, 0.0), fall) * s
			var v := clampf(g, 0.0, 2.5) * 6.0
			var lo := floorf(v)
			var fr := v - lo
			if fr > 0.75 and ShipRoom.bayer4(x, y) < (fr - 0.75) * 4.0:
				lo += 1.0
			if lo > 0.0:
				ci.draw_rect(Rect2(x, y, 1, 1), Color(c.r * lo / 6.0, c.g * lo / 6.0, c.b * lo / 6.0))
