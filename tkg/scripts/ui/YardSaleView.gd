class_name YardSaleView
extends CutawayView

## THE SHIP FOR SALE, OPENED THE WAY YOURS OPENS (Jon's A, Dec 6): your cutaway's push-in onto it, the rest
## broken up, and its panel over the elevator with its numbers against yours, the deal and TAKE IT. The deal TV
## is gone from every hall. Why: docs/why/YardSaleView.md#open-it-like-yours

## How long GONE stands before the camera backs out (s).
const GONE_S := 1.4
## The hold's cell, largest first: an empty grid at 40 like your cutaway's, smaller where a tall hold (and a
## frame with three perks) would push the deal off the panel.
const HOLD_CELLS: Array[int] = [40, 32, 24, 20, 16]
const PRICE := YardBand.LaunchKey.AMBER
## The perk's words wrap at this width: just inside the gauges' own, so they never widen the panel.
const PERK_W := 216.0

var hull: HullData = null
var node: MapGen.MapNode = null
## What TAKE IT does: `StationScreen._on_yard_take`, the TV's own call (claim, pay the net, move).
var buy: Callable
## TAKE IT pressed and its claim not back yet: the option is marked taken either way before the answer.
var taking := false
## The deal as last shown: {ask, trade, price, ok, gone, who}.
var deal: Dictionary = {}
var key: YardBand.LaunchKey
var hold_box: EmptyHold
var _for_sale: Label
var _hold_note: Label
var _vs: Label
var _sale_attrs: AttrBlock
var _mounts_row: HBoxContainer
var _hand: Label
var _perk_box: VBoxContainer
## The sale hull's set chip and its "KORVAN SET · 3" on the COMES WITH IT line; null with no set.
var _set_chip: HudBar.SetChip
var _set_label: Label
var _ask: Label
var _trade_cap: Label
var _trade: Label
var _net: Label
var _short: Label
var _foot: Label
var _gone_timer := false


## Open over `host`, from the yard's own picture of the ship for sale.
static func open_sale(host: Control, src: ShipView, h: HullData, n: MapGen.MapNode, on_buy: Callable) -> YardSaleView:
	var c := YardSaleView.new()
	c._src = src
	c.hull = h
	c.node = n
	c.buy = on_buy
	host.add_child(c)
	c._build()
	return c


## The cutaway's camera and backdrop, the hull for sale in place of yours: no parts, no hold of yours, no patches.
func _build() -> void:
	_build_backdrop()
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_ship = ShipView.new()
	_ship.self_clip = false
	_ship.dark_idle = true
	_ship.setup_preview(hull)
	_stand_layer = StandLayer.new()
	_stage.add_child(_stand_layer)
	_stage.add_child(_ship)
	_ship.zoom(1)
	_build_left()
	_build_panel()
	for s: Signal in [Sig.resources_changed, Sig.map_changed, Sig.party_map_changed, Sig.ship_changed]:
		s.connect(_on_ship_changed)
	_measure.call_deferred()


## The bounds the push-in centres right of the panel: the hull alone.
func _layout(_kk: int, _room: Rect2) -> Rect2:
	var ink := Rect2(_ship.ink_rect())
	ink.position.y -= float(_ship._bob_amp)
	return ink


# --------------------------------------------------------------- the panel

## Name and manufacturer, its hold empty, its gauges against yours, mounts, hand, perk; then the deal and TAKE IT.
func _build_left() -> void:
	_hold_panel = PanelContainer.new()
	_hold_panel.add_theme_stylebox_override("panel", UITheme.flat(Color(UITheme.PANEL, 0.98), UITheme.LINE, 1, 5, 10))
	_hold_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_hold_panel)
	var hc := VBoxContainer.new()
	hc.add_theme_constant_override("separation", 1)
	_hold_panel.add_child(hc)
	var name_row := _row(hc)
	_name = UITheme.body("", UITheme.ICE, UITheme.FS_BODY)
	name_row.add_child(_name)
	_for_sale = _right(name_row, "FOR SALE", UITheme.COLD)
	_class = UITheme.body("", UITheme.CHILL, UITheme.FS_SMALL)
	hc.add_child(_class)
	_hold_note = UITheme.body("", UITheme.COLD, UITheme.FS_SMALL)
	hc.add_child(_hold_note)
	hold_box = EmptyHold.new()
	hc.add_child(hold_box)
	hc.add_child(_rule())
	_vs = UITheme.body("", UITheme.COLD, UITheme.FS_SMALL)
	hc.add_child(_vs)
	_sale_attrs = AttrBlock.new()
	_sale_attrs.custom_minimum_size.x = 196
	hc.add_child(_sale_attrs)
	_mounts_row = _row(hc, 6)
	_hand = UITheme.body("", UITheme.CHILL, UITheme.FS_SMALL)
	hc.add_child(_hand)
	hc.add_child(_rule())
	_perk_box = VBoxContainer.new()
	_perk_box.add_theme_constant_override("separation", 1)
	_perk_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hc.add_child(_perk_box)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hc.add_child(sp)
	_build_deal(hc)


## ASKING, your ship's trade-in and the net, then TAKE IT on the front door's key plate beside BACK.
func _build_deal(hc: VBoxContainer) -> void:
	hc.add_child(_rule())
	var r1 := _row(hc)
	r1.add_child(UITheme.body("ASKING", UITheme.COLD, UITheme.FS_SMALL))
	_ask = _right(r1, "", UITheme.ICE)
	var r2 := _row(hc)
	_trade_cap = UITheme.body("", UITheme.COLD, UITheme.FS_SMALL)
	_trade_cap.clip_text = true
	_trade_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(_trade_cap)
	_trade = _right(r2, "", UITheme.ICE)
	hc.add_child(_gap(6))
	var r3 := _row(hc)
	_net = UITheme.body("", PRICE, UITheme.FS_HEAD)
	r3.add_child(_net)
	_short = _right(r3, "", UITheme.LEAVE)
	_short.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hc.add_child(_gap(6))
	var r4 := _row(hc)
	key = YardBand.LaunchKey.new()
	key.text = "TAKE IT"
	key.custom_minimum_size = Vector2(YardBand.LaunchKey.PLATE_W, YardBand.LaunchKey.PLATE_H + 5)
	key.pressed.connect(_press)
	r4.add_child(key)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r4.add_child(gap)
	var back := Widgets.button("BACK", close)
	back.custom_minimum_size = Vector2(0, 22)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r4.add_child(back)
	hc.add_child(_gap(4))
	_foot = UITheme.body("", UITheme.COLD, UITheme.FS_SMALL)
	hc.add_child(_foot)


func _row(into: Container, sep: int = 4) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", sep)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	into.add_child(r)
	return r


## A word at a row's right end.
func _right(row: HBoxContainer, s: String, c: Color) -> Label:
	var l := UITheme.body(s, c, UITheme.FS_SMALL)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(l)
	return l


## The three ruled gaps between the panel's blocks: 10 px, 4 where a tall hold and three perks need the room.
var _rules: Array[CutawayView.Rule] = []


func _rule() -> CutawayView.Rule:
	var g := _gap(10)
	_rules.append(g)
	return g


func _gap(h: int) -> CutawayView.Rule:
	var g := CutawayView.Rule.new()
	g.gap = h
	return g


## The ship's figures and the deal as they stand now: your credits, your ship's worth, whether it is still here.
func _refresh() -> void:
	if hull == null:
		return
	var mf: ManufacturerData = DB.manufacturers.get(hull.manufacturer)
	var accent: Color = mf.colour if mf != null else UITheme.CHILL
	_name.text = hull.name.to_upper()
	_class.text = "%s · %s · %s" % [mf.name.to_upper() if mf != null else "UNBRANDED SALVAGE",
		HullData.weight_name(hull.weight).to_upper(), hull.tier_letter()]
	_class.add_theme_color_override("font_color", accent)
	_fill_figures(accent)
	_fill_deal()
	_fit_hold()


func _fill_figures(accent: Color) -> void:
	var mine := Run.hull
	var g := hull.hold_grid
	var cells := g.x * g.y
	var yours := Run.hold_grid().x * Run.hold_grid().y
	_hold_note.text = "HOLD · %d · %s" % [cells, "SAME AS YOURS" if cells == yours
		else ("%d %s THAN YOURS" % [absi(cells - yours), "MORE" if cells > yours else "LESS"])]
	_vs.text = "AGAINST %s" % Run.display_name().to_upper()
	var theirs := Run.hull_attributes(hull)
	var base := Run.hull_attributes(mine)
	for i in mini(theirs.size(), base.size()):
		theirs[i]["base"] = int(base[i].value)
		theirs[i]["delta"] = int(theirs[i].value) - int(base[i].value)
	_sale_attrs.setup(theirs, accent)
	Widgets.clear(_mounts_row)
	_mounts_row.add_child(UITheme.body("MOUNTS", UITheme.CHILL, UITheme.FS_SMALL))
	for sl in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
		var d := hull.slots_for(sl) - (mine.slots_for(sl) if mine != null else 0)
		var cell := _row(_mounts_row, 2)
		cell.add_child(UITheme.body("%s %d" % [ModuleData.slot_name(sl).to_upper().substr(0, 3), hull.slots_for(sl)],
			UITheme.ICE, UITheme.FS_SMALL))
		if d != 0:
			cell.add_child(UITheme.body("%+d" % d, UITheme.GOOD if d > 0 else UITheme.LEAVE, UITheme.FS_SMALL))
	var dh := hull.hand_size - (mine.hand_size if mine != null else hull.hand_size)
	_hand.text = "%d CARDS A TURN · %s" % [hull.hand_size, "SAME" if dh == 0 else ("%d MORE" % dh if dh > 0 else "%d LESS" % -dh)]
	_fill_perks()


## The hull's perks, each with where it comes from: they come with the frame and need nothing fitted, which
## Jon read as set bonuses with terms when they stood bare. Why: docs/why/YardSaleView.md#perks-say-where-from
func _fill_perks() -> void:
	Widgets.clear(_perk_box)
	_set_chip = null
	_set_label = null
	var perks: Array[StringName] = []
	for pid in hull.perks():
		if DB.hull_perks.has(pid):
			perks.append(pid)
	var head := _row(_perk_box) if not perks.is_empty() or set_manufacturer(hull) != null else null
	if not perks.is_empty():
		head.add_child(UITheme.body("COMES WITH IT", UITheme.COLD, UITheme.FS_SMALL))
	if head != null:
		_set_tag(head)
	for pid in perks:
		_perk_box.add_child(Widgets.perk_row(hull, pid))
		var tx := UITheme.body(String(DB.hull_perks[pid].text), UITheme.ICE, UITheme.FS_SMALL)
		tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tx.custom_minimum_size.x = PERK_W
		_perk_box.add_child(tx)


## The set chip at the COMES WITH IT line's right end, then "KORVAN SET · 3": the count you would fly with
## after buying, its bonuses on the chip's own hover. On that line so it adds no height (Jon's B2, Dec 6).
## Why: docs/why/YardSaleView.md#the-set-it-keeps
func _set_tag(head: HBoxContainer) -> void:
	var mf := set_manufacturer(hull)
	if mf == null:
		return
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(fill)
	var parts := set_parts_after(hull)
	_set_chip = HudBar.SetChip.new()
	_set_chip.manufacturer = hull.manufacturer
	_set_chip.mark = mf.colour
	_set_chip.field = mf.field
	_set_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	_set_chip.setup(parts + 1, parts)
	# (in a holder as wide as the plate and as tall as the line, its top on the line's: the plate hangs below
	# the line, clear of the rule above it and of the source words below, rather than making the panel taller)
	var holder := Control.new()
	holder.custom_minimum_size.x = HudBar.SetChip.PLATE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(holder)
	holder.add_child(_set_chip)
	_set_label = UITheme.body("%s SET · %d" % [DB.short_name(mf.name).to_upper(), parts + 1],
		UITheme.EMBER if parts + 1 >= 3 else UITheme.COLD, UITheme.FS_SMALL)
	head.add_child(_set_label)


## The hull's manufacturer when it has a set bonus; null for an unbranded frame or a manufacturer with none.
static func set_manufacturer(h: HullData) -> ManufacturerData:
	var mf: ManufacturerData = DB.manufacturers.get(h.manufacturer) if h != null and h.manufacturer != &"" else null
	return mf if mf != null and mf.set3_name != "" else null


## Your fitted parts of `h`'s manufacturer that its mounts can take, slot by slot: the set you would fly after buying
## it and moving them over, the hull itself not counted. Why: docs/why/YardSaleView.md#the-set-it-keeps
static func set_parts_after(h: HullData) -> int:
	var n := 0
	for sl in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
		var have := 0
		for m in Run.installed:
			if m.manufacturer == h.manufacturer and m.slot == sl:
				have += 1
		n += mini(have, h.slots_for(sl))
	return n


## The TV's numbers from the same calls `StationScreen._on_action` pays by: ask less your ship's worth.
func _fill_deal() -> void:
	var gone := node != null and node.taken.has(MapGen.OPTION_SHOP_HULL) and not taking
	var ask := Market.hull_price(node, hull) if node != null else 0
	var trade := Market.hull_bid(node, Run.hull) if node != null else 0
	var price := maxi(0, ask - trade)
	var ok := Run.credits >= price and not gone
	var who := Net.taker_name(node.index, MapGen.OPTION_SHOP_HULL) if gone else ""
	deal = {"ask": ask, "trade": trade, "price": price, "ok": ok, "gone": gone, "who": who}
	_ask.text = "%d" % ask
	_trade_cap.text = Run.display_name().to_upper()
	_trade.text = "-%d" % trade
	_net.text = "%d CR" % price
	_net.add_theme_color_override("font_color", UITheme.QUOTE if gone else (PRICE if ok else UITheme.LEAVE))
	_short.text = "GONE" if gone else ("" if ok else "SHORT %d" % (price - Run.credits))
	key.set_on(ok and not taking)
	_foot.text = ("%s IS FLYING IT." % who.to_upper() if who != "" else "SOMEONE ELSE IS FLYING IT.") if gone \
		else "THEN MOVE YOUR PARTS."
	_foot.add_theme_color_override("font_color", UITheme.ICE if gone else UITheme.COLD)
	if gone and not _gone_timer and is_inside_tree():
		_gone_timer = true
		get_tree().create_timer(GONE_S).timeout.connect(close)


## The largest hold cell that leaves the whole panel inside the screen's height, with the full gaps if it can.
func _fit_hold() -> void:
	var avail := size.y if size.y > 0.0 else get_viewport_rect().size.y
	for gap: int in [10, 4]:
		for g in _rules:
			g.gap = gap
		for c: int in HOLD_CELLS:
			hold_box.set_grid(hull.hold_grid, c)
			if _hold_panel.get_combined_minimum_size().y <= avail:
				return


func _press() -> void:
	if taking or not bool(deal.get("ok", false)) or not buy.is_valid():
		return
	taking = true
	_fill_deal()
	await buy.call()
	if not is_instance_valid(self) or is_queued_for_deletion() or not is_inside_tree():
		return
	taking = false
	_refresh()


# --------------------------------------------------------------- the pointer

## Esc backs out; nothing else is a key here.
func _input(e: InputEvent) -> void:
	if _goal <= 0.0:
		return
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


## A click off the ship and its panel backs out; on the ship it does nothing.
func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if t < 0.98 or on_hull(_ship, _ship.get_global_transform().affine_inverse() * mb.global_position):
		return
	close()


## AN EMPTY HOLD, drawn as `HoldGrid` draws one (its well, its lattice, its edge), at a cell that fits.
class EmptyHold extends Control:
	var cols := 5
	var rows := 4
	var cell := HoldGrid.CELL

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	func set_grid(g: Vector2i, c: int) -> void:
		cols = maxi(1, g.x)
		rows = maxi(1, g.y)
		cell = c
		custom_minimum_size = Vector2(cols * cell, rows * cell)
		queue_redraw()

	func _draw() -> void:
		var ext := Vector2(cols * cell, rows * cell)
		draw_rect(Rect2(Vector2.ZERO, ext), HoldGrid.CELL_WELL, true)
		for x in range(1, cols):
			draw_line(Vector2(float(x * cell), 0.0), Vector2(float(x * cell), ext.y), UITheme.LINE, 1.0)
		for y in range(1, rows):
			draw_line(Vector2(0.0, float(y * cell)), Vector2(ext.x, float(y * cell)), UITheme.LINE, 1.0)
		draw_rect(Rect2(Vector2.ZERO, ext), UITheme.LINE, false, HoldGrid.EDGE)
