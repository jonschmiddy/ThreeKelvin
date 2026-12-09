class_name EndTurnButton
extends Button

## END TURN, a node of its own for its hover's table of costs (`_make_custom_tooltip`), as
## `PerkBox` is. Why: docs/why/SectorScreen.md#hand-layout

## What ending the turn costs, cause by cause (`Combat.end_turn_costs`), set with the words.
## Empty, the hover is the plain `SectorScreen.END_TIP` text.
var costs: Array[Combat.EndCost] = []
## The only-move look LIT (`SectorScreen.EndLook`): the stall cue's mark round the button, at
## this strength (0 none). Drawn just outside it, so the words keep their plate.
var cue := 0.0:
	set(v):
		if not is_equal_approx(v, cue):
			cue = v
			queue_redraw()


func _draw() -> void:
	if cue <= 0.0:
		return
	var px := float(UITheme.MARK_PX)
	MarkOutline.draw_rect_mark(self, Rect2(-Vector2(px, px), size + Vector2(px, px) * 2.0), px, Color(UITheme.MARK, cue))


## Godot asks for a tooltip only when `tooltip_text` is set, so the text is trigger and fallback.
func _make_custom_tooltip(_for_text: String) -> Object:
	return null if costs.is_empty() else table(costs)


## THE HOVER (Jon, Dec 8): END TURN, a row per cause, its name then its amount with the signs in
## one column, then END_TIP's sentence, in the perk hover's look (`Widgets.perk_readout`: no
## plate of its own, TagLayer gives it the tag's). Its amounts sum to the button's
## (`SectorScreen.end_words`), both from the same rows.
static func table(rows: Array[Combat.EndCost]) -> VBoxContainer:
	var parts := SectorScreen.END_TIP.split("\n\n", true, 1)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_line(parts[0], UITheme.COLD))
	box.add_child(UITheme.hsep())
	var grid := GridContainer.new()
	grid.name = "Costs"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 1)
	for r in rows:
		grid.add_child(_line(r.what, UITheme.COLD))
		grid.add_child(_line(amount(r), UITheme.ICE))
	box.add_child(grid)
	box.add_child(UITheme.hsep())
	box.add_child(_line(Widgets.tip(parts[1]), UITheme.COLD))
	return box


## A row's amount, in the button's words: "-2 HULL", "+1 HEAT".
static func amount(r: Combat.EndCost) -> String:
	return "-%d HULL" % r.hull if r.hull > 0 else "+%d HEAT" % r.heat


static func _line(text: String, ink: Color) -> Label:
	var l := UITheme.body(text, ink, UITheme.FS_SMALL)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
