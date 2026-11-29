class_name MaterialArt
extends RefCounted

## A MATERIAL'S PICTURE (Jon, Nov 29): the approved containers by source, the sheet's own pixels,
## everywhere outside the desk's terminal; Round 2's simple line icons only on the terminal's glass.
## And the tier pips. Why: docs/why/MaterialIcon.md#line-icons

const DIR := "res://art/sprites/materials/containers/"
## The container's 1x1 cell picture (a pixel of air round the 38 px tray, as the hold lays cells).
const W := 40
const H := 40
## The terminal's line icons: their native size, and the whole-pixel scale the glass draws them at.
const NATIVE := Vector2i(13, 11)
const LINE_SCALE := 2
const LINE_W := 26
const LINE_H := 22
## Which line icon a source wears.
const KIND := {&"wreck": &"plate", &"mining": &"ore", &"fauna": &"jar", &"event": &"box",
	&"cosmic": &"bottle", &"fight": &"grid"}
## The ore's pallet and the lumps' dark inside (Round 2's `ore`).
const PALLET := Color("#5a4a38")
const LUMP := Color("#141a22")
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


# ------------------------------------------------------------------ the containers

## A source the art has, else the event crate (every material has one of the six).
static func _src(src: StringName) -> StringName:
	return src if MaterialTable.SOURCES.has(src) else &"event"


## Source `src`'s container in grade `tier`, its 1x1 cell, as a texture.
static func texture(src: StringName, tier: StringName) -> Texture2D:
	return hold_texture(src, tier, Vector2i.ONE)


## The hold's picture for `cells` (unturned, as `MaterialData.size`), or null for a footprint the
## bake did not draw.
static func hold_texture(src: StringName, tier: StringName, cells: Vector2i) -> Texture2D:
	var key := "%s_%s_%dx%d" % [_src(src), tier, cells.x, cells.y]
	if not _tex.has(key):
		var p := DIR + key + ".png"
		_tex[key] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _tex[key]


## The container's 1x1 cell on a canvas at `at` (its top-left), at the hold's size.
static func draw_icon(ci: CanvasItem, at: Vector2, src: StringName, tier: StringName) -> void:
	ci.draw_texture_rect(texture(src, tier), Rect2(at.round(), Vector2(W, H)), false)


# ------------------------------------------------------------------ the terminal's line icons

## Source `src`'s line icon in grade `tier` at whole-pixel scale `s`, as a picture for the desk's
## glass; transparent round the lines.
static func line_icon(src: StringName, tier: StringName, s := LINE_SCALE) -> Image:
	var key := "%s/%s/%d" % [src, tier, s]
	if not _img.has(key):
		var im := Image.create(NATIVE.x, NATIVE.y, false, Image.FORMAT_RGBA8)
		im.fill(Color(0, 0, 0, 0))
		_lines(im, StringName(KIND.get(src, &"box")), ink(tier))
		if s > 1:
			im.resize(NATIVE.x * s, NATIVE.y * s, Image.INTERPOLATE_NEAREST)
		_img[key] = im
	return _img[key]


# ------------------------------------------------------------------ pips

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
