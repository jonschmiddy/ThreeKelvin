class_name YardFeet
extends RefCounted

## Each manufacturer's banner foot (Jon, Dec 9: "Can we have the tails move separately?"): the cloth's
## silhouette below row 74, and its cuts, where the tails part and each hangs and swings on its own
## (`YardCloth`). A locked ??? banner keeps its manufacturer's foot in grey (Jon, Dec 9).
## Why: docs/why/YardBanner.md#feet

## Each manufacturer's foot, Jon's picks (Dec 9).
const FOOT := {
	&"korvan": &"guidon",
	&"thalpyr": &"starray",
	&"probate": &"frayed",
	&"redline": &"raked",
	&"verity": &"cornered",
	&"cygnet": &"swarm",
	&"calyx": &"bite",
}
## The banner page's navy guidon with its shallow fork: Korvan's, and any banner's without a foot of its own.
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
const W := 48
const H := 100
## Verity's tassels' threads are painted (`YardClothTex`), not cloth: the cords in the accent, the knots'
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
	out.assign(CUTS.get(shape, CUTS[TODAY]))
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
				m[r * W + x] = 1 if r < 74 or _px(shape, x, r) else 0
		_masks[shape] = m
	return _masks[shape]


static func _rnd(v: float) -> int:
	return int(floorf(v + 0.5))


static func _px(s: StringName, x: int, r: int) -> bool:
	match s:
		&"starray":
			# one ray of Thalpyr's star
			return r <= int(floorf(74.0 + 25.0 * pow(1.0 - absf(x - 23.5) / 24.0, 2.2)))
		&"frayed":
			return _frayed(x, r)
		&"raked":
			# Redline's slant, cut for speed
			return r <= int(floorf(99.0 - x * 21.0 / 47.0))
		&"cornered":
			return r <= _hem(x) or thread(s, x, r) > 0
		&"swarm":
			# Cygnet's four tails, like its drones
			for g in [12, 24, 36]:
				if x >= g - 2 and x <= g + 1:
					return r <= 85
			return r <= 98
		&"bite":
			return _bite(x, r)
	# the guidon, the page's own fork: full width to ten rows from the foot, then two flaps meeting at the notch
	if r <= H - 10:
		return true
	var d := float(H - 1 - r) / 8.0
	return float(x) <= 24.0 * d or float(x) >= 47.0 - 23.0 * d


## Probate's: three strips ripped deep, their ends fraying out into loose threads.
static func _frayed(x: int, r: int) -> bool:
	if _rip(x, r, 12.0, 76, 4) or _rip(x, r, 32.0, 74, 4):
		return false
	var base := 90 if x < 12 else (93 if x < 32 else 86)
	if r <= base - [0, 2, 1, 3, 0, 2, 4, 1][((x >> 1) + 5) % 8]:
		return true
	var n := int(YardClothTex.hash01(x, 11) * 10.0)
	return n >= 3 and r <= base + n and posmod(x + (1 if base == 93 else 0), 2) == 0


## A rip at pixel p (a cut column's gap is 4c - 1 and 4c), opening a pixel every `slope` rows down from `top`.
static func _rip(x: int, r: int, p: float, top: int, slope: int) -> bool:
	if r <= top:
		return false
	var w := floori(float(r - top) / slope)
	return x >= p - 1 - (w >> 1) and x <= p + ((w + 1) >> 1)


## Verity's hem, dipping to a shallow point in the middle.
static func _hem(x: int) -> int:
	return 79 + _rnd(6.0 * (1.0 - absf(x + 0.5 - 24.0) / 24.0))


## What thread, if any, is at (x, r) of a foot (0 none): `CORD`, `HEAD`, `SKEIN` or `SKEIN_DARK`. Verity's
## tassels hang from its hem's two corners and its point.
static func thread(s: StringName, x: int, r: int) -> int:
	if s != &"cornered" or r <= _hem(x):
		return 0
	var t := 0
	for c: Array in [[2, 81, 96], [24, 86, 99], [45, 81, 96]]:
		t = maxi(t, _tassel(x, r, c[0], c[1], c[2]))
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


## Calyx's: a grown, softly uneven foot with one round bite taken out of it.
static func _bite(x: int, r: int) -> bool:
	if r > 96 + _rnd(1.5 * sin(x / 4.0 + 0.7)):
		return false
	var d := Vector2(x + 0.5 - 30.0, r + 0.5 - 98.0)
	return d.length() > 13.0 + 1.2 * cos(11.0 * atan2(d.y, d.x))
