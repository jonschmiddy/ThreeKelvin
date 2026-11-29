class_name MaterialIcon
extends ItemIcon

## Not a variant of ModuleIcon: a material has no hull form to echo, so it draws a container.
## Same flat rectangles and 40px cell as module icons, so a packed hold reads as one surface.
## Why: docs/why/MaterialIcon.md#material-icon

var item: MaterialData = null

## The same number the box was sized with: a mismatch put a 3x box around a 2x sprite
## on the module gallery.
## Why: docs/why/MaterialIcon.md#plate-scale
var plate_scale: float = ModuleIcon.HOLD_K

func setup(m: MaterialData, from: StringName) -> void:
	item = m
	origin = from
	# `Widgets.tip` wraps, as Godot does not and a raw paragraph becomes a banner.
	# Name, tier and source one a line, then its one line (Jon, Nov 18).
	# Why: docs/why/MaterialIcon.md#tooltip
	tooltip_text = tip_text(m)
	queue_redraw()


## One place for the tooltip words, as the cutaway's card must say the same thing.
static func tip_text(m: MaterialData) -> String:
	return Widgets.tip("%s\n%s\n%s\n\n%s" % [m.name.to_upper(), String(m.tier).to_upper(),
		String(m.source).to_upper(), m.text])


## The tag's lines, as `tip_text` reads: TagLayer would drop the caps head as a title.
## Why: docs/why/TagLayer.md#lines-as-written
func tag_lines() -> Array[Array]:
	var out: Array[Array] = []
	for l in tip_text(item).split("\n"):
		out.append([l, UITheme.ICE])
	return out


## A non-module hold item as a control for the cutaway's card,
## tagged with the item as `ModuleIcon.tip_for` does.
static func tip_for(m: HoldItem) -> Control:
	var l := Label.new()
	l.theme_type_variation = &"TooltipLabel"
	if m is MaterialData:
		l.text = tip_text(m as MaterialData)
	elif m is CreditChit:
		l.text = ChitIcon.tip_text(m as CreditChit)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta(&"item", m)
	return l


func held_item() -> HoldItem:
	return item


func _ghost() -> Control:
	var g := MaterialIcon.new()
	g.setup(item, origin)
	return ItemIcon.wrap_ghost(g, global_position)


func _draw() -> void:
	if item == null:
		return
	# Art when there is art, the crate underneath, decided in this one place or two would drift.
	# Only the ARTIFACT tier gets a picture, stood on end when turned.
	# Why: docs/why/MaterialIcon.md#art-or-crate
	if item.sprite != null:
		ModuleIcon.draw_sprite(self, item.sprite,
			Rect2(Vector2.ZERO, size), false, plate_scale,
			ModuleIcon.sprite_turn(item.sprite, item.footprint()))
		return
	# THE SOURCE'S LINE ICON in the grade's tray, one a cell (Jon, Nov 29, "1A Everywhere").
	# Why: docs/why/MaterialIcon.md#line-icons
	MaterialArt.draw_cells(self, Rect2(Vector2.ZERO, size), item.source, item.tier, item.footprint())
