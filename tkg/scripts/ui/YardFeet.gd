class_name YardFeet
extends RefCounted

## Each manufacturer's banner foot (Jon, Dec 9: "Can we have the tails move separately?"): the cloth's
## silhouette below row 74, and its cuts, where the tails part and each hangs and swings on its own
## (`YardCloth`). A locked ??? banner keeps its manufacturer's foot in grey (Jon, Dec 9).
## Why: docs/why/YardBanner.md#feet

## Each manufacturer's foot, Jon's picks (Dec 9).
const FOOT := {
	&"graevor": &"guidon",
	&"pyrath": &"starray",
	&"orvaken": &"frayed",
	&"rasken": &"raked",
	&"elitaris": &"cornered",
	&"heskard": &"swarm",
	&"vitrene": &"bite",
}
## The banner page's navy guidon with its shallow fork: Graevor's, and any banner's without a foot of its own.
const TODAY := &"guidon"
## Each foot's cuts, [node column, first node row]: from that row down, no link crosses the column (the
## column's own nodes hang alone, a strand), so the cloth on each side is its own tail. At most `MAX_CUTS`.
const CUTS := {
	&"guidon": [[6, 23]],
	&"starray": [],
	&"frayed": [[3, 19], [8, 18]],
	&"raked": [],
	&"cornered": [[2, 20], [10, 20]],
	&"swarm": [[3, 21], [6, 21], [9, 21]],
	&"bite": [],
}
const MAX_CUTS := 3
## The cloth's size (`YardBanner.cloth_size`): the feet are drawn for 48 x 100, spread across the wider cloth
## and ridden up by `D` on the shorter one, each foot its own height. Why: docs/why/YardBanner.md#size
static var W: int = YardBanner.cloth_size().x
static var H: int = YardBanner.cloth_size().y
static var D: int = H - 100
## Elitaris's tassels' threads are painted (`YardClothTex`), not cloth: the cords in the accent, the knots'
## heads and the skirts' threads, light and dark, in the emblem's colour.
const CORD := 1
const HEAD := 2
const SKEIN := 3
const SKEIN_DARK := 4

## Silhouettes by foot, 1 a cloth pixel, built once a session.
static var _masks := {}


## The foot a manufacturer's banner hangs with, open or locked.
static func of(m: StringName) -> StringName:
	return FOOT.get(m, TODAY)


static func cuts(shape: StringName) -> Array[Array]:
	var out: Array[Array] = []
	for c: Array in CUTS.get(shape, CUTS[TODAY]):
		# a cut starts at its foot's own pixel row or the first node row below it, on a shorter cloth
		out.append([c[0], ceili((float(c[1]) * 100.0 / 24.0 + D) * 24.0 / H - 0.001)])
	return out


## Is pixel (x, r) of a cloth with this foot cloth?
static func inside(shape: StringName, x: int, r: int) -> bool:
	if x < 0 or x >= W or r < 0 or r >= H:
		return false
	return mask(shape)[r * W + x] != 0


static func mask(shape: StringName) -> PackedByteArray:
	if not _masks.has(shape):
		var m := PackedByteArray()
		m.resize(W * H)
		for r in H:
			for x in W:
				m[r * W + x] = 1 if r < 74 + D or _px(shape, x, r) else 0
		_masks[shape] = m
	return _masks[shape]


static func _rnd(v: float) -> int:
	return int(floorf(v + 0.5))


static func _px(s: StringName, x: int, r: int) -> bool:
	match s:
		&"starray":
			# one ray of Pyrath's star
			return r <= int(floorf(74.0 + D + 25.0 * pow(1.0 - absf(x - (W - 1) / 2.0) / (W / 2.0), 2.2)))
		&"frayed":
			return _frayed(x, r)
		&"raked":
			# Rasken's slant, cut for speed
			return r <= int(floorf(99.0 + D - x * 21.0 / (W - 1)))
		&"cornered":
			return r <= _hem(x) or thread(s, x, r) > 0
		&"swarm":
			# Heskard's four tails, like its drones
			for g in [W / 4, W / 2, 3 * W / 4]:
				if x >= g - 2 and x <= g + 1:
					return r <= 85 + D
			return r <= 98 + D
		&"bite":
			return _bite(x, r)
	# the guidon, the page's own fork: full width to ten rows from the foot, then two flaps meeting at the notch
	if r <= H - 10:
		return true
	var d := float(H - 1 - r) / 8.0
	return float(x) <= W / 2.0 * d or float(x) >= W - 1.0 - (W / 2.0 - 1.0) * d


## Orvaken's: three strips ripped deep, their ends fraying out into loose threads.
static func _frayed(x: int, r: int) -> bool:
	var p1 := W / 4
	var p2 := W * 2 / 3
	if _rip(x, r, p1, 76 + D, 4) or _rip(x, r, p2, 74 + D, 4):
		return false
	var mid := x >= p1 and x < p2
	var base := (90 if x < p1 else (93 if mid else 86)) + D
	if r <= base - [0, 2, 1, 3, 0, 2, 4, 1][((x >> 1) + 5) % 8]:
		return true
	var n := int(YardClothTex.hash01(x, 11) * 10.0)
	return n >= 3 and r <= base + n and posmod(x + (1 if mid else 0), 2) == 0


## A rip at pixel p (a cut column's gap is 4c - 1 and 4c), opening a pixel every `slope` rows down from `top`.
static func _rip(x: int, r: int, p: float, top: int, slope: int) -> bool:
	if r <= top:
		return false
	var w := floori(float(r - top) / slope)
	return x >= p - 1 - (w >> 1) and x <= p + ((w + 1) >> 1)


## Elitaris's hem, dipping to a shallow point in the middle.
static func _hem(x: int) -> int:
	return 79 + D + _rnd(6.0 * (1.0 - absf(x + 0.5 - W / 2.0) / (W / 2.0)))


## What thread, if any, is at (x, r) of a foot (0 none): `CORD`, `HEAD`, `SKEIN` or `SKEIN_DARK`. Elitaris's
## tassels hang from its hem's two corners and its point.
static func thread(s: StringName, x: int, r: int) -> int:
	if s != &"cornered" or r <= _hem(x):
		return 0
	var t := 0
	for c: Array in [[2, 81, 96], [W / 2, 86, 99], [W - 3, 81, 96]]:
		t = maxi(t, _tassel(x, r, c[0], c[1] + D, c[2] + D))
	return t


## One tassel at column c: a cord from row `top`, a knot's head, a collar, then a skirt full for four rows and
## parting into threads, splaying a pixel each side every two rows down to `end`, its ends uneven.
static func _tassel(x: int, r: int, c: int, top: int, end: int) -> int:
	var k := r - top
	if k < 0 or r > end:
		return 0
	if k < 3:
		return CORD if x >= c - 1 and x <= c else 0
	if k < 7:
		var half := 1 if k == 3 or k == 6 else 2
		return HEAD if x >= c - half and x <= c + half - 1 else 0
	if k == 7:
		return CORD if x >= c - 2 and x <= c + 1 else 0
	var q := k - 8
	if x < c - 2 - (q >> 1) or x > c + 1 + (q >> 1):
		return 0
	var d := x - c
	if q >= 4 and posmod(d, 2) != 0:
		return 0
	if r == end and posmod(d, 4) == 2:
		return 0
	return SKEIN_DARK if posmod(d, 2) != 0 or posmod(d >> 1, 3) == 2 else SKEIN


## Vitrene's: a grown, softly uneven foot with one round bite taken out of it.
static func _bite(x: int, r: int) -> bool:
	if r > 96 + D + _rnd(1.5 * sin(x / 4.0 + 0.7)):
		return false
	var d := Vector2(x + 0.5 - W * 30.0 / 48.0, r + 0.5 - 98.0 - D)
	return d.length() > 13.0 + 1.2 * cos(11.0 * atan2(d.y, d.x))
