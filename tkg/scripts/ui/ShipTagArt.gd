class_name ShipTagArt
extends RefCounted

## Two labels on your own ship that hold more than words (Jon, Nov 28, direction A): the DESK tag
## at a science site (the flask and the site, the game's one line, the source's container and tier
## pips up to the ceiling) and the ONE result box over the ship (what you got, then what you paid),
## for a desk's haul and every event's result alike. Drawn here; `ShipChoices` lays them out.
## Why: docs/why/ShipTagArt.md#the-desk-tag-and-the-result-box

const FS := UITheme.FS_SMALL
const LINE := 11.0
const PAD := 6.0
## The flask, the map's science glyph, at 1 px a pixel.
const FLASK := &"science"
## How long the haul takes to rise from the ship to the box, wait, and drop into the hold (s).
const RISE_S := 0.7
const DROP_AT := 1.7
const DROP_S := 0.6


# ------------------------------------------------------------------ the DESK tag

## `d`: {site, line, source, top, note, note_ink}. The size it wants.
static func desk_want(d: Dictionary) -> Vector2:
	var f := UITheme.pixel_font()
	var w := 15.0 + _w(f, String(d.get("site", "")))
	w = maxf(w, _w(f, String(d.get("line", ""))))
	w = maxf(w, float(MaterialArt.W) + 4.0 + MaterialArt.pips_w() + 6.0 + _w(f, _src_word(d)))
	var rows := 3.0
	if String(d.get("note", "")) != "":
		w = maxf(w, _w(f, String(d.note)))
		rows += 1.0
	return Vector2(ceilf(w) + PAD * 2.0, 8.0 + rows * LINE + 4.0)


static func draw_desk(ci: CanvasItem, size: Vector2, d: Dictionary, hot: bool, live: bool) -> void:
	var f := UITheme.pixel_font()
	_panel(ci, size, UITheme.MARK, hot)
	var y := 8.0
	# the flask and the site
	for p: Vector3i in MapGlyphs.pixels(FLASK):
		ci.draw_rect(Rect2(PAD + p.x, y - 2.0 + p.y * 0.9, 1, 1), EncounterDrawer.TAG_SCIENCE if p.z == 0 else Color(EncounterDrawer.TAG_SCIENCE, 0.55))
	_text(ci, f, Vector2(PAD + 15.0, y), String(d.get("site", "")), ShipChoices.WHITE if hot else UITheme.MARK)
	y += LINE + 1.0
	_text(ci, f, Vector2(PAD, y), String(d.get("line", "")), UITheme.ICE if live else UITheme.COLD)
	y += LINE + 1.0
	var src := StringName(d.get("source", &"mining"))
	var top := int(d.get("top", 2))
	MaterialArt.draw_icon(ci, Vector2(PAD, y - 2.0), src, MaterialArt.tier_at(top))
	var px := PAD + float(MaterialArt.W) + 4.0
	MaterialArt.draw_pips(ci, Vector2(px, y + 1.0), top)
	_text(ci, f, Vector2(px + MaterialArt.pips_w() + 6.0, y), _src_word(d), UITheme.COLD)
	if String(d.get("note", "")) != "":
		y += LINE
		_text(ci, f, Vector2(PAD, y), String(d.note), d.get("note_ink", UITheme.FLARE))


static func _src_word(d: Dictionary) -> String:
	return String(d.get("source", &"mining")).to_upper()


# ------------------------------------------------------------------ the result box

## A row is {text, ink} and, for a haul, {source, tier}: its container drawn before the words.
static func box_want(rows: Array) -> Vector2:
	var f := UITheme.pixel_font()
	var w := 0.0
	for r: Dictionary in rows:
		w = maxf(w, _w(f, String(r.text)) + (float(MaterialArt.W) + 5.0 if r.has("source") else 0.0))
	return Vector2(ceilf(w) + PAD * 2.0, 6.0 + rows.size() * LINE + 4.0)


static func draw_box(ci: CanvasItem, size: Vector2, rows: Array, edge: Color, hot: bool) -> void:
	var f := UITheme.pixel_font()
	_panel(ci, size, edge, hot)
	var y := 6.0
	for r: Dictionary in rows:
		var x := PAD
		if r.has("source"):
			MaterialArt.draw_icon(ci, Vector2(x, y - 1.0), StringName(r.source), StringName(r.tier))
			x += float(MaterialArt.W) + 5.0
		_text(ci, f, Vector2(x, y), String(r.text), r.get("ink", UITheme.ICE))
		y += LINE


## Where the haul's container stands in the box (its first row), in the box's own px.
static func box_icon_at() -> Vector2:
	return Vector2(PAD, 5.0)


## The haul in flight, `t` s after the box came up: up from the ship into the box in its tier's
## colour, then a copy down into the hold, fading. `from` the ship's middle, `box` the box's icon,
## `hold` the hold's middle; nothing past the drop.
static func draw_haul(ci: CanvasItem, t: float, from: Vector2, box: Vector2, hold: Vector2,
		src: StringName, tier: StringName) -> void:
	var ink := MaterialArt.ink(tier)
	var one := Vector2(MaterialArt.W, MaterialArt.H)
	if t < RISE_S:
		# up at twice its size in a glow of its tier's colour, settling to the box's size
		var u := _ease(t / RISE_S)
		var at := from.lerp(box, u).round()
		var s := roundf(lerpf(2.0, 1.0, u))
		for g in [Vector2(10, 9), Vector2(6, 5)]:
			ci.draw_rect(Rect2(at - one * s * 0.5 - g, one * s + g * 2.0), Color(ink, 0.18 * (1.0 - u * 0.6)))
		ci.draw_texture_rect(MaterialArt.texture(src, tier), Rect2(at - one * s * 0.5, one * s), false)
		return
	var k := (t - DROP_AT) / DROP_S
	if k < 0.0 or k > 1.0:
		return
	# then down into the hold, a copy that fades as it goes in
	var at2 := box.lerp(hold, _ease(k)).round()
	ci.draw_rect(Rect2(at2 - one * 0.5 - Vector2(4, 3), one + Vector2(8, 6)), Color(ink, 0.25 * (1.0 - k)))
	ci.draw_texture_rect(MaterialArt.texture(src, tier), Rect2(at2 - one * 0.5, one), false, Color(1, 1, 1, 1.0 - k * 0.7))


## Whether the haul is still moving at `t` (the box redraws while it is).
static func haul_moving(t: float) -> bool:
	return t < DROP_AT + DROP_S


# ------------------------------------------------------------------ pieces

static func _panel(ci: CanvasItem, size: Vector2, edge: Color, hot: bool) -> void:
	var r := Rect2(Vector2.ZERO, size)
	ci.draw_rect(r, Color(ShipChoices.FILL, 0.92 if hot else 0.86))
	var e := Color(edge, 0.95 if hot else 0.7)
	ci.draw_rect(Rect2(0, 0, size.x, 1), e)
	ci.draw_rect(Rect2(0, size.y - 1, size.x, 1), e)
	ci.draw_rect(Rect2(0, 0, 1, size.y), e)
	ci.draw_rect(Rect2(size.x - 1, 0, 1, size.y), e)


static func _text(ci: CanvasItem, f: Font, at: Vector2, s: String, col: Color) -> void:
	ci.draw_string(f, at + Vector2(0, f.get_ascent(FS)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, FS, col)


static func _w(f: Font, s: String) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x


static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)
