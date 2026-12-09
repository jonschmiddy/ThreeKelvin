class_name DeckStrip
extends Control

## A deck laid out over the screen, every card at the hand's size, fanned across `area` (the yard's
## floor, your ship's picture), shown while its `DeckStack` is pointed at. Built when it is first shown
## after its cards change. Why: docs/why/ChassisSelect.md#what-a-ship-comes-with

## The step between cards where there is room, px; closer where there is not.
const STEP := 84
## Where the cards lie, in the strip's parent's space: centred across it, from its top.
var area := Rect2(0, 236, 960, CardView.CARD_H):
	set(v):
		if v != area:
			area = v
			_dirty = true
var _cards: Array[CardData] = []
var _dirty := true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## The cards to spread; laid out again the next time it shows.
func set_cards(cards: Array[CardData]) -> void:
	_cards = cards
	_dirty = true
	if visible:
		_lay()


func show_deck(on: bool) -> void:
	if on and _dirty:
		_lay()
	visible = on


## How many cards it holds (the harnesses).
func count() -> int:
	return _cards.size()


func _lay() -> void:
	_dirty = false
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var k := _cards.size()
	if k == 0:
		return
	var step := float(STEP)
	if k > 1:
		step = minf(step, floorf((area.size.x - CardView.CARD_W) / float(k - 1)))
	var x0 := area.position.x + roundf((area.size.x - (CardView.CARD_W + step * (k - 1))) / 2.0)
	for i in k:
		var cv := CardView.new()
		cv.setup(_cards[i], true, 1)
		cv.position = Vector2(x0 + i * step, area.position.y)
		add_child(cv)
		_ignore(cv)


static func _ignore(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignore(c)
