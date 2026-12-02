class_name ShipRoomProbateLift
extends RefCounted

## The Hook line's scissor lifts as mechanisms (the mock's scissor.js): crossed arms of a fixed length, never
## scaled, rollers sliding in as the lift rises. Lift 612 carries the cutters; the yard's own lift holds each
## welder raised and parked under a belly, welding in Korvan's lift welder's bursts.
## Why: docs/why/ShipRoomProbate.md#the-lifts

## Lift 612's arms: stages, arm length, track, and its palette (ink, body, back, lit, pin).
const L612 := {n = 4, L = 26.5, wmax = 26.0,
	col = [Color8(0x26, 0x26, 0x29), Color8(0x71, 0x5f, 0x4d), Color8(0x4b, 0x4c, 0x27), Color8(0x9b, 0x74, 0x4b), Color8(0xc3, 0xbf, 0xb4)]}
const LYARD := {n = 4, L = 34.0, wmax = 34.0,
	col = [Color8(0x08, 0x05, 0x05), Color8(0x60, 0x2f, 0x39), Color8(0x34, 0x12, 0x1a), Color8(0x8f, 0x61, 0x40), Color8(0x95, 0x62, 0x40)]}
## The welders' spots: [lift centre x, deck row (his feet), floor row], clear of the posts and the launch belly
## guns, the torch tip a row under the belly: the light's nose, the heavy's engines, the medium's tail.
const WSPOTS := [[252, 280, 372], [340, 299, 334], [700, 339, 372]]
## Korvan's weld_pose on a 15 s loop, offset 5 s a welder so all three never burn at once: the runs, and the long
## rest when he turns to look away.
const WLOOP := 15.0
const WOFF := [0.0, 5.0, 10.0]
const WRUNS := [[0.55, 3.35], [4.45, 6.75], [7.7, 9.45]]
const WTURN := [11.2, 12.6]
## The gas hoses from the bottles at the wall to under each belly (grime.js HOSES): where each tail starts.
const HOSE_ENDS := [Vector2(232, 371), Vector2(320, 333), Vector2(682, 371)]
const HOSE := Color8(0x1e, 0x1c, 0x18)
const HOSE_HI := Color8(0x3e, 0x3a, 0x32)
const COIL := Color8(0x20, 0x1e, 0x1a)


## A welder this frame: his lift's x, deck and floor, burning or not, his frame, and turned away.
class WeldAt:
	var j := 0
	var x := 0
	var deck := 0
	var floor_y := 0
	var on := false
	var frame := 5
	var turn := false


## Welder j now: parked for the whole loop, in Korvan's weld_pose (`welder_pose`), his loop offset 5 s a welder.
static func welder_at(j: int, t: float) -> WeldAt:
	var s: Array = WSPOTS[j]
	var o := WeldAt.new()
	o.j = j
	o.x = int(s[0])
	o.deck = int(s[1])
	o.floor_y = int(s[2])
	var u := fposmod(t - float(WOFF[j]), WLOOP)
	var p := welder_pose(u)
	o.frame = p.x
	o.on = p.y == 1
	o.turn = not o.on and u >= float(WTURN[0]) and u < float(WTURN[1])
	return o


## Korvan's weld_pose at u seconds into the loop: (frame, burning). Burning: frames 0, 1, 2, 1 at 8 fps; 0.39 s
## after a run the torch comes down through 3, 4, 5 (0.13 s each), 0.39 s before one it goes back up; idle on 5.
static func welder_pose(u: float) -> Vector2i:
	for r: Array in WRUNS:
		if u >= float(r[0]) and u < float(r[1]):
			return Vector2i([0, 1, 2, 1][int(floorf((u - float(r[0])) * 8.0)) % 4], 1)
	for r: Array in WRUNS:
		var a := float(r[0])
		var b := float(r[1])
		if u >= b and u < b + 0.39:
			return Vector2i(3 + mini(2, int(floorf((u - b) / 0.13))), 0)
		if u >= a - 0.39 and u < a:
			return Vector2i(5 - mini(2, int(floorf((u - (a - 0.39)) / 0.13))), 0)
	return Vector2i(5, 0)


## Lift 612 at x with its deck at `deck`: its base on the walkway (row 205), the arms, then its platform.
static func cutters(ci: CanvasItem, tex: Texture2D, m: Dictionary, lx: int, deck: int) -> void:
	var w := int(m.w)
	var hh := int(m.h)
	var x := ShipRoomProbateLine.jsround(lx - w / 2.0)
	var top := deck - int(m.deck)
	var pl := 24
	var b0 := 44
	var base_h := hh - b0
	ci.draw_texture_rect_region(tex, Rect2(x, 205 - base_h, w, base_h), Rect2(0, b0, w, base_h))
	arms(ci, x + 4, top + pl, 205 - base_h, L612)
	ci.draw_texture_rect_region(tex, Rect2(x, top, w, pl), Rect2(0, 0, w, pl))


## The yard's scissor lift under a welder: its contact shadow, wheeled base, the arms, then its rail deck.
static func yard(ci: CanvasItem, tex: Texture2D, cx: int, deck: int, fl: int) -> void:
	var x := ShipRoomProbateLine.jsround(cx - 21.5)
	var top := deck - 11
	var bh := 7
	ShipRoomProbateLife.contact_shadow(ci, x + 2, x + 42, fl, 3, 0.5)
	ci.draw_texture_rect_region(tex, Rect2(x, fl - bh + 1, 44, bh), Rect2(0, 25, 44, bh))
	arms(ci, x + 5, top + 12, fl - bh + 1, LYARD)
	ci.draw_texture_rect_region(tex, Rect2(x, top, 44, 12), Rect2(0, 0, 44, 12))


## scissorArms: per stage h = (base - top) / n and span w = sqrt(L^2 - h^2); the back arms, the front arms over
## them, a pin at every joint and crossing, and the two rollers.
static func arms(ci: CanvasItem, xl: int, top: int, base: int, o: Dictionary) -> void:
	var n := int(o.n)
	var big_l := float(o.L)
	var wmax := float(o.wmax)
	var c: Array = o.col
	var hh := maxf(n, base - top)
	var h := minf(hh / n, big_l - 1.0)
	var w := minf(wmax, sqrt(big_l * big_l - h * h))
	var xr := xl + w
	var ys := PackedFloat32Array()
	for k in n + 1:
		ys.append(top + (base - top) * float(k) / n)
	ci.draw_rect(Rect2(xl - 1, top, ShipRoomProbateLine.jsround(wmax) + 3, 1), c[0])
	ci.draw_rect(Rect2(xl - 1, base, ShipRoomProbateLine.jsround(wmax) + 3, 1), c[0])
	for k in n:
		_arm(ci, Vector2(xr, ys[k]), Vector2(xl, ys[k + 1]), c[0], c[2], false, c[3])
	for k in n:
		_arm(ci, Vector2(xl, ys[k]), Vector2(xr, ys[k + 1]), c[0], c[1], true, c[3])
	for k in n + 1:
		_pin(ci, Vector2(xl, ys[k]), c[0], c[4])
		_pin(ci, Vector2(xr, ys[k]), c[0], c[4])
	for k in n:
		_pin(ci, Vector2(xl + w / 2.0, (ys[k] + ys[k + 1]) / 2.0), c[0], c[4])
	var rx := ShipRoomProbateLine.jsround(xr)
	for y: int in [top, base]:
		ci.draw_rect(Rect2(rx - 2, y - 1, 5, 3), c[0])
		ci.draw_rect(Rect2(rx - 1, y, 3, 1), c[4])


## armLine: a 3 px bar in whole pixels, its ink outline, its body, and a lit top edge on the front arms.
static func _arm(ci: CanvasItem, a: Vector2, b: Vector2, ink: Color, mid: Color, lit: bool, hi: Color) -> void:
	var n := maxi(1, int(ceilf(a.distance_to(b) * 2.0)))
	var pts: Array[Vector2i] = []
	for i in n + 1:
		var u := float(i) / n
		var q := Vector2i(ShipRoomProbateLine.jsround(a.x + (b.x - a.x) * u), ShipRoomProbateLine.jsround(a.y + (b.y - a.y) * u))
		if pts.is_empty() or pts[pts.size() - 1] != q:
			pts.append(q)
	for q in pts:
		ci.draw_rect(Rect2(q.x - 1, q.y - 1, 3, 3), ink)
	for q in pts:
		ci.draw_rect(Rect2(q.x, q.y, 1, 1), mid)
	if lit:
		for i in range(1, pts.size() - 1, 2):
			ci.draw_rect(Rect2(pts[i].x, pts[i].y - 1, 1, 1), hi)


static func _pin(ci: CanvasItem, p: Vector2, ink: Color, lt: Color) -> void:
	var x := ShipRoomProbateLine.jsround(p.x)
	var y := ShipRoomProbateLine.jsround(p.y)
	ci.draw_rect(Rect2(x - 1, y - 1, 3, 3), ink)
	ci.draw_rect(Rect2(x, y, 1, 1), lt)


## hoseTails: each gas hose's slack tail from under its belly to the welder's lift base, coiled there.
static func hose_tail(ci: CanvasItem, j: int, lx: int, fl: int) -> void:
	var e: Vector2 = HOSE_ENDS[j]
	var bx := float(lx - 18)
	var pts: Array[Vector2] = [e, Vector2((e.x + bx) / 2.0, fl + 1), Vector2(bx, fl - 1)]
	ShipRoomProbateLife.hose(ci, pts, HOSE, HOSE_HI)
	# the coil: a 4 x 1.5 ellipse's outline, in whole pixels
	for i in 24:
		var a := TAU * i / 24.0
		ci.draw_rect(Rect2(ShipRoomProbateLine.jsround(bx - 3 + 4.0 * cos(a)), ShipRoomProbateLine.jsround(fl + 1.5 * sin(a)), 1, 1), COIL)
