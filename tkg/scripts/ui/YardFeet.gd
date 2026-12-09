class_name YardFeet
extends RefCounted

## Each manufacturer's banner foot (Jon, Dec 9: "Can we have the tails move separately?"): the cloth's
## silhouette below row 74, and its cuts, where the tails part and each hangs and swings on its own
## (`YardCloth`). A locked ??? banner keeps its manufacturer's foot in grey (Jon, Dec 9, A).
## Why: docs/why/YardBanner.md#feet

## THE PICK: one line a manufacturer. Any foot in `CUTS` goes; `IDEAS` holds each one's. Jon, Dec 9: Korvan
## today's fork (its tails now free), Solari C, Probate A, Redline A, Cygnet A.
const FOOT := {
	&"korvan": &"guidon",
	&"solari": &"starray",
	&"probate": &"torn",
	&"redline": &"raked",
	&"verity": &"seal",
	&"cygnet": &"swarm",
	&"calyx": &"roots",
}
## Each manufacturer's three ideas, from its own world (docs/why/YardBanner.md#feet).
const IDEAS := {
	&"korvan": [&"swallowtail", &"stepped", &"streamer"],
	&"solari": [&"flames", &"drip", &"starray"],
	&"probate": [&"torn", &"filetab", &"jaw"],
	&"redline": [&"raked", &"twin", &"saw"],
	&"verity": [&"roundhem", &"scallop", &"seal"],
	&"cygnet": [&"swarm", &"feathers", &"hexcell"],
	&"calyx": [&"sepals", &"roots", &"trimmed"],
}
## The banner every manufacturer hung until Dec 9: the navy guidon's shallow fork.
const TODAY := &"guidon"
## Each foot's cuts, [node column, first node row]: from that row down, no link crosses the column (the
## column's own nodes hang alone, a strand), so the cloth on each side is its own tail. At most `MAX_CUTS`.
const CUTS := {
	&"guidon": [[6, 23]],
	&"swallowtail": [[6, 20]],
	&"stepped": [],
	&"streamer": [[5, 19], [7, 19]],
	&"flames": [[4, 20], [8, 20]],
	&"drip": [],
	&"starray": [],
	&"torn": [[3, 20], [8, 19]],
	&"filetab": [],
	&"jaw": [[4, 21], [8, 21]],
	&"raked": [],
	&"twin": [[2, 21], [10, 21]],
	&"saw": [],
	&"roundhem": [],
	&"scallop": [],
	&"seal": [[4, 21], [8, 21]],
	&"swarm": [[3, 21], [6, 21], [9, 21]],
	&"feathers": [[4, 20], [8, 20]],
	&"hexcell": [],
	&"sepals": [[4, 21], [8, 21]],
	&"roots": [[3, 20], [6, 20], [9, 20]],
	&"trimmed": [],
}
const MAX_CUTS := 3
const W := 48
const H := 100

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
	var m := mini(x, W - 1 - x)
	match s:
		&"swallowtail":
			return r <= (99 if m <= 5 else int(floorf(80.0 + (23 - m) * 19.0 / 18.0)))
		&"stepped":
			return r <= (81 if m < 6 else (87 if m < 12 else (93 if m < 18 else 99)))
		&"streamer":
			return r <= 78 or (x >= 20 and x <= 27 and r <= 99 - int(absf(x - 23.5)) * 2)
		&"flames":
			return _flames(x, r)
		&"drip":
			return _drip(x, r)
		&"starray":
			return r <= int(floorf(74.0 + 25.0 * pow(1.0 - absf(x - 23.5) / 24.0, 2.2)))
		&"torn":
			return _torn(x, r)
		&"filetab":
			return r <= 84 or (x >= 4 and x <= 21 and r <= 99 - maxi(0, maxi(3 - (x - 4), 3 - (21 - x))))
		&"jaw":
			return r <= (84 if (x >= 13 and x <= 18) or (x >= 29 and x <= 34) else 99)
		&"raked":
			return r <= int(floorf(99.0 - x * 21.0 / 47.0))
		&"twin":
			return r <= 84 or (x <= 7 and r <= 99 - (x >> 1)) or (x >= 40 and r <= 95 - ((x - 40) >> 1))
		&"saw":
			return r <= 84 + int(floorf((x % 12) * 15.0 / 11.0))
		&"roundhem":
			var e := (x - 23.5) / 24.0
			return r <= int(floorf(76.0 + 23.0 * sqrt(maxf(0.0, 1.0 - e * e))))
		&"scallop":
			var e := ((x % 12) - 5.5) / 6.0
			return r <= int(floorf(89.0 + 9.0 * sqrt(maxf(0.0, 1.0 - e * e))))
		&"seal":
			return r <= 84 or (absf(x - 23.5) <= 2.0 and r <= 88) or (x - 23.5) ** 2 + (r - 92) ** 2 <= 7.3 ** 2
		&"swarm":
			for g in [12, 24, 36]:
				if x >= g - 2 and x <= g + 1:
					return r <= 85
			return r <= 98
		&"feathers":
			return _feathers(x, r)
		&"hexcell":
			return r <= (95 if m >= 16 else int(floorf(80.0 + m * 15.0 / 16.0)))
		&"sepals":
			return _sepals(x, r)
		&"roots":
			return _roots(x, r)
		&"trimmed":
			if x < 24:
				var e := ((x % 12) - 5.5) / 6.0
				return r <= int(floorf(86.0 + (11.0 if x < 12 else 8.0) * sqrt(maxf(0.0, 1.0 - e * e))))
			return r <= 88
	# the guidon, the page's own fork: full width to ten rows from the foot, then two flaps meeting at the notch
	if r <= H - 10:
		return true
	var d := float(H - 1 - r) / 8.0
	return float(x) <= 24.0 * d or float(x) >= 47.0 - 23.0 * d


## Three flame tongues, the middle one longest, each leaning to its tip.
static func _flames(x: int, r: int) -> bool:
	for t: Array in [[0, 14, 5, 94], [17, 30, 25, 99], [33, 47, 41, 92]]:
		if x >= t[0] and x <= t[1]:
			var f: float = float(x - t[0] + 1) / (t[2] - t[0] + 1) if x <= t[2] else float(t[1] - x + 1) / (t[1] - t[2] + 1)
			return r <= int(floorf(80.0 + (t[3] - 80) * pow(f, 1.4)))
	return r <= 80


## Metal running off a flat foot: three drips, long, middling and short.
static func _drip(x: int, r: int) -> bool:
	var b := 84
	for d: Array in [[12.5, 4.5, 99], [29.5, 3.5, 95], [39.5, 2.5, 91]]:
		var dx := absf(x - float(d[0]))
		var w: float = d[1]
		if dx <= w:
			b = maxi(b, int(floorf(float(d[2]) - (w - sqrt(maxf(0.0, w * w - dx * dx))))))
	return r <= b


## Three strips torn to uneven lengths, each tear opening as it runs down, the ends ragged.
static func _torn(x: int, r: int) -> bool:
	for t: Array in [[12, 81], [32, 76]]:
		var w := floori((r - int(t[1])) / 5.0)
		if r > t[1] and x >= t[0] - 1 - (w >> 1) and x <= t[0] + ((w + 1) >> 1):
			return false
	var base := 96 if x < 12 else (99 if x < 32 else 91)
	return r <= base - [0, 2, 1, 3, 0, 2, 4, 1][((x >> 1) + base) % 8]


## A wing's three primaries, longest outside, each a rounded tip sweeping up behind it.
static func _feathers(x: int, r: int) -> bool:
	for f: Array in [[0, 14, 99], [17, 30, 95], [33, 47, 91]]:
		if x >= f[0] and x <= f[1]:
			var tip: int = f[0] + 3
			if x <= tip:
				var e := (tip - x) / 4.0
				return r <= int(f[2]) - _rnd(6.0 * (1.0 - sqrt(1.0 - e * e)))
			return r <= int(f[2]) - _rnd(pow(float(x - tip) / (int(f[1]) - tip), 1.3) * 11.0)
	return r <= 80


## A flower's calyx: three rounded sepals, the middle one longest.
static func _sepals(x: int, r: int) -> bool:
	for s: Array in [[0, 14, 95], [17, 30, 99], [33, 47, 95]]:
		if x >= s[0] and x <= s[1]:
			var a := (int(s[1]) - int(s[0]) + 1) / 2.0
			var e := (x + 0.5 - (int(s[0]) + int(s[1]) + 1) / 2.0) / a
			return r <= int(floorf(82.0 + (int(s[2]) - 82) * sqrt(maxf(0.0, 1.0 - e * e))))
	return r <= 82


## Four roots grown down out of a wavy foot, each its own length, thinning at the tip.
static func _roots(x: int, r: int) -> bool:
	if r <= 80 + _rnd(1.5 * sin(x / 3.0)):
		return true
	var k := 0
	for t: Array in [[5.5, 99], [17.5, 92], [29.5, 97], [41.5, 89]]:
		if r <= t[1]:
			var px := _rnd(float(t[0]) + 1.4 * sin((r - 80) / 5.0 + k * 1.7) - 0.5) + 0.5
			if absf(x - px) <= (2.0 if r < int(t[1]) - 2 else 1.0):
				return true
		k += 1
	return false
