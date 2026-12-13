extends Node

## The till's tag (Jon, Dec 12, `TradeCounter._paint_cue`): DROP TO BUY or DROP TO SELL while a thing
## the till takes is carried, gone after, never for one it will not take, in the Promenade and the
## Exchange; it and the price under it at twice the game's letters, inside the room and clear of the
## till and each other on every level and against every edge. Headless. `film=stock|hold` (windowed)
## plays the carries slowly to be filmed.

var harness := Harness.new()
var _tree: SceneTree
var _st: StationScreen
## Where the pushed pointer is, and the carried plate eased onto it (film only).
var _at := Vector2.ZERO
var _plate := Vector2.ZERO
## A part the counter takes and one it refuses, on the shelf (Promenade) or in the hold (Exchange).
var _good: HoldItem
var _bad: HoldItem
## The longest thing the readout can say: a refusal with a four-figure shortfall.
const WORST := "NEED 9999 MORE"


func _ready() -> void:
	_tree = get_tree()
	_run.call_deferred()


func _run() -> void:
	await _tree.process_frame
	var film := Harness.arg("film")
	if film != "":
		await _film(StringName(film))
		_tree.quit(0)
		return
	for deck: StringName in [&"stock", &"hold"]:
		for dev: int in MapGen.Development.values():
			if not harness._ok("%s, level %d: docked, the deck up" % [deck, dev], await _dock(deck, dev)):
				continue
			var till := _till(deck)
			if dev == MapGen.Development.CITY:
				harness._ok("%s: the tag says %s" % [deck, till.cue_words()],
					till.cue_words() == ("DROP TO BUY" if deck == &"stock" else "DROP TO SELL"))
			if dev == MapGen.Development.CITY:
				await _check(deck)
			else:
				await _placed(deck, "level %d" % dev)
	harness.verdict("tillcuetest")
	_tree.quit(harness.code())


## One deck: a carry it takes shows the tag, clear of everything, and a let-go ends it; a
## refused carry shows nothing; then the till pushed against each edge of the room.
func _check(deck: StringName) -> void:
	var tag := String(deck)
	var till := _till(deck)
	var other := _till(&"hold" if deck == &"stock" else &"stock")
	var data: Variant = await _lift(_icon_of(_good))
	if not harness._ok("%s: the part it takes is picked up" % tag, data != null):
		return
	harness._ok("%s: carried, the tag shows" % tag, till.cue_showing())
	harness._ok("%s: the other deck's counter shows nothing" % tag, not other.cue_showing())
	_clear_of(till, tag + ", picked up")
	await _hover(till, data)
	harness._ok("%s: over the desk, quoted as before (%s) and the tag still up" % [tag,
		"quoting" if till._over != null and till._why == "" else "not quoting"],
		till._over != null and till._why == "" and till.cue_showing())
	_clear_of(till, tag + ", over the desk")
	_price(till, tag + ", over the desk")
	await _let_go()
	harness._ok("%s: let go, nothing shows" % tag,
		not till.cue_showing() and not till._armed and till._over == null)
	var bad: Variant = await _lift(_icon_of(_bad))
	if not harness._ok("%s: the part it refuses (%s) is picked up" % [tag, TradeCounter.refusal(till.side, _bad)],
			bad != null):
		return
	harness._ok("%s: carried, nothing shows" % tag, not till.cue_showing() and not till._armed)
	await _hover(till, bad)
	harness._ok("%s: over the desk it is still refused out loud (%s)" % [tag, till._why],
		till._over != null and till._why != "" and not till.cue_showing())
	_price(till, tag + ", refused")
	await _let_go()
	await _edges(till, tag)


## Where the tag stands on this level's room, the part carried: in the room, off the till.
func _placed(deck: StringName, level: String) -> void:
	var till := _till(deck)
	var data: Variant = await _lift(_icon_of(_good))
	var tag := "%s, %s" % [deck, level]
	if harness._ok("%s: the part it takes is picked up" % tag, data != null):
		_clear_of(till, tag)
		await _hover(till, data)
		_price(till, tag + ", over the desk")
	await _let_go()


## The tag's box is the size asked for, inside the room by its margin, off the till (its price
## and its labels are all inside its own rect), and not under the carried plate.
func _clear_of(till: TradeCounter, tag: String) -> void:
	var r := till.tag_rect()
	var one := HoloTag.measure([[till.cue_words(), UITheme.ICE]])
	var room := Rect2(-till.position, till.get_parent_control().size).grow(-TradeCounter.TAG_MARGIN)
	var plate := till.carried_rect()
	print("  %s: tag %s (1x %s), till %s, room %s, plate %s" % [tag, r, one, Rect2(till.position, till.size),
		till.get_parent_control().size, plate])
	harness._ok("%s: the tag is %d times today's (%s against %s)" % [tag, TradeCounter.TILL_K, r.size, one],
		r.size == one * float(TradeCounter.TILL_K))
	harness._ok("%s: the tag is inside the room" % tag, room.encloses(r))
	harness._ok("%s: the tag is off the till" % tag, not r.intersects(Rect2(Vector2.ZERO, till.size)))
	harness._ok("%s: the tag is not under the carried plate (%s)" % [tag, plate],
		plate.has_area() and not r.intersects(plate))


## The readout over the desk: its words at the tag's letter size in a box that holds them, and it
## and the longest it can say (WORST) inside the room, clear of the tag and the carried plate.
func _price(till: TradeCounter, tag: String) -> void:
	var f := UITheme.pixel_font()
	var r := till.quote_box()
	var room := till.room_rect().grow(-TradeCounter.TAG_MARGIN)
	var t := till.tag_rect() if till.cue_showing() else Rect2()
	print("  %s: readout '%s' %s, worst %s" % [tag, till.quote_text(), r,
		till.quote_rect(WORST, r.get_center())])
	harness._ok("%s: the price is at the tag's letter size (%d)" % [tag, TradeCounter.TILL_FS],
		TradeCounter.TILL_FS == UITheme.FS_SMALL * TradeCounter.TILL_K and r.size.y == 22.0 * TradeCounter.TILL_K)
	for text: String in [till.quote_text(), WORST]:
		var q := till.quote_rect(text, r.get_center())
		var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TradeCounter.TILL_FS).x
		harness._ok("%s: '%s' (%d px) fits its readout %s, in the room, clear of the tag" % [tag, text, tw, q],
			tw + 12.0 * TradeCounter.TILL_K <= q.size.x + 0.5 and room.encloses(q) and not q.intersects(t))
	harness._ok("%s: the readout is not under the carried plate (%s)" % [tag, till.carried_rect()],
		not r.intersects(till.carried_rect()))


## The till pushed against the room's left, right and top edges (and a corner): the tag slides in,
## or hangs under the till when there is no room over it, and never covers it or the longest readout.
func _edges(till: TradeCounter, tag: String) -> void:
	var home := till.position
	var room := till.get_parent_control().size
	till._armed = true
	for e: Array in [["left", Vector2(0.0, home.y)], ["right", Vector2(room.x - till.size.x, home.y)],
			["top", Vector2(home.x, 0.0)], ["top left", Vector2.ZERO]]:
		till.position = e[1]
		var r := till.tag_rect()
		var inside := Rect2(-till.position, room).grow(-TradeCounter.TAG_MARGIN)
		harness._ok("%s, till at the %s edge: the tag %s is in the room and off the till" % [tag, e[0], r],
			inside.encloses(r) and not r.intersects(Rect2(Vector2.ZERO, till.size)))
		var q := till.quote_rect(WORST, Vector2(till.size.x * 0.5, floorf(till.size.y * 0.55)))
		harness._ok("%s, till at the %s edge: '%s' %s is in the room and clear of the tag" % [tag, e[0], WORST, q],
			inside.encloses(q) and not q.intersects(r))
	till.position = home
	till._armed = false
	await _tree.process_frame


## A station at security 4 (a city unless `dev`), its shelf a part you can pay for and one you cannot,
## its hold a part the Exchange buys and one it will not (contraband); docked, on `deck`.
func _dock(deck: StringName, dev: int = MapGen.Development.CITY) -> bool:
	Rng.forced = 7171
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var here: MapGen.MapNode = Run.node_at()
	here.type = MapGen.NodeType.STATION
	here.development = dev as MapGen.Development
	here.security = 4
	here.danger = 5
	here.in_nebula = false
	here.berths.clear()
	here.manufacturer = &""
	here.stocked = true
	here.shop.clear()
	var parts: Array[ModuleData] = []
	for i in 40:
		var m := LootGen.roll_module(3 + i % 6, &"", true)
		if not m.contraband and m.size.x <= 2 and m.size.y <= 2:
			parts.append(m)
	parts.sort_custom(func(x: ModuleData, y: ModuleData) -> bool: return Market.ask(here, x) < Market.ask(here, y))
	if deck == &"stock":
		_good = parts[0]
		_bad = parts[parts.size() - 1]
		here.shop.append(_good)
		here.shop.append(_bad)
		# and two one-cell parts between them in price, so the rack is a shop's
		var small := parts.filter(func(m: ModuleData) -> bool: return m.size == Vector2i.ONE and m != _good and m != _bad)
		for k in mini(2, small.size()):
			here.shop.append(small[floori((k + 1) * small.size() / 3.0)])
		Run.credits = Market.ask(here, parts[parts.size() >> 1])
	else:
		_good = parts[1]
		var dirty := parts[2]
		for a in DB.affixes:
			if a.contraband:
				dirty.affixes.append(a)
				break
		_bad = dirty
		Run.stow(_good)
		Run.stow(_bad)
	Router.powered.clear()
	Router.park_at_station(here)
	Router.show_station()
	await Harness.frames(_tree, 30)
	_st = Router.current as StationScreen
	if _st == null:
		return false
	_st._show_tab(deck)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000 and (not _st.deck_subject(deck).has_area() or _icon_of(_good) == null
			or _st.deck_changing()):
		await _tree.process_frame
	await Harness.frames(_tree, 10)
	print("  %s: %s (%d CR) and %s (%s), %d credits" % [deck, _good.name, TradeCounter.offer(_good,
		_till(deck).side), _bad.name, TradeCounter.refusal(_till(deck).side, _bad), Run.credits])
	return _icon_of(_good) != null and _icon_of(_bad) != null


func _till(deck: StringName) -> TradeCounter:
	return _st._till if deck == &"stock" else _st._sell_desk


## The icon standing for `m`: on the shelf, or in the hold.
func _icon_of(m: HoldItem) -> Control:
	if _st == null or m == null:
		return null
	var from: Array[Node] = []
	if _st._shelf != null:
		from.append_array(_st._shelf.find_children("*", "ItemIcon", true, false))
	if _st._hold_grid != null:
		from.append_array(_st._hold_grid.get_children())
	for c in from:
		if c is ItemIcon and (c as ItemIcon).held_item() == m and (c as Control).is_visible_in_tree():
			return c as Control
	return null


## The middle of `c` on screen; the shelf is drawn at twice its size, so through its transform.
func _centre(c: Control) -> Vector2:
	return (c.get_global_transform() * Rect2(Vector2.ZERO, c.size)).get_center()


## Over the desk, the carried plate's foot just above the readout (55% down), so neither hides the other.
func _over_till(till: TradeCounter) -> Vector2:
	var r := till.get_global_rect()
	var ph := ItemIcon.carried.size.y if is_instance_valid(ItemIcon.carried) else 40.0
	var top := floorf(r.size.y * 0.55) - 11.0 * TradeCounter.TILL_K
	var y := maxf(r.position.y + 4.0, r.position.y + top - ph * 0.5 - 2.0)
	return Vector2(r.get_center().x, y).round()


## A spot on the room's back wall, clear of the rack, the hold and the counter: a drop there lands nowhere.
func _wall() -> Vector2:
	var r := (_st._pages[_st._tab] as Control).get_global_rect()
	return (r.position + Vector2(r.size.x * 0.5, 40.0)).round()


## Picked up as a player does: over it, pressed, a small move. The drag's payload, or null.
func _lift(icon: Control) -> Variant:
	if icon == null:
		return null
	var at := _centre(icon).round()
	await _move(at, 0)
	await _press(at, true)
	await _move(at + Vector2(10.0, -10.0), MOUSE_BUTTON_MASK_LEFT)
	var vp := GameShell.input_target(_tree)
	return vp.gui_get_drag_data() if vp.gui_is_dragging() else null


## Over the desk: the pointer there, and the till asked as the viewport asks it (the viewport's own
## drag-over follows the OS pointer, which a pushed event does not move; `FitTest` does the same).
func _hover(till: TradeCounter, data: Variant) -> void:
	var at := _over_till(till)
	await _move(at, MOUSE_BUTTON_MASK_LEFT)
	till._can_drop_data(at - till.get_global_rect().position, data)
	await Harness.frames(_tree, 2)


## Let go on the wall, so the drop lands nowhere and the drag ends.
func _let_go() -> void:
	await _move(_wall(), MOUSE_BUTTON_MASK_LEFT)
	await _press(_wall(), false)
	await Harness.frames(_tree, 6)


func _move(to: Vector2, mask: int) -> void:
	var e := InputEventMouseMotion.new()
	e.position = to
	e.global_position = to
	e.relative = to - _at
	e.button_mask = mask
	_at = to
	GameShell.input_target(_tree).push_input(e)
	await _tree.process_frame


func _press(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	_at = at
	GameShell.input_target(_tree).push_input(e)
	await _tree.process_frame


# ------------------------------------------------------------------------------------------- film

## The carries, slow enough to watch: the part it takes round the room, over the desk and put down;
## then the part it refuses the same way, held over the desk and taken back. Same moves every take.
func _film(deck: StringName) -> void:
	if not await _dock(deck):
		print("film: FAIL -- no station, or no parts to carry")
		return
	var till := _till(deck)
	var stills := Harness.arg("stills")
	print("film: %s, the room at %s, rolling from process frame %d" % [deck,
		(_st._pages[_st._tab] as Control).get_global_rect(), Engine.get_process_frames()])
	await _hold(0.8)
	var data: Variant = await _lift(_icon_of(_good))
	_plate = _at - (ItemIcon.carried.size * 0.5 if is_instance_valid(ItemIcon.carried) else Vector2.ZERO)
	var start := _at
	var far := _far_point(till, start)
	await _carry([start, far], 1.4, stills, "pickup", 0.5)
	await _carry([far, _over_till(till)], 1.0)
	await _hold(1.0, stills, "over", 0.6)
	var local := _over_till(till) - till.get_global_rect().position
	var cash := Run.credits
	var took := data != null and till._can_drop_data(local, data)
	if took:
		till._drop_data(local, data)
	await _press(_at, false)
	await Harness.frames(_tree, 6)
	print("film: the part it takes %s, credits %d -> %d" % ["bought/sold" if took else "REFUSED", cash, Run.credits])
	await _hold(1.0)
	var bad: Variant = await _lift(_icon_of(_bad))
	_plate = _at - (ItemIcon.carried.size * 0.5 if is_instance_valid(ItemIcon.carried) else Vector2.ZERO)
	start = _at
	far = _far_point(till, start)
	await _carry([start, far], 1.4, stills, "refused_pickup", 0.5)
	await _carry([far, _over_till(till)], 1.0)
	await _hold(0.8, stills, "refused_over", 0.4)
	await _carry([_at, start], 0.9)
	await _press(_at, false)
	print("film: the part it refuses was %s" % ["lifted" if bad != null else "NOT LIFTED"])
	await _hold(1.0)
	print("film: credits at the end %d" % Run.credits)
	await _bench(till)


## Out into the room away from the counter: the middle of the deck, a third of the way down.
func _far_point(till: TradeCounter, from: Vector2) -> Vector2:
	var r := (_st._pages[_st._tab] as Control).get_global_rect()
	var mid := r.position + r.size * Vector2(0.5, 0.35)
	var t := till.get_global_rect().get_center()
	# to the side of the room the till is not on
	mid.x += -90.0 if t.x > mid.x else 90.0
	return (mid + (from - mid) * 0.15).round()


## The pointer along `pts` over `secs`, eased; the plate follows it as the ghost would.
func _carry(pts: Array[Vector2], secs: float, stills := "", still := "", still_at := -1.0) -> void:
	var n := maxi(1, int(roundf(secs * 60.0)))
	for i in n:
		var u := float(i + 1) / float(n)
		var e := u * u * (3.0 - 2.0 * u)
		await _move((pts[0].lerp(pts[1], e)).round(), MOUSE_BUTTON_MASK_LEFT)
		_follow()
		if still != "" and stills != "" and i == int(roundf(still_at * 60.0)):
			await _shoot(stills, still)


## Rest the pointer where it is for `secs`, the plate still following.
func _hold(secs: float, stills := "", still := "", still_at := -1.0) -> void:
	for i in int(roundf(secs * 60.0)):
		if GameShell.input_target(_tree).gui_is_dragging():
			await _move(_at, MOUSE_BUTTON_MASK_LEFT)
		else:
			await _tree.process_frame
		_follow()
		if still != "" and stills != "" and i == int(roundf(still_at * 60.0)):
			await _shoot(stills, still)


## What the viewport does for a real pointer, which a film's pushed one does not move: the plate eased
## onto it at the ghost's rate (`ItemIcon.Ghost.FOLLOW`), and the till asked while it is over the desk.
func _follow() -> void:
	var g := ItemIcon.carried
	var vp := GameShell.input_target(_tree)
	if g == null or not is_instance_valid(g) or g.get_parent() == null or not vp.gui_is_dragging():
		return
	g.get_parent().set_process(false)
	_plate = _plate.lerp(_at - g.size * 0.5, 1.0 - exp(-ItemIcon.Ghost.FOLLOW / 60.0))
	g.global_position = _plate.round()
	var till := _till(_st._tab)
	var r := till.get_global_rect()
	if r.has_point(_at):
		till._can_drop_data(_at - r.position, vp.gui_get_drag_data())
	elif till._over != null:
		till.notification(Control.NOTIFICATION_MOUSE_EXIT)


func _shoot(dir: String, what: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("%s_%s.png" % [String(Harness.arg("film")), what])
	_tree.root.get_texture().get_image().save_png(path)
	print("film: still %s" % path)


## What painting the cue costs: a carry armed by hand, the painter timed 500 times inside a draw.
func _bench(till: TradeCounter) -> void:
	till._armed = true
	till._armed_at = GameClock.now()
	var probe := _Probe.new()
	probe.till = till
	add_child(probe)
	await Harness.frames(_tree, 4)
	print("film: painting the tag (up %s) costs %.2f us a frame on the CPU, %d draws" % [
		till.cue_showing(), probe.us, probe.draws])
	till._armed = false
	probe.queue_free()


class _Probe extends Control:
	var till: TradeCounter
	var us := 0.0
	var draws := 0

	func _draw() -> void:
		var t0 := Time.get_ticks_usec()
		for i in 500:
			till._paint_cue(self, Vector2(4000.0, 4000.0))
		us = float(Time.get_ticks_usec() - t0) / 500.0
		draws += 1
