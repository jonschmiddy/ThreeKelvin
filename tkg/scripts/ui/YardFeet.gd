class_name YardFeet
extends RefCounted

## Each manufacturer's banner foot (Jon, Dec 9: "Can we have the tails move separately?"): the cloth's
## silhouette below row 74, and its cuts, where the tails part and each hangs and swings on its own
## (`YardCloth`). A locked ??? banner keeps its manufacturer's foot in grey (Jon, Dec 9, A).
## Why: docs/why/YardBanner.md#feet

## THE PICK: one line a manufacturer. Any foot in `CUTS` goes; `IDEAS` holds each one's. Jon, Dec 9: Korvan
## today's fork (its tails now free), Solari C, Redline A, Cygnet A; then Calyx bite, Probate frayed, Verity tassels.
const FOOT := {
	&"korvan": &"guidon",
	&"solari": &"starray",
	&"probate": &"frayed",
	&"redline": &"raked",
	&"verity": &"tassels",
	&"cygnet": &"swarm",
	&"calyx": &"bite",
}
## Each manufacturer's ideas, from its own world (docs/why/YardBanner.md#feet); Probate's last three are its
## torn made more tattered (Jon, Dec 9: "I want more tattered").
const IDEAS := {
	&"korvan": [&"swallowtail", &"stepped", &"streamer"],
	&"solari": [&"flames", &"drip", &"starray"],
	&"probate": [&"torn", &"filetab", &"jaw", &"rags", &"frayed", &"burnt"],
	&"redline": [&"raked", &"twin", &"saw"],
	&"verity": [&"bevel", &"tassels", &"ribbon"],
	&"cygnet": [&"swarm", &"feathers", &"hexcell"],
	&"calyx": [&"bite", &"pod", &"pores"],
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
	&"rags": [[3, 18], [6, 20], [9, 19]],
	&"frayed": [[3, 19], [8, 18]],
	&"burnt": [[3, 19], [6, 20], [9, 18]],
	&"raked": [],
	&"twin": [[2, 21], [10, 21]],
	&"saw": [],
	&"bevel": [],
	&"tassels": [[4, 20], [8, 20]],
	&"ribbon": [[9, 20]],
	&"swarm": [[3, 21], [6, 21], [9, 21]],
	&"feathers": [[4, 20], [8, 20]],
	&"hexcell": [],
	&"bite": [],
	&"pod": [],
	&"pores": [],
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
		&"bevel":
			return r <= 99 - maxi(0, 16 - m)
		&"tassels":
			return _tassels(x, r)
		&"ribbon":
			return r <= 82 or (x >= 37 and r <= mini(99, 94 + absi(x - 42)))
		&"swarm":
			for g in [12, 24, 36]:
				if x >= g - 2 and x <= g + 1:
					return r <= 85
			return r <= 98
		&"feathers":
			return _feathers(x, r)
		&"hexcell":
			return r <= (95 if m >= 16 else int(floorf(80.0 + m * 15.0 / 16.0)))
		&"bite":
			return _bite(x, r)
		&"pod":
			return _pod(x, r)
		&"pores":
			return _pores(x, r)
		&"rags":
			return _rags(x, r)
		&"frayed":
			return _frayed(x, r)
		&"burnt":
			return _burnt(x, r)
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


## A flat hem with three corded tassels, each a tail of its own: cord, knot, then a skirt that flares and frays.
static func _tassels(x: int, r: int) -> bool:
	if r <= 82:
		return true
	for t: Array in [[8, 97], [24, 99], [40, 97]]:
		var c: int = t[0]
		if r > int(t[1]):
			continue
		# the cord two wide, the knot four, then the skirt a pixel wider each side every three rows
		var k := -1 if r <= 86 else maxi(0, floori((r - 89) / 3.0))
		if x >= c - 2 - k and x <= c + 1 + k:
			return r < int(t[1]) or posmod(x - c, 2) == 0
	return false


## A grown, softly uneven foot with one round bite taken out of it.
static func _bite(x: int, r: int) -> bool:
	if r > 96 + _rnd(1.5 * sin(x / 4.0 + 0.7)):
		return false
	var d := Vector2(x + 0.5 - 30.0, r + 0.5 - 98.0)
	return d.length() > 13.0 + 1.2 * cos(11.0 * atan2(d.y, d.x))


## The cloth draws in to a neck and swells into a seed pod.
static func _pod(x: int, r: int) -> bool:
	if r <= 74:
		return true
	var shoulder := 8.0 + 16.0 * pow(maxf(0.0, 1.0 - (r - 74) / 8.0), 2.0) if r <= 82 else 0.0
	var e := (r + 0.5 - 90.5) / 9.5
	var bulb := 13.0 * sqrt(maxf(0.0, 1.0 - e * e))
	return absf(x + 0.5 - 24.0) <= maxf(shoulder, bulb)


## A soft rounded foot breathing through a few open pores.
static func _pores(x: int, r: int) -> bool:
	if r > 95 + _rnd(2.0 * sin(x / 5.0)):
		return false
	for p: Array in [[11.5, 85.5, 3.1], [27.5, 81.5, 3.7], [37.0, 90.0, 2.9], [20.0, 92.0, 2.3], [5.5, 92.5, 1.9]]:
		if Vector2(x + 0.5 - float(p[0]), r + 0.5 - float(p[1])).length_squared() <= float(p[2]) * float(p[2]):
			return false
	return true


## A rip at pixel p (a cut column's gap is 4c - 1 and 4c), opening a pixel every `slope` rows down from `top`.
static func _rip(x: int, r: int, p: float, top: int, slope: int) -> bool:
	if r <= top:
		return false
	var w := floori(float(r - top) / slope)
	return x >= p - 1 - (w >> 1) and x <= p + ((w + 1) >> 1)


## The torn edge's jag, a few pixels up and down.
static func _ragged(x: int, r: int, base: int, seed: int) -> bool:
	return r <= base - [0, 2, 1, 3, 0, 2, 4, 1][((x >> 1) + seed) % 8]


## Torn into six rags, each its own length, the rips running up nearly to the name: three right through, so four
## pieces swing on their own, and two that split a piece.
static func _rags(x: int, r: int) -> bool:
	for t: Array in [[12.0, 74, 5], [24.0, 80, 5], [36.0, 76, 5], [7.0, 81, 6], [43.0, 78, 6]]:
		if _rip(x, r, t[0], t[1], t[2]):
			return false
	for t: Array in [[0, 6, 93], [7, 11, 98], [12, 23, 87], [24, 35, 97], [36, 42, 90], [43, 47, 96]]:
		if x >= int(t[0]) and x <= int(t[1]):
			return _ragged(x, r, t[2], t[0])
	return false


## Three strips ripped deep, their ends fraying out into loose threads.
static func _frayed(x: int, r: int) -> bool:
	if _rip(x, r, 12.0, 76, 4) or _rip(x, r, 32.0, 74, 4):
		return false
	var base := 90 if x < 12 else (93 if x < 32 else 86)
	if _ragged(x, r, base, 5):
		return true
	var n := int(YardClothTex.hash01(x, 11) * 10.0)
	return n >= 3 and r <= base + n and posmod(x + (1 if base == 93 else 0), 2) == 0


## Torn strips with burn holes through the lower cloth, each hole's edge eaten unevenly.
static func _burnt(x: int, r: int) -> bool:
	if _rip(x, r, 12.0, 77, 5) or _rip(x, r, 24.0, 82, 5) or _rip(x, r, 36.0, 74, 5):
		return false
	var i := 0
	for b: Array in [[7.5, 84.5, 2.8], [20.0, 78.5, 2.2], [27.5, 88.5, 3.4], [41.0, 79.5, 2.0], [16.5, 92.5, 1.8]]:
		var d := Vector2(x + 0.5 - float(b[0]), r + 0.5 - float(b[1]))
		if d.length() <= float(b[2]) + 0.8 * sin(3.0 * atan2(d.y, d.x) + i):
			return false
		i += 1
	var base: int = [95, 89, 98, 92][mini(3, floori(x / 12.0))]
	return _ragged(x, r, base, 7) and r <= base - int(YardClothTex.hash01(x, 29) * 4.0)
