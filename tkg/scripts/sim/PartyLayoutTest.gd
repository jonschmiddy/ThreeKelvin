extends Node

## Box-tests the PARTY screen's cards (Jon, Dec 2: no empty space; holds from 4 x 2 to 6 x 6):
## every party size and mix, every hold, the cards tile the area and nothing on a card overlaps.
## Headless: `-- sheet=PartyLayoutTest`.
## Why: docs/why/PartyCard.md#card-plan

var h := Harness.new()
var _boxes := 0
var _worst_cell := 999.0

## The cards' area at the game's 960 x 540, and a smaller one for margin.
const AREAS: Array[Vector2] = [Vector2(680, 484), Vector2(600, 430)]
## Ships' drawn sizes at 1x: a light, a medium and the widest heavy.
const SHIPS: Array[Vector2] = [Vector2(150, 60), Vector2(210, 80), Vector2(290, 118)]
const MIN_CELL := 6.0
const W := PartyScreen.WEIGHT_HERE
const A := PartyScreen.WEIGHT_AWAY
const L := PartyScreen.WEIGHT_LOST


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	var mixes: Array = [
		[W], [A], [L],
		[W, W], [W, A], [A, L], [W, L],
		[W, W, W, W, W], [W, W, A, A, L], [W, A, A, L, L], [A, A, A, A, L],
		[W, W, W, W, W, W, W], [W, W, W, A, A, L, L], [W, A, A, A, A, A, L], [A, A, A, L, L, L, L],
	]
	for area_size in AREAS:
		for mix: Array in mixes:
			var weights: Array[float] = []
			weights.assign(mix)
			_one(Rect2(Vector2.ZERO, area_size), weights)
	print("  %d cards box-tested; the smallest hold cell was %.0f px" % [_boxes, _worst_cell])
	h._ok("no hold cell under %.0f px at any party size" % MIN_CELL, _worst_cell >= MIN_CELL)
	# A lost ship never gets the big card
	var two: Array[float] = [W, L]
	var r := PartyScreen.card_rects(Rect2(Vector2.ZERO, AREAS[0]), two)
	h._ok("with one here and one lost, the lost card is the smaller (%s vs %s)" % [r[1].size, r[0].size],
		r[1].get_area() < r[0].get_area())
	var one: Array[float] = [W]
	h._ok("one partner fills the whole area", PartyScreen.card_rects(Rect2(Vector2.ZERO, AREAS[0]), one)[0].size == AREAS[0])
	h.verdict("partylayouttest")
	get_tree().quit(h.code())


func _one(area: Rect2, weights: Array[float]) -> void:
	var rects := PartyScreen.card_rects(area, weights)
	var tag := "%s in %s" % [weights, area.size]
	if not h._ok("%d cards for %d partners (%s)" % [rects.size(), weights.size(), tag], rects.size() == weights.size()):
		return
	var used := 0.0
	for i in rects.size():
		var a := rects[i]
		used += a.get_area()
		if not area.grow(0.5).encloses(a) or a.size.x <= 0.0 or a.size.y <= 0.0:
			h._fail("card %d %s outside %s (%s)" % [i, a, area, tag])
		for j in range(i + 1, rects.size()):
			if a.grow(-0.5).intersects(rects[j].grow(-0.5)):
				h._fail("cards %d and %d overlap (%s)" % [i, j, tag])
	# Filled: the gaps between cards are all that is not a card.
	if used < area.get_area() * 0.93:
		h._fail("cards cover only %.0f%% of the area (%s)" % [100.0 * used / area.get_area(), tag])
	for i in rects.size():
		var lost := weights[i] <= L
		for cols in range(4, 7):
			for rows in range(2, 7):
				for nat in SHIPS:
					_card(rects[i].size, cols, rows, lost, nat, "%s card %d hold %dx%d" % [tag, i, cols, rows])


func _card(sz: Vector2, cols: int, rows: int, lost: bool, nat: Vector2, tag: String) -> void:
	_boxes += 1
	var p := PartyCard.plan(sz, cols, rows, lost, nat)
	var card := Rect2(Vector2.ZERO, sz)
	var names: Array[String] = []
	for k: String in p:
		if k == "cell":
			continue
		names.append(k)
		if not card.grow(0.5).encloses(p[k]):
			h._fail("%s: %s %s leaves the card %s" % [tag, k, p[k], sz])
	for i in names.size():
		for j in range(i + 1, names.size()):
			var a: Rect2 = p[names[i]]
			var b: Rect2 = p[names[j]]
			if a.size.x > 0.0 and b.size.x > 0.0 and a.grow(-0.5).intersects(b.grow(-0.5)):
				h._fail("%s: %s and %s overlap (%s, %s)" % [tag, names[i], names[j], a, b])
	if p.has("hold"):
		var cell: float = p["cell"].size.x
		_worst_cell = minf(_worst_cell, cell)
		if not is_equal_approx(p["hold"].size.x, cols * cell) or not is_equal_approx(p["hold"].size.y, rows * cell):
			h._fail("%s: the hold is not %dx%d whole cells" % [tag, cols, rows])
	elif not lost and sz.y > 120.0:
		h._fail("%s: no room for the hold on a card %s" % [tag, sz])
