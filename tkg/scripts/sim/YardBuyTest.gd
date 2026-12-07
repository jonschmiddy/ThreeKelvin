extends Node

## Buying the ship for sale with the deal TV gone (Jon's A, Dec 6): no TV in any hall; pointed at, its corners
## and the hand; a click opens the cutaway's camera and its panel; TAKE IT pays the net and moves you as the TV's
## did; short, the plate is dark; Esc and a click off it back out; a sold bay has nothing to click; another's claim
## says GONE and backs out. Pointer events are pushed into the game's view. Why: docs/why/YardSaleView.md#open-it-like-yours

const LEVELS := {
	MapGen.Development.UNCLAIMED: "unclaimed", MapGen.Development.OUTPOST: "outpost",
	MapGen.Development.SETTLEMENT: "settlement", MapGen.Development.CITY: "city", MapGen.Development.CAPITAL: "capital",
}
const WAIT := 240

var h := Harness.new()
var _tree: SceneTree
var _at := Vector2.ZERO


func _ready() -> void:
	_tree = get_tree()
	_run.call_deferred()


func _run() -> void:
	Router.animate_in_harness = true
	await Harness.frames(_tree, 2)
	_no_tv_anywhere()
	for dev: int in LEVELS:
		await _hall(dev)
	await _take(MapGen.Development.UNCLAIMED)
	await _short(MapGen.Development.CAPITAL)
	await _back_out(MapGen.Development.CITY)
	await _gone(MapGen.Development.OUTPOST)
	await _tall_hold()
	await _sets()
	await _mine(MapGen.Development.CITY)
	h.verdict("yardbuytest")
	_tree.quit(h.code())


## The TV is gone from the code, the bake and the art: no class, no `tvs` or `tv` dial, no picture.
func _no_tv_anywhere() -> void:
	var classes := ProjectSettings.get_global_class_list().map(func(c: Dictionary) -> String: return String(c["class"]))
	h._ok("no YardDeal class (the deal TV's) in the game", not classes.has("YardDeal"))
	var doc := YardScene.doc()
	h._ok("the installed yard.json has no TVs and no TV dial", not doc.has("tvs") and not (doc.get("dial", {}) as Dictionary).has("tv"))
	var pics := Array(DirAccess.get_files_at(YardLight.DIR)).filter(func(f: String) -> bool: return f.begins_with("tv_"))
	h._ok("no TV pictures in the yard's art (%d)" % pics.size(), pics.is_empty())
	h._ok("the zoom's two sounds are on disk with their levels (%s)" % [Audio.SHIP_ZOOM_DB],
		ResourceLoader.exists(Audio.SFX_PATH % &"ship_zoom_in") and ResourceLoader.exists(Audio.SFX_PATH % &"ship_zoom_out")
		and Audio.SHIP_ZOOM_DB.size() == 2)


## The station at a level with `hull` on the blocks (a medium Korvan by default), its Shipyard on show.
func _station(dev: int, hull: HullData = null, credits: int = 5000) -> StationScreen:
	Rng.forced = 5151 + dev
	Run.start_new_run(&"korvan", 1)
	await Harness.frames(_tree, 2)
	var here: MapGen.MapNode = Run.node_at()
	here.type = MapGen.NodeType.STATION
	here.development = dev as MapGen.Development
	here.security = 4
	here.berths.clear()
	here.manufacturer = &""
	here.shop_hull = hull if hull != null else DB.at_tier(DB.hull_for(&"korvan", HullData.Weight.MEDIUM), 2)
	here.taken.clear()
	here.stocked = true
	Run.add_credits(credits - Run.credits)
	Router.park_at_station(here)
	Router.show_station()
	await Harness.frames(_tree, 2)
	var st := Router.current as StationScreen
	if st == null:
		return null
	st._show_tab(&"services")
	while st.deck_changing() or ZoomLadder.busy() or st._rail_slide != null:
		await _tree.process_frame
	await Harness.frames(_tree, 10)
	return st


func _push(e: InputEvent) -> void:
	GameShell.input_target(_tree).push_input(e)


func _move(p: Vector2) -> void:
	GameShell.input_target(_tree).notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	var mm := InputEventMouseMotion.new()
	mm.position = p
	mm.global_position = p
	mm.relative = p - _at
	_at = p
	_push(mm)
	await Harness.frames(_tree, 2)


func _click(p: Vector2) -> void:
	await _move(p)
	for down: bool in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		mb.position = p
		mb.global_position = p
		_push(mb)
		await Harness.frames(_tree, 1)
	await Harness.frames(_tree, 2)


## A click on a button as a hand makes it: the pointer onto it first, which a pushed motion does not tell a
## headless window (`FirstRunFilm._click` does the same).
func _press(b: Button) -> void:
	var p := b.get_global_rect().get_center().round()
	await _move(p)
	b.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await _click(p)
	if is_instance_valid(b):
		b.notification(Control.NOTIFICATION_MOUSE_EXIT)


## The zoom sounds and the hold's two, as asked for, since the tape was started.
func _tape_on() -> void:
	Audio.taping = true
	Audio.tape.clear()


func _tape_take() -> Array[String]:
	var out: Array[String] = []
	for row in Audio.tape:
		var nm := str((row as Array)[6]) if (row as Array).size() > 6 else str((row as Array)[0])
		if nm in ["ship_zoom_in", "ship_zoom_out", "hold_lift", "hold_stow"]:
			out.append(nm)
	Audio.taping = false
	Audio.tape.clear()
	return out


func _esc() -> void:
	var k := InputEventKey.new()
	k.keycode = KEY_ESCAPE
	k.pressed = true
	_push(k)
	await Harness.frames(_tree, 1)


## A point on the hull's own pixels near its middle, on screen.
func _hull_point(v: ShipView) -> Vector2:
	var r := v.ship_rect()
	var c := r.get_center()
	for dy in range(0, int(r.size.y * 0.5), 2):
		for sgn: int in [1, -1]:
			var p := c + Vector2(0.0, float(dy * sgn))
			if CutawayView.on_hull(v, p):
				return (v.get_global_transform() * p).round()
	return (v.get_global_transform() * c).round()


func _until(cond: Callable) -> bool:
	for i in WAIT:
		if cond.call():
			return true
		await _tree.process_frame
	return bool(cond.call())


func _open(st: StationScreen) -> YardSaleView:
	_strip_start(st)
	await _click(_hull_point(st._scene_ship))
	await _watch_in(st, func() -> CutawayView: return st._sale)
	await Harness.frames(_tree, 3)
	return st._sale


## The panel the first frame it is on screen ("" until then), and whether the elevator's column held the yard.
var arrival := ""
var column_open := true


## Each frame of a push-in: the panel's contents checked the first frame the panel shows, and the elevator's
## column checked while it is out and the panel not yet in.
func _watch_in(st: StationScreen, cut_of: Callable) -> void:
	arrival = ""
	column_open = true
	for i in WAIT:
		_strip_frame(st)
		var cut: CutawayView = cut_of.call()
		if cut != null and is_instance_valid(cut):
			if arrival == "":
				arrival = panel_arrival(cut)
			var r := st._rail
			if arrival == "" and r != null and r.position.x < -r.size.x * 0.5:
				# (the hall in the column, and held by the screen, under the HUD, never over it)
				var edge_x := st._scene.get_global_rect().position.x - YardScene.EDGE_W * st._scene.get_global_transform().get_scale().x
				column_open = column_open and st.clip_contents and Router.hud != null \
					and st.get_global_rect().position.y >= Router.hud.get_global_rect().end.y - 0.5 \
					and not (st._scene.get_parent() as Control).clip_contents and st._scene._edge.is_visible_in_tree() \
					and edge_x <= (r.get_parent() as Control).get_global_rect().position.x
			if cut.t >= 1.0:
				return
		await _tree.process_frame


## The elevator's strip: while the elevator is on screen and the yard may draw past its box, the elevator draws
## over it and carries the column's dark and the yard's frame line with it (`YardEdge.strip_rect`).
var strip_ok := true
var strip_bad := ""
var strip_frames := 0
var _rest_gap := 0.0


func _strip_start(st: StationScreen) -> void:
	strip_ok = true
	strip_bad = ""
	strip_frames = 0
	_rest_gap = (st._scene.get_parent() as Control).get_global_rect().position.x - st._rail.get_global_rect().end.x


func _strip_frame(st: StationScreen) -> void:
	var r := st._rail
	var box := st._scene.get_parent() as Control
	if r == null or box.clip_contents or r.get_global_rect().end.x <= st.get_global_rect().position.x + 0.5:
		return
	strip_frames += 1
	var sr := st._edge.strip_rect()
	var ok := r.z_index >= 1 and sr.has_area() and sr.end.x >= r.get_global_rect().end.x + _rest_gap - 0.5 \
		and sr.position.x <= r.get_global_rect().position.x + 0.5
	if not ok and strip_ok:
		strip_bad = "z %d, strip %s, elevator %s" % [r.z_index, sr, r.get_global_rect()]
	strip_ok = strip_ok and ok


## The back-out, each frame till the camera is shut and a few after, the strip held to the same.
func _watch_out(st: StationScreen, cut_of: Callable) -> void:
	await _esc()
	for i in WAIT:
		_strip_frame(st)
		var cut: CutawayView = cut_of.call()
		if cut == null or not is_instance_valid(cut):
			break
		await _tree.process_frame
	for i in 4:
		_strip_frame(st)
		await _tree.process_frame


## The left panel the first frame any of it is on screen: "" while it is still off, else "ok" or what is
## missing: every word, key and grid it holds visible, sized and inside it. CutawayTest asks it of LOCAL's.
static func panel_arrival(cut: CutawayView) -> String:
	var pr := cut._hold_panel.get_global_rect()
	if not cut.is_visible_in_tree() or pr.end.x <= cut.get_global_rect().position.x + 1.0:
		return ""
	var bad: Array[String] = []
	var n := 0
	for c in cut._hold_panel.find_children("*", "Control", true, false):
		var k := c as Control
		if not k.visible or not (k is Label or k is Button or k is AttrBlock.Cells or k is HoldGrid or k is YardSaleView.EmptyHold):
			continue
		if k is Label and (k as Label).text == "":
			continue
		n += 1
		var what := (k as Label).text if k is Label else k.get_class()
		if not k.is_visible_in_tree() or k.size.x <= 0.0 or k.size.y <= 0.0:
			bad.append("%s unshown" % what)
		elif not pr.grow(0.5).encloses(k.get_global_rect()):
			bad.append("%s outside" % what)
	if cut._hold_panel.modulate.a < 0.99 or n < 8:
		bad.append("%d things, alpha %.2f" % [n, cut._hold_panel.modulate.a])
	return "ok (%d things)" % n if bad.is_empty() else ", ".join(bad.slice(0, 4))


## One hall: no TV in it, the corners and the hand on the hull, a click opens the camera and the panel, every
## figure on the panel the hover card's and the deal the TV's, nothing on the panel overlapping.
func _hall(dev: int) -> void:
	var lv: String = LEVELS[dev]
	var st := await _station(dev)
	if not h._ok("%s: the Shipyard is up with a ship for sale" % lv, st != null and st._scene != null and st._scene_ship != null):
		return
	var y := st._scene
	h._ok("%s: no deal TV on the deck (no `deal_tv`, no Foot layer)" % lv, not ("deal_tv" in y) and y.find_child("Foot", false, false) == null)
	await _move(Vector2(600, 520))
	h._ok("%s: at rest, no corners on the ship for sale" % lv, not st._sale_outline.visible)
	await _move(_hull_point(st._scene_ship))
	h._ok("%s: pointed at, its four corners and the hand" % lv, st._sale_outline.visible
		and st._scene_hit.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND)
	h._ok("%s: pointing moves nothing (no card, the ship where it stood)" % lv, st._mine_slab == null or not st._mine_slab.visible)
	_tape_on()
	var sale := await _open(st)
	var heard_in := _tape_take()
	if not h._ok("%s: a click opens it" % lv, sale != null):
		return
	h._ok("%s: the cutaway's camera: the yard pushed in %dx onto it, the backdrop broken up" % [lv, sale.k],
		absf(y.scale.x - float(sale.k)) < 0.01 and sale._scrim_mat.get_shader_parameter(&"amount") > 0.99)
	h._ok("%s: the panel in over the elevator, the elevator out" % lv, sale._hold_panel.position.x == 0.0
		and st._rail != null and st._rail.position.x <= -st._rail.size.x)
	h._ok("%s: the names over the ships off, its reflection off" % lv, y.names_off and y.hide_sale)
	h._ok("%s: the HUD stays" % lv, Router.hud != null and Router.hud.is_visible_in_tree())
	h._ok("%s: the panel arrives filled: its words, gauges, hold and TAKE IT laid out the first frame it shows (%s)" % [lv, arrival],
		arrival.begins_with("ok"))
	h._ok("%s: the elevator's column holds the broken-up hall, not an empty box, till the panel comes; the HUD stays clear" % lv, column_open)
	_figures(lv, st, sale)
	_fits(lv, sale)
	_tape_on()
	await _watch_out(st, func() -> CutawayView: return st._sale)
	var heard_out := _tape_take()
	h._ok("%s: the zoom's own sounds, in %s and out %s, not the hold's lift and stow" % [lv, heard_in, heard_out],
		heard_in == ["ship_zoom_in"] and heard_out == ["ship_zoom_out"])
	h._ok("%s: the elevator draws over the yard with its column and the frame line, in and out (%d frames; %s)" % [
		lv, strip_frames, strip_bad], strip_ok and strip_frames > 0)
	await _until(func() -> bool: return st._sale == null)
	h._ok("%s: Esc backs out, the yard back at 1x, the names back" % lv, st._sale == null
		and absf(y.scale.x - 1.0) < 0.01 and not y.names_off and not y.hide_sale)


## Its name and manufacturer, its hold, seven gauges against yours (the hover card's sums), mounts, hand, perk; the
## deal from `Market` as `StationScreen._on_action` pays it.
func _figures(lv: String, st: StationScreen, sale: YardSaleView) -> void:
	var hull := st._yard_hull
	var n := Run.node_at()
	h._ok("%s: its name and manufacturer (%s · %s)" % [lv, sale._name.text, sale._class.text], sale._name.text == hull.name.to_upper()
		and sale._class.text.begins_with(DB.manufacturer_name(hull.manufacturer).to_upper() if DB.manufacturers.has(hull.manufacturer)
			else "UNBRANDED SALVAGE"))
	h._ok("%s: its hold empty, as wide and deep as its own (%dx%d)" % [lv, sale.hold_box.cols, sale.hold_box.rows],
		sale.hold_box.cols == hull.hold_grid.x and sale.hold_box.rows == hull.hold_grid.y)
	var theirs := Run.hull_attributes(hull)
	var base := Run.hull_attributes(Run.hull)
	var same := sale._sale_attrs._rows.size() == 7 and theirs.size() == 7
	for i in mini(7, sale._sale_attrs._rows.size()):
		var c := sale._sale_attrs._rows[i]
		same = same and c.value == int(theirs[i].value) and c.base == int(base[i].value)
	h._ok("%s: seven gauges, its against yours (gain white, loss slashed)" % lv, same)
	h._ok("%s: mounts, cards a turn (%s)" % [lv, sale._hand.text], sale._mounts_row.get_child_count() == 4
		and sale._hand.text.begins_with("%d CARDS A TURN" % hull.hand_size))
	_perks_say(lv, sale, hull)
	var ask := Market.hull_price(n, hull)
	var trade := Market.hull_bid(n, Run.hull)
	var d := sale.deal
	h._ok("%s: ASKING %d, your ship's trade-in -%d, the net %d (%s)" % [lv, ask, trade, maxi(0, ask - trade), sale._net.text],
		int(d.ask) == ask and int(d.trade) == trade and int(d.price) == maxi(0, ask - trade)
		and sale._net.text == "%d CR" % maxi(0, ask - trade))
	h._ok("%s: TAKE IT lit (credits %d)" % [lv, Run.credits], sale.key.on and not sale.key.disabled)


## Its perks under COMES WITH IT, one row each with its name and where it comes from (`Widgets.perk_source`), the
## sentence under each.
func _perks_say(lv: String, sale: YardSaleView, hull: HullData) -> void:
	var box := sale._perk_box
	var perks := hull.perks()
	var head := box.get_child(0) as HBoxContainer if box.get_child_count() > 0 else null
	var miss: Array[String] = []
	for i in perks.size():
		var row := box.get_child(1 + 2 * i) as HBoxContainer if box.get_child_count() > 1 + 2 * i else null
		var want := [String(DB.hull_perks[perks[i]].name).to_upper(), Widgets.perk_source(hull, perks[i])]
		var got := [(row.get_child(0) as Label).text, (row.get_child(1) as Label).text] if row != null else []
		if got != want:
			miss.append("%s: %s" % [want, got])
	var src := ", ".join(perks.map(func(pid: StringName) -> String: return Widgets.perk_source(hull, pid)))
	h._ok("%s: its perks under COMES WITH IT, each saying where it comes from (%s; %s)" % [lv, src, miss], miss.is_empty()
		and box.get_child_count() == (2 * perks.size() + 1 if not perks.is_empty() else 0)
		and (perks.is_empty() or (head != null and (head.get_child(0) as Label).text == "COMES WITH IT")))


## Nothing on the panel overlaps another thing on it, and the panel is whole on the screen.
func _fits(lv: String, sale: YardSaleView) -> void:
	var pr := sale._hold_panel.get_global_rect()
	var screen := sale.get_global_rect()
	var boxes: Array[Rect2] = []
	var names: Array[String] = []
	for c in sale._hold_panel.find_children("*", "Control", true, false):
		var k := c as Control
		if not k.is_visible_in_tree() or k.size.x <= 0.0 or k.size.y <= 0.0:
			continue
		if k is Label or k is Button or k is YardSaleView.EmptyHold or k is AttrBlock.Cells or k is HudBar.SetChip:
			if k is Label and (k as Label).text == "":
				continue
			var r := k.get_global_rect()
			if k is Label:
				var f := (k as Label).get_theme_font(&"font")
				var fs := (k as Label).get_theme_font_size(&"font_size")
				var w := f.get_multiline_string_size((k as Label).text, HORIZONTAL_ALIGNMENT_LEFT, r.size.x if (k as Label).autowrap_mode != TextServer.AUTOWRAP_OFF else -1, fs).x
				if (k as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
					r = Rect2(Vector2(r.end.x - minf(w, r.size.x), r.position.y), Vector2(minf(w, r.size.x), r.size.y))
				else:
					r.size.x = minf(w, r.size.x)
			boxes.append(r)
			names.append((k as Label).text if k is Label else ((k as Button).text if k is Button else k.get_class()))
	var bad: Array[String] = []
	for i in boxes.size():
		if not pr.grow(0.5).encloses(boxes[i]):
			bad.append("%s outside the panel" % names[i])
		for j in range(i + 1, boxes.size()):
			if boxes[i].grow(-0.5).intersects(boxes[j].grow(-0.5)):
				bad.append("%s over %s" % [names[i], names[j]])
	h._ok("%s: nothing on the panel overlaps or leaves it (%d boxes; %s)" % [lv, boxes.size(), bad.slice(0, 4)], bad.is_empty())
	h._ok("%s: the panel whole on the screen (%s in %s)" % [lv, pr, screen], screen.grow(0.5).encloses(pr)
		and sale._hold_panel.get_combined_minimum_size().y <= screen.size.y + 0.5)


## TAKE IT: the net paid, the hull yours, the move opened over the yard, the camera shut under it; the same
## sum and the same transfer `StationScreen._on_action("take_hull")` makes for the TV.
func _take(dev: int) -> void:
	var lv: String = LEVELS[dev]
	var st := await _station(dev)
	if st == null or st._scene_ship == null:
		h._ok("%s: a ship for sale to take" % lv, false)
		return
	var n := Run.node_at()
	var hull := st._yard_hull
	var old := Run.hull
	var net := maxi(0, Market.hull_price(n, hull) - Market.hull_bid(n, Run.hull))
	var cr := Run.credits
	var sale := await _open(st)
	if not h._ok("%s: open for TAKE IT" % lv, sale != null):
		return
	await _press(sale.key)
	await _until(func() -> bool: return Run.hull == hull and st._sale == null)
	h._ok("%s: TAKE IT pays the net (%d -> %d, net %d)" % [lv, cr, Run.credits, net], Run.credits == cr - net)
	h._ok("%s: the hull is yours, the old one left at the pad (%s -> %s)" % [lv, old.name, Run.hull.name],
		Run.hull == hull and Run.old_hull == old and n.taken.has(MapGen.OPTION_SHOP_HULL))
	var moved := false
	if Router.dock != null and is_instance_valid(Router.dock):
		moved = Router.dock.find_children("*", "TransferScreen", true, false).size() > 0 or Router.move_open()
	h._ok("%s: the move opens over the yard (Router.show_transfer)" % lv, moved)
	h._ok("%s: the camera shut under it, the yard at 1x" % lv, st._sale == null and absf(st._scene.scale.x - 1.0) < 0.01)
	Router.leave_transfer()
	await Harness.frames(_tree, 4)


## Short of the net: the net red, SHORT and by how much, the plate dark; a click on it pays nothing and opens nothing.
func _short(dev: int) -> void:
	var lv: String = LEVELS[dev]
	var st := await _station(dev)
	if st == null or st._scene_ship == null:
		h._ok("%s: a ship for sale" % lv, false)
		return
	var n := Run.node_at()
	var net := maxi(0, Market.hull_price(n, st._yard_hull) - Market.hull_bid(n, Run.hull))
	Run.add_credits(net - 119 - Run.credits)
	var cr := Run.credits
	var old := Run.hull
	var sale := await _open(st)
	if not h._ok("%s: open while short" % lv, sale != null):
		return
	h._ok("%s: the net red, SHORT 119, the plate dark (%s)" % [lv, sale._short.text], sale._short.text == "SHORT 119"
		and sale._net.get_theme_color(&"font_color") == UITheme.LEAVE and not sale.key.on and sale.key.disabled)
	var taped := Audio.taping
	Audio.taping = true
	Audio.tape.clear()
	await _press(sale.key)
	await Harness.frames(_tree, 10)
	var thud := Audio.tape.any(func(e: Array) -> bool: return e[0] == &"ui_denied")
	Audio.taping = taped
	h._ok("%s: a click on the dark plate thuds and pays nothing (credits %d -> %d)" % [lv, cr, Run.credits],
		thud and Run.credits == cr and Run.hull == old and not Router.move_open() and st._sale != null)
	Run.add_credits(net + 10 - Run.credits)
	await Harness.frames(_tree, 3)
	h._ok("%s: paid up, the plate lights and SHORT goes" % lv, sale.key.on and sale._short.text == "")
	await _esc()
	await _until(func() -> bool: return st._sale == null)


## A click anywhere off the ship and its panel backs out; on the ship it does not.
func _back_out(dev: int) -> void:
	var lv: String = LEVELS[dev]
	var st := await _station(dev)
	if st == null or st._scene_ship == null:
		h._ok("%s: a ship for sale" % lv, false)
		return
	var sale := await _open(st)
	if not h._ok("%s: open" % lv, sale != null):
		return
	await _click(_hull_point(sale._ship))
	await Harness.frames(_tree, 10)
	h._ok("%s: a click on the ship keeps it open" % lv, st._sale != null and st._sale.is_open())
	var off := Vector2(sale._hold_panel.get_global_rect().end.x + 12.0, sale.get_global_rect().position.y + 12.0)
	await _click(off)
	await _until(func() -> bool: return st._sale == null)
	h._ok("%s: a click off the ship and its panel backs out" % lv, st._sale == null and absf(st._scene.scale.x - 1.0) < 0.01)


## Co-op: another player's TAKE IT lands while you look: GONE, who flies it, the plate dark, then the camera backs
## out and the bay is empty -- no stands, no name, nothing to click.
func _gone(dev: int) -> void:
	var lv: String = LEVELS[dev]
	var st := await _station(dev)
	if st == null or st._scene_ship == null:
		h._ok("%s: a ship for sale" % lv, false)
		return
	var n := Run.node_at()
	var at := _hull_point(st._scene_ship)
	var sale := await _open(st)
	if not h._ok("%s: open" % lv, sale != null):
		return
	var cr := Run.credits
	var old := Run.hull
	Net.roster[7] = {"name": "Kevin"}
	Net.claims[n.index] = {MapGen.OPTION_SHOP_HULL: 7}
	Sig.party_map_changed.emit()
	await Harness.frames(_tree, 3)
	h._ok("%s: GONE, KEVIN IS FLYING IT, the plate dark (%s / %s)" % [lv, sale._short.text, sale._foot.text],
		st._sale == sale and sale._short.text == "GONE" and sale._foot.text == "KEVIN IS FLYING IT." and not sale.key.on)
	await _until(func() -> bool: return st._sale == null)
	h._ok("%s: then the camera backs out on its own" % lv, st._sale == null)
	await Harness.frames(_tree, 4)
	h._ok("%s: nothing paid, nothing moved" % lv, Run.credits == cr and Run.hull == old)
	h._ok("%s: the bay sold: no ship, no stands, nothing to click" % lv, st._scene_ship == null and st._scene_hit == null
		and (st._scene.placed[1] as Dictionary).is_empty() and not st.sale_ready())
	await _click(at)
	await Harness.frames(_tree, 6)
	h._ok("%s: a click where it stood opens nothing" % lv, st._sale == null)
	Net.claims.erase(n.index)
	Net.roster.erase(7)


## A heavy frame's hold, the tallest there is, still leaves the deal and TAKE IT on the panel.
func _tall_hold() -> void:
	var tall: HullData = null
	for mid: StringName in DB.manufacturers:
		var hh := DB.hull_for(mid, HullData.Weight.HEAVY)
		if hh != null and (tall == null or hh.hold_grid.y > tall.hold_grid.y):
			tall = hh
	var st := await _station(MapGen.Development.SETTLEMENT, DB.at_tier(tall, 2))
	if st == null or st._scene_ship == null:
		h._ok("a heavy frame for sale", false)
		return
	var sale := await _open(st)
	if not h._ok("the heavy %s opens (hold %s)" % [tall.name, tall.hold_grid], sale != null):
		return
	_fits("heavy %s" % tall.name, sale)
	h._ok("its hold drawn at %d px a cell" % sale.hold_box.cell, sale.hold_box.cell in YardSaleView.HOLD_CELLS)
	await _esc()
	await _until(func() -> bool: return st._sale == null)


## Your own cutaway shares the camera: its panel arrives filled too, and the column holds the hall.
func _mine(dev: int) -> void:
	var st := await _station(dev)
	if st == null or st._mine_view == null:
		h._ok("your ship in the yard", false)
		return
	_strip_start(st)
	_tape_on()
	await _click(_hull_point(st._mine_view))
	await _watch_in(st, func() -> CutawayView: return st._cutaway)
	var heard_in := _tape_take()
	h._ok("your own cutaway: the panel arrives filled (%s)" % arrival, arrival.begins_with("ok"))
	h._ok("your own cutaway: the elevator's column holds the broken-up hall", column_open)
	_tape_on()
	await _watch_out(st, func() -> CutawayView: return st._cutaway)
	var heard_out := _tape_take()
	h._ok("your own cutaway: the zoom's own sounds, in %s and out %s" % [heard_in, heard_out],
		heard_in == ["ship_zoom_in"] and heard_out == ["ship_zoom_out"])
	h._ok("your own cutaway: the elevator draws over the yard with its column and frame line, in and out (%d frames; %s)" % [
		strip_frames, strip_bad], strip_ok and strip_frames > 0)
	await _until(func() -> bool: return st._cutaway == null)


## The sale hull's set (Jon's B2, Dec 6): its chip and "KORVAN SET · N" at the right end of the COMES WITH IT
## line, N the set you would fly after buying it (the hull and your parts of its manufacturer its mounts take); the chip
## its own hover; nothing for an unbranded frame; a heavy grade S with four perks still fits. Why: docs/why/YardSaleView.md#the-set-it-keeps
func _sets() -> void:
	var st := await _station(MapGen.Development.CITY)
	var sale := await _open(st) if st != null and st._scene_ship != null else null
	if h._ok("set: a Korvan medium A for sale opens", sale != null):
		_set_says("set: flying the starter", sale, _parts_for(sale.hull))
		await _close(st)
	# every weapon mount of a Korvan heavy S Korvan, a Korvan light C for sale: its one-or-two weapon mounts cap N
	st = await _station(MapGen.Development.OUTPOST, DB.at_tier(DB.hull_for(&"korvan", HullData.Weight.LIGHT), 0))
	if st != null:
		Run.fit_chassis(&"korvan", HullData.Weight.HEAVY, 3)
		_korvan_guns()
		Sig.ship_changed.emit()
		await Harness.frames(_tree, 4)
	sale = await _open(st) if st != null and st._scene_ship != null else null
	if h._ok("set: a Korvan light C for sale opens beside a heavy full of Korvan guns", sale != null):
		var all := 0
		for m in Run.installed:
			all += 1 if m.manufacturer == &"korvan" else 0
		var capped := _parts_for(sale.hull)
		h._ok("set: the light's mounts cap the count (%d Korvan parts fitted, %d it takes)" % [all, capped], capped < all)
		_set_says("set: onto fewer mounts", sale, capped)
		await _close(st)
	st = await _station(MapGen.Development.SETTLEMENT, DB.at_tier(DB.hull_for(&"", HullData.Weight.MEDIUM), 2))
	sale = await _open(st) if st != null and st._scene_ship != null else null
	if h._ok("set: an unbranded frame for sale opens", sale != null):
		h._ok("set: an unbranded frame shows no chip and no SET line", sale._set_chip == null and sale._set_label == null
			and not sale._hold_panel.find_children("*", "Control", true, false).any(func(k: Node) -> bool: return k is HudBar.SetChip))
		await _close(st)
	var big := DB.at_tier(DB.hull_for(&"korvan", HullData.Weight.HEAVY), 3)
	st = await _station(MapGen.Development.UNCLAIMED, big)
	sale = await _open(st) if st != null and st._scene_ship != null else null
	if h._ok("set: the heavy %s grade S opens (%d perks)" % [big.name, big.perks().size()], sale != null and big.perks().size() == 4):
		_set_says("set: heavy S", sale, _parts_for(sale.hull))
		_perks_say("set: heavy S", sale, sale.hull)
		_fits("set: heavy S", sale)
		await _close(st)


## Your fitted parts of `hull`'s manufacturer, slot by slot no more than its mounts: counted here, not by the panel.
func _parts_for(hull: HullData) -> int:
	var n := 0
	for sl in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
		var have := Run.installed.filter(func(m: ModuleData) -> bool: return m.manufacturer == hull.manufacturer and m.slot == sl).size()
		n += mini(have, hull.slots_for(sl))
	return n


## Every weapon mount filled with a Korvan gun.
func _korvan_guns() -> void:
	var guns: Array[ModuleData] = []
	for id in DB.modules:
		var d: ModuleData = DB.modules[id]
		if d.manufacturer == &"korvan" and d.slot == ModuleData.Slot.WEAPON and not d.starter_only:
			guns.append(d)
	for i in Run.slots_for(ModuleData.Slot.WEAPON):
		var on := Run.module_at(ModuleData.Slot.WEAPON, i)
		if on != null:
			Run.installed.erase(on)
		var m := guns[i % guns.size()].duplicate(true) as ModuleData
		m.mount = i
		Run.installed.append(m)


## The chip on the COMES WITH IT line, its manufacturer and the count after buying; the words beside it; the line no
## taller than its words; the chip the thing the pointer finds there, with its own hover.
func _set_says(lv: String, sale: YardSaleView, parts: int) -> void:
	var chip := sale._set_chip
	var head := sale._perk_box.get_child(0) as HBoxContainer if sale._perk_box.get_child_count() > 0 else null
	var want := "%s SET · %d" % [DB.short_name(DB.manufacturer_name(sale.hull.manufacturer)).to_upper(), parts + 1]
	if not h._ok("%s: the chip and %s on the COMES WITH IT line (%s)" % [lv, want, sale._set_label.text if sale._set_label != null else "none"],
			chip != null and head != null and chip.get_parent().get_parent() == head and sale._set_label.get_parent() == head
			and sale._set_label.text == want):
		return
	h._ok("%s: the chip is %s's, at %d with %d fitted" % [lv, sale.hull.manufacturer, chip.count, chip.fitted],
		chip.manufacturer == sale.hull.manufacturer and chip.count == parts + 1 and chip.fitted == parts)
	var words := (head.get_child(0) as Label).get_combined_minimum_size().y
	h._ok("%s: the line adds no height (%d px, its words %d)" % [lv, head.size.y, words], head.size.y <= words + 0.5)
	# (headless keeps no hover, so: the chip stops the pointer and nothing drawn after it that takes the pointer covers it)
	var at := chip.get_global_rect().get_center()
	var over: Array[String] = []
	var after := false
	for k in sale.find_children("*", "Control", true, false):
		if k == chip:
			after = true
			continue
		var c := k as Control
		if after and c.is_visible_in_tree() and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and c.get_global_rect().has_point(at):
			over.append(c.get_class())
	var mf: ManufacturerData = DB.manufacturers[sale.hull.manufacturer]
	h._ok("%s: the chip takes the pointer, nothing over it (%s), its hover both bonuses (%s, %s)" % [lv, over, mf.set3_name, mf.set5_name],
		over.is_empty() and chip.mouse_filter == Control.MOUSE_FILTER_STOP and chip.tooltip_text.contains(mf.set3_name)
		and chip.tooltip_text.contains(mf.set5_name))
	var cr := chip.get_global_rect()
	var ruled: Array[float] = []
	for g in sale._rules:
		var line := g.get_global_position().y + floorf(g.size.y * 0.5)
		if g.is_visible_in_tree() and line >= cr.position.y - 0.5 and line < cr.end.y + 0.5:
			ruled.append(line)
	h._ok("%s: no rule line touches the chip (%s; chip %d to %d)" % [lv, ruled, cr.position.y, cr.end.y], ruled.is_empty())
	h._ok("%s: the chip whole on the panel (%s in %s)" % [lv, chip.get_global_rect(), sale._hold_panel.get_global_rect()],
		sale._hold_panel.get_global_rect().encloses(chip.get_global_rect()))


func _close(st: StationScreen) -> void:
	await _esc()
	await _until(func() -> bool: return st._sale == null)
