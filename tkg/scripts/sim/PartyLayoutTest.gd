extends Node

## Box-tests the PARTY screen's six equal panels (Jon, Dec 2): 1 to 6 partners, every hold from
## 4 x 2 to 6 x 6, here or lost; the panels tile without overlap and nothing on a card overlaps.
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


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	for area_size in AREAS:
		var area := Rect2(Vector2.ZERO, area_size)
		var g := PartyScreen.best_grid(area_size)
		var rects := PartyScreen.panel_rects(area)
		print("  %s: a %dx%d grid of %s panels" % [area_size, g.x, g.y, rects[0].size])
		_panels(area, rects)
		for n in range(1, PartyScreen.PANELS + 1):
			for i in n:
				for cols in range(4, 7):
					for rows in range(2, 7):
						for nat in SHIPS:
							for lost in [false, true]:
								_card(rects[i].size, cols, rows, lost, nat,
									"%d partners in %s, card %d, hold %dx%d" % [n, area_size, i, cols, rows])
		var other := Vector2i(2, 3) if g == Vector2i(3, 2) else Vector2i(3, 2)
		var mine := _cell_6x6(PartyScreen.grid_rects(area, g.x, g.y)[0].size)
		var theirs := _cell_6x6(PartyScreen.grid_rects(area, other.x, other.y)[0].size)
		h._ok("the %dx%d grid gives a 6x6 hold %.0f px cells, the %dx%d %.0f" % [g.x, g.y, mine, other.x, other.y, theirs],
			mine >= theirs)
	print("  %d cards box-tested; the smallest hold cell was %.0f px" % [_boxes, _worst_cell])
	h._ok("no hold cell under %.0f px at any party size" % MIN_CELL, _worst_cell >= MIN_CELL)
	h.verdict("partylayouttest")
	get_tree().quit(h.code())


## Six panels, all one size, inside the area, none overlapping, covering most of it.
func _panels(area: Rect2, rects: Array[Rect2]) -> void:
	h._ok("%d panels in %s" % [rects.size(), area.size], rects.size() == PartyScreen.PANELS)
	var used := 0.0
	for i in rects.size():
		var a := rects[i]
		used += a.get_area()
		if a.size != rects[0].size:
			h._fail("panel %d is %s, not %s" % [i, a.size, rects[0].size])
		if not area.grow(0.5).encloses(a):
			h._fail("panel %d %s outside %s" % [i, a, area])
		for j in range(i + 1, rects.size()):
			if a.grow(-0.5).intersects(rects[j].grow(-0.5)):
				h._fail("panels %d and %d overlap in %s" % [i, j, area.size])
	if used < area.get_area() * 0.93:
		h._fail("panels cover only %.0f%% of %s" % [100.0 * used / area.get_area(), area.size])


func _cell_6x6(sz: Vector2) -> float:
	var p := PartyCard.plan(sz, 6, 6, false, PartyScreen.WIDEST_SHIP)
	return p["cell"].size.x if p.has("cell") else 0.0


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
