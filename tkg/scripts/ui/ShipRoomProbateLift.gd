class_name ShipRoomProbateLift
extends RefCounted

## The Hook line's scissor lifts as mechanisms (Jon, Dec 1: "The scissor lift STRETCHES instead of expanding
## like in real life"; the mock's scissor.js): n stages of crossed arms of a fixed length, never scaled, pinned at
## their middles, the right ends on rollers that slide in as the lift rises. Lift 612 carries the cutters; the
## yard's own lift (lift_unclaimed.png) carries each welder between two seams under a belly.
## Why: docs/why/ShipRoomProbate.md#the-lifts

## Lift 612's arms: stages, arm length, track, and its palette (ink, body, back, lit, pin).
const L612 := {n = 4, L = 26.5, wmax = 26.0,
	col = [Color8(0x26, 0x26, 0x29), Color8(0x71, 0x5f, 0x4d), Color8(0x4b, 0x4c, 0x27), Color8(0x9b, 0x74, 0x4b), Color8(0xc3, 0xbf, 0xb4)]}
const LYARD := {n = 4, L = 34.0, wmax = 34.0,
	col = [Color8(0x08, 0x05, 0x05), Color8(0x60, 0x2f, 0x39), Color8(0x34, 0x12, 0x1a), Color8(0x8f, 0x61, 0x40), Color8(0x95, 0x62, 0x40)]}
## The welders' seams: [seam a x, seam b x, deck row raised (his feet), floor row], one pair under each belly.
const WSPOTS := [[214, 262, 285, 372], [452, 508, 310, 334], [790, 812, 332, 372]]
## The gas hoses from the bottles at the wall to under each belly (grime.js HOSES): where each tail starts.
const HOSE_ENDS := [Vector2(232, 371), Vector2(490, 333), Vector2(804, 371)]
const HOSE := Color8(0x1e, 0x1c, 0x18)
const HOSE_HI := Color8(0x3e, 0x3a, 0x32)
const COIL := Color8(0x20, 0x1e, 0x1a)


## A welder's lift this frame: its x, deck row and floor, whether he is at his seam, and burning.
class WeldAt:
	var j := 0
	var x := 0
	var deck := 0
	var floor_y := 0
	var at_seam := false
	var on := false
	var frame := 4


## The welder j's cycle: weld at seam A 8.2 s in bursts, fold down, drive at 10 px/s to seam B, rise, and back.
## Rise and fall take max(2.2 s, rise / 14) eased, so the lift moves at most 1 px a frame.
static func welder_at(j: int, t: float) -> WeldAt:
	var s: Array = WSPOTS[j]
	var xa := float(s[0])
	var xb := float(s[1])
	var top := int(s[2])
	var fl := int(s[3])
	var low := fl - 20
	var rise := low - top
	var d := maxf(2.2, rise / 14.0)
	var w8 := 8.2
	var dv := absf(xb - xa) / 10.0
	var period := 2.0 * (w8 + 2.0 * d + dv)
	var u := fposmod(t + j * 7.3, period)
	var half := period / 2.0
	var h := u if u < half else u - half
	var x0 := xa if u < half else xb
	var x1 := xb if u < half else xa
	var o := WeldAt.new()
	o.j = j
	o.floor_y = fl
	var x := x0
	o.deck = top
	if h < w8:
		o.at_seam = true
		o.on = fposmod(t + j * 1.37, 4.1) < 2.2
	elif h < w8 + d:
		o.deck = ShipRoomProbateLine.jsround(top + rise * ShipRoomProbateLine.smooth((h - w8) / d))
	elif h < w8 + d + dv:
		o.deck = low
		x = x0 + (x1 - x0) * ShipRoomProbateLine.smooth((h - w8 - d) / dv)
	else:
		x = x1
		o.deck = ShipRoomProbateLine.jsround(low - rise * ShipRoomProbateLine.smooth((h - w8 - d - dv) / d))
	o.x = ShipRoomProbateLine.jsround(x)
	if o.on:
		o.frame = int(floorf(t * 10.0)) % 3
	elif o.at_seam and fposmod(t + j * 1.37, 4.1) < 2.9:
		o.frame = 3
	return o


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
