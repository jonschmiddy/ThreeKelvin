class_name GivePicker
extends Control

## How much: 10, 50 or all, after a CREDITS or SCRAP figure is dropped on a partner's ship
## (Jon, Dec 1). The drop chose who; a click here is the give. A click off it, or Esc, gives nothing.
## Built once per drop and never rebuilt while open, so a click always lands.
## Why: docs/why/PartyScreen.md#giving

## The amounts offered; ALL is whatever you have.
const STEPS: Array[int] = [10, 50]

signal chose(amount: int)

var _card: PanelContainer


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


## Open by `at` (this control's own coordinates), for `have` of a purse called `what` going to `who`.
func open(at: Vector2, what: String, have: int, who: String) -> void:
	if _card != null:
		_card.queue_free()
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel",
		UITheme.flat(Color(UITheme.PANEL, 0.97), UITheme.MARK, 0, 6, 8))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_card.add_child(col)
	col.add_child(UITheme.body("%s TO %s" % [what, who.to_upper()], UITheme.COLD, UITheme.FS_SMALL))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	col.add_child(row)
	for n in STEPS:
		var b := Widgets.button(str(n), _pick.bind(n))
		b.disabled = have < n
		row.add_child(b)
	row.add_child(Widgets.button("ALL", _pick.bind(have)))
	add_child(_card)
	visible = true
	# Placed once it has a size: by the drop, held inside the screen.
	_card.reset_size()
	var sz := _card.get_combined_minimum_size()
	_card.position = Vector2(
		clampf(at.x - sz.x * 0.5, 4.0, maxf(4.0, size.x - sz.x - 4.0)),
		clampf(at.y - sz.y - 6.0, 4.0, maxf(4.0, size.y - sz.y - 4.0)))


func close() -> void:
	visible = false
	if _card != null:
		_card.queue_free()
		_card = null


func is_open() -> bool:
	return visible


func _pick(n: int) -> void:
	close()
	chose.emit(n)


func _gui_input(e: InputEvent) -> void:
	# Off the card is no.
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed:
		accept_event()
		close()


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
