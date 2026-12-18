class_name DeckPopup
extends Control

## THE DECK, CLICKED (Jon, Dec 16: "When you click the deck... it just fans the cards and you can't scrub through
## them. Can we open a popup instead?"): every card in a deck at the hand's size, in a dimmed popup you scroll, a
## card pointed at risen with its readout as on the CARDS page. Your ship's refit view and the shipyard's ship info.
## Why: docs/why/DeckPopup.md#the-deck-popup

signal closed

## Cards across, as the fight's piles list theirs (`SectorScreen.PILE_COLS`).
const COLS := 7
const GAP := 4
## What the popup leaves clear of its host's top and bottom.
const EDGE := 12
## The popup's height round its cards: the heading, the rule, the gaps and the case's padding.
const CHROME := 72

var _scroll: ScrollContainer
var _lift: CardLift
var _count: Label
var _bad: Label = null


## Opens over `host` (the screen it is drawn on) with `cards`, closing any other deck popup there first.
static func open(host: Control, cards: Array[CardData]) -> DeckPopup:
	for c in host.get_children():
		if c is DeckPopup:
			(c as DeckPopup).close()
	var p := DeckPopup.new()
	host.add_child(p)
	p._build(cards, host.size.y)
	return p


func _build(cards: Array[CardData], room: float) -> void:
	name = "DeckPopup"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the dim eats the pointer, so nothing under it is clicked through; a click on it closes the popup
	var mid := Widgets.prompt(self, close)
	_lift = CardLift.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(UITheme.body("DECK", UITheme.ICE, UITheme.FS_HEAD))
	_count = UITheme.body("%d CARDS" % cards.size(), UITheme.COLD, UITheme.FS_SMALL)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_count)
	# (the malfunctions in it, counted in red: they sit last in the grid, after the parts' cards)
	var bad := cards.filter(func(c: CardData) -> bool: return c.unplayable).size()
	if bad > 0:
		_bad = UITheme.body("%d MALFUNCTION%s" % [bad, "" if bad == 1 else "S"], UITheme.LEAVE, UITheme.FS_SMALL)
		_bad.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(_bad)
	var pad := Control.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(pad)
	head.add_child(Widgets.button("CLOSE", close))
	col.add_child(head)
	col.add_child(UITheme.hsep())
	col.add_child(_grid(cards, room))
	var case := Widgets.panel_with(Widgets.pad(col, 14, 12))
	# the case stops the press, so only the dim round it closes the popup
	case.mouse_filter = Control.MOUSE_FILTER_STOP
	mid.add_child(case)
	# over the case: a risen card may stand past its edge
	add_child(_lift)


## The cards in rows of `COLS`, as tall as fits in `room` (the host's height), scrolled past that.
func _grid(cards: Array[CardData], room: float) -> ScrollContainer:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", GAP)
	flow.add_theme_constant_override("v_separation", GAP)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.custom_minimum_size = Vector2(COLS * (CardView.CARD_W + GAP) - GAP, 0)
	_scroll.add_child(flow)
	for c in cards:
		var v := CardView.new()
		v.setup(c, true, 1)
		_lift.watch(v)
		flow.add_child(v)
	var rows := maxi(1, ceili(float(cards.size()) / COLS))
	var tall := rows * (CardView.CARD_H + GAP) - GAP
	_scroll.custom_minimum_size = Vector2(0, minf(tall, maxf(CardView.CARD_H, room - 2.0 * EDGE - CHROME)))
	# a card risen where the grid was is wrong once it scrolls
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _lift.clear())
	return _scroll


## Esc closes the popup, not the screen under it.
func _input(e: InputEvent) -> void:
	var key := e as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if is_queued_for_deletion():
		return
	_lift.clear()
	queue_free()
	closed.emit()


## The scroll, the lift and the count line (the harnesses).
func scroller() -> ScrollContainer:
	return _scroll


func lift() -> CardLift:
	return _lift


func count_line() -> String:
	return _count.text if _bad == null else "%s · %s" % [_count.text, _bad.text]
