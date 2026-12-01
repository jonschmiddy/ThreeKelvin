class_name PatchArt
extends RefCounted

## The pixels of a Probate hull's damage and plates, as the approved mock drew them (patch_mock/app.js,
## `damage` and `drawPlate`): built once when a spot changes, never per frame. Why: docs/why/PatchLayer.md

const PLATES: Array[Array] = [
	# hi, base, lo, line: red, bronze, white, as the mock's PLATE_ORDER
	[Color8(176, 104, 84), Color8(146, 76, 60), Color8(104, 52, 42), Color8(36, 22, 18)],
	[Color8(182, 146, 88), Color8(146, 112, 62), Color8(102, 78, 44), Color8(34, 26, 16)],
	[Color8(214, 207, 186), Color8(184, 177, 158), Color8(134, 128, 114), Color8(38, 36, 32)],
	[Color8(182, 146, 88), Color8(146, 112, 62), Color8(102, 78, 44), Color8(34, 26, 16)],
	[Color8(176, 104, 84), Color8(146, 76, 60), Color8(104, 52, 42), Color8(36, 22, 18)],
	[Color8(214, 207, 186), Color8(184, 177, 158), Color8(134, 128, 114), Color8(38, 36, 32)],
]
const WELD := Color8(196, 98, 45)
const RIVET := Color8(232, 222, 196)
const PIT := Color8(5, 5, 7)
const PIT_RIM := Color8(22, 20, 20)
const TEAR := Color8(14, 13, 12)
const GLOW := Color8(190, 80, 30)
const BLISTER := Color8(198, 120, 70)
const CHAR := Color8(8, 8, 10)
const LIFT_TO := Color8(235, 225, 210)
const BAYER: Array[Array] = [[0, 2], [3, 1]]


## A Park-Miller step, so a spot's look is the same on every machine and every rebuild.
class Lcg:
	var s: int
	func _init(seed_in: int) -> void:
		s = posmod(seed_in, 2147483646) + 1
	func next() -> float:
		s = (s * 48271) % 2147483647
		return float(s) / 2147483647.0


## Where a plate sits, in sheet pixels, around a spot at `c` with radius `r`.
static func plate_rect(c: Vector2i, r: int) -> Rect2i:
	var w := 2 * r + 9
	var h := 2 * r + 6
	return Rect2i(c.x - w / 2, c.y - h / 2, w, h)


## The overlay for a hull: transparent but for damage and plates, the size of `hull` (the view's
## canvas, read at `dy`, the bob). `open` spots draw as damage; `plated` as plates, `lifted` 1 px up.
static func build(hull: Image, dy: int, sheet: float, open: Array[PatchSpot], plated: Array[PatchSpot],
		lifted: PatchSpot) -> Image:
	var out := Image.create(hull.get_width(), hull.get_height(), false, Image.FORMAT_RGBA8)
	var pix := Pix.new(hull, out, dy)
	for s in open:
		_damage(pix, s, sheet)
	for s in plated:
		_plate(pix, s, sheet, s == lifted)
	return out


## Reads the hull, writes the overlay: a pixel the overlay has touched reads back as its new colour.
class Pix:
	var src: Image
	var dst: Image
	var dy: int
	func _init(a: Image, b: Image, d: int) -> void:
		src = a
		dst = b
		dy = d
	func on(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < dst.get_width() and y < dst.get_height() \
			and y + dy < src.get_height() and src.get_pixel(x, y + dy).a > 0.5
	func get_c(x: int, y: int) -> Color:
		var c := dst.get_pixel(x, y)
		return c if c.a > 0.0 else src.get_pixel(x, y + dy)
	func put(x: int, y: int, c: Color) -> void:
		dst.set_pixel(x, y, Color(c, 1.0))
	func shade(x: int, y: int, f: float) -> void:
		var c := get_c(x, y)
		put(x, y, Color(c.r * f, c.g * f, c.b * f))
	func lift(x: int, y: int, f: float) -> void:
		put(x, y, get_c(x, y).lerp(LIFT_TO, f))


static func _damage(p: Pix, s: PatchSpot, sheet: float) -> void:
	var rnd := Lcg.new(s.look)
	var cx := int(round(s.at.x * sheet))
	var cy := int(round(s.at.y * sheet))
	var r := maxi(2, int(round(s.r * sheet)))
	var reach := r + 7
	for dy in range(-reach, reach + 1):
		for dx in range(-reach - 3, reach + 4):
			var x := cx + dx
			var y := cy + dy
			if not p.on(x, y):
				continue
			var d := Vector2(dx / 1.3, dy).length() + (rnd.next() - 0.5) * 1.8
			var dith := float(BAYER[y & 1][x & 1]) / 4.0
			match s.kind:
				PatchSpot.Kind.HOLE:
					_hole_px(p, x, y, dx, dy, d, r, dith)
				PatchSpot.Kind.SCORCH:
					_scorch_px(p, x, y, d, r, dith, rnd)
				_:
					_dent_px(p, x, y, dx, dy, d, r)
	_tears(p, s, cx, cy, r, rnd)


static func _hole_px(p: Pix, x: int, y: int, dx: int, dy: int, d: float, r: int, dith: float) -> void:
	var core := r * 0.75 + 1.2
	if d < core:
		p.put(x, y, PIT if d < core - 1.4 else PIT_RIM)
	elif d < core + 1.3:
		if dx + dy < 0:
			p.lift(x, y, 0.65)
		else:
			p.shade(x, y, 0.35)
	elif d < r + 6:
		var k := 1.0 - (d - core - 1.3) / (r + 6 - core - 1.3)
		var steps := int(floor(k * 3.0 + dith))
		if steps > 0:
			p.shade(x, y, [1.0, 0.7, 0.5, 0.32][mini(steps, 3)])


static func _scorch_px(p: Pix, x: int, y: int, d: float, r: int, dith: float, rnd: Lcg) -> void:
	var rr := r + 6.0
	if d >= rr:
		return
	var k := pow(1.0 - d / rr, 0.6)
	var steps := int(floor(k * 4.0 + dith))
	if steps > 0:
		p.shade(x, y, [1.0, 0.74, 0.52, 0.34, 0.2][mini(steps, 4)])
	if d < 2.2:
		p.put(x, y, CHAR)
	elif k > 0.35 and rnd.next() < 0.1:
		p.put(x, y, BLISTER)


## Light from the top left: the dent's top-left wall in shadow, its far wall lit.
static func _dent_px(p: Pix, x: int, y: int, dx: int, dy: int, d: float, r: int) -> void:
	var rr := r + 2.0
	if d < rr:
		var t := (dx * 0.6 + dy) / rr
		if t < -0.2:
			p.shade(x, y, 0.3)
		elif t > 0.35:
			p.lift(x, y, 0.45)
		else:
			p.shade(x, y, 0.62)
	elif d < rr + 2.0 and dx + dy > 0:
		p.shade(x, y, 0.55)


## Tears out of holes and dents, a scrape across a scorch; a hole keeps two warm pixels.
static func _tears(p: Pix, s: PatchSpot, cx: int, cy: int, r: int, rnd: Lcg) -> void:
	var n := 1 if s.kind == PatchSpot.Kind.SCORCH else 3 + int(rnd.next() * 2.0)
	for k in n:
		var a := rnd.next() * TAU
		var fx := float(cx)
		var fy := float(cy)
		var ln := r + 4 + int(rnd.next() * 5.0)
		for j in ln:
			fx += cos(a)
			fy += sin(a)
			a += (rnd.next() - 0.5) * 0.6
			var px := int(round(fx))
			var py := int(round(fy))
			if Vector2(px - cx, py - cy).length() < r * 0.7:
				continue
			if p.on(px, py):
				p.put(px, py, TEAR)
			if p.on(px + 1, py + 1) and j % 2 == 0:
				p.lift(px + 1, py + 1, 0.3)
	if s.kind == PatchSpot.Kind.HOLE:
		for o: Vector2i in [Vector2i(1, 1), Vector2i(-1, 2)]:
			if p.on(cx + o.x, cy + o.y):
				p.put(cx + o.x, cy + o.y, GLOW)


static func _plate(p: Pix, s: PatchSpot, sheet: float, lifted: bool) -> void:
	var cols: Array = PLATES[s.serial % PLATES.size()]
	var c := Vector2i(int(round(s.at.x * sheet)), int(round(s.at.y * sheet)))
	var rc := plate_rect(c, maxi(2, int(round(s.r * sheet))))
	if lifted:
		rc.position.y -= 1
	var rnd := Lcg.new(s.look * 7 + 3)
	var inside := func(x: int, y: int) -> bool:
		return rc.has_point(Vector2i(x, y)) and p.on(x, y)
	# its shadow on the hull, one pixel down and right
	for y in range(rc.position.y + 1, rc.end.y + 1):
		for x in range(rc.position.x + 1, rc.end.x + 1):
			if not inside.call(x, y) and p.on(x, y) and inside.call(x - 1, y - 1):
				p.shade(x, y, 0.55)
	for y in range(rc.position.y, rc.end.y):
		for x in range(rc.position.x, rc.end.x):
			if not inside.call(x, y):
				continue
			var edge: bool = not inside.call(x - 1, y) or not inside.call(x + 1, y) \
				or not inside.call(x, y - 1) or not inside.call(x, y + 1)
			var col: Color = cols[1]
			if edge:
				col = cols[3]
			elif y == rc.position.y + 1:
				col = cols[0]
			elif y >= rc.end.y - 2:
				col = cols[2]
			elif rnd.next() < 0.12:
				col = cols[2]
			p.put(x, y, col)
	# the weld bead along the bottom, cooled to Probate's orange-brown
	for x in range(rc.position.x + 1, rc.end.x - 1):
		if inside.call(x, rc.end.y - 1) and (x + s.look) % 3 != 0:
			p.put(x, rc.end.y - 1, WELD)
	var riv: Array[Vector2i] = [rc.position + Vector2i(1, 1), Vector2i(rc.end.x - 2, rc.position.y + 1),
		Vector2i(rc.position.x + 1, rc.end.y - 3), Vector2i(rc.end.x - 2, rc.end.y - 3)]
	if rc.size.x >= 10:
		riv.append(Vector2i(rc.position.x + rc.size.x / 2, rc.position.y + 1))
	for q in riv:
		if inside.call(q.x, q.y) and inside.call(q.x + 1, q.y + 1):
			p.put(q.x, q.y, RIVET)
			p.put(q.x + 1, q.y + 1, cols[3])
