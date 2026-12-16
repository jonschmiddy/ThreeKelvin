class_name ShipRoomOrvakenLift
extends RefCounted

## The Hook line's lifts: Graevor's own ship-select lift, recoloured as the stands were (tools/dev/orvaken_hangar/
## klift.py), whole at its own height; at any other the arms between platform and base are the mock's scissor.js
## mechanism, never stretched. It carries the cutters, and each welder parked raised under a belly.
## Why: docs/why/ShipRoomOrvaken.md#the-lifts

## Which colours the lifts wear: &"orvaken" (Graevor's lift recoloured as the stands were) or &"graevor" (his yellow).
## Jon has not picked; this is the one line to change.
const LOOK := &"orvaken"
## Graevor's lift in his atlas, and its rows: the railed platform 0-13 (feet on 11), the arms 13-39, the base 40-49.
const GRAEVOR_RECT := Rect2(227, 0, 44, 50)
## The arms between platform and base at any height but the sprite's own: stages, arm length, track.
const KL := {n = 4, L = 27.0, wmax = 28.0}
## The arms' palettes (ink, body, back, lit, pin), read off the sprite's arm rows through the same ramps.
const PAL := {
	&"orvaken": [Color8(0x0c, 0x0a, 0x09), Color8(0x26, 0x1b, 0x14), Color8(0x1c, 0x15, 0x11), Color8(0x3c, 0x27, 0x1b), Color8(0x48, 0x2d, 0x1e)],
	&"graevor": [Color8(0, 0, 0), Color8(0x30, 0x36, 0x3d), Color8(0x1f, 0x24, 0x28), Color8(0x4a, 0x50, 0x58), Color8(0x66, 0x68, 0x6b)],
}
## The welders' spots: [lift centre x, deck row (his feet), floor row], clear of the posts and the launch belly
## guns, the torch tip a row under the belly: the light's nose, the heavy's engines, the medium's tail. The heavy's
## welder stands under his bottom engine bell's mouth, his head clear of the hull to its left (Jon, Dec 2: "the
## middle guy is still aiming too low": at 333 his chest torch met only the hoses hanging under the plating). Each
## moved with his hull when the heavy was cut to 302 px (Dec 15): the light +18, the heavy +30, the medium -24.
const WSPOTS := [[270, 280, 372], [327, 267, 334], [672, 334, 372]]
## Each one's job (Jon, Dec 2: "the three welders all have the same welding animation"): the light welds overhead
## (life_welder_strip 0-2), the heavy at his chest (6-8), the medium grinds (Graevor's tech_tg). [kind, burning
## frames, tool tip from his feet (where the frame's flame meets metal), rows the tip sits under the plating's
## lowest row (`place`): the light's torch 1, the heavy's 3 up his bottom engine bell's lip, the grinder's disc 5 up
## its lower face]. Why: docs/why/ShipRoomOrvaken.md#welders-aim
const JOB := [
	[&"weld", [0, 1, 2, 1], Vector2i(5, -34), 1],
	[&"weld", [6, 7, 8, 7], Vector2i(7, -14), -3],
	[&"grind", [0], Vector2i(13, -25), -5],
]

## Each welder's own beat, one table for the picture, the light, the sparks and the sound (Jon, Dec 2: "why do all
## the welders have the same animation?"): [loop s, offset s, arc-on runs within the loop]. The light: Graevor's lift
## welder's three runs (A_RUNS) on 11 s; the heavy: Graevor's ladder welder (weld8, 7.5 s, two burns); the medium: one
## long run of Pyrath's welder on 10 s. The loops meet every 330 s; all three burn together about 10 % of the time
## and the room is never quiet for 2 s.
const WELD := [
	[11.0, 0.0, [[0.55, 3.35], [4.45, 6.75], [7.7, 9.45]]],
	[7.5, 6.5, [[1.6, 3.6], [5.0, 6.6]]],
	[10.0, 2.0, [[0.4, 3.9]]],
]
## The gas hoses from the bottles at the wall to under each belly (grime.js HOSES): where each tail starts.
const HOSE_ENDS := [Vector2(232, 371), Vector2(320, 333), Vector2(682, 371)]
const HOSE := Color8(0x1e, 0x1c, 0x18)
const HOSE_HI := Color8(0x3e, 0x3a, 0x32)
const COIL := Color8(0x20, 0x1e, 0x1a)


## Each lift's deck as placed (`place`): the row his feet stand on, so his tool meets the belly.
static var decks: PackedInt32Array = PackedInt32Array()
## The back berth's welder and lift, smaller by its depth (Jon, Dec 5: "the guy working on the heavy ship is roughly 15
## feet behind"): tools/dev/orvaken_hangar/far_lift.py's pictures and where his feet, middle and tip land in them.
## Why: docs/why/ShipRoomOrvaken.md#the-far-welder
const FAR_JSON := "res://art/sprites/station/shiprooms/orvaken/far.json"
static var _far: Dictionary[String, Variant] = {}


## A thing's size on floor row `fl` against the front row's (YardSlot's depth rule: size goes as the row's distance
## from the floor's vanishing row); 334, the back berth, is 0.889.
static func depth_k(fl: int) -> float:
	return (float(fl) - YardSlot.HORIZON) / (float(YardSlot.FRONT_FEET) - YardSlot.HORIZON)


## far.json, read once.
static func far() -> Dictionary[String, Variant]:
	if _far.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FAR_JSON))
		if d is Dictionary:
			_far.assign(d)
		else:
			_far["none"] = true
	return _far


## Is worker j drawn from the smaller pictures: a welder whose lift stands on the back berth's floor.
static func is_far(j: int) -> bool:
	return JOB[j][0] == &"weld" and int(WSPOTS[j][2]) == YardSlot.BACK_FEET and far().has("welder")


## Worker j's tool tip from his lift's middle and his feet, at his own size.
static func tip_of(j: int) -> Vector2i:
	if is_far(j):
		var t: Array = far()["welder"]["tip"]
		return Vector2i(int(t[0]), int(t[1]))
	return JOB[j][2]


## Welder j's picture box: where his frame is drawn, his feet on his deck.
static func welder_box(w: WeldAt) -> Rect2i:
	if is_far(w.j):
		var f: Dictionary = far()["welder"]
		return Rect2i(w.x - int(f["centre"]), w.deck - int(f["feet"]), int(f["frame"][0]), int(f["frame"][1]))
	if w.kind == &"grind":
		return Rect2i(w.x - 18, w.deck - 43, 36, 44)
	return Rect2i(w.x - 20, w.deck - 38, 32, 40)


## A lift's picture: its width, platform rows (his feet on `feet`), base rows, where the arms start, their length and
## span, and the rise at which it is drawn whole (-1 never: the far picture has no arm rows).
class Kit:
	var w := 44
	var plat := 14
	var feet := 11
	var base := 10
	var arm_x := 8
	var arm_l: float = KL.L
	var wmax: float = KL.wmax
	var whole := 38


## The front lift's picture rows and arms (Graevor's at its own size), or the back berth's smaller drawing (far.json).
static func kit(far_: bool) -> Kit:
	var o := Kit.new()
	if far_ and far().has("lift"):
		var l: Dictionary = far()["lift"]
		o.w = int(l["w"])
		o.plat = int(l["plat"])
		o.feet = int(l["feet"])
		o.base = int(l["base"])
		o.arm_x = int(l["arm_x"])
		o.arm_l = float(l["L"])
		o.wmax = float(l["wmax"])
		o.whole = -1
	return o


## A welder this frame: his lift's x, deck and floor, his job, at work or not, his frame (he holds his pose) and
## where his tool's tip is.
class WeldAt:
	var j := 0
	var x := 0
	var deck := 0
	var floor_y := 0
	var kind: StringName = &"weld"
	## His size against the front row's (`depth_k`): his lights, sparks and air follow it.
	var k := 1.0
	var on := false
	var frame := 0
	var tip := Vector2i.ZERO


## Raise each lift so its worker's tool meets the belly above it: the torch's tip a row under the plating's lowest
## row (the mock's rule), the grinder's disc pressed into it (JOB's bite). Without a mask, the table's decks.
static func place(mask: Image) -> void:
	decks = PackedInt32Array()
	for j in WSPOTS.size():
		var s: Array = WSPOTS[j]
		var deck := int(s[1])
		var tip := tip_of(j)
		var col := int(s[0]) + tip.x
		if mask != null and col >= 0 and col < mask.get_width():
			for y in range(int(s[2]) - 1, 150, -1):
				if plated(mask, col, y):
					deck = mini(int(s[2]) - 14, y + int(JOB[j][3]) - tip.y)
					break
		decks.append(deck)


## The block of hull a tool must meet to be on plating, wide x tall (`plated`).
const PLATE := Vector2i(7, 5)


## Is (col, y) the bottom of the plating: a PLATE block solid up from it? The hoses and cables that hang under a
## belly are a few pixels across and never fill it (Jon, Dec 2: the heavy's torch met only hoses).
static func plated(mask: Image, col: int, y: int) -> bool:
	var hw := PLATE.x / 2
	if col - hw < 0 or col + hw >= mask.get_width() or y - PLATE.y + 1 < 0:
		return false
	for yy in range(y - PLATE.y + 1, y + 1):
		for xx in range(col - hw, col + hw + 1):
			if mask.get_pixel(xx, yy).a <= 0.0:
				return false
	return true


## Welder j now: parked for the whole loop, holding his welding pose; only the arc (frames 0, 1, 2, 1 at 8 fps,
## its light and its sparks) comes and goes, on his own beat (`weld_on`).
static func welder_at(j: int, t: float) -> WeldAt:
	var s: Array = WSPOTS[j]
	var o := WeldAt.new()
	o.j = j
	o.x = int(s[0])
	o.deck = decks[j] if j < decks.size() else int(s[1])
	o.floor_y = int(s[2])
	o.kind = JOB[j][0]
	var frames: Array = JOB[j][1]
	o.frame = int(frames[0])
	var u := fposmod(t - float(WELD[j][1]), float(WELD[j][0]))
	for r: Array in WELD[j][2]:
		if u >= float(r[0]) and u < float(r[1]):
			o.on = true
			o.frame = int(frames[int(floorf((u - float(r[0])) * 8.0)) % frames.size()])
	o.k = depth_k(o.floor_y) if is_far(j) else 1.0
	o.tip = Vector2i(o.x, o.deck) + tip_of(j)
	return o


## Is welder j's arc on at t (room clock): the one rule the picture, light, sparks and sound all read.
static func weld_on(j: int, t: float) -> bool:
	return welder_at(j, t).on


## Worker j's job: &"weld" or &"grind" (the sound picks its cue by this).
static func kind(j: int) -> StringName:
	return JOB[j][0]


## The grinder's running windows that overlap [t0, t1): `weld_windows` for a worker whose kind is &"grind", else none.
static func grind_windows(j: int, t0: float, t1: float) -> Array[Vector2]:
	return weld_windows(j, t0, t1) if kind(j) == &"grind" else ([] as Array[Vector2])


## Worker j's at-work windows (arc on, or grinder running) that overlap [t0, t1) on the room clock, each
## (start, end): for the sound's cues, whatever his job (`kind`).
static func weld_windows(j: int, t0: float, t1: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var loop_s := float(WELD[j][0])
	var off := float(WELD[j][1])
	var k := floorf((t0 - off) / loop_s) - 1.0
	while off + k * loop_s < t1:
		for r: Array in WELD[j][2]:
			var a := off + k * loop_s + float(r[0])
			var b := off + k * loop_s + float(r[1])
			if b > t0 and a < t1:
				out.append(Vector2(a, b))
		k += 1.0
	return out


## The lift's picture (`LOOK`): Orvaken's recolour, or Graevor's atlas; `far_` its back berth's smaller drawing (its
## platform rows, then its base rows).
static func picture(far_: bool = false) -> Texture2D:
	if far_:
		return ShipRoom.tex(&"orvaken", "klift_far_graevor.png" if LOOK == &"graevor" else "klift_far.png")
	return ShipRoom.tex(&"graevor", "atlas.png") if LOOK == &"graevor" else ShipRoom.tex(&"orvaken", "klift.png")


## Where the lift lies in its picture.
static func origin(far_: bool = false) -> Vector2:
	return GRAEVOR_RECT.position if LOOK == &"graevor" and not far_ else Vector2.ZERO


## kLift: Graevor's lift centred on cx with his feet on `deck`, its base on `fl`: its contact shadow, then the sprite
## whole when it stands at its own height (feet 38 over the floor), else its base, the arms, and its platform.
## `far_`: the back berth's smaller lift (`kit`), its arms the same mechanism at its scale.
static func graevor(ci: CanvasItem, tex: Texture2D, cx: int, deck: int, fl: int, far_: bool = false) -> void:
	var kt := kit(far_)
	var o := origin(far_)
	var w := kt.w
	var plat := kt.plat
	var base := kt.base
	var x := ShipRoomOrvakenLine.jsround(cx - w / 2.0)
	var top := deck - kt.feet
	ShipRoomOrvakenLife.contact_shadow(ci, x + 3, x + w - 2, fl, 3, 0.5)
	if tex == null:
		return
	if fl - deck == kt.whole:
		ci.draw_texture_rect_region(tex, Rect2(x, top, w, 50), Rect2(o.x, o.y, w, 50))
		return
	# the far picture holds the platform's rows and then the base's; Graevor's has the arms between (rows 14-39)
	var base_src := o.y + (plat if far_ else 40)
	ci.draw_texture_rect_region(tex, Rect2(x, fl - base + 1, w, base), Rect2(o.x, base_src, w, base))
	arms(ci, x + kt.arm_x, top + plat - 1, fl - base + 1, {n = KL.n, L = kt.arm_l, wmax = kt.wmax, col = PAL[LOOK]})
	ci.draw_texture_rect_region(tex, Rect2(x, top, w, plat), Rect2(o.x, o.y, w, plat))


## scissorArms (the col list is ink, body, back, lit, pin): per stage h = (base - top) / n and span w = sqrt(L^2 - h^2); the back arms, the front arms over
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
	ci.draw_rect(Rect2(xl - 1, top, ShipRoomOrvakenLine.jsround(wmax) + 3, 1), c[0])
	ci.draw_rect(Rect2(xl - 1, base, ShipRoomOrvakenLine.jsround(wmax) + 3, 1), c[0])
	for k in n:
		_arm(ci, Vector2(xr, ys[k]), Vector2(xl, ys[k + 1]), c[0], c[2], false, c[3])
	for k in n:
		_arm(ci, Vector2(xl, ys[k]), Vector2(xr, ys[k + 1]), c[0], c[1], true, c[3])
	for k in n + 1:
		_pin(ci, Vector2(xl, ys[k]), c[0], c[4])
		_pin(ci, Vector2(xr, ys[k]), c[0], c[4])
	for k in n:
		_pin(ci, Vector2(xl + w / 2.0, (ys[k] + ys[k + 1]) / 2.0), c[0], c[4])
	var rx := ShipRoomOrvakenLine.jsround(xr)
	for y: int in [top, base]:
		ci.draw_rect(Rect2(rx - 2, y - 1, 5, 3), c[0])
		ci.draw_rect(Rect2(rx - 1, y, 3, 1), c[4])


## armLine: a 3 px bar in whole pixels, its ink outline, its body, and a lit top edge on the front arms.
static func _arm(ci: CanvasItem, a: Vector2, b: Vector2, ink: Color, mid: Color, lit: bool, hi: Color) -> void:
	var n := maxi(1, int(ceilf(a.distance_to(b) * 2.0)))
	var pts: Array[Vector2i] = []
	for i in n + 1:
		var u := float(i) / n
		var q := Vector2i(ShipRoomOrvakenLine.jsround(a.x + (b.x - a.x) * u), ShipRoomOrvakenLine.jsround(a.y + (b.y - a.y) * u))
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
	var x := ShipRoomOrvakenLine.jsround(p.x)
	var y := ShipRoomOrvakenLine.jsround(p.y)
	ci.draw_rect(Rect2(x - 1, y - 1, 3, 3), ink)
	ci.draw_rect(Rect2(x, y, 1, 1), lt)


## hoseTails: each gas hose's slack tail from under its belly to the welder's lift base, coiled there.
static func hose_tail(ci: CanvasItem, j: int, lx: int, fl: int) -> void:
	var e: Vector2 = HOSE_ENDS[j]
	var bx := float(lx - ShipRoomOrvakenLine.jsround(18.0 * (depth_k(fl) if is_far(j) else 1.0)))
	var pts: Array[Vector2] = [e, Vector2((e.x + bx) / 2.0, fl + 1), Vector2(bx, fl - 1)]
	ShipRoomOrvakenLife.hose(ci, pts, HOSE, HOSE_HI)
	# the coil: a 4 x 1.5 ellipse's outline, in whole pixels
	for i in 24:
		var a := TAU * i / 24.0
		ci.draw_rect(Rect2(ShipRoomOrvakenLine.jsround(bx - 3 + 4.0 * cos(a)), ShipRoomOrvakenLine.jsround(fl + 1.5 * sin(a)), 1, 1), COIL)
