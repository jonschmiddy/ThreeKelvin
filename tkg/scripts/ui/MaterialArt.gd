class_name MaterialArt
extends RefCounted

## THE SIX CONTAINERS BY SOURCE (Jon, Nov 18 to 19): the shape says where a material came from, the
## colour its grade. The pictures are the approved drawings baked by `tools/art_containers/bake.py`:
## the hold's at 40 px a cell for each footprint, and a small read (the same drawing box-filtered to
## 16 px) for a tag, a reel, a row or the result box. And the tier pips: five, lit in each grade's
## colour up to a ceiling, dark past it. Why: docs/why/MaterialIcon.md#approved-containers

const DIR := "res://art/sprites/materials/containers/"
## The small read's square.
const SMALL := 16
const W := SMALL
const H := SMALL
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


## A source the art has, else the event crate (every material has one of the six).
static func _src(src: StringName) -> StringName:
	return src if MaterialTable.SOURCES.has(src) else &"event"


## Source `src`'s container in grade `tier`, the small read, as a texture (a Control draws it).
static func texture(src: StringName, tier: StringName) -> Texture2D:
	var key := "%s_%s_small" % [_src(src), tier]
	if not _tex.has(key):
		_tex[key] = load(DIR + key + ".png") as Texture2D
	return _tex[key]


## The same as a picture (the desk's glass blits it).
static func icon(src: StringName, tier: StringName) -> Image:
	var key := "%s/%s" % [src, tier]
	if not _img.has(key):
		var t := texture(src, tier)
		var im := t.get_image() if t != null else Image.create(SMALL, SMALL, false, Image.FORMAT_RGBA8)
		im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		_img[key] = im
	return _img[key]


## The hold's picture for `cells` (unturned, as `MaterialData.size`), or null for a footprint the
## bake did not draw.
static func hold_texture(src: StringName, tier: StringName, cells: Vector2i) -> Texture2D:
	var key := "%s_%s_%dx%d" % [_src(src), tier, cells.x, cells.y]
	if not _tex.has(key):
		var p := DIR + key + ".png"
		_tex[key] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _tex[key]


## The container on a canvas at `at`, `s` screen px a game px.
static func draw_icon(ci: CanvasItem, at: Vector2, src: StringName, tier: StringName, s := 1.0) -> void:
	ci.draw_texture_rect(texture(src, tier), Rect2(at, Vector2(W, H) * s), false)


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
