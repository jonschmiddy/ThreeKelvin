class_name MaterialArt
extends RefCounted

## ONE LINE ICON A SOURCE (Jon, Nov 29, "1A Everywhere"): the Material Reveal Round 2 page's
## `srcIcon`, flat outlines in the grade's colour at their native 13 x 11 px, drawn in code and
## scaled only by whole pixels, in every place a material shows. And the tier pips.
## Why: docs/why/MaterialIcon.md#line-icons

## The icons' native size, and the scale they are drawn at outside the hold's cells (W x H).
const NATIVE := Vector2i(13, 11)
const SCALE := 2
const W := 26
const H := 22
## Which icon a source wears.
const KIND := {&"wreck": &"plate", &"mining": &"ore", &"fauna": &"jar", &"event": &"box",
	&"cosmic": &"bottle", &"fight": &"grid"}
## The ore's pallet and the lumps' dark inside (Round 2's `ore`).
const PALLET := Color("#5a4a38")
const LUMP := Color("#141a22")
## The hold's cell round the icons (the approved sheet's tray): its floor and ring are the grade's
## colour over the dark, the floor faint, the ring strong; the pip in the corner with a dark keyline.
const TRAY_DARK := Color("#0e121a")
const FLOOR_K := 0.16
const RING_K := 0.75
const KEYLINE := Color("#0b0f16")
## A pip, and the step from one to the next, in game px.
const PIP_W := 4
const PIP_H := 6
const PIP_STEP := 5
## The five grades a pip row shows: common to legendary.
const PIPS := 5
const OFF := Color("#26303a")

static var _img: Dictionary = {}
static var _tex: Dictionary = {}


## The grade's colour, the one the game uses everywhere (`UITheme.tier_colour`).
static func ink(tier: StringName) -> Color:
	return UITheme.tier_colour(tier)


## The grade at index `i` of the ladder (0 common .. 4 legendary).
static func tier_at(i: int) -> StringName:
	return UITheme.TIER_ORDER[clampi(i, 0, UITheme.TIER_ORDER.size() - 1)]


## Source `src`'s icon in grade `tier` at whole-pixel scale `s`, as a picture (the desk's glass
## blits it); transparent round the lines.
static func icon(src: StringName, tier: StringName, s := SCALE) -> Image:
	var key := "%s/%s/%d" % [src, tier, s]
	if not _img.has(key):
		var im := Image.create(NATIVE.x, NATIVE.y, false, Image.FORMAT_RGBA8)
		im.fill(Color(0, 0, 0, 0))
		_lines(im, StringName(KIND.get(src, &"box")), ink(tier))
		if s > 1:
			im.resize(NATIVE.x * s, NATIVE.y * s, Image.INTERPOLATE_NEAREST)
		_img[key] = im
	return _img[key]


## The same at `s` as a texture (a Control draws it).
static func texture(src: StringName, tier: StringName, s := SCALE) -> Texture2D:
	var key := "%s/%s/%d" % [src, tier, s]
	if not _tex.has(key):
		_tex[key] = ImageTexture.create_from_image(icon(src, tier, s))
	return _tex[key]


## The icon on a canvas at `at` (its top-left), at the drawing scale.
static func draw_icon(ci: CanvasItem, at: Vector2, src: StringName, tier: StringName) -> void:
	ci.draw_texture_rect(texture(src, tier), Rect2(at.round(), Vector2(W, H)), false)


## A hold piece in `r` (game px, `cells` across and down): the sheet's tray (floor, chamfered ring,
## corner pip), then one icon centred in each cell, as the sheet repeated a wide container.
static func draw_cells(ci: CanvasItem, r: Rect2, src: StringName, tier: StringName, cells: Vector2i) -> void:
	var c := ink(tier)
	var box := Rect2(r.position + Vector2.ONE, r.size - Vector2(2, 2))
	ci.draw_rect(box.grow(-1.0), TRAY_DARK.lerp(c, FLOOR_K))
	var ring := TRAY_DARK.lerp(c, RING_K)
	ci.draw_rect(Rect2(box.position.x + 1, box.position.y, box.size.x - 2, 1), ring)
	ci.draw_rect(Rect2(box.position.x + 1, box.end.y - 1, box.size.x - 2, 1), ring)
	ci.draw_rect(Rect2(box.position.x, box.position.y + 1, 1, box.size.y - 2), ring)
	ci.draw_rect(Rect2(box.end.x - 1, box.position.y + 1, 1, box.size.y - 2), ring)
	var cell := Vector2(r.size.x / maxi(1, cells.x), r.size.y / maxi(1, cells.y))
	# (2x in the hold's 40 px cells; 1x where the cell is too small for it, as the shelf's 20)
	var s := SCALE if cell.x >= NATIVE.x * SCALE + 6 and cell.y >= NATIVE.y * SCALE + 6 else 1
	var tex := texture(src, tier, s)
	var one := Vector2(NATIVE * s)
	for j in cells.y:
		for i in cells.x:
			var mid := r.position + cell * Vector2(i + 0.5, j + 0.5)
			ci.draw_texture_rect(tex, Rect2((mid - one * 0.5).round(), one), false)
	ci.draw_rect(Rect2(box.position + Vector2(1, 5), Vector2(5, 1)), KEYLINE)
	ci.draw_rect(Rect2(box.position + Vector2(5, 1), Vector2(1, 5)), KEYLINE)
	ci.draw_rect(Rect2(box.position + Vector2(2, 2), Vector2(3, 3)), c)
	ci.draw_rect(Rect2(box.position + Vector2(2, 2), Vector2(1, 1)), c.lerp(Color.WHITE, 0.35))


## Five pips at `at`: lit in their grade's colour up to `top` (0..4), dark past it; `got` ringed.
## Returns the row's width.
static func draw_pips(ci: CanvasItem, at: Vector2, top: int, got := -1, s := 1.0) -> float:
	for i in PIPS:
		var r := Rect2(at + Vector2(i * PIP_STEP, 0) * s, Vector2(PIP_W, PIP_H) * s)
		ci.draw_rect(r, ink(tier_at(i)) if i <= top else OFF)
		if i == got:
			ci.draw_rect(r.grow(s), UITheme.ICE, false, s)
	return pips_w() * s


static func pips_w() -> float:
	return float((PIPS - 1) * PIP_STEP + PIP_W)


## The same pips into a picture (the desk's glass).
static func pips_into(img: Image, x: int, y: int, top: int) -> void:
	for i in PIPS:
		img.fill_rect(Rect2i(x + i * PIP_STEP, y, PIP_W, PIP_H), ink(tier_at(i)) if i <= top else OFF)


# ------------------------------------------------------------------ the six, Round 2's srcIcon

static func _lines(im: Image, kind: StringName, c: Color) -> void:
	match kind:
		&"ore":
			_rect(im, 0, 9, 13, 2, PALLET)
			_disc(im, 3, 5, 3, LUMP, c)
			_disc(im, 9, 4, 4, LUMP, c)
			_rect(im, 9, 3, 1, 1, c)
		&"jar":
			_rect(im, 1, 0, 10, 2, c)
			_frame(im, 2, 2, 8, 9, c)
			_rect(im, 5, 5, 2, 2, c)
		&"bottle":
			_rect(im, 4, 0, 3, 2, c)
			_frame(im, 1, 2, 10, 9, c)
			_rect(im, 3, 6, 6, 1, c)
		&"plate":
			_frame(im, 0, 2, 12, 8, c)
			_rect(im, 3, 5, 1, 1, c)
			_rect(im, 8, 4, 1, 1, c)
		&"box":
			_frame(im, 0, 2, 12, 9, c)
			_rect(im, 4, 0, 4, 2, c)
			_rect(im, 3, 5, 6, 2, c)
		_:
			_frame(im, 0, 2, 12, 9, c)
			_rect(im, 0, 6, 12, 1, c)
			_rect(im, 6, 2, 1, 9, c)


static func _rect(im: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if xx >= 0 and yy >= 0 and xx < im.get_width() and yy < im.get_height():
				im.set_pixel(xx, yy, c)


static func _frame(im: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	_rect(im, x, y, w, 1, c)
	_rect(im, x, y + h - 1, w, 1, c)
	_rect(im, x, y, 1, h, c)
	_rect(im, x + w - 1, y, 1, h, c)


## The page's `disc`: filled, its last ring the edge colour.
static func _disc(im: Image, cx: int, cy: int, r: int, fill: Color, edge: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var d := Vector2(x, y).length()
			if d <= r + 0.3:
				_rect(im, cx + x, cy + y, 1, 1, edge if d > r - 1 else fill)
