class_name DeckStack
extends Control

## The deck as a small stack of card backs in its manufacturer's colours; pointing at it spreads it
## (`DeckStrip`). The yard's, by LAUNCH (`YardInfo`), with its count under it; your ship's, in its panel's deck
## block (`CutawayView`), `small` or full, no count of its own: the lines beside it count the cards.
## Why: docs/why/ChassisSelect.md#what-a-ship-comes-with

## Backs for a hull no manufacturer built.
const PLAIN_FIELD := Color8(30, 38, 50)

var manufacturer: ManufacturerData = null
var n := 10
## Three backs of 14x20 and no count or emblem, to sit in a 22 px row.
var small := false:
	set(v):
		small = v
		_size()
		queue_redraw()


## The "N CARDS" line under the full stack; off where a line beside it counts them (your ship's deck block).
var count := true:
	set(v):
		count = v
		_size()
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_size()


func _size() -> void:
	size = Vector2(24, 22) if small else Vector2(44, 52 if count else 41)
	custom_minimum_size = size


func _draw() -> void:
	var field := manufacturer.field if manufacturer != null else PLAIN_FIELD
	var ink := manufacturer.colour if manufacturer != null else UITheme.COLD
	for i in 3:
		var r := Rect2(1 + i * 4, 2 - i, 14, 20) if small else Rect2(4 + i * 5, 2 + (2 - i) * 2, 24, 34)
		draw_rect(r, Color8(22, 26, 34), true)
		draw_rect(r.grow(-1), field.darkened(0.3), true)
		draw_rect(r, ink.darkened(0.2), false, 1.0)
	if small:
		return
	if manufacturer != null:
		CardView.draw_emblem(self, manufacturer.id, Vector2(26.5, 21.5), 1.0, manufacturer.colour, manufacturer.field)
	if not count:
		return
	draw_string(UITheme.pixel_font(), Vector2(0, 50), "%d CARDS" % n, HORIZONTAL_ALIGNMENT_LEFT, -1,
		UITheme.FS_SMALL, YardBand.MINT)
