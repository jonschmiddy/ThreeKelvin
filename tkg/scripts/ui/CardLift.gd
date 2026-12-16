class_name CardLift
extends Control

## A card pointed at in a grid of cards rises out of it, framed, its readout beside it: the CARDS page's lift, shared
## with the deck's popup (`DeckPopup`). An overlay over the grid, deaf to the mouse, or hovering the copy would count
## as leaving the card. Why: docs/why/CardGalleryScreen.md#lift-not-zoom

## The lift is enough that the row visibly has a gap; a 2 or 3 px nudge reads as a rendering wobble.
const LIFT := 18.0

var _hot: CardView = null
## The risen copy of `_hot`: a picture, deaf to the mouse, its words lit from `_hot`'s motions.
var _pop: CardView = null


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `v` rises when pointed at; it alone hears the pointer, for itself and for its risen copy.
func watch(v: CardView) -> void:
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.hovered.connect(_on_hover)
	v.gui_input.connect(_on_card_input.bind(v))


## The risen copy, for the harnesses.
func risen() -> CardView:
	return _pop if is_instance_valid(_pop) and _pop.is_inside_tree() else null


func clear() -> void:
	if _hot != null and is_instance_valid(_hot):
		_hot.modulate.a = 1.0
	_hot = null
	_pop = null
	Widgets.clear(self)


func _on_hover(v: CardView, entered: bool) -> void:
	if not entered:
		# Only the card owning the pop may dismiss it:
		# exited fires after entered between adjacent cards.
		if _hot == v:
			clear()
		return
	# A second enter for the card already up keeps its copy: a rebuild restarts the rise.
	# Why: docs/why/CardGalleryScreen.md#deaf-copy
	if _hot == v and is_instance_valid(_pop) and _pop.is_inside_tree():
		return
	if _hot != null and _hot != v and is_instance_valid(_hot):
		_hot.modulate.a = 1.0
	# The hand's card-hover sound, here too (Jon asked), once per card raised.
	if _hot != v:
		Audio.play(&"card_hover", 0.08, 45)
	_hot = v
	Widgets.clear(self)
	# The grid card goes invisible by alpha, not `visible`,
	# which would close the gap the lift opened.
	v.modulate.a = 0.0

	# Only two card scales exist, frozen apart, and between them softens the 8px font. Doubling
	# swallowed a third of the screen, so the card rises instead, at no cost in resolution.
	# Why: docs/why/CardGalleryScreen.md#lift-not-zoom
	var rest := v.global_position - global_position
	# Never above the top edge: a card on the first visible row still has to
	# have somewhere to rise to.
	var pos := Vector2(rest.x, maxf(2.0, rest.y - LIFT))

	# Frame and card ride in one wrapper so one tween moves both and dies with them.
	var wrap := Control.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.position = rest
	add_child(wrap)

	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel",
		UITheme.flat(Color(0, 0, 0, 0), UITheme.FLARE, 0, 0, 0))
	frame.position = Vector2(-2, -2)
	frame.size = Vector2(CardView.CARD_W + 4, CardView.CARD_H + 4)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(frame)

	# Deaf, words and all: a copy that took the mouse over its words left the card under it,
	# which cleared the copy and raised it again, once a motion. Why: docs/why/CardGalleryScreen.md#deaf-copy
	var pop := CardView.new()
	pop.setup(v.card, true, 1)
	pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(pop)
	_pop = pop

	# Rises from the card's own spot, as a card blinking
	# into a higher place reads as a second card.
	var tw := wrap.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(wrap, "position", pos, 0.14)

	# The readout opens right, or left if no room:
	# a panel off the edge loses the part you hovered for.
	var info := Widgets.card_readout(v.card)
	add_child(info)
	var iw := info.custom_minimum_size.x
	var ix := pos.x + CardView.CARD_W + 6
	if ix + iw > size.x - 2.0:
		ix = pos.x - iw - 6.0
	info.position = Vector2(maxf(2.0, ix), pos.y)
	# Fades rather than slides. Two things travelling on different vectors reads
	# as two events; the card moves, the readout simply arrives with it.
	info.modulate.a = 0.0
	var it := info.create_tween()
	it.tween_property(info, "modulate:a", 1.0, 0.12)

	# The panel's height is only known after layout, so it is clamped a frame later;
	# a flat 200px guess ran off the bottom for wordier cards.
	# Why: docs/why/CardGalleryScreen.md#readout-clamp
	await get_tree().process_frame
	if is_instance_valid(info):
		info.position.y = clampf(pos.y, 2.0,
			maxf(2.0, size.y - info.size.y - 2.0))


## The pointer over the grid card lights the word on its copy, where the eye is: the copy
## stands LIFT above it, so the motion is moved onto the copy's own coordinates.
func _on_card_input(e: InputEvent, v: CardView) -> void:
	var mm := e as InputEventMouseMotion
	if mm == null or v != _hot or not is_instance_valid(_pop):
		return
	_pop.point_at(_pop.get_global_transform().affine_inverse() * (v.get_global_transform() * mm.position))
