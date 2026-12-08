class_name ShakedownSlip
extends Control

## THE SHAKEDOWN SLIP (idea 2, Jon's scope C, Dec 8): the yard's work order under GOAL on LOCAL,
## five lines that tick in any order. Pointing at a line says how in one sentence and lights its
## door (`Hints.slip_hover`). Off LOCAL a tick shows as one line for a few seconds. All five:
## SIGNED OFF, then never again. Why: docs/why/GoalLine.md#the-shakedown-slip

const ROWS := {
	&"jump": "JUMP", &"fight": "FIGHT", &"salvage": "SALVAGE", &"fit": "FIT A PART", &"dock": "DOCK",
}
## Each line's one sentence, shown while it is pointed at.
const HOW := {
	&"jump": "Pick a star on the starchart, then jump.",
	&"fight": "Win a fight. Some events start one.",
	&"salvage": "Open a wreck after you win a fight.",
	&"fit": "Open your ship. Drag parts onto mounts.",
	&"dock": "Fly to a station and click its bay.",
}
const HEAD := "SHAKEDOWN"
const SIGNED := "SIGNED OFF"
const W := 92.0
const ROW := 11.0
const LINE_H := 13.0
## A ticked line: the hull's green, lifted enough to read on the dim backing.
const DONE := Color8(104, 150, 126)
## The hover sentence's widest line, px (it wraps to two).
const HOW_W := 170.0

## &"slip" (the whole slip, LOCAL), &"line" (the latest tick alone), &"" hidden.
var mode: StringName = &""
var _hot := -1


func _init() -> void:
	name = "ShakedownSlip"
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false


## Shown as `m` (see `mode`); sized to it.
func show_as(m: StringName) -> void:
	if m != mode:
		mode = m
		if m != &"slip":
			_point(-1)
	visible = m != &""
	var want := want_size(m)
	if size != want:
		size = want
	mouse_filter = Control.MOUSE_FILTER_STOP if m == &"slip" else Control.MOUSE_FILTER_IGNORE
	queue_redraw()


## Its size as `m`, px.
static func want_size(m: StringName) -> Vector2:
	if m == &"slip":
		return Vector2(W, 3.0 + ROW * 6.0 + 3.0 + (ROW + 5.0 if signed_now() else 0.0))
	if m == &"line":
		var f := UITheme.pixel_font()
		var w := 17.0 + f.get_string_size(_line_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x + 10.0 \
			+ f.get_string_size("5/5", HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x + 5.0
		return Vector2(ceilf(w), LINE_H)
	return Vector2.ZERO


static func signed_now() -> bool:
	return Hints.slip_news() == &"signed"


static func _line_text() -> String:
	var n := Hints.slip_news()
	return SIGNED if n == &"signed" else String(ROWS.get(n, ""))


static func ticked_count() -> int:
	var k := 0
	for l in Hints.SLIP:
		if Hints.slip_ticked(l):
			k += 1
	return k


func _gui_input(e: InputEvent) -> void:
	var mm := e as InputEventMouseMotion
	if mm == null or mode != &"slip":
		return
	var i := int(floorf((mm.position.y - 3.0) / ROW)) - 1
	_point(i if i >= 0 and i < Hints.SLIP.size() else -1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_point(-1)


func _point(i: int) -> void:
	if i == _hot:
		return
	_hot = i
	Hints.slip_hover = Hints.SLIP[i] if i >= 0 else &""
	if i >= 0:
		Audio.hover()
	queue_redraw()


## The line pointed at (`Hints.SLIP` index), -1 none.
func pointed() -> int:
	return _hot


func _draw() -> void:
	if mode == &"slip":
		_draw_slip()
	elif mode == &"line":
		_draw_line()


func _draw_slip() -> void:
	var f := UITheme.pixel_font()
	var fs := UITheme.FS_SMALL
	var asc := f.get_ascent(fs)
	draw_rect(Rect2(Vector2.ZERO, size), Color(UITheme.VOID, 0.72))
	draw_string(f, Vector2(5, 5 + asc - 1), HEAD, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.COLD)
	var count := "%d/%d" % [ticked_count(), Hints.SLIP.size()]
	var cw := f.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(W - 5 - cw, 5 + asc - 1), count, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.COLD)
	var news := Hints.slip_news()
	for i in Hints.SLIP.size():
		var l: StringName = Hints.SLIP[i]
		var ry := 3.0 + ROW * float(i + 1)
		var st := &"open"
		if Hints.slip_ticked(l):
			st = &"fresh" if news == l else &"done"
		var col: Color = {&"open": UITheme.CHILL, &"done": DONE, &"fresh": UITheme.GOOD}[st]
		if i == _hot:
			draw_rect(Rect2(1, ry - 1, W - 2, ROW + 1), UITheme.PANEL2)
			MarkOutline.draw_rect_mark(self, Rect2(1, ry - 1, W - 2, ROW + 1), 1.0, UITheme.MARK)
			col = UITheme.ICE
			if st == &"open":
				st = &"hot"
		_box(Vector2(5, ry + 1), st)
		draw_string(f, Vector2(17, ry + 2 + asc - 1), String(ROWS[l]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	if signed_now():
		var sy := 3.0 + ROW * 6.0 + 3.0
		var sw := f.get_string_size(SIGNED, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 9.0
		MarkOutline.draw_rect_mark(self, Rect2(5, sy, sw, ROW + 2), 1.0, UITheme.EMBER)
		draw_string(f, Vector2(10, sy + 4 + asc - 1), SIGNED, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.EMBER)
	if _hot >= 0:
		_draw_how(3.0 + ROW * float(_hot + 1) + ROW * 0.5)


## The pointed line's sentence, in a hover tag beside the slip (`ShipChoices`' tag look).
func _draw_how(cy: float) -> void:
	var f := UITheme.pixel_font()
	var fs := UITheme.FS_SMALL
	var text := String(HOW[Hints.SLIP[_hot]]).to_upper()
	var lines := _wrap(text, f, fs)
	var w := 0.0
	for ln in lines:
		w = maxf(w, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var h := 6.0 + 11.0 * lines.size()
	var r := Rect2(W + 6.0, roundf(cy - h * 0.5), ceilf(w) + 12.0, h)
	draw_rect(r, Color(ShipChoices.FILL, 0.92))
	MarkOutline.draw_rect_mark(self, r, 1.0, UITheme.MARK)
	for j in lines.size():
		draw_string(f, r.position + Vector2(6, 4 + f.get_ascent(fs) + 11.0 * j), lines[j],
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.ICE)


## The hover tag's rect (local), for the harnesses; empty with nothing pointed at.
func how_rect() -> Rect2:
	if _hot < 0 or mode != &"slip":
		return Rect2()
	var f := UITheme.pixel_font()
	var lines := _wrap(String(HOW[Hints.SLIP[_hot]]).to_upper(), f, UITheme.FS_SMALL)
	var w := 0.0
	for ln in lines:
		w = maxf(w, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x)
	var h := 6.0 + 11.0 * lines.size()
	var cy := 3.0 + ROW * float(_hot + 1) + ROW * 0.5
	return Rect2(W + 6.0, roundf(cy - h * 0.5), ceilf(w) + 12.0, h)


## `text` in lines no wider than HOW_W, broken at spaces.
static func _wrap(text: String, f: Font, fs: int) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in text.split(" "):
		var t := word if cur == "" else cur + " " + word
		if cur != "" and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > HOW_W:
			out.append(cur)
			cur = word
		else:
			cur = t
	if cur != "":
		out.append(cur)
	return out


func _draw_line() -> void:
	var f := UITheme.pixel_font()
	var fs := UITheme.FS_SMALL
	var asc := f.get_ascent(fs)
	draw_rect(Rect2(Vector2.ZERO, size), Color(UITheme.VOID, 0.72))
	var signed := signed_now()
	_box(Vector2(5, 3), &"fresh")
	draw_string(f, Vector2(17, 4 + asc - 1), _line_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		UITheme.EMBER if signed else UITheme.GOOD)
	var count := "%d/%d" % [ticked_count(), Hints.SLIP.size()]
	var cw := f.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(size.x - 5 - cw, 4 + asc - 1), count, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.COLD)


## A line's 7 px box, ticked when done.
func _box(at: Vector2, st: StringName) -> void:
	var col: Color = {&"open": UITheme.COLD, &"done": DONE, &"fresh": UITheme.GOOD, &"hot": UITheme.ICE}[st]
	draw_rect(Rect2(at, Vector2(7, 1)), col)
	draw_rect(Rect2(at + Vector2(0, 6), Vector2(7, 1)), col)
	draw_rect(Rect2(at, Vector2(1, 7)), col)
	draw_rect(Rect2(at + Vector2(6, 0), Vector2(1, 7)), col)
	if st == &"done" or st == &"fresh":
		var tick := UITheme.GOOD if st == &"done" else UITheme.ICE
		for d: Vector2 in [Vector2(1, 3), Vector2(2, 4), Vector2(3, 3), Vector2(4, 2), Vector2(5, 1)]:
			draw_rect(Rect2(at + d, Vector2(1, 2)), tick)
