class_name PatchSpots
extends RefCounted

## Where damage may land on a Probate hull: solid plate only, never glass, the hull's edge or a mount.
## Read once per sprite from the hull's own pixels (the mock's bake.py rules). Why: docs/why/RunState.md#patching

## Half a box around a candidate: plate on all of it (the mock's 6 px in from the edge, plus the spot).
const SOLID_HALF := Vector2i(12, 10)
## Half the box that must be mostly plain plate (not glass, not dark).
const PLAIN_HALF := Vector2i(8, 6)
const PLAIN_SHARE := 0.85
## The stern's engines: no damage in the first 30 px from the hull's left end.
const STERN := 30
## Kept clear of a weapon mount (its gun lies along the hull) and of any other mount.
const GUN_CLEAR := Vector2i(36, 14)
const PART_CLEAR := 12
## Spots stay this far apart where the hull has room.
const SPREAD := 18.0
## Tries per new spot; the farthest from the others wins.
const TRIES := 40

static var _cache: Dictionary = {}


## Every place a spot may sit on this hull, in full-sheet pixels, every 2 px.
static func candidates(h: HullData) -> PackedVector2Array:
	if h == null or h.sprite == null:
		return PackedVector2Array()
	var key := "%s|%s" % [h.sprite.resource_path, h.name]
	if _cache.has(key):
		return _cache[key]
	var out := _scan(h)
	_cache[key] = out
	return out


static func _scan(h: HullData) -> PackedVector2Array:
	var out := PackedVector2Array()
	var img := h.sprite.get_image()
	if img == null:
		return out
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var ht := img.get_height()
	var solid := PackedInt32Array()
	var plain := PackedInt32Array()
	solid.resize((w + 1) * (ht + 1))
	plain.resize((w + 1) * (ht + 1))
	var left := w
	for y in ht:
		var rs := 0
		var rp := 0
		for x in w:
			var c := img.get_pixel(x, y)
			var is_solid := c.a >= 0.99
			if is_solid:
				left = mini(left, x)
			var glass := c.b > c.r + 0.1 and c.b > 0.43
			var lum := 0.3 * c.r + 0.59 * c.g + 0.11 * c.b
			rs += 1 if is_solid else 0
			rp += 1 if is_solid and not glass and lum > 0.12 else 0
			solid[(y + 1) * (w + 1) + x + 1] = solid[y * (w + 1) + x + 1] + rs
			plain[(y + 1) * (w + 1) + x + 1] = plain[y * (w + 1) + x + 1] + rp
	var mounts := _mounts(h)
	for y in range(SOLID_HALF.y, ht - SOLID_HALF.y, 2):
		for x in range(maxi(SOLID_HALF.x, left + STERN), w - SOLID_HALF.x, 2):
			var sa := (2 * SOLID_HALF.x + 1) * (2 * SOLID_HALF.y + 1)
			if _sum(solid, w, x, y, SOLID_HALF) < sa:
				continue
			var pa := (2 * PLAIN_HALF.x + 1) * (2 * PLAIN_HALF.y + 1)
			if float(_sum(plain, w, x, y, PLAIN_HALF)) < PLAIN_SHARE * pa:
				continue
			if _near_mount(Vector2(x, y), mounts):
				continue
			out.append(Vector2(x, y))
	return out


static func _sum(t: PackedInt32Array, w: int, x: int, y: int, half: Vector2i) -> int:
	var x0 := x - half.x
	var y0 := y - half.y
	var x1 := x + half.x + 1
	var y1 := y + half.y + 1
	var s := w + 1
	return t[y1 * s + x1] - t[y0 * s + x1] - t[y1 * s + x0] + t[y0 * s + x0]


## Each mount as [point, half box]: a weapon's gun lies along the hull.
static func _mounts(h: HullData) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for p in h.weapon_anchors:
		out.append(Rect2(p - Vector2(GUN_CLEAR), Vector2(GUN_CLEAR) * 2.0))
	for p in h.system_anchors + h.utility_anchors:
		out.append(Rect2(p - Vector2.ONE * PART_CLEAR, Vector2.ONE * PART_CLEAR * 2.0))
	return out


static func _near_mount(p: Vector2, mounts: Array[Rect2]) -> bool:
	for r in mounts:
		if r.has_point(p):
			return true
	return false


## A new spot's place: of `TRIES` random candidates, the one farthest from every spot already there.
## (-1, -1) when the hull has no room left.
static func place(h: HullData, taken: Array[PatchSpot], rng: RandomNumberGenerator) -> Vector2i:
	var c := candidates(h)
	if c.is_empty():
		return -Vector2i.ONE
	var best := -Vector2i.ONE
	var best_d := -1.0
	for i in TRIES:
		var p := c[rng.randi_range(0, c.size() - 1)]
		var d := INF
		for s in taken:
			d = minf(d, Vector2(s.at).distance_to(p))
		if d > best_d:
			best_d = d
			best = Vector2i(p)
	return best
