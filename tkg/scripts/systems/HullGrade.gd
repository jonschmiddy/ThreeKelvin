class_name HullGrade
extends RefCounted

## One hull per weight, four grades baked from it (Jon, Oct 14).
## Grade is build quality, damage is condition. Looks A, B, C are on trial for Jon.
## Why: docs/why/HullGrade.md#hull-grades

enum Look { WEAR, PAINT, MARKS, LIGHTS, KIT }
const LOOKS := {&"A": Look.WEAR, &"B": Look.PAINT, &"D": Look.MARKS, &"E": Look.LIGHTS, &"F": Look.KIT}
## WHAT SHIPS (Jon, Oct 14: "AB+DEF"). A finish-and-light look (C) was tried
## and cut ("kinda sucks"); git has it.
const SHIPPED := [Look.WEAR, Look.PAINT, Look.MARKS, Look.LIGHTS, Look.KIT]
## C, B, A, S: how far from the yard's best each grade is (1 the worst).
const AGE := [1.0, 0.55, 0.2, 0.0]
## Which scars a poor grade carries over the looks (Jon, Nov 17: "C is not messed up enough"):
## a HullScars.Idea; `drama` is the one in use, set apart only by a sheet comparing them.
const DRAMA := HullScars.Idea.JUNKER
static var drama: int = DRAMA
## Thalpyr's own (Jon, Nov 20: "Can you do all three?"): heat, patches and old bronze together.
const THALPYR_DRAMA := HullScars.Idea.MIXED
static var thalpyr_drama: int = THALPYR_DRAMA
## How hard Probate's C and B are scarred (Jon, Nov 29: "make it even more prominent?"): 0 as
## first shipped, 1 stronger, 2 much stronger (`HullScars.PROBATE_WEAR`); a sheet sets it apart.
const PROBATE_WEAR := 1
static var probate_wear: int = PROBATE_WEAR


## The graded copy. `grade` 0..3 is C..S. The source is never touched.
static func bake(src: Image, grade: int, look: int, seed_in: int = 7, hull: String = "") -> Image:
	return bake_mix(src, grade, [look], seed_in, hull)


## A Thalpyr bake's picture up to its marks, by hull, grade, idea, looks and source (`bake_mix`): no
## seed reaches it, so every run after the first reuses it. Off for a sheet comparing with it.
## Why: docs/why/HullGrade.md#held-for-the-session
static var own_held := true
static var _held := {}
static var _held_lock := Mutex.new()


## Fixed pass order (paint, age, light), each stepping along ramps read off the SOURCE.
## Why: docs/why/HullGrade.md#mixed-looks
static func bake_mix(src: Image, grade: int, looks: Array, seed_in: int = 7, hull: String = "") -> Image:
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	_band(img, hull)
	var r := _Ramps.new(img, hull.get_slice("/", 0) if hull != "" else "korvan")
	var at := places(hull)
	var base := img.duplicate() as Image
	# on Thalpyr a chosen idea is the whole of the wear (docs/why/ThalpyrScars.md#thalpyr-wear)
	var dr := thalpyr_drama if r.mf == "thalpyr" else drama
	var own := r.mf == "thalpyr" and dr >= HullScars.Idea.HEAT
	# with no paint or age, nothing before the marks reads the seed: that much is kept for the session
	var held := ""
	if own and own_held:
		held = "%s|%d|%d|%s|%d" % [hull, grade, dr, str(looks), hash(base.get_data())]
		_held_lock.lock()
		var was: Image = _held.get(held)
		_held_lock.unlock()
		if was != null:
			img = was.duplicate() as Image
			return _finish(img, base, r, grade, looks, seed_in, at)
	# the silhouette first, then the yard's paint, the age over it, the marks,
	# then the lights shining through the grime
	if Look.KIT in looks:
		_kit(img, r, grade, seed_in, at)
	if Look.PAINT in looks and not own:
		_paint(img, r, grade, seed_in)
	if Look.WEAR in looks:
		if not own:
			_wear(img, r, AGE[grade], seed_in)
		HullScars.scar(img, base, r, grade, dr, hull, at)
	if held != "":
		_held_lock.lock()
		_held[held] = img.duplicate() as Image
		_held_lock.unlock()
	return _finish(img, base, r, grade, looks, seed_in, at)


## The marks and the lights, the passes after the wear.
static func _finish(img: Image, base: Image, r: _Ramps, grade: int, looks: Array, seed_in: int, at: Dictionary) -> Image:
	# after the age: the S clean-up wipes lone pixels, and a stencil is made of them
	if Look.MARKS in looks:
		_marks(img, r, grade, seed_in, at)
	_unlit(img, base, at)
	if Look.LIGHTS in looks:
		_lights(img, r, grade, at)
	return img


# ------------------------------------------------------------------- the ramps

## The sprite's own colours, split into its greys and its accent (Korvan's
## amber), each sorted dark to light. Every move below is along one of these.
class _Ramps extends RefCounted:
	var grey: Array = []
	var accent: Array = []
	## Probate's bronze and rust, a ramp of their own beside its steel and white.
	var warm: Array = []
	var _where := {}           ## colour key -> [ramp (0 grey, 1 accent, 2 warm), index]
	## Probate's greys by hue family: colour key -> [its family's ramp, index] (`_families`).
	var _fam := {}
	## Whose hull: its own, not a static, so bakes can run side by side (`bake_ahead`).
	var mf := "korvan"

	func _init(img: Image, who: String = "korvan") -> void:
		mf = who
		var seen := {}
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.0:
					seen[HullGrade.key(c)] = c
		for k in seen:
			var c: Color = seen[k]
			if mf == "thalpyr":
				_thalpyr(c)
				continue
			if mf == "probate":
				_probate(c)
				continue
			# Warm only: a navy grey is saturated too and
			# was worn as if it were Korvan's amber band.
			if c.s > 0.28 and c.v > 0.25 and (c.h < 0.17 or c.h > 0.95):
				accent.append(c)
			elif mf != "korvan" and c.s > 0.45:
				# A pale hull's glass and cold glints sit on
				# neither ramp, so grime never steps into blue.
				pass
			else:
				grey.append(c)
		var by := func(a: Color, b: Color) -> bool: return HullGrade.luma(a) < HullGrade.luma(b)
		grey.sort_custom(by)
		accent.sort_custom(by)
		warm.sort_custom(by)
		for i in grey.size():
			_where[HullGrade.key(grey[i])] = [0, i]
		for i in accent.size():
			_where[HullGrade.key(accent[i])] = [1, i]
		for i in warm.size():
			_where[HullGrade.key(warm[i])] = [2, i]
		if mf == "probate":
			_families()

	## Thalpyr is warm all over: its brass is the grey ramp, only the deep orange paint is
	## the accent, and the furnace's hot colours are on neither. Why: docs/why/HullGrade.md#thalpyr-ramps
	func _thalpyr(c: Color) -> void:
		if c.v > 0.85 or (c.v > 0.78 and c.s > 0.7):
			return
		if c.s >= 0.75 and c.v > 0.18 and (c.h <= 0.065 or c.h > 0.95):
			accent.append(c)
		else:
			grey.append(c)

	## Probate is salvage from three yards: its faded red is the accent, its bronze and rust a
	## ramp apart from its steel and white, and the weld glow on none. Why: docs/why/HullGrade.md#probate-ramps
	func _probate(c: Color) -> void:
		if (c.h > 0.93 or c.h < 0.025) and c.s > 0.3 and c.v > 0.2:
			accent.append(c)
		elif c.h < 0.13 and c.s >= 0.5 and (c.v >= 0.88 or (c.h <= 0.08 and c.v >= 0.68 and c.s >= 0.6)):
			return
		elif (c.h < 0.17 or c.h > 0.93) and c.s > 0.28 and c.v > 0.2:
			warm.append(c)
		elif c.v >= 0.2 and c.h > 0.35 and c.h < 0.8 and c.s > 0.18:
			# the cockpit's teal glass and its dark tones: a steel plate stepped into them went blue
			return
		elif c.s <= 0.45 or c.v < 0.35:
			grey.append(c)

	## Probate's greys hold its blue-grey steel and its off-white beside each other at every
	## lightness, so a step along one ramp changed a plate's hue; each family steps on its own,
	## the true greys with both. Why: docs/why/HullGrade.md#probate-ramps
	func _families() -> void:
		var by: Dictionary[String, Array] = {"n": [], "c": [], "w": []}
		for c: Color in grey:
			var f := "n"
			if c.v >= 0.2 and c.s >= 0.07:
				f = "c" if c.h > 0.35 and c.h < 0.8 else "w"
			by[f].append(c)
		var ramps := {"n": by["n"], "c": by["c"] + by["n"], "w": by["w"] + by["n"]}
		var lum := func(a: Color, b: Color) -> bool: return HullGrade.luma(a) < HullGrade.luma(b)
		for f: String in ramps:
			var r: Array = ramps[f]
			r.sort_custom(lum)
			for c: Color in by[f]:
				_fam[HullGrade.key(c)] = [r, r.find(c)]

	## A set whose S is its drawing as made: no speck wipe and no trim (Thalpyr, Probate).
	func as_drawn() -> bool:
		return mf == "thalpyr" or mf == "probate"

	## What rust is made of: the warm ramp where a hull has one apart, else the accent.
	func rust_ramp() -> Array[Color]:
		var out: Array[Color] = []
		out.assign(warm if not warm.is_empty() else accent)
		return out

	func is_accent(c: Color) -> bool:
		var w = _where.get(HullGrade.key(c))
		return w != null and int(w[0]) == 1

	## `k` steps lighter (or darker, negative) along the colour's own ramp.
	func step(c: Color, k: int) -> Color:
		var w = _where.get(HullGrade.key(c))
		if w == null:
			return c
		var ramp: Array = [grey, accent, warm][int(w[0])]
		var f = _fam.get(HullGrade.key(c))
		if f != null:
			w = f
			ramp = f[0]
		return ramp[clampi(int(w[1]) + k, 0, ramp.size() - 1)]

	## The grey of the same lightness: an accent with its paint gone.
	func to_grey(c: Color) -> Color:
		var best: Color = c
		var d := 9.0
		for g in grey:
			var e := absf(HullGrade.luma(g) - HullGrade.luma(c))
			if e < d:
				d = e
				best = g
		return best

	## The grey nearest `dl` away: a fixed lightness step, where a ramp step may be crowded.
	func lift(c: Color, dl: float) -> Color:
		var want := HullGrade.luma(c) + dl
		var best: Color = c
		var d := 9.0
		for g in grey:
			var e := absf(HullGrade.luma(g) - want)
			if e < d:
				d = e
				best = g
		return best

	func lightest_grey() -> Color:
		return grey[grey.size() - 1]

	func light_accent() -> Color:
		return accent[accent.size() - 1] if not accent.is_empty() else lightest_grey()


static func key(c: Color) -> int:
	return (int(c.r * 255.0) << 16) | (int(c.g * 255.0) << 8) | int(c.b * 255.0)


static func luma(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


## A stable 0..1 per cell, so a grade looks the same every time it is drawn.
static func noise(x: int, y: int, seed_in: int) -> float:
	var h := (x * 374761393 + y * 668265263 + seed_in * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


## Soft noise, eased between corners, so thresholds cut round patches, not a checker (Jon, Oct 14).
static func smooth(x: int, y: int, sx: int, sy: int, seed_in: int) -> float:
	var gx := floori(float(x) / sx)
	var gy := floori(float(y) / sy)
	var fx := float(x - gx * sx) / sx
	var fy := float(y - gy * sy) / sy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := lerpf(noise(gx, gy, seed_in), noise(gx + 1, gy, seed_in), fx)
	var b := lerpf(noise(gx, gy + 1, seed_in), noise(gx + 1, gy + 1, seed_in), fx)
	return lerpf(a, b, fy)


## A 0..1 per pixel that cuts into solid clumps a few pixels across, spread about as evenly as
## a per-pixel roll, so `clump(...) < t` covers about `t` of an area with ragged solid shapes.
static func clump(x: int, y: int, seed_in: int) -> float:
	return clampf(0.5 + (smooth(x, y, 3, 2, seed_in) - 0.5) * 1.9, 0.0, 1.0)


static func _opaque(img: Image, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() \
		and img.get_pixel(x, y).a > 0.0


## A pixel inside the hull: opaque, with opaque on all four sides (no outline).
static func _inner(img: Image, x: int, y: int) -> bool:
	return _opaque(img, x, y) and _opaque(img, x - 1, y) and _opaque(img, x + 1, y) \
		and _opaque(img, x, y - 1) and _opaque(img, x, y + 1)


# --------------------------------------------------------------------- A  wear

## AGE: grime blotches, drips under seams and patchy amber wear; an S has stray speckles wiped.
static func _wear(img: Image, r: _Ramps, age: float, seed_in: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var src := img.duplicate() as Image
	if age <= 0.0:
		# Thalpyr's and Probate's S is the art as drawn: the wipe took Thalpyr's one-pixel coil bars for specks
		if r.as_drawn():
			return
		for y in h:
			for x in range(1, w - 1):
				if not _inner(src, x, y):
					continue
				var c := src.get_pixel(x, y)
				var a := src.get_pixel(x - 1, y)
				var b := src.get_pixel(x + 1, y)
				if key(a) == key(b) and key(c) != key(a) and absf(luma(c) - luma(a)) > 0.08:
					img.set_pixel(x, y, a)
		return
	for y in h:
		for x in w:
			if not _inner(src, x, y):
				continue
			var c := src.get_pixel(x, y)
			# Amber wears in soft patches to grey in a few, never
			# gone (Jon, Oct 14); a checker read as pixelation.
			# Why: docs/why/HullGrade.md#manufacturer-colour-stays
			if r.is_accent(c):
				var f := smooth(x, y, 6, 5, seed_in + 2)
				if f < age * 0.2:
					c = r.to_grey(c)
				elif f < age * 0.62:
					c = r.step(c, -1)
				img.set_pixel(x, y, c)
				continue
			# grime: 3x2 blotches, with a speckled edge
			var blot := noise(x / 3, y / 2, seed_in)
			if blot < age * 0.18:
				c = r.step(c, -2)
			elif blot < age * 0.45 and noise(x, y, seed_in + 1) < 0.8:
				c = r.step(c, -1)
			img.set_pixel(x, y, c)
	# drips: down from under a seam, a few pixels, thinning out
	for y in range(1, h):
		for x in w:
			if not _inner(src, x, y):
				continue
			var above := src.get_pixel(x, y - 1)
			var here := src.get_pixel(x, y)
			if luma(here) > luma(above) - 0.12:
				continue
			if noise(x, y, seed_in + 3) > age * 0.32:
				continue
			var run := 2 + int(noise(x, y, seed_in + 4) * 8.0 * age)
			for k in range(1, run + 1):
				if not _inner(src, x, y + k):
					break
				if k > 2 and noise(x, y + k, seed_in + 5) < 0.35:
					break
				img.set_pixel(x, y + k, r.step(img.get_pixel(x, y + k), -1))


# -------------------------------------------------------------------- B  paint

## LIVERY: C in primer with odd panels, B chipped, A as painted, S adds a trim line.
static func _paint(img: Image, r: _Ramps, grade: int, seed_in: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var src := img.duplicate() as Image
	for y in h:
		for x in w:
			if not _inner(src, x, y):
				continue
			var c := src.get_pixel(x, y)
			match grade:
				0:
					# Some colour even at C (Jon, Oct 14): the band is
					# manufacturer identity, so darker and worn, never gone.
					# Why: docs/why/HullGrade.md#manufacturer-colour-stays
					if r.is_accent(c):
						if smooth(x, y, 7, 6, seed_in + 7) < 0.3:
							c = r.to_grey(c)
						else:
							c = r.step(c, -1)
						img.set_pixel(x, y, c)
						continue
					# mismatched panels: 12x8 cells, two shades either way
					var p := noise(x / 12, y / 8, seed_in)
					if p < 0.2:
						c = r.step(c, -2)
					elif p > 0.8:
						c = r.step(c, 2)
				1:
					if r.is_accent(c):
						# chips in solid clumps, not a 4x4 checker. Why: docs/why/HullGrade.md#no-dither-fills
						if clump(x, y, seed_in + 8) < 0.45 * noise(x / 3, y / 3, seed_in + 6) + 0.1:
							c = r.to_grey(c)
			img.set_pixel(x, y, c)
	# (no trim on Thalpyr: its deep orange along the top outline read as a rust streak; Probate's S is as drawn)
	if grade == 3 and not r.accent.is_empty() and not r.as_drawn():
		# the trim: the second row under the top edge, along every column
		var trim: Color = r.accent[r.accent.size() / 2]
		for x in w:
			var top := -1
			for y in h:
				if src.get_pixel(x, y).a > 0.0:
					top = y
					break
			if top < 0:
				continue
			var y2 := top + 2
			if _inner(src, x, y2) and _inner(src, x, y2 + 1):
				img.set_pixel(x, y2, trim)


# ------------------------------------------------------------------- the band

## Band colours are read off the medium sprite and put on other hulls by lightness (Jon, Oct 14).
## Why: docs/why/HullGrade.md#manufacturer-band
const BAND_FROM := {"korvan": "res://art/sprites/hulls/korvan/hull_medium_a.png"}
## A warm run smaller than this is a rust speck, not the band, and keeps its colour.
const BAND_MIN := 40
static var _band_ramps: Dictionary = {}


## The manufacturer's band colours, dark to light, or [] for a hull with none.
static func band_ramp(hull: String) -> Array:
	var who := hull.get_slice("/", 0)
	if not BAND_FROM.has(who):
		return []
	if not _band_ramps.has(who):
		var img := (load(BAND_FROM[who]) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_band_ramps[who] = _Ramps.new(img).accent
	return _band_ramps[who]


static func _band(img: Image, hull: String) -> void:
	var ramp := band_ramp(hull)
	if ramp.size() < 3 or hull == "" or BAND_FROM[hull.get_slice("/", 0)].ends_with(hull.get_slice("/", 1) + ".png"):
		return
	# a set drawn together carries its own band (`"band": false` in its placements)
	if not bool(places(hull).get("band", true)):
		return
	var own := _Ramps.new(img).accent
	if own.size() < 2:
		return
	var lo := luma(own[0])
	var hi := luma(own[own.size() - 1])
	# Own lightest onto the ramp's face colour, darkest
	# onto its second step; the curve lifts the shaded half.
	var t_lo := luma(ramp[1])
	var t_hi := luma(ramp[ramp.size() - 2])
	var to := {}
	for c: Color in own:
		var t := pow(clampf((luma(c) - lo) / maxf(hi - lo, 0.001), 0.0, 1.0), 0.6)
		var want := lerpf(t_lo, t_hi, t)
		var best: Color = ramp[0]
		for rc: Color in ramp:
			if absf(luma(rc) - want) < absf(luma(best) - want):
				best = rc
		to[key(c)] = best
	# only runs big enough to be the band: 4-connected, over the warm pixels
	var w := img.get_width()
	var h := img.get_height()
	var seen := PackedByteArray()
	seen.resize(w * h)
	for y0 in h:
		for x0 in w:
			if seen[y0 * w + x0] or not to.has(key(img.get_pixel(x0, y0))) or img.get_pixel(x0, y0).a <= 0.0:
				continue
			var run: Array[Vector2i] = [Vector2i(x0, y0)]
			seen[y0 * w + x0] = 1
			var i := 0
			while i < run.size():
				var p := run[i]
				i += 1
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q := p + d
					if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or seen[q.y * w + q.x]:
						continue
					var cq := img.get_pixel(q.x, q.y)
					if cq.a > 0.0 and to.has(key(cq)):
						seen[q.y * w + q.x] = 1
						run.append(q)
			if run.size() < BAND_MIN:
				continue
			for p: Vector2i in run:
				img.set_pixel(p.x, p.y, to[key(img.get_pixel(p.x, p.y))])


# --------------------------------------------------------- the hand placements

const PLACES_PATH := "res://art/hull_grade.json"
static var _places: Dictionary = {}

## A hull's hand-placed spots, or {} when it has none.
static func places(hull: String) -> Dictionary:
	if _places.is_empty() and FileAccess.file_exists(PLACES_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PLACES_PATH))
		if d is Dictionary:
			_places = d
	return _places.get(hull, {})


## The painted light a hull carries (`lit` in its placements: discs, lines, boxes) as a mask,
## 1 where it shines. Why: docs/why/HullGrade.md#painted-light
static func lit_mask(at: Dictionary, w: int, h: int) -> PackedByteArray:
	var m := PackedByteArray()
	m.resize(w * h)
	var lit: Dictionary = at.get("lit", {})
	for d: Array in lit.get("discs", []):
		var c := Vector2(float(d[0]), float(d[1]))
		var rx := float(d[2])
		var ry := float(d[3])
		for y in range(maxi(0, int(c.y - ry) - 1), mini(h, int(c.y + ry) + 2)):
			for x in range(maxi(0, int(c.x - rx) - 1), mini(w, int(c.x + rx) + 2)):
				var u := (float(x) - c.x) / rx
				var v := (float(y) - c.y) / ry
				if u * u + v * v <= 1.0:
					m[y * w + x] = 1
	# a line's points are its core's top row; the core and a row either side shine
	for ln: Array in lit.get("lines", []):
		for i in range(ln.size() - 1):
			var a: Array = ln[i]
			var b: Array = ln[i + 1]
			for x in range(int(a[0]), int(b[0]) + 1):
				var t := 0.0 if int(b[0]) == int(a[0]) else float(x - int(a[0])) / float(int(b[0]) - int(a[0]))
				var yt := int(round(lerpf(float(a[1]), float(b[1]), t)))
				for y in range(yt - 1, yt + 3):
					if x >= 0 and y >= 0 and x < w and y < h:
						m[y * w + x] = 1
	for bx: Array in lit.get("boxes", []):
		for y in range(maxi(0, int(bx[1])), mini(h, int(bx[1]) + int(bx[3]))):
			for x in range(maxi(0, int(bx[0])), mini(w, int(bx[0]) + int(bx[2]))):
				m[y * w + x] = 1
	return m


## The painted light back as drawn: grime, paint and scars never dim a furnace or a pane.
static func _unlit(img: Image, base: Image, at: Dictionary) -> void:
	if not at.has("lit"):
		return
	var w := img.get_width()
	var m := lit_mask(at, w, img.get_height())
	for i in m.size():
		if m[i] == 1 and img.get_pixel(i % w, i / w).a > 0.0:
			img.set_pixel(i % w, i / w, base.get_pixel(i % w, i / w))


# -------------------------------------------------------------------- D  marks

## A 3x5 stencil for the registry: K, a dash and the digits.
const STENCIL := {
	"K": ["1.1", "11.", "1..", "11.", "1.1"], "S": [".11", "1..", ".1.", "..1", "11."], "-": ["...", "...", "111", "...", "..."],
	"0": ["111", "1.1", "1.1", "1.1", "111"], "1": [".1.", "11.", ".1.", ".1.", "111"],
	"2": ["111", "..1", "111", "1..", "111"], "3": ["111", "..1", ".11", "..1", "111"],
	"4": ["1.1", "1.1", "111", "..1", "..1"], "5": ["111", "1..", "111", "..1", "111"],
	"6": ["111", "1..", "111", "1.1", "111"], "7": ["111", "..1", ".1.", ".1.", ".1."],
	"8": ["111", "1.1", "111", "1.1", "111"], "9": ["111", "1.1", "111", "..1", "111"],
}

## Registry painted on the hull, not a plate, which looked stuck on: tone on tone (Jon's
## pick A, Oct 15), a fifth lighter, up from a tenth, as it was too faint.
## Why: docs/why/HullGrade.md#markings

## The registry's first letter is the hull's manufacturer's (`_Ramps.mf`):
## Thalpyr's ships read S-, Korvan's K-.


## How much lighter the registry's strokes are than the panel under them.
const REG_LIFT := 0.2


static func _marks(img: Image, r: _Ramps, grade: int, seed_in: int, at: Dictionary) -> void:
	if not at.has("registry"):
		_chevrons(img, r, grade, at)
		return
	var reg: Array = at.registry
	var num := "%d%02d" % [2 + seed_in % 7, (seed_in * 37) % 100]
	var light := String(reg[2]) != "dark"
	# where each glyph goes: in a row from the placement
	var cells: Array = []
	var cx := int(reg[0])
	var letter := r.mf.substr(0, 1).to_upper()
	for ch in (letter if STENCIL.has(letter) else "K") + "-" + num:
		cells.append([ch, Vector2i(cx, int(reg[1]))])
		cx += 4
	var src := img.duplicate() as Image
	# One ink for the whole number: per-stroke lifting
	# made a speckled number read fainter on some hulls.
	# Why: docs/why/HullGrade.md#markings
	var sum := 0.0
	var k := 0
	for cell in cells:
		var c0: Vector2i = cell[1]
		for gy in 5:
			for gx in 3:
				if _inner(src, c0.x + gx, c0.y + gy):
					sum += luma(src.get_pixel(c0.x + gx, c0.y + gy))
					k += 1
	var under := sum / maxf(1.0, float(k))
	var ink := r.lift(Color(under, under, under), REG_LIFT if light else -REG_LIFT)
	for cell in cells:
		var glyph: Array = STENCIL.get(cell[0], STENCIL["-"])
		var at0: Vector2i = cell[1]
		for gy in 5:
			for gx in 3:
				if String(glyph[gy])[gx] != "1":
					continue
				var x := at0.x + gx
				var y := at0.y + gy
				if not _inner(img, x, y):
					continue
				var on := true
				match grade:
					0: on = noise(x, y, seed_in + 11) < 0.3
					1: on = clump(x, y, seed_in + 12) < 0.55
				if not on:
					continue
				img.set_pixel(x, y, ink)
	_chevrons(img, r, grade, at)


static func _chevrons(img: Image, r: _Ramps, grade: int, at: Dictionary) -> void:
	if grade == 3 and at.has("chevrons") and not r.accent.is_empty():
		var amber: Color = r.accent[r.accent.size() / 2]
		var tip := Vector2i(int(at.chevrons[0]), int(at.chevrons[1]))
		for k in 2:
			var tx := tip.x - k * 6
			for d in 5:
				for t in 2:
					for p in [Vector2i(tx - d - t, tip.y - d), Vector2i(tx - d - t, tip.y + d)]:
						if _inner(img, p.x, p.y):
							img.set_pixel(p.x, p.y, amber)


# ------------------------------------------------------------------- E  lights

## Every pane and running light lit at every grade (Jon, Nov 16); the beacon and
## surface markers still come with the grade.
## Why: docs/why/HullGrade.md#running-lights
static func _lights(img: Image, r: _Ramps, grade: int, at: Dictionary) -> void:
	var glass: Color = r.grey[0]
	var wins: Array = at.get("windows", [])
	var amb := r.accent
	for i in wins.size():
		var on := _lit(i, grade)
		var w: Array = wins[i]
		var ww := int(w[2])
		for dy in int(w[3]):
			for dx in ww:
				var x := int(w[0]) + dx
				var y := int(w[1]) + dy
				if not _opaque(img, x, y):
					continue
				# a shaped pane: only its dark glass inside the box
				if w.size() > 4 and String(w[4]) == "glass" and luma(img.get_pixel(x, y)) > 0.2:
					continue
				if not on:
					if grade == 0:
						img.set_pixel(x, y, glass)
					continue
				# a lit pane is brightest in its middle, deeper amber at its ends
				var edge := dx == 0 or dx == ww - 1
				var c: Color = amb[amb.size() - 1] if not edge or ww <= 2 else amb[maxi(0, amb.size() - 3)]
				img.set_pixel(x, y, c)
	for nv in at.get("nav", []):
		if not _nav_on(String(nv[2]), grade):
			continue
		var c: Color = r.lightest_grey() if String(nv[2]) == "white" else r.light_accent()
		for dy in 2:
			for dx in 2:
				if _opaque(img, int(nv[0]) + dx, int(nv[1]) + dy):
					img.set_pixel(int(nv[0]) + dx, int(nv[1]) + dy, c)
	for mk in at.get("markers", []):
		if _marker_on(String(mk[3]), grade) and _opaque(img, int(mk[0]), int(mk[1])):
			img.set_pixel(int(mk[0]), int(mk[1]), r.lightest_grey() if String(mk[2]) == "white" else r.light_accent())


## Which panes light at a grade: fixed by their order, never rolled.
static func _lit(_i: int, _grade: int) -> bool:
	# every pane at every grade (Jon, Nov 16: "the lights going black for C is weird")
	return true


## Surface markers, an aircraft's: on the hull at A and S; on a tip the kit
## trims below S, at S alone.
static func _marker_on(where: String, grade: int) -> bool:
	return grade == 3 or (grade == 2 and where == "hull")


static func _nav_on(kind: String, grade: int) -> bool:
	if kind == "beacon":
		return grade == 3
	# the running lights burn at every grade, C included (Jon, Nov 16)
	return true


## The glow is a separate additive layer, as a light is brighter than any colour the hull has.
## Why: docs/why/HullGrade.md#light-glow
const GLOW := [0.55, 0.28, 0.12]
## `t` is the game clock; -1 draws every light at rest. Each light kind has its own beat.
## Why: docs/why/HullGrade.md#live-lights
static func level(kind: String, i: int, t: float) -> float:
	if t < 0.0:
		return 1.0
	var ph := noise(i, 17, 31) * 10.0
	match kind:
		"marker_white", "marker_amber":
			var period := 1.2 + noise(i, 3, 7) * 0.4
			var u := fposmod(t + ph, period)
			if u < 0.08:
				return 1.0
			if kind == "marker_white" and u > 0.18 and u < 0.26:
				return 1.0
			return 0.0
		"beacon":
			return 0.25 + 0.75 * pow(0.5 + 0.5 * sin((t + ph) * TAU / 1.5), 2.0)
		"pulse":
			return 0.4 + 0.6 * pow(0.5 + 0.5 * cos(TAU * (t - i * 0.35) / 2.4), 3.0)
		"window":
			# a dip: 0.15 s at 55%, roughly once every eight seconds a pane
			var k := floori((t + ph) / 8.0)
			var at := noise(i, k, 5) * 7.5
			var u2 := fposmod(t + ph, 8.0)
			return 0.55 if u2 > at and u2 < at + 0.15 else 1.0
		"flicker":
			# a bad contact: every few seconds half a second of stutter, never out for long
			var k2 := floori((t + ph) / 3.0)
			var u3 := fposmod(t + ph, 3.0)
			var at2 := noise(i, k2, 9) * 2.3
			if u3 > at2 and u3 < at2 + 0.5:
				return 0.12 if fposmod((u3 - at2) * 9.0, 1.0) < 0.45 else 1.0
			return 1.0
	return 1.0


static func light_layer(size: Vector2i, grade: int, hull: String, t: float = -1.0) -> Image:
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBAF)
	var acc := light_layer_sparse(grade, hull, t)
	for p in acc:
		if p.x >= 0 and p.y >= 0 and p.x < size.x and p.y < size.y:
			out.set_pixel(p.x, p.y, acc[p])
	return out


## Every lit thing at a grade and time: [Rect2i, colour, glow reach, level].
static func _spots(grade: int, hull: String, t: float) -> Array:
	var spots: Array = []
	var at := places(hull)
	if at.is_empty():
		return spots
	var warm := Color(1.0, 0.72, 0.32)
	var white := Color(0.95, 0.97, 1.0)
	var wins: Array = at.get("windows", [])
	for i in wins.size():
		if _lit(i, grade):
			var w: Array = wins[i]
			var kind := "pulse" if w.size() > 4 and String(w[4]) == "pulse" else "window"
			if kind == "window" and grade == 0 and drama == HullScars.Idea.JUNKER:
				kind = "flicker"
			spots.append([Rect2i(int(w[0]), int(w[1]), int(w[2]), int(w[3])), warm, GLOW.size(), level(kind, i, t)])
	var navs: Array = at.get("nav", [])
	for i in navs.size():
		var nv: Array = navs[i]
		if _nav_on(String(nv[2]), grade):
			var lv := level("beacon", i, t) if String(nv[2]) == "beacon" else 1.0
			spots.append([Rect2i(int(nv[0]), int(nv[1]), 2, 2), white if String(nv[2]) == "white" else warm, GLOW.size(), lv])
	var marks: Array = at.get("markers", [])
	for i in marks.size():
		var mk: Array = marks[i]
		if _marker_on(String(mk[3]), grade):
			spots.append([Rect2i(int(mk[0]), int(mk[1]), 1, 1), white if String(mk[2]) == "white" else warm, 2,
				level("marker_" + String(mk[2]), i, t)])
	return spots


## The hull with its light layer added, as the game draws them together: for a
## still, a film or a test, never for the palette check (the glow is light).
static func lit(baked: Image, grade: int, hull: String, t: float = -1.0) -> Image:
	var glow := light_layer(baked.get_size(), grade, hull, t)
	var out := baked.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			var g := glow.get_pixel(x, y)
			if g.r + g.g + g.b <= 0.0:
				continue
			var c := out.get_pixel(x, y)
			out.set_pixel(x, y, Color(minf(1.0, c.r + g.r), minf(1.0, c.g + g.g), minf(1.0, c.b + g.b),
				maxf(c.a, minf(1.0, (g.r + g.g + g.b) / 1.2))))
	return out


# ---------------------------------------------------------------------- F  kit

## Grades only remove detail (Jon, Oct 14): S as drawn,
## A loses a third of thin things, B two thirds, C all.
## Why: docs/why/HullGrade.md#kit
static func _kit(img: Image, _r: _Ramps, grade: int, _seed_in: int, _at: Dictionary) -> void:
	if grade >= 3:
		return
	var src := img.duplicate() as Image
	var w := src.get_width()
	var h := src.get_height()
	var keep: float = [0.0, 0.34, 0.67][grade]
	# every row's run widths, once: each pixel's run, 0 where clear
	var runs := PackedInt32Array()
	runs.resize(w * h)
	for y in h:
		var x0 := 0
		while x0 < w:
			if src.get_pixel(x0, y).a <= 0.0:
				x0 += 1
				continue
			var x1 := x0
			while x1 < w and src.get_pixel(x1, y).a > 0.0:
				x1 += 1
			for k in range(x0, x1):
				runs[y * w + k] = x1 - x0
			x0 = x1
	for x in w:
		var top := -1
		for y in h:
			if src.get_pixel(x, y).a > 0.0:
				top = y
				break
		if top < 0:
			continue
		var y := top
		while y < h and runs[y * w + x] > 0 and runs[y * w + x] <= 3:
			y += 1
		var n := y - top
		if n < 2:
			continue
		# cut from the top down, leaving the lower `keep` of it
		var cut := n - int(round(float(n) * keep))
		for k in cut:
			img.set_pixel(x, top + k, Color(0, 0, 0, 0))


# ------------------------------------------------------------------- in game

## The hull's key in art/hull_grade.json, or empty
## when its weight is not graded; others use Korvan's.
static func key_for(h: HullData) -> String:
	if h == null or not DB.graded(h.weight, h.manufacturer):
		return ""
	# a hull wearing another manufacturer's picture (art/sprites/hulls/<manufacturer>/)
	# grades by that picture's entry
	if h.sprite != null and h.sprite.resource_path.begins_with("res://art/sprites/hulls/"):
		var mf := h.sprite.resource_path.get_base_dir().get_file()
		if mf != "korvan" and mf != "half":
			return mf + "/" + h.sprite.resource_path.get_file().get_basename()
	return DB.hull_art_dir(h.manufacturer) + "/" + DB.hull_art_name(h.weight, h.tier, h.manufacturer)

static var _tex := {}

## Baked once and kept; its resource path is set apart
## from the base's, as HullWear's cache is keyed by path.
static func graded_tex(h: HullData, half: bool, seed_in: int) -> Texture2D:
	var key := key_for(h)
	if key == "" or h.sprite == null:
		return h.sprite_half if half and h.sprite_half != null else h.sprite
	var ck := "%s|%d|%d|%d" % [key, h.tier, int(half), seed_in]
	if _tex.has(ck):
		return _tex[ck]
	var img: Image = _collect(ck) if _ahead.has(ck) else bake_mix(_full(h), clampi(h.tier, 0, 3), SHIPPED, seed_in, key)
	if half and h.sprite_half != null:
		var small := Image.create(h.sprite_half.get_width(), h.sprite_half.get_height(), false, Image.FORMAT_RGBA8)
		for y in small.get_height():
			for x in small.get_width():
				if x * 2 < img.get_width() and y * 2 < img.get_height():
					small.set_pixel(x, y, img.get_pixel(x * 2, y * 2))
		img = small
	var tex := ImageTexture.create_from_image(img)
	tex.resource_path = "%s#grade%d%s%d" % [h.sprite.resource_path, h.tier, "h" if half else "", seed_in]
	_tex[ck] = tex
	return tex


static func _full(h: HullData) -> Image:
	if _fulls.has(h.sprite):
		return _fulls[h.sprite]
	var full := h.sprite.get_image()
	if full.is_compressed():
		full.decompress()
	full.convert(Image.FORMAT_RGBA8)
	_fulls[h.sprite] = full
	return full


## Each hull picture's pixels, read once a session: every grade bakes from the same picture, and its pixels come
## back from the renderer (developer mode's grade chips bake four grades of each, Dec 10). Never written: a bake
## copies it first (`bake_mix`).
static var _fulls: Dictionary[Texture2D, Image] = {}


## Bakes started on worker threads, by `graded_tex` key: [task id, [image], hull, seed].
static var _ahead := {}


## Bake these hulls' whole-size pictures on worker threads now, so the screen that
## shows them next finds them done (the front door's banner click baked three, 0.6 s).
## Why: docs/why/HullGrade.md#baked-ahead
static func bake_ahead(hulls: Array[HullData], seed_of: Callable) -> void:
	for h in hulls:
		var key := key_for(h)
		if key == "" or h.sprite == null:
			continue
		var s: int = seed_of.call(h)
		var ck := "%s|%d|%d|%d" % [key, h.tier, 0, s]
		if _tex.has(ck) or _ahead.has(ck):
			continue
		# (the tables a bake reads, filled here: the workers only read them)
		band_ramp(key)
		places(key)
		var full := _full(h)
		var grade := clampi(h.tier, 0, 3)
		var out: Array = [null]
		var task := WorkerThreadPool.add_task(func() -> void: out[0] = bake_mix(full, grade, SHIPPED, s, key),
			false, "hull grade ahead")
		_ahead[ck] = [task, out, h, s]


## No bake still running on a worker.
static func ahead_idle() -> bool:
	for a: Array in _ahead.values():
		if not WorkerThreadPool.is_task_completed(int(a[0])):
			return false
	return true


## The bake started ahead for `ck`, waited for if it is still going.
static func _collect(ck: String) -> Image:
	var a: Array = _ahead[ck]
	_ahead.erase(ck)
	WorkerThreadPool.wait_for_task_completion(int(a[0]))
	return (a[1] as Array)[0]


## One bake started ahead that is done, made its texture now so no click pays for it; false when none is.
static func take_done() -> bool:
	for ck: String in _ahead.keys():
		var a: Array = _ahead[ck]
		if WorkerThreadPool.is_task_completed(int(a[0])):
			graded_tex(a[2], false, int(a[3]))
			return true
	return false


## Would `graded_tex` (whole size) show this hull without baking on the main thread or waiting for a worker?
static func baked(h: HullData, seed_in: int) -> bool:
	var key := key_for(h)
	if key == "" or h.sprite == null:
		return true
	var ck := "%s|%d|%d|%d" % [key, h.tier, 0, seed_in]
	return _tex.has(ck) or (_ahead.has(ck) and WorkerThreadPool.is_task_completed(int(_ahead[ck][0])))


## Every bake still out, waited for and let go, as the game quits: one left running hung the quit.
## Why: docs/why/HullGrade.md#quit-drain
static func drain() -> void:
	for a: Array in _ahead.values():
		WorkerThreadPool.wait_for_task_completion(int(a[0]))
	_ahead.clear()


## Every bake still out, waited for and kept: none may outlive the screen that asked.
static func finish_ahead() -> void:
	for ck: String in _ahead.keys():
		var a: Array = _ahead[ck]
		graded_tex(a[2], false, int(a[3]))


## Every lit spot's pixels and brightness at `t`, glow included, to draw additively.
static func light_pixels(grade: int, hull: String, t: float) -> Array:
	var out: Array = []
	var glow := light_layer_sparse(grade, hull, t)
	for k in glow:
		out.append([k, glow[k]])
	return out


## light_layer's sums, kept only where something shines.
static func light_layer_sparse(grade: int, hull: String, t: float) -> Dictionary:
	var acc := {}
	for sp in _spots(grade, hull, t):
		var rc: Rect2i = sp[0]
		var lv: float = sp[3]
		if lv <= 0.0:
			continue
		var col: Color = (sp[1] as Color) * lv
		var reach: int = sp[2]
		for y in range(rc.position.y - reach, rc.end.y + reach):
			for x in range(rc.position.x - reach, rc.end.x + reach):
				var dx := maxi(maxi(rc.position.x - x, x - (rc.end.x - 1)), 0)
				var dy := maxi(maxi(rc.position.y - y, y - (rc.end.y - 1)), 0)
				var d := dx + dy
				var a: float = 0.35 if d == 0 else (float(GLOW[d - 1]) if d <= reach else 0.0)
				if a <= 0.0:
					continue
				var p := Vector2i(x, y)
				var prev: Color = acc.get(p, Color(0, 0, 0, 1))
				acc[p] = Color(minf(1.0, prev.r + col.r * a), minf(1.0, prev.g + col.g * a),
					minf(1.0, prev.b + col.b * a), 1.0)
	return acc


## Draw the lights into `ci` (additive) in the picture's own pixels; `scale` 0.5 for a half sheet.
static func draw_lights(ci: CanvasItem, h: HullData, t: float, scale: float = 1.0) -> void:
	var key := key_for(h)
	if key == "":
		return
	for e in light_pixels(clampi(h.tier, 0, 3), key, t):
		var p: Vector2i = e[0]
		ci.draw_rect(Rect2(Vector2(p) * scale, Vector2(scale, scale)), e[1])
