class_name ShipTagArt
extends RefCounted

## The DESK tag at a science site and the ONE result box over the ship (Jon, Nov 28), laid out
## alike: the container in a column at the left, centred on the text, rows on one baseline grid.
## Why: docs/why/ShipTagArt.md#the-desk-tag-and-the-result-box

const FS := UITheme.FS_SMALL
## The baseline grid: a row every LINE px.
const LINE := 11.0
## The padding inside the frame, every side, and between the icon column and the text.
const PAD := 6.0
const GUTTER := 6.0
## The flask, the map's science glyph, at 1 px a pixel, and the room it takes before the site.
const FLASK := &"science"
const FLASK_W := 15.0
## How long the haul takes to rise from the ship into the box, wait there, and drop into the hold (s).
const RISE_S := 0.7
const DROP_AT := 1.9
const DROP_S := 0.6


# ------------------------------------------------------------------ the layout both share

## The size of a label of `rows` text rows `text_w` wide, with the container column or without.
static func size_for(text_w: float, rows: int, icon: bool) -> Vector2:
	var w := text_w + (float(MaterialArt.W) + GUTTER if icon else 0.0)
	var h := maxf(float(MaterialArt.H) if icon else 0.0, rows * LINE)
	return Vector2(ceilf(w) + PAD * 2.0, ceilf(h) + PAD * 2.0)


## Where the container column's cell stands, in the label's px: centred on the content's height.
static func icon_at(size: Vector2) -> Vector2:
	return Vector2(PAD, floorf((size.y - float(MaterialArt.H)) * 0.5))


## The top of text row `i` for `rows` rows: the block centred on the content's height.
static func row_y(size: Vector2, rows: int, i: int) -> float:
	return floorf((size.y - rows * LINE) * 0.5) + i * LINE


static func _text_x(icon: bool) -> float:
	return PAD + (float(MaterialArt.W) + GUTTER if icon else 0.0)


# ------------------------------------------------------------------ the DESK tag

## `d`: {site, line, source, top, note, note_ink}. The size it wants.
static func desk_want(d: Dictionary) -> Vector2:
	var f := UITheme.pixel_font()
	var w := FLASK_W + _w(f, String(d.get("site", "")))
	w = maxf(w, _w(f, String(d.get("line", ""))))
	w = maxf(w, MaterialArt.pips_w() + GUTTER + _w(f, _src_word(d)))
	if String(d.get("note", "")) != "":
		w = maxf(w, _w(f, String(d.note)))
	return size_for(w, _desk_rows(d), true)


static func _desk_rows(d: Dictionary) -> int:
	return 4 if String(d.get("note", "")) != "" else 3


static func draw_desk(ci: CanvasItem, size: Vector2, d: Dictionary, hot: bool, live: bool) -> void:
	var f := UITheme.pixel_font()
	_panel(ci, size, UITheme.MARK, hot)
	var src := StringName(d.get("source", &"mining"))
	var top := int(d.get("top", 2))
	MaterialArt.draw_icon(ci, icon_at(size), src, MaterialArt.tier_at(top))
	var n := _desk_rows(d)
	var x := _text_x(true)
	var y := row_y(size, n, 0)
	# the flask and the site
	for p: Vector3i in MapGlyphs.pixels(FLASK):
		ci.draw_rect(Rect2(x + p.x, y - 1.0 + floorf(p.y * 0.8), 1, 1), EncounterDrawer.TAG_SCIENCE if p.z == 0 else Color(EncounterDrawer.TAG_SCIENCE, 0.55))
	_text(ci, f, Vector2(x + FLASK_W, y), String(d.get("site", "")), ShipChoices.WHITE if hot else UITheme.MARK)
	_text(ci, f, Vector2(x, row_y(size, n, 1)), String(d.get("line", "")), UITheme.ICE if live else UITheme.COLD)
	y = row_y(size, n, 2)
	MaterialArt.draw_pips(ci, Vector2(x, y + 1.0), top)
	_text(ci, f, Vector2(x + MaterialArt.pips_w() + GUTTER, y), _src_word(d), UITheme.COLD)
	if n == 4:
		_text(ci, f, Vector2(x, row_y(size, n, 3)), String(d.note), d.get("note_ink", UITheme.FLARE))


static func _src_word(d: Dictionary) -> String:
	return String(d.get("source", &"mining")).to_upper()


# ------------------------------------------------------------------ the result box

## `rows`: {text, ink} each; `icon`: {source, tier} for a haul, else empty. The size it wants.
static func box_want(rows: Array, icon: Dictionary) -> Vector2:
	var f := UITheme.pixel_font()
	var w := 0.0
	for r: Dictionary in rows:
		w = maxf(w, _w(f, String(r.text)))
	return size_for(w, rows.size(), not icon.is_empty())


## `icon_on`: the container is in its cell (not while the haul is in flight to it or from it).
static func draw_box(ci: CanvasItem, size: Vector2, rows: Array, icon: Dictionary, edge: Color, hot: bool, icon_on: bool) -> void:
	var f := UITheme.pixel_font()
	_panel(ci, size, edge, hot)
	var has := not icon.is_empty()
	if has and icon_on:
		MaterialArt.draw_icon(ci, icon_at(size), StringName(icon.source), StringName(icon.tier))
	var x := _text_x(has)
	for i in rows.size():
		var r: Dictionary = rows[i]
		_text(ci, f, Vector2(x, row_y(size, rows.size(), i)), String(r.text), r.get("ink", UITheme.ICE))


## The haul in flight, `t` s after the box came up, as ONE sprite: up from the ship into the box's
## container cell in a glow of its tier's colour, then out of it and down into the hold, fading.
## `from` the ship's middle, `cell` the cell's middle, `hold` the hold's middle.
static func draw_haul(ci: CanvasItem, t: float, from: Vector2, cell: Vector2, hold: Vector2,
		src: StringName, tier: StringName) -> void:
	var ink := MaterialArt.ink(tier)
	var one := Vector2(MaterialArt.W, MaterialArt.H)
	if t < RISE_S:
		var u := _ease(t / RISE_S)
		var at := from.lerp(cell, u).round()
		for g: float in [8.0, 4.0]:
			ci.draw_rect(Rect2(at - one * 0.5 - Vector2(g, g), one + Vector2(g, g) * 2.0), Color(ink, 0.16 * (1.0 - u * 0.7)))
		ci.draw_texture_rect(MaterialArt.texture(src, tier), Rect2(at - one * 0.5, one), false)
		return
	var k := (t - DROP_AT) / DROP_S
	if k < 0.0 or k > 1.0:
		return
	var at2 := cell.lerp(hold, _ease(k)).round()
	ci.draw_texture_rect(MaterialArt.texture(src, tier), Rect2(at2 - one * 0.5, one), false, Color(1, 1, 1, 1.0 - k))


## Whether the box's cell holds the container at `t`: once the haul has risen into it, not while it
## drops out of it, and again once it is in the hold (the box keeps what you got).
static func icon_in_cell(t: float) -> bool:
	return (t >= RISE_S and t < DROP_AT) or t >= DROP_AT + DROP_S


## Whether the haul is still moving at `t` (the box redraws while it is).
static func haul_moving(t: float) -> bool:
	return t < DROP_AT + DROP_S


## How many pictures of the haul are drawn at `t`: the one in the cell and the one in flight.
static func hauls_drawn(t: float) -> int:
	var flying := t < RISE_S or (t >= DROP_AT and t <= DROP_AT + DROP_S)
	return (1 if icon_in_cell(t) else 0) + (1 if flying else 0)


# ------------------------------------------------------------------ pieces

static func _panel(ci: CanvasItem, size: Vector2, edge: Color, hot: bool) -> void:
	var r := Rect2(Vector2.ZERO, size)
	ci.draw_rect(r, Color(ShipChoices.FILL, 0.92 if hot else 0.86))
	var e := Color(edge, 0.95 if hot else 0.7)
	ci.draw_rect(Rect2(0, 0, size.x, 1), e)
	ci.draw_rect(Rect2(0, size.y - 1, size.x, 1), e)
	ci.draw_rect(Rect2(0, 0, 1, size.y), e)
	ci.draw_rect(Rect2(size.x - 1, 0, 1, size.y), e)


## Text with its cap top on `at.y`: the baseline is the font's ascent below.
static func _text(ci: CanvasItem, f: Font, at: Vector2, s: String, col: Color) -> void:
	ci.draw_string(f, at + Vector2(0, f.get_ascent(FS)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, FS, col)


static func _w(f: Font, s: String) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x


static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)
