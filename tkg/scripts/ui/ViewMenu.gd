class_name ViewMenu
extends Button

## ONE VIEW BUTTON (Jon, Nov 28, 5B): the map's and the chart's switches and their key in one
## drop-down off the toolbar, instead of a row of switches and a key along the foot. Dev mode's
## extra buttons go in the same drop-down. Why: docs/why/ViewMenu.md#one-view-button

const WIDTH := 64.0
## The drop-down's width; its rows are its own.
const DROP_W := 168.0

## The drop-down, shown under the button while open. Built once: a rebuilt button eats clicks.
var drop: PanelContainer
var _col: VBoxContainer
var _section := 0


func _init() -> void:
	text = "VIEW"
	name = "View"
	toggle_mode = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(WIDTH, 14)
	pressed.connect(Audio.click)
	mouse_entered.connect(Audio.hover)
	pressed.connect(func() -> void: set_open(not is_open()))
	drop = PanelContainer.new()
	drop.name = "ViewDrop"
	drop.top_level = true
	drop.z_index = 40
	drop.visible = false
	drop.mouse_filter = Control.MOUSE_FILTER_STOP
	drop.add_theme_stylebox_override("panel", UITheme.bevel(UITheme.PANEL, 6, 8))
	drop.custom_minimum_size = Vector2(DROP_W, 0)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 2)
	drop.add_child(_col)
	add_child(drop)


func is_open() -> bool:
	return drop.visible


func set_open(on: bool) -> void:
	drop.visible = on
	if on:
		_place()
	_paint()


## A switch in the drop-down: the screen keeps the button and paints it as before.
func add_switch(b: Button) -> Button:
	_start_section()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, UITheme.empty())
	b.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
	b.add_theme_color_override("font_hover_color", UITheme.ICE)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 14)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.add_child(b)
	return b


## A key row: a glyph and its word, nothing pressable about it.
func add_key(item: Control) -> void:
	_start_section()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(item)


## A dev-only button, under its own rule.
func add_dev(b: Button) -> Button:
	_start_section()
	_col.add_child(b)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


## A rule between groups: switches, key, dev.
func rule() -> void:
	_section += 1


var _ruled := 0

func _start_section() -> void:
	if _ruled < _section and _col.get_child_count() > 0:
		var gap := UITheme.hsep()
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_col.add_child(gap)
	_ruled = _section


## Under the button, its right edge on the button's.
func _place() -> void:
	drop.reset_size()
	var r := get_global_rect()
	var sz := drop.get_combined_minimum_size()
	drop.size = sz
	drop.global_position = Vector2(roundf(r.end.x - sz.x), roundf(r.end.y + 3.0))


## Lit while open, as a tab is while its page is up.
func _paint() -> void:
	if is_open():
		add_theme_stylebox_override("normal", UITheme.flat(Color("#1d1409"), UITheme.EMBER, 0, 1, 6))
		add_theme_color_override("font_color", UITheme.EMBER)
	else:
		remove_theme_stylebox_override("normal")
		remove_theme_color_override("font_color")


func _process(_d: float) -> void:
	if is_open():
		if not is_visible_in_tree():
			set_open(false)
		else:
			_place()


## A press anywhere but the button or the drop-down shuts it; so does Esc.
func _input(e: InputEvent) -> void:
	if not is_open():
		return
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed:
		var p := mb.position
		if not drop.get_global_rect().has_point(p) and not get_global_rect().has_point(p):
			set_open(false)
		return
	var k := e as InputEventKey
	if k != null and k.pressed and k.keycode == KEY_ESCAPE:
		set_open(false)
		get_viewport().set_input_as_handled()
