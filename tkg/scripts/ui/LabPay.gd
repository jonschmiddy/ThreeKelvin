class_name LabPay
extends Control

## PAYING AT THE LAB (Jon, Nov 19, v2): a page's yellow key pops your hold up as a hologram, and
## the bill is a phosphor tube on the glass. Click a material to drop it in; the tube fills by its
## points, a hovered one shows as a ghost, and "+N OVER" warns before an overpay. Once the tube is
## full the materials are spent and the thing is done. Dropped ones stay yours until then.
## Why: docs/why/LabPay.md#paying-at-the-lab

signal lit_changed

const W := 960
const H := 540
const T := 26
## The tube: right-aligned over the strip, as wide as the keys' column and more.
const TUBE := Rect2i(W - T - 14 - 330, 426, 330, 13)
## The hologram above it: rows of materials, a head line, a foot line.
const HOLO_W := 300
## A row holds the material's container cell at the hold's size (Jon, Nov 29: detailed outside the desk).
const ROW := MaterialArt.H + 2
const MAX_ROWS := 7
const HEAD := 18
const FOOT := 16

const BG := LabBoard.BG
const OWN := LabBoard.OWN
const HOT := LabBoard.HOT
const EMBER := LabBoard.EMBER
const CHILL := LabBoard.CHILL
const ICE := LabBoard.ICE
const BAD := LabBoard.BAD
const GLASS_EDGE := Color("#9fd8cc")

## What is being paid for: the bill in points, whether an artifact pays it all, the key's word.
var need := 0
var whole := false
var label := ""
## Materials dropped into the tube so far (still in the hold until the tube is full).
var dropped: Array[MaterialData] = []
## The hold row under the pointer, or -1.
var hover := -1
## The key that opened it, in board px: a press there shuts it.
var key_rect := Rect2()
var light := false
var _on_paid := Callable()
var _rows: Array = []        # [{id, items: Array[MaterialData], rect: Rect2i}]
var _holo := Rect2i()
var _age := 0.0


func _init() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false


func is_open() -> bool:
	return visible


## Open the hold to pay `cost` for `word` (`whole`: an artifact pays it all); `paid(items)` runs
## with exactly the materials dropped once they cover it. `key` is the key that asked.
func ask(cost: int, word: String, paid: Callable, key: Rect2 = Rect2(), all_in := false) -> void:
	need = maxi(1, cost)
	whole = all_in
	label = word
	_on_paid = paid
	key_rect = key
	dropped.clear()
	hover = -1
	_age = 0.0
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout()
	queue_redraw()
	lit_changed.emit()


## Shut it: whatever was dropped stays in the hold.
func cancel() -> void:
	if not visible:
		return
	dropped.clear()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_on_paid = Callable()
	lit_changed.emit()


## Points in the tube now, and with the hovered material added.
func filled() -> int:
	return Science.paid(dropped, need, whole)


func ghost() -> int:
	if hover < 0 or hover >= _rows.size() or _next_of(hover) == null:
		return filled()
	var more: Array = dropped.duplicate()
	more.append(_next_of(hover))
	return Science.paid(more, need, whole)


## How far over the bill dropping the hovered material would go (0 when it would not).
func over() -> int:
	return maxi(0, ghost() - need) if ghost() > filled() else 0


## Drop one of row `i`'s materials in. When the tube is full, pay and shut.
func drop(i: int) -> void:
	if i < 0 or i >= _rows.size() or filled() >= need:
		return
	var m := _next_of(i)
	if m == null:
		return
	dropped.append(m)
	Audio.click()
	if filled() >= need:
		var items: Array = dropped.duplicate()
		var f := _on_paid
		cancel()
		if f.is_valid():
			f.call(items)
		return
	_layout()
	queue_redraw()
	lit_changed.emit()


## Row `i`'s next material not yet dropped.
func _next_of(i: int) -> MaterialData:
	for m: MaterialData in _rows[i].items:
		if not dropped.has(m):
			return m
	return null


## The hold's materials, one row a kind, cheapest first, those all dropped gone.
func _layout() -> void:
	var by: Dictionary = {}
	var order: Array = []
	for m in Science.hold_materials():
		if not by.has(m.id):
			by[m.id] = [] as Array[MaterialData]
			order.append(m.id)
		(by[m.id] as Array[MaterialData]).append(m)
	order.sort_custom(func(a: StringName, b: StringName) -> bool:
		var pa := Science.points_of(by[a][0])
		var pb := Science.points_of(by[b][0])
		return pa < pb if pa != pb else String(a) < String(b))
	_rows.clear()
	for id: StringName in order:
		var items: Array[MaterialData] = by[id]
		var left := items.filter(func(m: MaterialData) -> bool: return not dropped.has(m))
		if left.is_empty():
			continue
		_rows.append({id = id, items = items})
	var n := mini(_rows.size(), MAX_ROWS)
	var h := HEAD + maxi(1, n) * ROW + FOOT
	_holo = Rect2i(TUBE.end.x - HOLO_W, TUBE.position.y - 18 - h, HOLO_W, h)
	if hover >= mini(_rows.size(), MAX_ROWS):
		hover = -1
	for i in _rows.size():
		_rows[i].rect = Rect2i(_holo.position.x + 4, _holo.position.y + HEAD + i * ROW, HOLO_W - 8, ROW) if i < MAX_ROWS else Rect2i()


func row_at(p: Vector2) -> int:
	for i in mini(_rows.size(), MAX_ROWS):
		if Rect2(_rows[i].rect).has_point(p):
			return i
	return -1


func _gui_input(e: InputEvent) -> void:
	if not visible:
		return
	var mm := e as InputEventMouseMotion
	if mm != null:
		var at := row_at(mm.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if at >= 0 else Control.CURSOR_ARROW
		if at != hover:
			hover = at
			queue_redraw()
			lit_changed.emit()
		accept_event()
		return
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var at2 := row_at(mb.position)
		if at2 >= 0:
			drop(at2)
		elif not Rect2(_holo).has_point(mb.position) and not Rect2(TUBE).grow(4).has_point(mb.position):
			cancel()


func _process(delta: float) -> void:
	if visible:
		_age += delta
		if _age < HoloTag.OPEN + 0.1:
			queue_redraw()


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	paint(self)


## The tube and the hologram onto `ci`; with `light`, only what glows.
func paint(ci: CanvasItem) -> void:
	if not visible:
		return
	_tube(ci)
	if not light:
		_hologram(ci)
	else:
		# (the page's words under the hologram glow in the light pass too: black there, no bloom)
		ci.draw_rect(Rect2(_holo), Color.BLACK)


## THE PHOSPHOR TUBE: glass with rounded ends, lit in each dropped material's grade colour, a
## dithered ghost for the hovered one, a tick a point when the bill is short enough to count.
func _tube(ci: CanvasItem) -> void:
	var r := TUBE
	var inner := Rect2i(r.position.x + 3, r.position.y + 3, r.size.x - 6, r.size.y - 6)
	if not light:
		ci.draw_rect(Rect2(r.grow(3)), BG)
		_capsule(ci, r, LabBoard.mixc(BG, GLASS_EDGE, 0.55))
		ci.draw_rect(Rect2(inner), LabBoard.mixc(BG, OWN, 0.08))
	var px_per := float(inner.size.x) / float(need)
	var x := float(inner.position.x)
	for m in dropped:
		var w := float(Science.paid([m], need, whole)) * px_per
		var x1 := minf(x + w, float(inner.end.x))
		if x1 > x:
			ci.draw_rect(Rect2(roundf(x), inner.position.y, roundf(x1) - roundf(x), inner.size.y), MaterialArt.ink(m.tier))
			ci.draw_rect(Rect2(roundf(x), inner.position.y, roundf(x1) - roundf(x), 1), LabBoard.mixc(MaterialArt.ink(m.tier), Color.WHITE, 0.5))
		x = x1
	var g := mini(ghost(), need)
	if g > filled() and hover >= 0 and _next_of(hover) != null:
		var gx0 := int(x)
		var gx1 := int(minf(float(inner.end.x), float(inner.position.x) + float(g) * px_per))
		var gc := MaterialArt.ink(_next_of(hover).tier)
		for yy in range(inner.position.y, inner.end.y):
			for xx in range(gx0, gx1):
				if (xx + yy) % 2 == 0:
					ci.draw_rect(Rect2(xx, yy, 1, 1), Color(gc, 0.7))
	if need <= 60 and not light:
		for k in range(1, need):
			var tx := inner.position.x + roundi(float(k) * px_per)
			ci.draw_rect(Rect2(tx, inner.end.y - 2, 1, 2), LabBoard.mixc(BG, ICE, 0.35))
	if light:
		return
	# the bill: what it pays for, how full, and the warning
	var head := "%s  %d OF %d %s" % [label, filled(), need, Science.WORD]
	LabBoard.text_at(ci, r.position.x, r.position.y - 9, head, HOT)
	if over() > 0:
		var ow := "+%d OVER" % over()
		LabBoard.text_at(ci, r.end.x - LabBoard.tw(ow), r.position.y - 9, ow, BAD)
	elif whole and hover >= 0 and ghost() > filled() and _next_of(hover).tier == &"artifact":
		var aw := "PAYS IT ALL"
		LabBoard.text_at(ci, r.end.x - LabBoard.tw(aw), r.position.y - 9, aw, OWN)


## A 1 px capsule outline round `r`: straight sides, ends cut round.
func _capsule(ci: CanvasItem, r: Rect2i, c: Color) -> void:
	ci.draw_rect(Rect2(r.position.x + 3, r.position.y, r.size.x - 6, 1), c)
	ci.draw_rect(Rect2(r.position.x + 3, r.end.y - 1, r.size.x - 6, 1), c)
	for x0: int in [r.position.x, r.end.x - 1]:
		ci.draw_rect(Rect2(x0, r.position.y + 3, 1, r.size.y - 6), c)
	for p: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		ci.draw_rect(Rect2(r.position.x + p.x, r.position.y + p.y, 1, 1), c)
		ci.draw_rect(Rect2(r.end.x - 1 - p.x, r.position.y + p.y, 1, 1), c)
		ci.draw_rect(Rect2(r.position.x + p.x, r.end.y - 1 - p.y, 1, 1), c)
		ci.draw_rect(Rect2(r.end.x - 1 - p.x, r.end.y - 1 - p.y, 1, 1), c)


## THE HOLD AS A HOLOGRAM: HoloTag's box, its arrow at the tube, a row a kind of material.
func _hologram(ci: CanvasItem) -> void:
	# (the page under it hidden: a hologram over words read as both at once)
	ci.draw_rect(Rect2(_holo), BG)
	HoloTag.draw_tag(ci, Rect2(_holo), [], 1.0, 1, _age)
	var x0 := _holo.position.x + 8
	LabBoard.text_at(ci, x0, _holo.position.y + 6, "YOUR HOLD", HoloTag.EDGE)
	var pw := LabBoard.tw(Science.WORD)
	LabBoard.text_at(ci, _holo.end.x - 8 - pw, _holo.position.y + 6, Science.WORD, CHILL)
	if _rows.is_empty():
		LabBoard.text_at(ci, x0, _holo.position.y + HEAD + 4, "NO MATERIALS LEFT.", CHILL)
	for i in mini(_rows.size(), MAX_ROWS):
		var row: Dictionary = _rows[i]
		var rr: Rect2i = row.rect
		var m: MaterialData = _next_of(i)
		if m == null:
			continue
		if i == hover:
			ci.draw_rect(Rect2(rr), Color(HoloTag.EDGE, 0.14))
		MaterialArt.draw_icon(ci, Vector2(rr.position.x, rr.position.y + 1), m.source, m.tier)
		var left := (row.items as Array).filter(func(q: MaterialData) -> bool: return not dropped.has(q)).size()
		var nm := m.name.to_upper()
		# (the words on the cell's middle, as the result box sets its rows by its container)
		var ty := rr.position.y + (ROW >> 1) - 3
		LabBoard.text_at(ci, rr.position.x + MaterialArt.W + 6, ty, nm, MaterialArt.ink(m.tier))
		if left > 1:
			LabBoard.text_at(ci, rr.position.x + MaterialArt.W + 10 + LabBoard.tw(nm), ty, "X%d" % left, CHILL)
		var pts := "ALL" if whole and m.tier == &"artifact" else str(Science.points_of(m))
		LabBoard.text_at(ci, rr.end.x - 4 - LabBoard.tw(pts), ty, pts, ICE)
	if _rows.size() > MAX_ROWS:
		LabBoard.text_at(ci, x0, _holo.end.y - FOOT + 4, "AND %d MORE" % (_rows.size() - MAX_ROWS), CHILL)
	else:
		LabBoard.text_at(ci, x0, _holo.end.y - FOOT + 4, "CLICK ONE TO DROP IT IN.", CHILL)
