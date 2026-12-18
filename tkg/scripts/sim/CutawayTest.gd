extends Harness

## Drives the view's own drop handlers and checks both the model and what is drawn.
## A moved model with an unmoved screen is the bug the transfer screen had three times.
## Why: docs/why/CutawayTest.md#cutaway-test

## Where LOCAL's SECTOR LOOT sits, on the bottom bar under the cutaway.
const BAR_BUTTON := Rect2(770, 466, 94, 20)
## The panel-arrival check the yard's ship for sale is held to (`YardBuyTest.panel_arrival`).
const YARD_BUY := preload("res://scripts/sim/YardBuyTest.gd")

var _tree: SceneTree
var _cut: CutawayView
var _node: MapGen.MapNode


func run(tree: SceneTree) -> void:
	_tree = tree
	await tree.process_frame
	# `-- cutawaytest swaps`: the swap marks alone (10c)
	if "swaps" in OS.get_cmdline_user_args():
		await _check_swap_marks()
		return _finish()
	# `-- cutawaytest power`: the reactor's rule alone (9b)
	if "power" in OS.get_cmdline_user_args():
		await _check_power()
		return _finish()
	# `-- cutawaytest routines`: the ROUTINES row and the game over line alone (10a)
	if "routines" in OS.get_cmdline_user_args():
		await _check_routines()
		_check_game_over()
		return _finish()
	# `-- cutawaytest plumes`: the flames kept clear alone (10b2)
	if "plumes" in OS.get_cmdline_user_args():
		await _check_balance()
		await _check_plumes()
		return _finish()
	# `-- cutawaytest perks`: the perk rows alone (10a0)
	if "perks" in OS.get_cmdline_user_args():
		await _check_perk_rows()
		return _finish()
	# `-- cutawaytest deck`: the deck by DONE alone (10d)
	if "deck" in OS.get_cmdline_user_args():
		await _check_deck()
		return _finish()
	# `-- cutawaytest local`: the real LOCAL and its fight alone (11)
	if "local" in OS.get_cmdline_user_args():
		await _check_local()
		return _finish()
	seed_run(4242)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	_node = Run.node_at()
	_node.jetsam.clear()
	_node.taken.clear()
	Run.cargo.clear()

	var host := Control.new()
	host.size = Vector2(960, 459)
	tree.root.add_child(host)
	_cut = CutawayView.open_over(host, null)
	for i in 4:
		await tree.process_frame
	_ok("the cutaway opens without LOCAL's hull (headless, reduced)", _cut != null and is_instance_valid(_cut))
	_ok("and picks a push-in scale (%dx)" % _cut.k, _cut.k == 1 or _cut.k == 2)

	# the hover card prints every gauge a part moved, not just the ones named like a field
	for pair in [[&"plating", "HULL"], [&"shroud", "THERMAL"], [&"chaff", "MANEUVER"]]:
		var part: ModuleData = (DB.modules[pair[0]] as ModuleData).duplicate()
		DB.regrade(part, int(ModuleData.Rarity.RARE))
		var tip := Widgets.module_tip_panel(part)
		var said := ""
		for c in tip.find_children("*", "Label", true, false):
			said += (c as Label).text + "\n"
		_ok("the tip of %s shows a %s gauge" % [pair[0], pair[1]], said.contains(pair[1]))
		tip.free()

	# a weapon mount with something on it, and a spare weapon in the hold
	var w := ModuleData.Slot.WEAPON
	var on: ModuleData = null
	var at_mount := -1
	for i in Run.slots_for(w):
		if Run.module_at(w, i) != null:
			on = Run.module_at(w, i)
			at_mount = i
			break
	if not _ok("the ship has a gun fitted", on != null):
		return _finish()
	var spare := _module_of(w)
	_ok("a spare gun goes in the hold", Run.place_in_hold(spare))
	await _settle()
	_ok("the hold draws it (%d icon)" % _icons(_cut._hold), _icons(_cut._hold) == Run.cargo.size())

	# 1. hold -> occupied mount: the spare is fitted, the resident goes to the hold
	await _cut._on_mount_drop({module = spare, origin = &"cargo"}, w, at_mount)
	await _settle()
	_ok("a part from the hold onto an occupied mount is fitted there",
		Run.module_at(w, at_mount) == spare)
	_ok("and the part it displaced is in the hold", Run.cargo.has(on) and not Run.installed.has(on))
	_ok("and the hold draws it as it is (%d icons, %d in cargo)" % [_icons(_cut._hold), Run.cargo.size()],
		_icons(_cut._hold) == Run.cargo.size())

	# 2. a lift that never lands goes back where it was
	var mount_was := spare.mount
	_cut._on_lift(spare)
	_ok("lifting takes it off the ship", not Run.installed.has(spare))
	_cut._on_release()
	_ok("a lift that never landed puts it back on its mount",
		Run.installed.has(spare) and spare.mount == mount_was)

	# 3. lifted onto another occupied mount of its kind: the two trade
	var other := -1
	for i in Run.slots_for(w):
		if i != spare.mount and Run.module_at(w, i) != null:
			other = i
			break
	if other >= 0:
		var there := Run.module_at(w, other)
		var from := spare.mount
		_cut._on_lift(spare)
		await _cut._on_mount_drop({module = spare, origin = &"hull"}, w, other)
		_ok("a fitted part moved onto another fitted one trades places",
			Run.module_at(w, other) == spare and Run.module_at(w, from) == there)
	else:
		print("  --   (one weapon mount fitted: the trade is not exercised)")

	# 4. off the ship into the hold
	var cell := _free_cell(spare)
	_cut._on_lift(spare)
	await _cut._on_hold_drop({module = spare, origin = &"hull"}, cell)
	await _settle()
	_ok("a fitted part dropped on the hold is stored there",
		Run.cargo.has(spare) and not Run.installed.has(spare) and spare.mount == -1)
	_ok("and the hold draws it (%d icons)" % _icons(_cut._hold), _icons(_cut._hold) == Run.cargo.size())

	# 5. this system's loot: its popup (LOCAL's SECTOR LOOT opens it beside the
	# button on the bottom bar), and into the hold with the claim SECTOR LOOT makes
	var pile := Run.sector_jetsam(_node, true)
	var loose := MaterialData.of(MaterialTable.all()[0])
	pile.items.append(loose)
	_cut._refresh()
	_cut.open_popup(pile, BAR_BUTTON)
	await _settle()
	# a pile seen for the first time is revealed one thing at a time (Jon, Nov 18); let it land
	await _until_revealed(_cut._pop_grid)
	_ok("this system's pile opens in a popup (%d drawn)" % (_icons(_cut._pop_grid) if _cut._pop_grid != null else -1),
		_cut.popup_open() and _cut._pop_jetsam == pile and _icons(_cut._pop_grid) == 1)
	await _cut._on_hold_drop({module = loose, origin = &"bag"}, _free_cell(loose))
	await _settle()
	_ok("loot dragged to the hold is taken", Run.cargo.has(loose))
	_ok("and claimed, so SECTOR LOOT shows it gone (%d left)" % Run.jetsam_left(_node, pile),
		Run.jetsam_left(_node, pile) == 0)
	_ok("and the popup stops drawing it (%d), and says so" % _icons(_cut._pop_grid),
		_icons(_cut._pop_grid) == 0 and _cut._pop_empty.visible)

	# 6. the pile again, with a gun in it: straight onto an empty mount
	var wreck := pile
	var prize := _module_of(w)
	wreck.items.append(prize)
	wreck.items.append(MaterialData.of(MaterialTable.all()[1]))
	_cut.open_popup(wreck, BAR_BUTTON)
	await _settle()
	_ok("the pile opens in the popup, one popup at a time (%d drawn)" % _icons(_cut._pop_grid),
		_cut._pop_jetsam == wreck and _icons(_cut._pop_grid) == 2 and _popups() == 1)
	var empty := -1
	for i in Run.slots_for(w):
		if Run.module_at(w, i) == null:
			empty = i
			break
	if empty >= 0:
		await _cut._on_mount_drop({module = prize, origin = &"bag"}, w, empty)
		await _settle()
		_ok("a part from the pile dropped on an empty mount is fitted", Run.module_at(w, empty) == prize)
		_ok("and claimed out of the pile", Run.jetsam_left(_node, wreck) == 1)

	# 7. TAKE ALL
	_cut._pop_take.pressed.emit()
	for i in 4:
		await _tree.process_frame
	_ok("TAKE ALL empties the pile into the hold", Run.jetsam_left(_node, wreck) == 0)
	_ok("and the popup is drawn empty (%d)" % _icons(_cut._pop_grid), _icons(_cut._pop_grid) == 0)

	# 7b. Esc shuts the popup first, then the cutaway
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	_cut._input(esc)
	await _settle()
	_ok("Esc shuts the popup and leaves the cutaway open", not _cut.popup_open() and _cut.is_open())

	# 7c. the popup's sounds: every grade rings as the sweep finds it, a take only stows
	await _check_loot_sounds()

	# Clicks: an open popup alone shuts; tags and rings do nothing; a dropped drag restores.
	_cut.open_popup(wreck, BAR_BUTTON)
	await _settle()
	_cut._sky_click(_cut.get_global_rect().position + Vector2(_cut.size.x - 6, 6))
	await _settle()
	_ok("a click on the sky with a popup open shuts the popup, not the cutaway",
		not _cut.popup_open() and _cut.is_open())
	var tag_hit := Vector2.INF
	for d in _cut._mounts.drawn_rects():
		if d.kind == "tag":
			tag_hit = (d.rect as Rect2).get_center()
			break
	if tag_hit.x < INF:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = true
		mb.position = tag_hit
		mb.global_position = _cut._mounts.get_global_transform() * tag_hit
		_cut._on_hull_input(mb)
		await _settle()
		_ok("a click on a part's tag shuts nothing", _cut.is_open())
	var held := Run.installed[0]
	var held_at := held.mount
	_cut._on_lift(held)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.global_position = _cut.get_global_rect().position + Vector2(_cut.size.x - 6, 6)
	_cut._gui_input(up)
	_cut._mounts.released.emit()
	await _settle()
	_ok("a drag let go of over the sky puts the part back and shuts nothing",
		Run.installed.has(held) and held.mount == held_at and _cut.is_open())

	# 8. a full hold refuses a swap BEFORE anything moves
	var fill := 0
	while fill < 40:
		fill += 1
		var junk := MaterialData.of(MaterialTable.all()[0])
		if not Run.place_in_hold(junk):
			break
	var big := _module_of(w, Vector2i(3, 1))
	var resident: ModuleData = null
	var rm := -1
	for i in Run.slots_for(w):
		if Run.module_at(w, i) != null:
			resident = Run.module_at(w, i)
			rm = i
			break
	if big != null and resident != null:
		var before_fit := Run.installed.duplicate()
		var before_hold := Run.cargo.duplicate()
		big.hold_at = -Vector2i.ONE
		# from nowhere (a part not in the hold) onto an occupied mount, hold full
		await _cut._on_mount_drop({module = big, origin = &"cargo"}, w, rm)
		_ok("a full hold refuses the swap and nothing moves",
			Run.installed == before_fit and Run.cargo == before_hold and Run.module_at(w, rm) == resident)

	# 8b. R TURNS A PART IN THE HOLD (the refit screen's own call; no F since Jon, Dec 9), and the pencil opens the
	# refit screen's own prompt
	Run.cargo.clear()
	var long := _module_of(w, Vector2i(2, 1))
	if long == null:
		long = _module_of(w, Vector2i(3, 1))
	if long != null and Run.place_in_hold(long):
		_cut._refresh()
		await _settle()
		var ic := _icon_for(_cut._hold, long)
		var was_turned := long.turned
		if ic != null:
			ShipScreen.turn_in_hold(_cut._hold, ic.get_global_rect().get_center())
		_ok("R turns a part in the cutaway's hold (%s)" % long.name, long.turned != was_turned and Run.cargo.has(long))
	# 8c. AND A MATERIAL, in the hold and in the hand off the loot popup
	await _check_turn_material()
	# NO FLIP KEY (Jon, Dec 9: "You can remove F actually"): no binding, and F over a fitted part changes nothing
	var fitted := Run.installed[0]
	var was_flipped := fitted.flipped
	var fk := InputEventKey.new()
	fk.keycode = KEY_F
	fk.physical_keycode = KEY_F
	fk.pressed = true
	for sp in _cut._mounts.spots():
		if sp.held == fitted:
			var pr := _cut._mounts.part_rect(fitted, sp.slot, _cut._mounts.part_drawn_at(sp), _cut._mounts.part_mag())
			_cut._point(_cut._mounts.get_global_transform() * pr.get_center())
	_cut._input(fk)
	_ok("no flip key: no part_flip binding, and F over a fitted part leaves it as it was",
		not InputMap.has_action(&"part_flip") and not Keys.actions().has(&"part_flip")
		and fitted.flipped == was_flipped)
	_cut.open_rename()
	await _settle()
	_ok("the pencil opens the refit screen's rename prompt over the cutaway", _cut._rename != null and is_instance_valid(_cut._rename))
	var esc2 := InputEventKey.new()
	esc2.keycode = KEY_ESCAPE
	esc2.pressed = true
	_cut._input(esc2)
	await _settle()
	_ok("Esc shuts the prompt and leaves the cutaway open", _cut._rename == null and _cut.is_open())

	# 9. closing puts nothing in limbo
	var n_before := Run.installed.size() + Run.cargo.size()
	_cut._on_lift(Run.installed[0])
	_cut.close()
	for i in 3:
		await tree.process_frame
	_ok("closing with a part in hand puts it back (%d -> %d)" % [n_before, Run.installed.size() + Run.cargo.size()],
		Run.installed.size() + Run.cargo.size() == n_before)
	host.queue_free()

	# 9a. close_now with nothing animating shuts once: close() had already finished it
	var host2 := Control.new()
	host2.size = Vector2(960, 459)
	tree.root.add_child(host2)
	var cut2 := CutawayView.open_over(host2, null)
	for i in 3:
		await tree.process_frame
	var shut := [0]
	cut2.closed.connect(func() -> void: shut[0] += 1)
	cut2.close_now()
	_ok("close_now sends closed once (%d)" % shut[0], shut[0] == 1)
	host2.queue_free()

	# 9b. the reactor's rule on a mount, as the transfer screen keeps it
	await _check_power()
	# 10. the picture itself, on every hull
	await _check_layouts()
	# 10a0. the hull's perks one row each with their source, on every weight and the heavy S's four
	await _check_perk_rows()
	# 10a. the run's ROUTINES on the left panel (science), and the game over line
	await _check_routines()
	_check_game_over()
	# 10b. every empty mount's words, on every startable hull
	await _check_empty_words()
	# 10b2. no lifted part or its words on an engine's flame, every hull at S, every mount full
	await _check_balance()
	await _check_plumes()
	# 10c. what a carried part can go on: every mount marked is a drop that lands
	await _check_swap_marks()
	# 10d. the deck by DONE, spread over the picture while pointed at
	await _check_deck()
	# 11. the real LOCAL: a wreck in the sky behind is not opened from in here,
	# and outside it opens its own screen; in a fight your ship is a dead button
	await _check_local()
	# 12. the MODULES page still builds its own popup through the one builder
	var gm := _module_of(ModuleData.Slot.WEAPON)
	var gi := ModuleIcon.new()
	gi.setup(gm, &"gallery")
	var gt := gi._make_custom_tooltip("") as Control
	_ok("the MODULES page's icon builds its popup with ModuleIcon.tip_for",
		gt != null and gt.has_meta(&"module") and gt.get_meta(&"module") == gm)
	if gt != null:
		gt.free()
	gi.free()
	_finish()


func _popups() -> int:
	var n := 0
	for c in _cut.get_children():
		if c == _cut._popup:
			n += 1
		elif c is PanelContainer and c != _cut._panel and c != _cut._hold_panel and not c.is_queued_for_deletion():
			n += 1
	return n


## Read off what is drawn (rects), not off the layout's own bookkeeping.
## Why: docs/why/CutawayTest.md#layout-checks
func _check_layouts() -> void:
	var widths := {}
	for pair in [["light", HullData.Weight.LIGHT], ["medium", HullData.Weight.MEDIUM], ["heavy", HullData.Weight.HEAVY]]:
		var wname: String = pair[0]
		seed_run(4242)
		Run.start_new_run(&"graevor", int(pair[1]))
		var node := Run.node_at()
		node.jetsam.clear()
		node.taken.clear()
		Run.cargo.clear()
		# something in every place the pointer can find a module
		var in_hold := _module_of(ModuleData.Slot.SYSTEM)
		Run.place_in_hold(in_hold)
		var in_loot := _module_of(ModuleData.Slot.WEAPON)
		Run.sector_jetsam(node, true).items.append(in_loot)
		# and a material in each of the hold and the pile, whose card is its own
		# tooltip (Jon, Oct 22: a material's tooltip did not show in here)
		var mat_hold := MaterialData.of(MaterialTable.all()[0])
		Run.place_in_hold(mat_hold)
		var mat_loot := MaterialData.of(MaterialTable.all()[1])
		Run.sector_jetsam(node, true).items.append(mat_loot)
		# and two malfunctions in the deck, so their line is there to be measured
		var junk: Array[StringName] = [DB.MALFUNCTIONS[0][0], DB.MALFUNCTIONS[0][0]]
		Run.dross = junk
		# (LOCAL's content area between the HUD and its bottom bar: what the cutaway covers)
		var host := Control.new()
		host.size = Vector2(960, 459)
		_tree.root.add_child(host)
		var cut := CutawayView.open_over(host, null)
		for i in 4:
			await _tree.process_frame
		var view := cut.get_global_rect()
		var left := cut._hold_panel.get_global_rect()
		print("  ..   %s: %dx, left panel %dx%d; %s" % [wname, cut.k, left.size.x, left.size.y, cut.fit_note])

		# THE EXPLODED SHIP
		var mp := cut._mounts
		var to_cut := cut.get_global_transform().affine_inverse() * mp.get_global_transform()
		var img := cut._ship.canvas()
		var origin := cut._ship.canvas_to_local(Vector2(0, -float(cut._ship._bob_amp + cut._ship._bob_off)))
		var sc := cut._ship.art_scale()
		var rects := mp.drawn_rects()
		var words := 0
		var clash: Array[String] = []
		var on_hull: Array[String] = []
		var outside: Array[String] = []
		for i in rects.size():
			var a: Dictionary = rects[i]
			var ra: Rect2 = a.rect
			if a.kind != "part":
				words += 1
			if _opaque_in(img, Rect2((ra.position - origin) / sc, ra.size / sc)):
				on_hull.append("%s %s" % [a.kind, a.text])
			var g := to_cut * ra
			if g.position.x < cut._hold_w or g.position.y < 0.0 or g.end.x > cut.size.x or g.end.y > cut.size.y:
				outside.append("%s %s (%d,%d %dx%d)" % [a.kind, a.text, g.position.x, g.position.y, g.size.x, g.size.y])
			for j in range(i + 1, rects.size()):
				var b: Dictionary = rects[j]
				if ra.intersects(b.rect):
					clash.append("%s %s / %s %s" % [a.kind, a.text, b.kind, b.text])
		_ok("%s: no word or part overlaps another (%s)" % [wname, ", ".join(clash) if not clash.is_empty() else "%d drawn" % rects.size()], clash.is_empty())
		_ok("%s: no word or lifted part sits on the hull's pixels (%s)" % [wname, ", ".join(on_hull) if not on_hull.is_empty() else "%d words" % words], on_hull.is_empty())
		_ok("%s: the ship is right of the left panel and inside the view (%s)" % [wname,
			", ".join(outside) if not outside.is_empty() else "clear"], outside.is_empty())

		# No rings at rest (Jon): empty mounts ping only while a part that fits is carried.
		mp.queue_redraw()
		await _tree.process_frame
		var rest_words := 0
		for d in mp.drawn_rects():
			if d.kind == "label":
				rest_words += 1
		_ok("%s: at rest no empty mount is drawn (%d words, %d rings, %d hints)" % [wname, rest_words, mp.pinged, mp.hinted],
			rest_words == 0 and mp.pinged == 0 and mp.hinted == 0)
		for slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
			var empties := 0
			for sp in mp.spots():
				if sp.held == null and (sp.slot as ModuleData.Slot) == slot:
					empties += 1
			if empties == 0:
				continue
			var carried: ModuleData = null
			for mid in DB.modules:
				if (DB.modules[mid] as ModuleData).slot == slot:
					carried = DB.modules[mid]
					break
			mp.light(carried)
			mp.queue_redraw()
			await _tree.process_frame
			var lr := mp.drawn_rects()
			var wrong := 0
			var shown := 0
			var crossed := 0
			for i in lr.size():
				if lr[i].kind == "label":
					shown += 1
					if lr[i].text != MountPoints.empty_text(int(slot)):
						wrong += 1
				for j in range(i + 1, lr.size()):
					if (lr[i].rect as Rect2).intersects(lr[j].rect):
						crossed += 1
			_ok("%s: carrying a %s part, its %d empty mount(s) ring (%d) and no other slot's (%d words, %d wrong, %d crossing)" % [
				wname, ModuleData.Slot.keys()[slot].to_lower(), empties, mp.pinged, shown, wrong, crossed],
				mp.pinged == empties and wrong == 0 and crossed == 0)
			mp._unlight()
		mp.queue_redraw()
		await _tree.process_frame

		# THE LEFT PANEL: from the top, ending under DONE (Jon, Dec 9: "B, panel shrinks to fit"), every hold cell and
		# button on it, on screen
		var hug := minf(view.size.y, cut._hold_panel.get_combined_minimum_size().y)
		_ok("%s: the left panel starts at the top and ends under DONE (%d tall, %d for its contents, %d the view)" % [wname,
			left.size.y, hug, view.size.y], absf(left.size.y - hug) <= 0.5 and is_equal_approx(left.position.y, view.position.y))
		_ok("%s: the left panel's contents fit it (%d of %d tall)" % [wname, cut._hold_panel.get_combined_minimum_size().y, left.size.y],
			cut._hold_panel.get_combined_minimum_size().y <= left.size.y + 0.5)
		# AIR BETWEEN THE BLOCKS (Jon: "increase the vertical space between the
		# hold, the attributes, and the perks"): hold to attributes, cards to perks
		var air_a := cut._attrs.get_global_rect().position.y - cut._hold.get_global_rect().end.y
		var air_b := cut._perks.get_global_rect().position.y - cut._mount_line.get_global_rect().end.y
		_ok("%s: the hold, the attributes and the perks have air between them (%d, %d px; at least %d)" % [
			wname, air_a, air_b, CutawayView.GAP_MIN + 2], air_a >= CutawayView.GAP_MIN + 2 and air_b >= CutawayView.GAP_MIN + 2)
		_ok("%s: DONE is on the panel, nothing over it" % wname, left.encloses(cut._done.get_global_rect()))
		var g2 := Run.hold_grid()
		var hold_rect := cut._hold.get_global_rect()
		var bad_cells := 0
		for y in g2.y:
			for x in g2.x:
				var c := Rect2(hold_rect.position + Vector2(x, y) * float(HoldGrid.CELL + HoldGrid.GAP), Vector2.ONE * float(HoldGrid.CELL))
				if not view.encloses(c) or not left.encloses(c):
					bad_cells += 1
		_ok("%s: all %d hold cells are on screen and in the left panel, %d px each (%d not)" % [wname, g2.x * g2.y, HoldGrid.CELL, bad_cells],
			bad_cells == 0 and cut._hold.mouse_filter == Control.MOUSE_FILTER_STOP)
		_ok("%s: the hold is above the attributes (Jon: hold on top)" % wname,
			cut._hold.get_global_rect().end.y <= cut._attrs.get_global_rect().position.y)
		# THE REFIT SCREEN'S PIECES, here now
		var said := cut._mount_line.text.split("\n")
		_ok("%s: the deck block's lines are the mounts, the deck's cards and the hand, inside the panel (%s)" % [wname,
			" / ".join(said)], said.size() == 3 and said[0].begins_with("MOUNTS ") and said[1].ends_with(" CARDS")
			and said[2].ends_with(" CARDS A TURN") and cut._mount_line.get_line_count() == 3
			and left.encloses(cut._mount_line.get_global_rect()))
		_ok("%s: the perks are in the left panel (%d pieces)" % [wname, cut._perks.get_child_count()],
			cut._perks.get_child_count() > 0 and left.encloses(cut._perks.get_global_rect()))
		_ok("%s: MALFUNCTIONS · 2 IN YOUR DECK is in it (%s)" % [wname, cut._dross.text],
			cut._dross.is_visible_in_tree() and cut._dross.text.contains("2") and left.encloses(cut._dross.get_global_rect()))
		cut._point(cut._dross.get_global_rect().get_center())
		await _tree.process_frame
		var dcard := cut._panel.get_global_rect()
		_ok("%s: pointing at it shows the malfunction's card, clear of the left panel" % wname,
			cut._panel.visible and cut._panel_box.find_children("*", "CardView", true, false).size() == 1
			and not dcard.intersects(left))
		_dross_words(wname, cut)
		# a drag ending (a part's, elsewhere) must not reset a card's filter or fade
		var dcv := cut._panel_box.find_children("*", "CardView", true, false)[0] as CardView
		dcv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dcv.modulate.a = 0.34
		dcv.notification(Node.NOTIFICATION_DRAG_END)
		_ok("%s: a drag ending leaves a card's mouse filter and fade alone" % wname,
			dcv.mouse_filter == Control.MOUSE_FILTER_IGNORE and is_equal_approx(dcv.modulate.a, 0.34))
		cut._show(null)
		await _check_keys(wname, cut)
		var dr := cut._done.get_global_rect()
		_ok("%s: DONE (\"%s\", no ESC on it) is on screen at the foot of the left panel" % [wname, cut._done.text],
			cut._done.text == "DONE" and cut._done.is_visible_in_tree() and view.encloses(dr) and left.encloses(dr) and dr.end.y >= left.end.y - 40.0)

		# POINTING: the hold and the hull, no popup open
		await _point_at(cut, wname, "hold", in_hold, _icon_for(cut._hold, in_hold))
		var on_ship: ModuleData = null
		var ship_at := Vector2.ZERO
		for s in mp.spots():
			if s.held != null:
				on_ship = s.held
				var pr := mp.part_rect(s.held, s.slot, mp.part_drawn_at(s), mp.part_mag())
				ship_at = mp.get_global_transform() * pr.get_center()
				break
		await _point_gp(cut, wname, "hull", on_ship, ship_at)
		await _point_material(cut, wname, "hold", mat_hold, _icon_for(cut._hold, mat_hold))

		# EACH POPUP over this hull, and a module in it pointed at
		for which in ["loose"]:
			# (looked into already: this is the popup's layout, the reveal is checked in 7c)
			Run.sector_jetsam(node, false).scanned = true
			cut.open_popup(Run.sector_jetsam(node, false), BAR_BUTTON)
			await _settle()
			var pop := cut._popup.get_global_rect() if cut._popup != null else Rect2()
			var bad := 0
			for c in cut._pop_grid.get_children():
				if c is ItemIcon and (c as Control).is_visible_in_tree():
					var r := (c as Control).get_global_rect()
					if not view.encloses(r) or not pop.encloses(r) or r.intersects(left):
						bad += 1
			var tr := cut._pop_take.get_global_rect()
			_ok("%s: the %s popup is on screen, right of the left panel, every cell and TAKE ALL in it (%d cells off)" % [wname, which, bad],
				cut.popup_open() and view.encloses(pop) and not pop.intersects(left) and bad == 0 and pop.encloses(tr) and _popups_of(cut) == 1)
			var want: ModuleData = in_loot
			await _point_at(cut, wname, which, want, _icon_for(cut._pop_grid, want))
			await _point_material(cut, wname, which, mat_loot, _icon_for(cut._pop_grid, mat_loot))
			_ok("%s: nothing in the hold or the popup carries Godot's own tooltip (one hover, one popup)" % wname,
				_tipless(cut._hold) and _tipless(cut._pop_grid))
			cut.close_popup()
			await _settle()
		_ok("%s: the hull's parts give no tooltip of their own in here" % wname,
			ship_at != Vector2.ZERO and mp._get_tooltip(mp.get_global_transform().affine_inverse() * ship_at) == "")
		# THE BOB: the hull stepped two pixels down, every part, tag and ring rides
		# with it by exactly that, and a part is still found where it is drawn
		var before := mp.drawn_rects()
		cut._ship._bob_off += 2
		mp._process(0.0)
		var after := mp.drawn_rects()
		var moved := before.size() == after.size() and not before.is_empty()
		var want_d := Vector2(0, 2.0 * cut._ship.art_scale())
		for i in mini(before.size(), after.size()):
			if not ((after[i].rect as Rect2).position - (before[i].rect as Rect2).position).is_equal_approx(want_d):
				moved = false
		var hit_part := false
		for d in after:
			if d.kind == "part":
				hit_part = mp.part_under((d.rect as Rect2).get_center()) != null
				break
		_ok("%s: a bob step moves every part, tag and label with the hull, and the parts are hit where drawn" % wname,
			moved and hit_part)
		cut._ship._bob_off -= 2
		mp._process(0.0)
		widths[wname] = float(cut._ship.ink_rect().size.x) * sc
		# REAL CLICKS, through the viewport: anywhere on the left panel -- its
		# empty foot included -- shuts nothing; one on the empty sky shuts it
		await _click(left.position + Vector2(left.size.x * 0.5, left.size.y - 60.0))
		await _click(left.position + Vector2(6, 6))
		_ok("%s: clicks on the left panel, even its empty space, leave the cutaway open" % wname,
			is_instance_valid(cut) and cut.is_open())
		await _click(view.position + Vector2(view.size.x - 6, 6))
		_ok("%s: a click on the empty sky shuts the cutaway" % wname, not is_instance_valid(cut) or not cut.is_open())
		if is_instance_valid(cut):
			cut.queue_free()
		host.queue_free()
		await _settle()
	_ok("the heavy is drawn at least as big as the medium (%d px wide against %d)" % [int(widths.heavy), int(widths.medium)],
		widths.heavy >= widths.medium)


## THE HULL'S PERKS, ONE ROW EACH (Jon's B, Dec 6): name left, source right (`Widgets.perk_source`), the rule the
## row's own hover and nowhere else (Jon, Dec 9), MALFUNCTIONS kept; the freed height in three equal gaps, no hole
## under DONE; Graevor's light C to heavy S, Pyrath's heavy S, Orvaken's heavy A and S, a malfunction lodged in each;
## nothing on the left panel over anything else and DONE on screen. Why: docs/why/ShipScreen.md#perk-corner
func _check_perk_rows() -> void:
	# (the last three at LOCAL's own height, 491, as `CutawayShot` prints it; headless type sets a line taller, so the
	# fullest, Orvaken's heavy S fitted with a malfunction, 12 px gaps in the game (`CutawayShot`), has 3 here: the floors
	# of the full ones are the headless ones, over `CutawayView.SCROLL_AT`, where the perks would start to scroll)
	for c in [["light C", HullData.Weight.LIGHT, 0, &"graevor", 459, CutawayView.GAP_MIN + 2],
			["medium A", HullData.Weight.MEDIUM, 2, &"graevor", 459, CutawayView.GAP_MIN + 2],
			["heavy C", HullData.Weight.HEAVY, 0, &"graevor", 459, CutawayView.GAP_MIN + 2],
			["heavy S", HullData.Weight.HEAVY, 3, &"graevor", 459, 5],
			["pyrath heavy S", HullData.Weight.HEAVY, 3, &"pyrath", 491, CutawayView.GAP_MIN + 2],
			["orvaken heavy A", HullData.Weight.HEAVY, 2, &"orvaken", 491, 6],
			["orvaken heavy S", HullData.Weight.HEAVY, 3, &"orvaken", 491, CutawayView.SCROLL_AT + 1]]:
		var wname: String = c[0]
		var mid: StringName = c[3]
		seed_run(4242)
		Run.start_new_run(mid, int(c[1]))
		Run.fit_chassis(mid, c[1] as HullData.Weight, int(c[2]))
		Run.cargo.clear()
		var junk: Array[StringName] = [DB.MALFUNCTIONS[0][0]]
		Run.dross = junk
		var host := Control.new()
		host.size = Vector2(960, int(c[4]))
		_tree.root.add_child(host)
		var cut := CutawayView.open_over(host, null)
		for i in 4:
			await _tree.process_frame
		var perks := Run.hull.perks()
		var rows: Array[HBoxContainer] = []
		for k in cut._perks.get_children():
			if k is HBoxContainer and k.get_child_count() == 2 and k.get_child(0) is Label:
				rows.append(k as HBoxContainer)
		var said: Array[String] = []
		var want: Array[String] = []
		for i in rows.size():
			said.append("%s | %s" % [(rows[i].get_child(0) as Label).text, (rows[i].get_child(1) as Label).text])
		for pid in perks:
			want.append("%s | %s" % [String(DB.hull_perks[pid].name).to_upper(), Widgets.perk_source(Run.hull, pid)])
		_ok("%s: one row a perk, its source at the right (%s)" % [wname, said], said == want and perks.size() == (1 + int(c[2])))
		var left := cut._hold_panel.get_global_rect()
		var right_end := true
		for r in rows:
			var src := r.get_child(1) as Label
			right_end = right_end and src.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT \
				and src.mouse_filter == Control.MOUSE_FILTER_IGNORE and absf(src.get_global_rect().end.x - cut._perks.get_global_rect().end.x) < 0.5
		_ok("%s: the sources sit at the panel's right edge" % wname, right_end)
		_ok("%s: its own bonus first, the rows all the box holds, MALFUNCTIONS kept (%d of %d; %s)" % [wname,
			cut._perks.get_child_count(), rows.size(), cut._dross.text], perks[0] == DB.hull_bonus(mid)
			and cut._perks.get_child_count() == rows.size() and cut._dross.is_visible_in_tree())
		# WHAT EACH DOES: the row's own hover, its rule and nothing else, in the game's tooltip (`Widgets.tip`); the
		# row's words let the pointer through to it, and the box has no hover of its own to show between two rows
		var hovers := rows.size() == perks.size() and cut._perks.mouse_filter == Control.MOUSE_FILTER_IGNORE \
			and cut._perks.tooltip_text == ""
		for i in mini(rows.size(), perks.size()):
			var r := rows[i]
			hovers = hovers and r.mouse_filter == Control.MOUSE_FILTER_STOP \
				and r.tooltip_text == Widgets.tip(String(DB.hull_perks[perks[i]].text)) and r.tooltip_text != "" \
				and (r.get_child(0) as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE
		_ok("%s: each perk's rule is its row's hover, the rule alone" % wname, hovers)
		_ok("%s: the perks do not scroll: no bar, the section as tall as its rows (%d of %d)" % [wname,
			cut._perk_scroll.size.y, cut._perks.size.y], not cut._perk_scroll.get_v_scroll_bar().visible
			and absf(cut._perk_scroll.size.y - cut._perks.get_combined_minimum_size().y) < 0.5)
		# no rule hidden: every perk's row is on the panel, and no rule is printed on it
		var printed: Array[String] = []
		for l in cut._hold_panel.find_children("*", "Label", true, false):
			for pid in perks:
				var rule := String(DB.hull_perks[pid].text).to_upper()
				if (l as Label).is_visible_in_tree() and rule.length() > 8 and (l as Label).text.to_upper().contains(rule.left(24)):
					printed.append(rule.left(16))
		var all_on := true
		for r in rows:
			all_on = all_on and r.is_visible_in_tree() and left.encloses(r.get_global_rect())
		_ok("%s: every perk's row on the panel, no rule printed under it (%s)" % [wname, printed if not printed.is_empty() else "none"],
			all_on and rows.size() == perks.size() and printed.is_empty())
		# THE FREED HEIGHT (Jon, Dec 9: "way more space to breathe"): three equal gaps take it all, DONE at the foot
		var gaps := [cut._gap_a.gap, cut._gap_b.gap, cut._gap_c.gap]
		var hc := cut._hold_panel.get_child(0) as VBoxContainer
		var sp := hc.get_child(hc.get_child_count() - 2) as Control
		_ok("%s: the three gaps are equal, %d to %d px (%s), the space over DONE under 3 px (%d)" % [wname,
			int(c[5]), CutawayView.GAP_CAP, gaps, sp.size.y], gaps[0] == gaps[1] and gaps[1] == gaps[2]
			and gaps[0] >= int(c[5]) and gaps[0] <= CutawayView.GAP_CAP and sp.size.y < 3.0
			and sp.size_flags_vertical == Control.SIZE_EXPAND_FILL and _foot_of(cut) == hc.get_child(hc.get_child_count() - 1))
		var hug := minf(host.size.y, cut._hold_panel.get_combined_minimum_size().y)
		_ok("%s: the left panel ends under DONE and DONE is on screen (%d tall, %d for its contents, %d the view)" % [wname,
			left.size.y, hug, host.size.y], left.end.y <= host.get_global_rect().end.y + 0.5
			and left.encloses(cut._done.get_global_rect()) and absf(left.size.y - hug) <= 0.5)
		var clash := _panel_clash(cut)
		_ok("%s: nothing on the left panel overlaps or leaves it (%s)" % [wname, clash.slice(0, 4) if not clash.is_empty() else "clear"],
			clash.is_empty())
		_ok("%s: the left panel's contents fit it (%d of %d tall)" % [wname, cut._hold_panel.get_combined_minimum_size().y, left.size.y],
			cut._hold_panel.get_combined_minimum_size().y <= left.size.y + 0.5)
		cut.queue_free()
		host.queue_free()
		await _settle()
	await _check_name_plate()
	await _check_perk_scroll()


## THE PERKS' SAFETY NET (Jon, Dec 9: "if it gets SUPER long or busy .. we can have a scroll section for the
## perks?"): a hull forced to eight perks at Orvaken's heavy S scrolls them under the wheel, the theme's bar showing;
## every row reachable, whole in view and its hover its rule. Why: docs/why/CutawayView.md#left-panel
func _check_perk_scroll() -> void:
	seed_run(4242)
	Run.start_new_run(&"orvaken", int(HullData.Weight.HEAVY))
	Run.fit_chassis(&"orvaken", HullData.Weight.HEAVY, 3)
	var junk: Array[StringName] = [DB.MALFUNCTIONS[0][0]]
	Run.dross = junk
	var more: Array[StringName] = []
	for pid: StringName in DB.hull_perks:
		if pid != Run.hull.perk_id and more.size() < 7:
			more.append(pid)
	Run.hull.tier_perks = more
	var host := Control.new()
	host.size = Vector2(960, 491)
	_tree.root.add_child(host)
	var cut := CutawayView.open_over(host, null)
	for i in 4:
		await _tree.process_frame
	var perks := Run.hull.perks()
	var sc := cut._perk_scroll
	var bar := sc.get_v_scroll_bar()
	var left := cut._hold_panel.get_global_rect()
	_ok("eight perks: every one a row (%d of %d), the section scrolls with its bar showing (%d of %d px shown)" % [
		cut._perks.get_child_count(), perks.size(), sc.size.y, cut._perks.size.y], perks.size() == 8
		and cut._perks.get_child_count() == 8 and bar.visible and sc.size.y < cut._perks.size.y)
	_ok("eight perks: the panel still the view's height, DONE on it, the gaps %d px each" % cut._gap_a.gap,
		left.end.y <= host.get_global_rect().end.y + 0.5 and left.encloses(cut._done.get_global_rect())
		and cut._gap_a.gap >= CutawayView.SCROLL_AT and cut._hold_panel.get_combined_minimum_size().y <= left.size.y + 0.5)
	# the wheel moves it: a wheel-down pushed at the first row's middle (the row stops the pointer, the wheel passes)
	var at := (cut._perks.get_child(0) as Control).get_global_rect().get_center()
	var was := sc.scroll_vertical
	var wd := InputEventMouseButton.new()
	wd.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wd.pressed = true
	wd.position = at
	wd.global_position = at
	wd.factor = 1.0
	GameShell.input_target(_tree).notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	_tree.root.push_input(wd)
	for i in 3:
		await _tree.process_frame
	_ok("the wheel over a perk row scrolls the section (%d to %d)" % [was, sc.scroll_vertical], sc.scroll_vertical > was)
	var unreached: Array[String] = []
	for i in perks.size():
		var row := cut._perks.get_child(i) as Control
		sc.ensure_control_visible(row)
		for f in 2:
			await _tree.process_frame
		var rr := row.get_global_rect()
		if not sc.get_global_rect().grow(0.5).encloses(rr) or row.mouse_filter != Control.MOUSE_FILTER_STOP \
				or row.tooltip_text != Widgets.tip(String(DB.hull_perks[perks[i]].text)):
			unreached.append((row.get_child(0) as Label).text)
	_ok("each of the eight rows scrolls whole into view, its hover its rule (%s)" % [unreached if not unreached.is_empty()
		else "all"], unreached.is_empty())
	cut.queue_free()
	host.queue_free()
	await _settle()


## R'S HINT AND THE TOASTS (Jon, Dec 9: "when a player is holding and dragging a module have it show 'R TO
## ROTATE'"): gone at rest, on a hold part and on a fitted part; a part in hand (a real drag's payload) lays R TO ROTATE
## over the gap under the hold grid and hides its rule, nothing else moving; the drag over, gone; a toast in the same
## spot.
func _check_keys(wname: String, cut: CutawayView) -> void:
	var gap := cut._gap_a.get_global_rect()
	var at_rest := cut._attrs.get_global_rect()
	var r_says := "%s TO ROTATE" % Keys.describe(&"hold_turn")
	var calm := cut._attrs.get_global_rect().get_center()
	var spots: Array[Vector2] = [calm]
	for d in cut._mounts.drawn_rects():
		if d.kind == "part":
			spots.append(cut._mounts.get_global_transform() * (d.rect as Rect2).get_center())
			break
	for ic in cut._hold.get_children():
		if ic is ItemIcon and (ic as ItemIcon).held_item() != null:
			spots.append((ic as Control).get_global_rect().get_center())
			break
	var said: PackedStringArray = []
	for at in spots:
		cut._point(at)
		await _tree.process_frame
		if cut._keys.visible:
			said.append(cut._keys.text)
	cut._point(calm)
	await _tree.process_frame
	_ok("%s: with nothing in hand no line and no toast, at rest, on a fitted part or a hold part (%d spots; %s)" % [wname,
		spots.size(), ", ".join(said) if not said.is_empty() else "nothing"], said.is_empty() and not cut._keys.visible
		and not cut._say.visible and not cut._gap_a._covered and spots.size() == 3)
	var part: HoldItem = Run.cargo[0] if not Run.cargo.is_empty() else Run.installed[0]
	cut.force_drag({module = part, origin = &"cargo"}, Control.new())
	for i in 3:
		await _tree.process_frame
	var kr := cut._keys.get_global_rect()
	_ok("%s: a part in hand shows \"%s\" over the gap under the grid, its rule hidden, nothing moved (%s in %s)" % [wname,
		cut._keys.text, kr, gap], cut._carrying() and cut._keys.is_visible_in_tree() and cut._gap_a._covered
		and absf(kr.get_center().y - gap.get_center().y) <= 1.0 and kr.position.x >= gap.position.x - 0.5
		and kr.end.x <= gap.end.x + 0.5 and cut._gap_a.get_global_rect() == gap and cut._attrs.get_global_rect() == at_rest
		and cut._keys.text == r_says)
	cut._point(spots[spots.size() - 1])
	await _tree.process_frame
	_ok("%s: carried over anything it still says only \"%s\" (%s)" % [wname, r_says, cut._keys.text], cut._keys.text == r_says)
	cut._point(calm)
	cut.get_viewport().gui_cancel_drag()
	for i in 3:
		await _tree.process_frame
	_ok("%s: put down, the line goes and the rule is back" % wname, not cut._keys.visible and not cut._gap_a._covered)
	cut._toast("NO ROOM IN THE HOLD FOR A TEST", true)
	await _tree.process_frame
	var sr := cut._say.get_global_rect()
	_ok("%s: a toast stands in the same spot (%s)" % [wname, sr], cut._say.is_visible_in_tree() and not cut._keys.visible
		and absf(sr.get_center().y - gap.get_center().y) <= 1.0 and cut._gap_a._covered
		and cut._attrs.get_global_rect() == at_rest)
	cut._say_until = 0
	await _tree.process_frame
	_ok("%s: and goes when its time is up" % wname, not cut._say.visible and not cut._gap_a._covered)


## DONE's row, the panel's last.
func _foot_of(cut: CutawayView) -> Node:
	return cut._done.get_parent()


## THE NAME AND ITS PENCIL AT TWICE THEIR SIZE (Jon, Dec 9: "double the size of the ship name and the ship renaming
## icon"): FS_HEAD, the pencil's art at a whole 2x, every hull's name whole beside it, a long name of your own cut
## short without widening the panel, and the pencil's press still opening the rename prompt.
## Why: docs/why/CutawayView.md#left-panel
func _check_name_plate() -> void:
	seed_run(4242)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	Run.fit_chassis(&"graevor", HullData.Weight.MEDIUM, 0)
	var host := Control.new()
	host.size = Vector2(960, 459)
	_tree.root.add_child(host)
	var cut := CutawayView.open_over(host, null)
	for i in 4:
		await _tree.process_frame
	var pen := cut._pencil
	# the mark as tall as the name's capitals, their top and bottom its own (Jon, Dec 9: "the same height as the
	# name"), on whole pixels; its box no smaller than the 2x one's, to hit
	var nf := cut._name.get_theme_font(&"font")
	var nfs := cut._name.get_theme_font_size(&"font_size")
	var base := cut._name.global_position.y + nf.get_ascent(nfs) + ShipScreen.NameEdit.CAP_SINK
	var cap := roundf(float(nfs) * ShipScreen.NameEdit.CAP_RATIO)
	var art := pen.art_rect()
	var art_g := Rect2(pen.global_position + art.position, art.size)
	_ok("the name is set at twice the small type (%d); the pencil's mark %s, the capitals %d px from %d to %d" % [nfs,
		art_g, int(cap), int(base - cap), int(base)], nfs == UITheme.FS_BODY * 2 and UITheme.FS_BODY * 2 == UITheme.FS_HEAD
		and pen.caps_of == cut._name and is_equal_approx(art_g.size.y, cap) and is_equal_approx(art_g.size.x, cap)
		and is_equal_approx(art_g.position.y, base - cap) and is_equal_approx(art_g.end.y, base)
		and art_g.position == art_g.position.round() and art_g.position.x > cut._name.get_global_rect().end.x)
	_ok("its box is still the size it was to hit (%s)" % pen.size, pen.size.x >= CutawayView.PENCIL_HIT.x
		and pen.size.y >= CutawayView.PENCIL_HIT.y)
	# every hull's own name, whole, the pencil after it, both inside the panel
	var cut_short: Array[String] = []
	var widest := ""
	var widest_w := 0.0
	var f := cut._name.get_theme_font(&"font")
	var fs := cut._name.get_theme_font_size(&"font_size")
	for frame in DB.hull_frames:
		Run.transfer_to_hull((frame as HullData).duplicate() as HullData)
		Sig.ship_changed.emit()
		await _settle()
		var w := f.get_string_size(cut._name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if w > widest_w:
			widest_w = w
			widest = cut._name.text
		var left := cut._hold_panel.get_global_rect()
		if w > cut._name.size.x + 0.5 or not left.encloses(pen.get_global_rect()) \
				or pen.get_global_rect().position.x < cut._name.get_global_rect().end.x:
			cut_short.append(cut._name.text)
	_ok("every hull's name is whole beside its pencil (%d hulls; the widest %s, %d px; %s)" % [DB.hull_frames.size(), widest,
		widest_w, cut_short if not cut_short.is_empty() else "none cut"], cut_short.is_empty() and DB.hull_frames.size() > 0)
	# a name of your own at the cap, the widest letters: cut short at the panel's edge, the panel no wider
	var panel_w := cut._hold_panel.size.x
	Run.ship_name = "W".repeat(ShipScreen.NAME_MAX)
	Sig.ship_changed.emit()
	await _settle()
	var lr := cut._hold_panel.get_global_rect()
	_ok("a name of your own at %d letters is cut short, the panel no wider (%d to %d px) and the pencil on it" % [
		ShipScreen.NAME_MAX, panel_w, cut._hold_panel.size.x], is_equal_approx(cut._hold_panel.size.x, panel_w)
		and lr.encloses(pen.get_global_rect()) and cut._name.size.x < f.get_string_size(cut._name.text, HORIZONTAL_ALIGNMENT_LEFT,
		-1, fs).x)
	Run.ship_name = ""
	Sig.ship_changed.emit()
	await _settle()
	pen.pressed.emit()
	await _settle()
	_ok("the doubled pencil still opens the rename prompt", cut._rename != null and is_instance_valid(cut._rename))
	cut.queue_free()
	host.queue_free()
	await _settle()


## Every fitted part's cards, and nothing else (no chassis basics, Jon, Dec 8).
func _grants() -> int:
	var n := 0
	for m: ModuleData in Run.installed:
		n += m.grant_count()
	return n


## THE DECK (Jon, Dec 8; Dec 9, its block; Dec 16, the popup and the cards going in): the stack beside the mounts'
## lines under the gauges, counting the deck a fight deals from (`DeckBuilder.build`: the parts' cards and a
## malfunction, nothing free); pointed at, lit; clicked, every card in a popup (`DeckPopup`); a part lifted off and
## put back fans its cards out and in (`DeckFly`). Graevor's light at 459 and Orvaken's heavy S at LOCAL's 491.
## Why: docs/why/DeckPopup.md#the-deck-popup
func _check_deck() -> void:
	for c in [["light", HullData.Weight.LIGHT, 0, &"graevor", 459], ["orvaken heavy S", HullData.Weight.HEAVY, 3, &"orvaken", 491]]:
		var wname: String = c[0]
		seed_run(4242)
		Run.start_new_run(c[3], int(c[1]))
		Run.fit_chassis(c[3], c[1] as HullData.Weight, int(c[2]))
		Run.cargo.clear()
		var junk: Array[StringName] = [DB.MALFUNCTIONS[0][0]]
		Run.dross = junk
		var host := Control.new()
		host.size = Vector2(960, int(c[4]))
		_tree.root.add_child(host)
		var cut := CutawayView.open_over(host, null)
		for i in 4:
			await _tree.process_frame
		var st := cut._deck_stack
		var want := DeckBuilder.build().size()
		var left := cut._hold_panel.get_global_rect()
		var block := st.get_parent().get_parent() as Control
		var lines := cut._mount_line.get_global_rect()
		_ok("%s: the deck block under the gauges, its stack at the left and the lines beside it, %d px over it (%s, %s)" % [wname,
			int(block.get_global_rect().position.y - cut._attrs.get_global_rect().end.y), st.get_global_rect(), lines],
			st.is_visible_in_tree() and not st.small and not st.count and block.name == "DeckBlock"
			and block.get_index() == cut._attrs.get_index() + 1 and cut._mount_line.get_parent() == st.get_parent()
			and lines.position.x >= st.get_global_rect().end.x + CutawayView.DECK_SEP - 0.5 and left.encloses(st.get_global_rect())
			and st.get_global_rect().position.y >= cut._attrs.get_global_rect().end.y + CutawayView.DECK_AIR - 0.5
			and cut._done.get_parent().get_child_count() == 1 and cut._gap_a.get_index() == cut._hold.get_index() + 1)
		_ok("%s: it and the mounts' lines count the deck a fight deals, the malfunction in it (%d, %s)" % [wname, want,
			cut._mount_line.text.replace("\n", " / ")], st.n == want
			and cut._mount_line.text.contains("\n%d CARDS\n" % want) and want == Run.deck_size() and want == _grants() + 1)
		var clash := _panel_clash(cut)
		_ok("%s: nothing on the left panel overlaps or leaves it with the stack in (%s)" % [wname, clash.slice(0, 4) if not clash.is_empty() else "clear"],
			clash.is_empty() and cut._hold_panel.get_combined_minimum_size().y <= left.size.y + 0.5)
		_ok("%s: nothing open at rest, the stack unlit, no cards in the air" % wname, cut.deck_popup() == null and not st.lit()
			and not cut._deck_fly.busy())
		st.mouse_entered.emit()
		_ok("%s: pointed at, the stack lights, the hand pointer, a tooltip saying a click looks" % wname, st.lit()
			and st.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND and st.tooltip_text.contains("Click to look"))
		st.mouse_exited.emit()
		_ok("%s: pointed away, unlit" % wname, not st.lit())
		await _deck_popup(cut, host, wname, want, junk[0])
		await _deck_fly(cut, wname, want)
		cut.queue_free()
		host.queue_free()
		await _settle()


## The stack clicked: the deck's popup over the view with every card in deck order, on screen, scrolling, a card
## lifted when pointed at; Esc shuts it and not the view; a click on the dim shuts it.
func _deck_popup(cut: CutawayView, host: Control, wname: String, want: int, junk: StringName) -> void:
	await _click(cut._deck_stack.get_global_rect().get_center(), cut)
	await _settle()
	var pop := cut.deck_popup()
	if not _ok("%s: a click on the stack opens the deck's popup over the view" % wname, pop != null
			and pop.get_parent() == cut and pop.get_index() == cut.get_child_count() - 1):
		return
	var views: Array[CardView] = []
	for n in pop.scroller().find_children("*", "CardView", true, false):
		views.append(n as CardView)
	var deck := DeckBuilder.build()
	var same := views.size() == deck.size()
	var junk_shown := 0
	for i in mini(views.size(), deck.size()):
		same = same and views[i].card.name == deck[i].name
		if views[i].card.name == DB.malfunction(junk).name:
			junk_shown += 1
	_ok("%s: it holds every card of the deck in deck order, the malfunction last (%d of %d, %s)" % [wname, views.size(), want,
		pop.count_line()], same and junk_shown == 1 and views[-1].card.name == DB.malfunction(junk).name
		and pop.count_line() == "%d CARDS · 1 MALFUNCTION" % want)
	var view := host.get_global_rect()
	var sc := pop.scroller()
	var case := sc.get_parent().get_parent().get_parent() as Control
	var cols := 0
	for v in views:
		if is_equal_approx(v.get_global_rect().position.y, views[0].get_global_rect().position.y):
			cols += 1
	_ok("%s: the popup on screen, seven cards across, its scroll inside it (%s in %s, %d across)" % [wname,
		case.get_global_rect(), view, cols], view.encloses(case.get_global_rect()) and case.get_global_rect().encloses(sc.get_global_rect())
		and cols == mini(DeckPopup.COLS, want))
	views[0].emitted_hover(true)
	await _settle()
	var risen := pop.lift().risen()
	_ok("%s: a card pointed at rises with its readout (%s)" % [wname, risen.card.name if risen != null else "none"],
		risen != null and risen.card == views[0].card and pop.lift().get_child_count() >= 2)
	views[0].emitted_hover(false)
	await _settle()
	_ok("%s: pointed away, it goes back" % wname, pop.lift().risen() == null)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	_tree.root.push_input(esc)
	await _settle()
	_ok("%s: Esc shuts the popup and leaves the view open" % wname, cut.deck_popup() == null and cut.is_open())
	cut.open_deck()
	await _settle()
	await _click(view.position + Vector2(view.size.x - 6.0, 6.0), cut)
	_ok("%s: a click on the dim round it shuts it, the view open" % wname, cut.deck_popup() == null and cut.is_open())
	await _deck_scroll(cut, wname)


## A deck too long for the popup (fourteen malfunctions lodged): it scrolls under the wheel, and a card risen when it
## does is put back.
func _deck_scroll(cut: CutawayView, wname: String) -> void:
	var was_dross := Run.dross.duplicate()
	for i in 14:
		Run.dross.append(DB.MALFUNCTIONS[i % DB.MALFUNCTIONS.size()][0])
	cut.open_deck()
	await _settle()
	var pop := cut.deck_popup()
	var sc := pop.scroller()
	var n := sc.find_children("*", "CardView", true, false).size()
	var first := sc.find_children("*", "CardView", true, false)[0] as CardView
	first.emitted_hover(true)
	await _settle()
	var at := sc.get_global_rect().get_center()
	var wd := InputEventMouseButton.new()
	wd.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wd.pressed = true
	wd.position = at
	wd.global_position = at
	wd.factor = 1.0
	GameShell.input_target(_tree).notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	_tree.root.push_input(wd)
	for i in 3:
		await _tree.process_frame
	_ok("%s: %d cards, taller than the popup (%d px of %d), the wheel scrolls it (to %d) and puts the risen card back" % [wname,
		n, int(sc.size.y), int(sc.get_v_scroll_bar().max_value), sc.scroll_vertical], n == DeckBuilder.build().size()
		and sc.get_v_scroll_bar().max_value > sc.size.y and sc.scroll_vertical > 0 and pop.lift().risen() == null)
	pop.close()
	Run.dross.assign(was_dross)
	await _settle()


## A part lifted off into the hold plays the fit backwards: its cards lift off the stack, fan lit over the part in the
## hold and fold into it, "-N CARDS" by the lines, the count ticking down; fitted again they fan in and sweep into the
## stack, "+N CARDS" as they land; a real swap puts the old cards away before the new ones start. Stepped at 60 a
## second, the length `DeckFly.length` says; each step's cost printed (not judged: the gate runs on a busy machine).
func _deck_fly(cut: CutawayView, wname: String, want: int) -> void:
	var part: ModuleData = null
	for m: ModuleData in Run.installed:
		if m.grant_count() > 0:
			part = m
			break
	var slot := part.slot
	var at := part.mount
	var fly := cut._deck_fly
	var line_x := cut._mount_line.get_global_rect().position.x
	CutawayView.fixed_step = 1.0 / 60.0
	cut._on_lift(part)
	await cut._on_hold_drop({module = part, origin = &"hull"}, _free_cell(part))
	await _settle()
	var less := DeckBuilder.build().size()
	var k := part.grant_count()
	var said := _said(fly, "-%d CARDS" % k)
	var box := fly._local(cut._hold_box(part))
	_ok("%s: a part dropped in the hold flies its %d cards, lit, off the stack to it (%s), \"-%d CARDS\" by the lines" % [
		wname, k, box, k], fly.busy() and _flying(fly).size() == k and _all_lit(fly, DeckFly.LIT) and said != null
		and said.at.x > line_x and not box.is_equal_approx(fly._local(UiRect.of(cut._hold))) and _mirrors(fly, box))
	var frames := await _fly_frames(fly)
	_ok("%s: done in %d frames at 60 (%.2f s by `DeckFly.length`, as long as a fit), the stack and the line at %d" % [
		wname, frames, DeckFly.length(0, k), less], not fly.busy() and _flying(fly).is_empty() and st_n(cut) == less
		and cut._mount_line.text.contains("\n%d CARDS\n" % less) and absi(frames - roundi(DeckFly.length(0, k) * 60.0)) <= 3
		and is_equal_approx(DeckFly.length(0, k), DeckFly.IN_LAND))
	await cut._on_mount_drop({module = part, origin = &"cargo"}, slot, at)
	await _settle()
	var inn := _flying(fly)
	_ok("%s: fitted again, its cards fan in lit, the line still at %d and nothing said until they land" % [wname, less],
		fly.busy() and inn.size() == k and _all_lit(fly, DeckFly.LIT) and cut._mount_line.text.contains("\n%d CARDS\n" % less)
		and _said(fly, "+%d CARDS" % k) == null)
	var cost: Array[int] = []
	frames = await _fly_frames(fly, cost)
	cost.sort()
	print("  deck fly %s: %d cards in, %d frames, a step %d us median, %d us at most (headless, no drawing)" % [wname,
		part.grant_count(), frames, cost[cost.size() / 2] if not cost.is_empty() else 0, cost[-1] if not cost.is_empty() else 0])
	var plus = _said(fly, "+%d CARDS" % k)
	_ok("%s: landed in %d frames (%.2f s), the stack and the line back at %d, \"+%d CARDS\" said by the lines" % [wname,
		frames, DeckFly.length(k, 0), want, k], not fly.busy() and st_n(cut) == want
		and cut._mount_line.text.contains("\n%d CARDS\n" % want) and absi(frames - roundi(DeckFly.length(k, 0) * 60.0)) <= 3
		and plus != null and plus.at.x > line_x)
	# lifted and put straight back is no change: nothing plays
	cut._on_lift(part)
	await _settle()
	await cut._on_mount_drop({module = part, origin = &"hull"}, slot, at)
	await _settle()
	_ok("%s: a part lifted and put back where it was plays nothing" % wname, not fly.busy() and Run.installed.has(part))
	# a real swap: a twin from the hold dropped on the part's mount pushes the part into the hold
	var twin := part.duplicate(true) as ModuleData
	Run.place_in_hold(twin)
	cut._refresh()
	await _settle()
	var old_minus = _said(fly, "-%d CARDS" % k)
	var old_plus = _said(fly, "+%d CARDS" % k)
	await cut._on_mount_drop({module = twin, origin = &"cargo"}, slot, at)
	# (the view plays it once laid out: `_fly_deck` is deferred)
	await _tree.process_frame
	await _tree.process_frame
	var minus = _said(fly, "-%d CARDS" % k)
	var away := fly._local(cut._hold_box(part))
	var last_out := 0.0
	var first_in := INF
	for f in fly._flights:
		if f.tick < 0:
			last_out = maxf(last_out, f.keys[-1].t)
		else:
			first_in = minf(first_in, f.keys[0].t)
	_ok("%s: a swap flies the old part's %d cards to it in the hold (%s) and only then the twin's %d in (%.2f s, %.2f s)" % [
		wname, k, away, k, last_out, first_in], Run.installed.has(twin) and Run.cargo.has(part) and fly._flights.size() == 2 * k
		and minus != null and minus != old_minus and first_in >= last_out and _mirrors(fly, away))
	var plus_t := -1.0
	while fly.busy():
		var plus_now = _said(fly, "+%d CARDS" % k)
		if plus_t < 0.0 and plus_now != null and plus_now != old_plus:
			plus_t = fly._t
		await _tree.process_frame
	_ok("%s: the swap says \"-%d CARDS\" at once and \"+%d CARDS\" at %.2f s, as its cards land, not both at once" % [wname,
		k, k, plus_t], plus_t >= DeckFly.OUT_LEAD + DeckFly.IN_LAND - 0.02 and plus_t >= minus.life
		and st_n(cut) == want and cut._mount_line.text.contains("\n%d CARDS\n" % want))
	CutawayView.fixed_step = 0.0


## Whether the take-off's cards play a fit backwards: each starts on the stack as a back, fans out lit and face up at
## full size, and ends shrunk and faded on the middle of `box` (the part in the hold, the view's px).
static func _mirrors(fly: DeckFly, box: Rect2) -> bool:
	var n := 0
	for f in fly._flights:
		if f.tick >= 0:
			continue
		n += 1
		var a: DeckFly.Pose = f.keys[0]
		var fan: DeckFly.Pose = f.keys[1]
		var z: DeckFly.Pose = f.keys[-1]
		if not (a.p.is_equal_approx(fly._stack_mid()) and a.face == 0.0 and is_equal_approx(a.s, DeckFly.BACK_S)
				and fan.face == 1.0 and fan.s == 1.0 and fan.glow == 1.0 and z.p.is_equal_approx(box.get_center())
				and z.a == 0.0 and is_equal_approx(z.s, 0.3) and is_equal_approx(z.t, DeckFly.OUT_END)):
			return false
	return n > 0


## The newest pop with `text` the fly has said, or null.
static func _said(fly: DeckFly, text: String) -> CombatFx.Pop:
	if fly._fx == null:
		return null
	for i in range(fly._fx._pops.size() - 1, -1, -1):
		if fly._fx._pops[i].text == text:
			return fly._fx._pops[i]
	return null


static func st_n(cut: CutawayView) -> int:
	return cut._deck_stack.n


## The cards in the air, not yet let go.
static func _flying(fly: DeckFly) -> Array[CardView]:
	var out: Array[CardView] = []
	for c in fly.get_children():
		if c is CardView and not c.is_queued_for_deletion():
			out.append(c as CardView)
	return out


static func _all_lit(fly: DeckFly, ink: Color) -> bool:
	for f in fly._flights:
		if f.lit != ink:
			return false
	return not fly._flights.is_empty()


## Frames until the cards are down (a generous cap), each frame's own step timed into `cost` if given.
func _fly_frames(fly: DeckFly, cost: Array[int] = []) -> int:
	var n := 0
	while fly.busy() and n < 600:
		var t0 := Time.get_ticks_usec()
		fly._step(0.0)
		cost.append(Time.get_ticks_usec() - t0)
		await _tree.process_frame
		n += 1
	await _tree.process_frame
	return n


## Every word (its ink, not its box), button, gauge row and the hold on the left panel, pairwise: what
## overlaps, and what leaves the panel.
func _panel_clash(cut: CutawayView) -> Array[String]:
	var pr := cut._hold_panel.get_global_rect()
	var boxes: Array[Rect2] = []
	var names: Array[String] = []
	for c in cut._hold_panel.find_children("*", "Control", true, false):
		var k := c as Control
		if not k.is_visible_in_tree() or k.size.x <= 0.0 or k.size.y <= 0.0 or cut._hold.is_ancestor_of(k):
			continue
		if not (k is Label or k is Button or k is AttrBlock.Cells or k is HoldGrid):
			continue
		var r := k.get_global_rect()
		if k is Label:
			var l := k as Label
			if l.text == "":
				continue
			var w := l.get_theme_font(&"font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT,
				r.size.x if l.autowrap_mode != TextServer.AUTOWRAP_OFF else -1, l.get_theme_font_size(&"font_size")).x
			if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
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
	return bad


## THE RUN'S ROUTINES ON THE LEFT PANEL (science, plan S8): one line, "ROUTINES · N OF 9", under
## the hull's perks, the names on hover (`RoutineBox`).
## Why: docs/why/CutawayTest.md#the-runs-routines-on-the-left
func _check_routines() -> void:
	# (each case: the hull's weight, routines bought, malfunctions; the last is
	# the heavy's widest pair, both lines two digits wide, 24 px of its row to
	# spare when the two went side by side)
	var cases := []
	for pair in [["light", HullData.Weight.LIGHT], ["medium", HullData.Weight.MEDIUM], ["heavy", HullData.Weight.HEAVY]]:
		for bought in [0, 1, 9]:
			cases.append([pair, bought, 2])
	cases.append([["heavy", HullData.Weight.HEAVY], 9, 12])
	for cs in cases:
		var pair: Array = cs[0]
		var bought: int = cs[1]
		var ndross: int = cs[2]
		var wname := "%s, %d routine%s%s" % [pair[0], bought, "" if bought == 1 else "s",
			"" if ndross == 2 else ", %d malfunctions" % ndross]
		seed_run(4242)
		Run.start_new_run(&"graevor", int(pair[1]))
		var node := Run.node_at()
		node.jetsam.clear()
		node.taken.clear()
		Run.cargo.clear()
		Run.place_in_hold(_module_of(ModuleData.Slot.SYSTEM))
		Run.place_in_hold(MaterialData.of(MaterialTable.all()[0]))
		var junk: Array[StringName] = []
		for i in ndross:
			junk.append(DB.MALFUNCTIONS[0][0])
		Run.dross = junk
		Run.board_owned = PackedInt32Array([3, 3, 3] if bought == 9 else ([1, 0, 0] if bought == 1 else [0, 0, 0]))
		if not _ok("%s: the board is dealt and %d bought on it" % [wname, bought],
				Run.board.size() == 9 and Run.owned_routines().size() == bought):
			continue
		var host := Control.new()
		host.size = Vector2(960, 459)
		_tree.root.add_child(host)
		var cut := CutawayView.open_over(host, null)
		for i in 4:
			await _tree.process_frame
		var row := cut._routines
		if bought == 0:
			_ok("%s: no ROUTINES row (shown %s, %d pieces, hover \"%s\")" % [wname, row.is_visible_in_tree(), row.get_child_count(), row.tooltip_text.left(20)],
				not row.is_visible_in_tree() and row.get_child_count() == 0 and row.tooltip_text == ""
				and row._make_custom_tooltip("") == null)
		else:
			await _routine_row_on(cut, wname, bought)
		cut.queue_free()
		host.queue_free()
		await _settle()
	await _routines_after_swap()


## The row as drawn on one cutaway with `bought` routines: inside, clear, air
## kept, and its hover the routines' alone.
func _routine_row_on(cut: CutawayView, wname: String, bought: int) -> void:
	var view := cut.get_global_rect()
	var left := cut._hold_panel.get_global_rect()
	var row := cut._routines
	var rr := row.get_global_rect()
	var line := row.get_child(0) as Label if row.get_child_count() > 0 else null
	var want := "ROUTINES · %d OF 9" % bought
	_ok("%s: one line, \"%s\" (%s)" % [wname, want, line.text if line != null else "none"],
		row.is_visible_in_tree() and row.get_child_count() == 1 and line != null and line.text == want)
	_ok("%s: the row is inside the left panel and on screen (%s in %s)" % [wname, rr, left],
		rr.has_area() and left.encloses(rr) and view.encloses(rr))
	# (one row with the malfunctions, wrapping: beside them where the panel is
	# wide enough, over them where it is not)
	var dr := cut._dross.get_global_rect()
	var beside := rr.end.x <= dr.position.x and is_equal_approx(rr.position.y, dr.position.y)
	_ok("%s: under the perks, and %s the malfunctions (%d and %d px wide, in %d)" % [wname, "beside" if beside else "over",
		rr.size.x, dr.size.x, cut._tail.size.x],
		rr.position.y >= cut._perks.get_global_rect().end.y and (beside or rr.end.y <= dr.position.y))
	var crossed: PackedStringArray = []
	var pieces := {"name": cut._name, "class": cut._class, "hold": cut._hold, "attributes": cut._attrs, "mounts": cut._mount_line, "perks": cut._perks,
		"malfunctions": cut._dross, "keys": cut._keys, "DONE": cut._done}
	for nm in pieces:
		var c: Control = pieces[nm]
		if c.is_visible_in_tree() and c.get_global_rect().intersects(rr):
			crossed.append(nm)
	_ok("%s: the row crosses none of the panel's other pieces (%s)" % [wname, ", ".join(crossed) if not crossed.is_empty() else "clear"],
		crossed.is_empty())
	_ok("%s: the panel's contents still fit it (%d of %d tall)" % [wname, cut._hold_panel.get_combined_minimum_size().y, left.size.y],
		cut._hold_panel.get_combined_minimum_size().y <= left.size.y + 0.5)
	var air_a := cut._attrs.get_global_rect().position.y - cut._hold.get_global_rect().end.y
	var air_b := cut._perks.get_global_rect().position.y - cut._mount_line.get_global_rect().end.y
	_ok("%s: the hold, the attributes and the perks keep their air (%d, %d px; at least %d)" % [
		wname, air_a, air_b, CutawayView.GAP_MIN + 2], air_a >= CutawayView.GAP_MIN + 2 and air_b >= CutawayView.GAP_MIN + 2)
	_ok("%s: DONE is still on the panel" % wname, left.encloses(cut._done.get_global_rect()))
	# THE HOVER: every routine bought by name, no perk; the box takes the pointer
	# and its line lets it through; the cutaway's card shows nothing over it
	var miss := _routine_hover_misses(row)
	_ok("%s: the hover names every routine bought and no perk (%s)" % [wname, miss if miss != "" else "%d named" % bought],
		miss == "" and row.mouse_filter == Control.MOUSE_FILTER_STOP and line.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	cut._point(rr.get_center())
	await _tree.process_frame
	_ok("%s: pointing at it opens no card of the cutaway's own (one hover)" % wname, not cut._panel.visible)
	cut._show(null)


## What the routine box's hover gets wrong, "" when nothing: the panel Godot
## shows (`_make_custom_tooltip`) and the plain text behind it must each name
## every owned routine and no perk of the hull flown now.
func _routine_hover_misses(row: RoutineBox) -> String:
	var panel := row._make_custom_tooltip(row.tooltip_text) as Control
	if panel == null:
		return "no panel"
	var said: PackedStringArray = []
	for l in panel.find_children("*", "Label", true, false):
		said.append((l as Label).text)
	panel.free()
	var shown := "\n".join(said)
	var plain := row.tooltip_text
	var bad: PackedStringArray = []
	for id in Run.owned_routines():
		var nm := str(DB.routines[id].name)
		if not said.has(nm):
			bad.append("panel lacks %s" % nm)
		if not plain.contains(nm):
			bad.append("text lacks %s" % nm)
	for pid in Run.hull.perks():
		var pd: Dictionary = DB.hull_perks.get(pid, {})
		if pd.is_empty():
			continue
		var pn := str(pd.name)
		if shown.containsn(pn) or plain.containsn(pn):
			bad.append("names the perk %s" % pn)
	return ", ".join(bad)


## A HULL SWAP KEEPS THE ROUTINES (they are the flight computer's) and changes
## the perks (they are the hull's): the cutaway open on Graevor's medium with
## four bought, the ship moved into Pyrath's heavy, and the panel refreshed by
## the swap's own signal.
func _routines_after_swap() -> void:
	seed_run(4242)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	Run.cargo.clear()
	Run.board_owned = PackedInt32Array([2, 1, 1])
	var host := Control.new()
	host.size = Vector2(960, 459)
	_tree.root.add_child(host)
	var cut := CutawayView.open_over(host, null)
	for i in 4:
		await _tree.process_frame
	var names_before := Run.owned_routines().map(func(id): return str(DB.routines[id].name))
	var tip_before := cut._routines.tooltip_text
	var perks_before := _perk_tips(cut)
	var line_before := (cut._routines.get_child(0) as Label).text if cut._routines.get_child_count() > 0 else ""
	var other := DB.hull_for(&"pyrath", HullData.Weight.HEAVY)
	if not _ok("a Pyrath heavy to swap into", other != null):
		cut.queue_free()
		host.queue_free()
		return
	Run.transfer_to_hull(other.duplicate() as HullData)
	Sig.ship_changed.emit()
	await _settle()
	var line_after := (cut._routines.get_child(0) as Label).text if cut._routines.get_child_count() > 0 else ""
	var names_after := Run.owned_routines().map(func(id): return str(DB.routines[id].name))
	var miss := _routine_hover_misses(cut._routines)
	_ok("after a hull swap the same %d routines are listed (%s; %s to %s)" % [names_before.size(),
		", ".join(names_after), line_before, line_after],
		names_before.size() == 4 and names_after == names_before and line_after == line_before
		and line_after == "ROUTINES · 4 OF 9" and cut._routines.tooltip_text == tip_before and miss == "")
	_ok("and the perks changed with the hull (%s)" % Run.hull.manufacturer,
		Run.hull.manufacturer == &"pyrath" and _perk_tips(cut) != perks_before)
	cut.queue_free()
	host.queue_free()
	await _settle()


## THE GAME OVER LINE (science): the routines bought on the jumps line, "N
## routines" (one "routine"), none with none; and never DATA (gone Nov 28).
func _check_game_over() -> void:
	seed_run(4242)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	Run.death_reason = "The hull gave out."
	var go := GameOverScreen.new()
	var texts: Array[String] = []
	for state in [[0, 0, 0], [2, 1, 1], [1, 0, 0]]:
		Run.board_owned = PackedInt32Array(state)
		var l := go._stats()
		texts.append(l.text)
		l.free()
	go.free()
	var none := texts[0].split("
")
	var four := texts[1].split("
")
	var one := texts[2].split("
")
	_ok("game over, nothing bought: no routines said (%s / %s)" % [none[1], none[2]],
		none.size() >= 3 and not texts[0].containsn("routine")
		and none[1].begins_with("%d jumps · %d kills · danger " % [Run.jumps, Run.kills]))
	_ok("game over, four bought: \"4 routines\" on the jumps line, the credits after (%s / %s)" % [four[1], four[2]],
		four.size() >= 3 and four[1].contains(" · 4 routines · danger ")
		and four[2].begins_with("%d credits unspent" % Run.credits))
	_ok("game over, one bought: \"1 routine\" (%s), and DATA in none of them" % one[1],
		one.size() >= 3 and one[1].contains(" · 1 routine · ")
		and not (texts[0] + texts[1] + texts[2]).contains("DATA"))


## Every empty mount gets its words: EMPTY UTILITY was dropped for lack of room (Jon).
## Why: docs/why/CutawayTest.md#empty-mount-words
func _check_empty_words() -> void:
	var weights := [["light", HullData.Weight.LIGHT], ["medium", HullData.Weight.MEDIUM], ["heavy", HullData.Weight.HEAVY]]
	for mk: StringName in DB.STARTABLE:
		for pair in weights:
			for state in ["launched", "stripped", "crowded"]:
				var wname := "%s %s %s" % [mk, pair[0], state]
				seed_run(4242)
				Run.start_new_run(mk, int(pair[1]))
				var node := Run.node_at()
				node.jetsam.clear()
				node.taken.clear()
				Run.cargo.clear()
				Run.place_in_hold(_module_of(ModuleData.Slot.SYSTEM))
				Run.sector_jetsam(node, true).items.append(_module_of(ModuleData.Slot.WEAPON))
				var junk: Array[StringName] = [DB.MALFUNCTIONS[0][0], DB.MALFUNCTIONS[0][0]]
				Run.dross = junk
				for slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
					if state == "stripped":
						for i in Run.slots_for(slot):
							var m := Run.module_at(slot, i)
							if m != null:
								if not Run.uninstall_module(m):
									Run.installed.erase(m)
									m.mount = -1
								break
					elif state == "crowded":
						for i in Run.slots_for(slot) - 1:
							if Run.module_at(slot, i) == null:
								var m := _module_of(slot)
								m.mount = i
								Run.installed.append(m)
				Sig.ship_changed.emit()
				var host := Control.new()
				host.size = Vector2(960, 459)
				_tree.root.add_child(host)
				var cut := CutawayView.open_over(host, null)
				for i in 4:
					await _tree.process_frame
				await _empty_words_on(cut, wname)
				cut.queue_free()
				host.queue_free()
				await _tree.process_frame


func _empty_words_on(cut: CutawayView, wname: String) -> void:
	var view := cut.get_global_rect()
	var left := cut._hold_panel.get_global_rect()
	var mp := cut._mounts
	var to_cut := cut.get_global_transform().affine_inverse() * mp.get_global_transform()
	var img := cut._ship.canvas()
	var origin := cut._ship.canvas_to_local(Vector2(0, -float(cut._ship._bob_amp + cut._ship._bob_off)))
	var sc := cut._ship.art_scale()
	var k := mp.part_mag()
	var rings: Array[Rect2] = []
	var per := {}
	for sp in mp.spots():
		if sp.held == null:
			rings.append(Rect2((sp.at as Vector2) - Vector2.ONE * (MountPoints.R + 1.0) * k, Vector2.ONE * (MountPoints.R + 1.0) * k * 2.0))
			per[sp.slot] = int(per.get(sp.slot, 0)) + 1
	print("  ..   %s: %dx, empty mounts W%d S%d U%d of W%d S%d U%d" % [wname, cut.k,
		per.get(ModuleData.Slot.WEAPON, 0), per.get(ModuleData.Slot.SYSTEM, 0), per.get(ModuleData.Slot.UTILITY, 0),
		Run.slots_for(ModuleData.Slot.WEAPON), Run.slots_for(ModuleData.Slot.SYSTEM), Run.slots_for(ModuleData.Slot.UTILITY)])
	for slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
		var empties := int(per.get(slot, 0))
		if empties == 0:
			continue
		var carried := _module_of(slot)
		# Carry a part the reactor can run, as a mount is lit only for such a part.
		carried.reactor = 40
		mp.light(carried)
		mp.queue_redraw()
		await _tree.process_frame
		var lr := mp.drawn_rects()
		var leads: Array = mp.call("empty_leaders") if mp.has_method("empty_leaders") else []
		var shown := 0
		var bad: Array[String] = []
		for i in lr.size():
			if lr[i].kind != "label":
				continue
			var ra: Rect2 = lr[i].rect
			var txt: String = lr[i].text
			shown += 1
			if txt != MountPoints.empty_text(int(slot)):
				bad.append("wrong words %s" % txt)
			for j in lr.size():
				if j != i and ra.intersects(lr[j].rect):
					bad.append("on %s %s" % [lr[j].kind, lr[j].text])
			for rg in rings:
				if ra.intersects(rg):
					bad.append("on a ring")
			if _opaque_in(img, Rect2((ra.position - origin) / sc, ra.size / sc)):
				bad.append("on the hull")
			var g := to_cut * ra
			if g.position.x < cut._hold_w or g.position.y < 0.0 or g.end.x > cut.size.x or g.end.y > cut.size.y or g.intersects(left):
				bad.append("off the picture (%d,%d %dx%d)" % [g.position.x, g.position.y, g.size.x, g.size.y])
			# beside its ring, or led to it
			var led := false
			for ld in leads:
				if (ld.rect as Rect2).is_equal_approx(ra):
					led = true
			var near := INF
			for sp in mp.spots():
				if sp.held == null and (sp.slot as ModuleData.Slot) == slot:
					var at: Vector2 = sp.at
					near = minf(near, at.distance_to(Vector2(clampf(at.x, ra.position.x, ra.end.x), clampf(at.y, ra.position.y, ra.end.y))))
			if not led and near > (MountPoints.R + 16.0) * k:
				bad.append("%d px from any ring with no leader" % int(near))
		# each leader: 1 px, from its ring to its words, over nothing else drawn
		for ld in leads:
			var pts: PackedVector2Array = ld.points
			var own: Rect2 = ld.rect
			var at: Vector2 = ld.at
			if pts.is_empty():
				bad.append("an empty leader")
				continue
			if pts[0].distance_to(at) > (MountPoints.R + 4.0) * k or own.grow(3.0).has_point(pts[pts.size() - 1]) == false:
				bad.append("a leader that does not join its ring to its words")
			for p in pts:
				var px := Rect2(p, Vector2.ONE)
				for d in lr:
					if (d.rect as Rect2) != own and (d.rect as Rect2).intersects(px):
						bad.append("a leader over %s %s" % [d.kind, d.text])
						break
				for rg in rings:
					if rg.intersects(px) and not rg.has_point(at):
						bad.append("a leader over another ring")
						break
		_ok("%s: carrying a %s part, every one of its %d empty mount(s) has its words (%d, %d led), clear of everything (%s)" % [
			wname, ModuleData.Slot.keys()[slot].to_lower(), empties, shown, leads.size(),
			", ".join(bad) if not bad.is_empty() else "clear"],
			shown == empties and bad.is_empty())
		mp._unlight()
	mp.queue_redraw()
	await _tree.process_frame


## Every startable manufacturer's three hulls at S with a part on every mount: no lifted part or tag on a flame.
## Why: docs/why/CutawayTest.md#flames-kept-clear
func _check_plumes() -> void:
	for mk: StringName in DB.STARTABLE:
		for pair in [["light", HullData.Weight.LIGHT], ["medium", HullData.Weight.MEDIUM], ["heavy", HullData.Weight.HEAVY]]:
			var wname := "%s %s S" % [mk, pair[0]]
			seed_run(4242)
			Run.start_new_run(mk, int(pair[1]))
			Run.fit_chassis(mk, pair[1] as HullData.Weight, 3)
			Run.cargo.clear()
			_fill_every_mount(mk)
			Sig.ship_changed.emit()
			var host := Control.new()
			host.size = Vector2(960, 459)
			_tree.root.add_child(host)
			var cut := CutawayView.open_over(host, null)
			for i in 4:
				await _tree.process_frame
			var mp := cut._mounts
			var sc := cut._ship.art_scale()
			var flames: Array[Rect2] = []
			for b: Rect2 in cut._ship.flame_reach():
				flames.append(Rect2(cut._ship.canvas_to_local(b.position), b.size * sc))
			var rects := mp.drawn_rects()
			var parts := 0
			var on: Array[String] = []
			var clash: Array[String] = []
			for i in rects.size():
				var r: Rect2 = rects[i].rect
				if rects[i].kind == "part":
					parts += 1
				for fl in flames:
					if r.intersects(fl):
						on.append("%s %s" % [rects[i].kind, rects[i].text])
						break
				for j in range(i + 1, rects.size()):
					if r.intersects(rects[j].rect):
						clash.append("%s %s / %s %s" % [rects[i].kind, rects[i].text, rects[j].kind, rects[j].text])
			print("  ..   %s: %dx, %d parts, %d flame boxes; %s" % [wname, cut.k, parts, flames.size(), cut.fit_note])
			_ok("%s: every mount full (%d parts) and the flame's reach is known (%d engines)" % [wname, parts, flames.size()],
				parts == Run.installed.size() and parts > 0 and not flames.is_empty())
			_ok("%s: no lifted part or its words on an engine's flame (%s)" % [wname,
				", ".join(on) if not on.is_empty() else "clear"], on.is_empty())
			_ok("%s: and none on another (%s)" % [wname, ", ".join(clash) if not clash.is_empty() else "clear"], clash.is_empty())
			cut.queue_free()
			host.queue_free()
			await _tree.process_frame


## As launched at C (Jon, Dec 15: on the Nova "the coolant line and hull plating modules sit right on top of each
## other"): the Nova's HULL PLATING crosses below, and the Picker's SIGNAL BOARD above while its RANGING SCOPE,
## whose place above is too far out, stays. Why: docs/why/CutawayView.md#balanced-layout
func _check_balance() -> void:
	for case in [[&"pyrath", HullData.Weight.HEAVY, {&"plating": "below", &"coolline": "above"}, [3, 2]],
			[&"orvaken", HullData.Weight.LIGHT, {&"board": "above", &"scope": "below", &"plating": "below"}, [2, 3]]]:
		seed_run(4242)
		Run.start_new_run(case[0], int(case[1]))
		Run.cargo.clear()
		var host := Control.new()
		host.size = Vector2(960, 459)
		_tree.root.add_child(host)
		var cut := CutawayView.open_over(host, null)
		for i in 4:
			await _tree.process_frame
		var ud := _sides(cut)
		var where := {}
		var ink := Rect2(cut._ship.ink_rect())
		ink.position.y -= float(cut._ship._bob_amp)
		for slot in [ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
			var pts := Run.hull.mounts_along(slot, Run.slots_for(slot))
			for i in pts.size():
				var m := Run.module_at(slot, i)
				if m != null:
					var r := cut._mounts.part_rect(m, slot, pts[i], 1.0)
					r.position += cut._mounts.lift.get(MountPoints.spot_key(slot, i), Vector2.ZERO)
					where[m.id] = "below" if r.get_center().y >= ink.get_center().y else "above"
		var want: Dictionary = case[2]
		var right := ud[0] == int(case[3][0]) and ud[1] == int(case[3][1])
		for id: StringName in want:
			right = right and where.get(id) == want[id]
		_ok("%s %s as launched: %s, %d up and %d down (%s, %d up, %d down)" % [case[0], HullData.weight_name(case[1]), want,
			case[3][0], case[3][1], where, ud[0], ud[1]], right)
		cut.queue_free()
		host.queue_free()
		await _tree.process_frame


## [above, below]: the fitted parts by the hull's middle row as laid out.
func _sides(cut: CutawayView) -> Array[int]:
	var out: Array[int] = [0, 0]
	var ink := Rect2(cut._ship.ink_rect())
	ink.position.y -= float(cut._ship._bob_amp)
	for slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
		var pts := Run.hull.mounts_along(slot, Run.slots_for(slot))
		for i in pts.size():
			var m := Run.module_at(slot, i)
			if m == null:
				continue
			var r := cut._mounts.part_rect(m, slot, pts[i], 1.0)
			r.position += cut._mounts.lift.get(MountPoints.spot_key(slot, i), Vector2.ZERO)
			out[1 if r.get_center().y >= ink.get_center().y else 0] += 1
	return out


## A part on every mount: first as `CutawayShot fit=full` fits it (the picture Jon saw), then any gap filled.
func _fill_every_mount(mk: StringName) -> void:
	var kit: Array[ModuleData] = []
	for id in DB.modules:
		if (DB.modules[id] as ModuleData).manufacturer == mk:
			kit.append(DB.modules[id])
	kit.sort_custom(func(x: ModuleData, y: ModuleData) -> bool:
		return x.reactor > y.reactor if x.reactor != y.reactor else x.cells() < y.cells())
	for p in 2:
		for m: ModuleData in kit:
			if p == 0 and Run.installed.any(func(on: ModuleData) -> bool: return on.id == m.id):
				continue
			if Run.slots_used(m.slot) < Run.slots_for(m.slot) and Run.can_power(m):
				Run.install_module(m.duplicate(true) as ModuleData)
	for slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
		var own: Array[ModuleData] = []
		for id in DB.modules:
			var d: ModuleData = DB.modules[id]
			if d.slot == slot and d.manufacturer == mk and not d.starter_only:
				own.append(d)
		for i in Run.slots_for(slot):
			if Run.module_at(slot, i) != null:
				continue
			var m := (own[i % own.size()].duplicate(true) as ModuleData) if not own.is_empty() else _module_of(slot)
			m.mount = i
			Run.installed.append(m)


## Marked mounts must be exactly the mounts a drop lands on, found by dropping on every mount.
## Why: docs/why/CutawayTest.md#swap-marks
func _check_swap_marks() -> void:
	if _tree.root.size.x < 1000:
		_tree.root.size = Vector2i(1920, 1080)
		await _settle()
	var swaps_marked := 0
	var swaps_refused := 0
	var drops := 0
	for hull in [[&"graevor", HullData.Weight.LIGHT], [&"pyrath", HullData.Weight.MEDIUM], [&"rasken", HullData.Weight.HEAVY]]:
		for state in ["roomy", "packed"]:
			var wname := "%s %s %s" % [hull[0], HullData.weight_name(hull[1]).to_lower(), state]
			seed_run(4242)
			Run.start_new_run(hull[0], int(hull[1]))
			var node := Run.node_at()
			node.jetsam.clear()
			node.taken.clear()
			Run.cargo.clear()
			var pile := Run.sector_jetsam(node, true)
			var in_hold := {}
			var in_pile := {}
			for slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
				var sizes := _sizes_of(slot)
				var n := Run.slots_for(slot)
				for i in n:
					var was := Run.module_at(slot, i)
					if was != null:
						Run.installed.erase(was)
						was.mount = -1
					if n >= 2 and i == n - 1:
						continue
					var p := _module_of(slot, sizes[i % sizes.size()])
					p.mount = i
					Run.installed.append(p)
				in_hold[slot] = _module_of(slot, sizes[0])
				Run.place_in_hold(in_hold[slot])
				in_pile[slot] = _module_of(slot, sizes[0])
				pile.items.append(in_pile[slot])
			var crate := MaterialData.of(MaterialTable.all()[0])
			Run.place_in_hold(crate)
			if state == "packed":
				for i in 60:
					if not Run.place_in_hold(MaterialData.of(MaterialTable.all()[0])):
						break
			Sig.ship_changed.emit()
			var host := Control.new()
			host.size = Vector2(960, 459)
			_tree.root.add_child(host)
			var cut := CutawayView.open_over(host, null)
			for i in 4:
				await _tree.process_frame
			var mp := cut._mounts
			for slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
				var fitted: ModuleData = null
				for i in Run.slots_for(slot):
					if Run.module_at(slot, i) != null:
						fitted = Run.module_at(slot, i)
						break
				for c in [[in_hold[slot], &"cargo"], [fitted, &"hull"], [in_pile[slot], &"bag"]]:
					var m: ModuleData = c[0]
					var origin: StringName = c[1]
					if m == null:
						continue
					var what := "%s: a %s from the %s" % [wname, ModuleData.Slot.keys()[slot].to_lower(),
						{&"cargo": "hold", &"hull": "hull", &"bag": "pile"}[origin]]
					var snap := _snap(node)
					# what the hull marks while it is carried, and no rect moved by it
					await _lift(cut, m, origin)
					var before := _pressables(cut)
					await _drag(cut, m, origin)
					mp.queue_redraw()
					await _tree.process_frame
					var marked: Array[String] = mp.marked.duplicate()
					var framed := mp.swapped
					var moved := _rects_differ(before, _pressables(cut))
					_tree.root.gui_cancel_drag()
					await _settle()
					mp.queue_redraw()
					await _tree.process_frame
					var after_cancel := mp.marked.size() + mp.swapped + mp.pinged
					_restore(node, snap)
					await _settle()
					# where it really lands: dropped on every mount, one at a time
					var lands: Array[String] = []
					var left_lit: Array[String] = []
					var missed: Array[String] = []
					# (a drop delivered to the hull AND the part on that mount after it:
					# a part lifted and let go of anywhere also goes back on its own)
					var hit := [false]
					var on_drop := func(_p: Dictionary, _s: ModuleData.Slot, _i: int) -> void: hit[0] = true
					mp.dropped.connect(on_drop)
					for sp in mp.spots().duplicate():
						var key := MountPoints.spot_key(int(sp.slot), int(sp.index))
						hit[0] = false
						await _lift(cut, m, origin)
						await _drag(cut, m, origin)
						var at := _spot_point(mp, int(sp.slot), int(sp.index))
						if at.x == INF:
							missed.append(key)
							_tree.root.gui_cancel_drag()
						else:
							await _drop_on(mp, at, {module = m, origin = origin})
						drops += 1
						if hit[0] and Run.module_at(sp.slot as ModuleData.Slot, int(sp.index)) == m:
							lands.append(key)
						mp.queue_redraw()
						await _tree.process_frame
						if mp._lit != null or not mp.marked.is_empty() or mp.swapped > 0 or mp.pinged > 0:
							left_lit.append(key)
						_restore(node, snap)
						await _settle()
					mp.dropped.disconnect(on_drop)
					var want := lands.duplicate()
					want.sort()
					var got := marked.duplicate()
					got.sort()
					for sp in mp.spots():
						if sp.held != null and sp.held != m and (sp.slot as ModuleData.Slot) == slot:
							if marked.has(MountPoints.spot_key(int(sp.slot), int(sp.index))):
								swaps_marked += 1
							else:
								swaps_refused += 1
					_ok("%s: the mounts marked while it is carried are the ones a drop lands on (marked %s, %d framed; lands %s)%s" % [
						what, ",".join(got), framed, ",".join(want), (" (no point to drop on: %s)" % ",".join(missed)) if not missed.is_empty() else ""],
						got == want and missed.is_empty())
					_ok("%s: nothing is marked after any drop or a cancel (%s; %d after the cancel)" % [what,
						",".join(left_lit) if not left_lit.is_empty() else "clear", after_cancel],
						left_lit.is_empty() and after_cancel == 0)
					_ok("%s: the marks move or resize nothing drawn or pressed (%s)" % [what, moved if moved != "" else "same"], moved == "")
				# a crate carried: nothing marked, anywhere
			await _drag(cut, null, &"cargo", crate)
			mp.queue_redraw()
			await _tree.process_frame
			_ok("%s: a crate carried marks nothing (%d)" % [wname, mp.marked.size()], mp.marked.is_empty() and mp.swapped == 0)
			_tree.root.gui_cancel_drag()
			await _settle()
			cut.queue_free()
			host.queue_free()
			await _settle()
	_ok("the marks were tested both ways: %d fitted parts marked, %d left unmarked, %d drops" % [swaps_marked, swaps_refused, drops],
		swaps_marked > 0 and swaps_refused > 0)


## Every size of part a slot comes in, smallest first.
func _sizes_of(s: ModuleData.Slot) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for id in DB.modules:
		var m: ModuleData = DB.modules[id]
		if m.slot == s and not m.starter_only and not out.has(m.size):
			out.append(m.size)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x * a.y < b.x * b.y or (a.x * a.y == b.x * b.y and a.x < b.x))
	return out


## The ship, the hold and the pile as they are, to put back after a drop.
func _snap(node: MapGen.MapNode) -> Dictionary:
	var fit := []
	for m in Run.installed:
		fit.append([m, m.mount])
	var hold := []
	for m in Run.cargo:
		hold.append([m, m.hold_at, m.turned])
	return {fit = fit, hold = hold, taken = node.taken.duplicate()}


func _restore(node: MapGen.MapNode, s: Dictionary) -> void:
	for m in Run.installed:
		m.mount = -1
	for m in Run.cargo:
		m.hold_at = -Vector2i.ONE
	Run.installed.clear()
	for p in s.fit:
		(p[0] as ModuleData).mount = p[1]
		Run.installed.append(p[0])
	Run.cargo.clear()
	for p in s.hold:
		(p[0] as HoldItem).hold_at = p[1]
		(p[0] as HoldItem).turned = p[2]
		Run.cargo.append(p[0])
	node.taken = (s.taken as PackedInt32Array).duplicate()
	Sig.ship_changed.emit()


## Off the hull into the hand, as `MountPoints._get_drag_data` does it.
func _lift(cut: CutawayView, m: ModuleData, origin: StringName) -> void:
	if origin == &"hull" and Run.installed.has(m):
		cut._mounts.lifted.emit(m)
		await _settle()


## A REAL DRAG, the viewport's own: the payload every source hands over, from
## the place it comes from; Godot tells every control it began.
func _drag(cut: CutawayView, m: ModuleData, origin: StringName, item: HoldItem = null) -> void:
	var src: Control = cut._mounts if origin == &"hull" else cut._hold
	src.force_drag({module = item if item != null else m, origin = origin}, null)
	await _settle()


## Where a drop on this mount is aimed, in the hull's own px: the part's middle
## as drawn, or the ring's. INF if the pointer there would find another mount.
func _spot_point(mp: MountPoints, slot: int, index: int) -> Vector2:
	for sp in mp.spots():
		if int(sp.slot) != slot or int(sp.index) != index:
			continue
		var p: Vector2 = sp.at
		if sp.held != null:
			p = mp.part_rect(sp.held, sp.slot, mp.part_drawn_at(sp), mp.part_mag()).get_center()
		var i := mp.spot_at(p)
		if i < 0 or int(mp.spots()[i].slot) != slot or int(mp.spots()[i].index) != index:
			return Vector2.INF
		return p
	return Vector2.INF


## Mimics `Viewport._perform_drop`: headless, a pushed pointer never finds the hull on a drag.
func _drop_on(mp: MountPoints, p: Vector2, data: Dictionary) -> void:
	if mp._can_drop_data(p, data):
		mp._drop_data(p, data)
	_tree.root.gui_cancel_drag()
	for i in 5:
		await _tree.process_frame


## Everything the cutaway draws or takes a click on; empty mounts' words are excluded.
func _pressables(cut: CutawayView) -> Array:
	var out := []
	for d in cut._mounts.drawn_rects():
		if d.kind != "label":
			out.append(["%s %s" % [d.kind, d.text], cut._mounts.get_global_transform() * (d.rect as Rect2)])
	out.append(["the hull's control", cut._mounts.get_global_rect()])
	for c in cut._hold.get_children():
		if c is Control:
			out.append(["a hold icon", (c as Control).get_global_rect()])
	out.append(["the left panel", cut._hold_panel.get_global_rect()])
	out.append(["DONE", cut._done.get_global_rect()])
	return out


func _rects_differ(a: Array, b: Array) -> String:
	if a.size() != b.size():
		return "%d things, then %d" % [a.size(), b.size()]
	for i in a.size():
		if a[i][0] != b[i][0] or not (a[i][1] as Rect2).is_equal_approx(b[i][1]):
			return "%s %s -> %s %s" % [a[i][0], a[i][1], b[i][0], b[i][1]]
	return ""


func _point_at(cut: CutawayView, wname: String, where: String, want: ModuleData, icon: Control) -> void:
	if icon == null:
		_ok("%s: a module is there to point at in the %s" % [wname, where], false)
		return
	await _point_gp(cut, wname, where, want, icon.get_global_rect().get_center(), icon.get_global_rect())


func _point_gp(cut: CutawayView, wname: String, where: String, want: ModuleData, gp: Vector2, item := Rect2()) -> void:
	if want == null:
		_ok("%s: a module is there to point at on the %s" % [wname, where], false)
		return
	cut._show(null)
	cut._point(gp)
	await _tree.process_frame
	var card := cut._panel.get_global_rect()
	var left := cut._hold_panel.get_global_rect()
	var pop := cut._popup.get_global_rect() if cut._popup != null else Rect2()
	if not item.has_area():
		item = Rect2(gp - Vector2(4, 4), Vector2(8, 8))
	_ok("%s: pointing at a module in the %s shows the MODULES page's popup for it (%s)" % [wname, where,
		cut._shown.name if cut._shown != null else "nothing"],
		cut._shown == want and cut._panel.visible and _is_tip_for(cut, want))
	_ok("%s: and the card is on screen, clear of the left panel, the %s module%s" % [wname, where, " and the popup" if pop.has_area() else ""],
		cut.get_global_rect().encloses(card) and not card.intersects(left) and not card.intersects(item)
		and (not pop.has_area() or not card.intersects(pop)))
	cut._show(null)


## A pointed material shows its own tooltip (Jon, Oct 22); `_quiet` had hidden it.
func _point_material(cut: CutawayView, wname: String, where: String, want: MaterialData, icon: Control) -> void:
	if icon == null:
		_ok("%s: a material is there to point at in the %s" % [wname, where], false)
		return
	cut._show(null)
	cut._point(icon.get_global_rect().get_center())
	await _tree.process_frame
	var tip: Node = cut._panel_box.get_child(0) if cut._panel_box.get_child_count() == 1 else null
	var card := cut._panel.get_global_rect()
	_ok("%s: pointing at a material in the %s shows its tooltip on the card (%s)" % [wname, where,
		want.name],
		cut._shown == want and cut._panel.visible and tip is Label
		and tip.get_meta(&"item", null) == want and (tip as Label).text == MaterialIcon.tip_text(want))
	_ok("%s: and that card is clear of the left panel and the material" % wname,
		not card.intersects(cut._hold_panel.get_global_rect()) and not card.intersects(icon.get_global_rect()))
	cut._show(null)


## A left click pushed into the viewport the node is drawn in, as a pointer would.
func _click(gp: Vector2, on: Node = null) -> void:
	var vp: Viewport = on.get_viewport() if on != null else _tree.root
	# (headless, the window is 64 px square and a click past it goes nowhere)
	if vp == _tree.root and _tree.root.size.x < 1000:
		_tree.root.size = Vector2i(1920, 1080)
		await _settle()
	for down in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.position = gp
		mb.global_position = gp
		vp.push_input(mb)
		await _tree.process_frame
	await _settle()


func _popups_of(cut: CutawayView) -> int:
	var n := 0
	for c in cut.get_children():
		if c is PanelContainer and c != cut._panel and c != cut._hold_panel and not c.is_queued_for_deletion():
			n += 1
	return n


func _icon_for(g: Control, m: HoldItem) -> Control:
	if g == null:
		return null
	for c in g.get_children():
		if c is ItemIcon and (c as ItemIcon).held_item() == m and (c as Control).is_visible_in_tree():
			return c
	return null


## The card is `ModuleIcon.tip_for(m)` -- the builder the MODULES page's icons
## call -- and shows every card the module grants.
func _is_tip_for(cut: CutawayView, m: ModuleData) -> bool:
	if cut._panel_box.get_child_count() != 1:
		return false
	var tip := cut._panel_box.get_child(0)
	return tip.has_meta(&"module") and tip.get_meta(&"module") == m \
		and tip.find_children("*", "CardView", true, false).size() == m.resolved_cards().size()


## Whether a point is on the opened ship: its hull's pixels, a part, a tag, a
## ring -- what a click keeps the cutaway open on.
func _on_opened_ship(cut: CutawayView, gp: Vector2) -> bool:
	var lp := cut._mounts.get_global_transform().affine_inverse() * gp
	return cut._mounts.part_under(lp) != null or cut._mounts.hit_drawn(lp) or CutawayView.on_hull(cut._ship, lp)


## A point on the wreck's own metal, on screen, and (with the cutaway open) not
## on the opened ship; INF if none.
func _wreck_point(slot: EnemySlot, cut: CutawayView) -> Vector2:
	var view := slot.get_viewport().get_visible_rect()
	var r := slot.art.get_global_rect() if slot.art != null else slot.get_global_rect()
	for yy in range(int(r.position.y), int(r.end.y), 2):
		for xx in range(int(r.end.x) - 1, int(r.position.x), -2):
			var p := Vector2(xx, yy)
			if not view.has_point(p) or not slot._on_hull(slot.get_global_transform().affine_inverse() * p):
				continue
			if cut != null and (_on_opened_ship(cut, p) or cut._hold_panel.get_global_rect().has_point(p) 					or not cut.get_global_rect().has_point(p)):
				continue
			return p
	return Vector2.INF


func _tipless(g: Control) -> bool:
	if g == null:
		return true
	for c in g.get_children():
		if c is ItemIcon and (c as Control).tooltip_text != "":
			return false
	return true


## A wreck behind your ship cannot be opened; a dead click in a fight makes the thud (Jon).
## Why: docs/why/CutawayTest.md#real-local
func _check_local() -> void:
	seed_run(4242)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	# A WEAPON, A SYSTEM AND A UTILITY FITTED, one apiece, so LOCAL and the fight
	# have a part of every kind to leave off the hull (`_parts_on_hull`)
	_one_of_each()
	var idx := -1
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM and not n.cleared:
			idx = n.index
			break
	if idx < 0:
		_ok("a system to stand in", false)
		return
	Run.at = idx
	Run.map[idx].visited = true
	SectorScreen._approached_at = idx
	var node: MapGen.MapNode = Run.node_at()
	var wreck := Run.new_wreck(node, DB.enemies[&"cutter"])
	wreck.items.append(_module_of(ModuleData.Slot.UTILITY))
	Router.show_local()
	for i in 40:
		await _tree.process_frame
	var sc := Router.current as SectorScreen
	if not _ok("LOCAL is up", sc != null):
		return
	var made: Array = sc._view._made
	if not _ok("the wreck is drawn on LOCAL", not made.is_empty()):
		return
	await _parts_on_hull(sc, "LOCAL, fresh")
	var row_was := sc._view._row.get_global_rect()
	var ship_was := sc._view.ship_view().get_global_rect()
	# (animated, as in play: the push-in and the ease back out)
	Router.animate_in_harness = true
	var cut := sc.open_cutaway()
	var t1 := Time.get_ticks_msec()
	var came := ""
	while cut.t < 1.0 and Time.get_ticks_msec() - t1 < 3000:
		if came == "":
			came = YARD_BUY.panel_arrival(cut)
		await _tree.process_frame
	_ok("your ship opens up on LOCAL", cut != null and is_instance_valid(cut) and cut.is_open())
	_ok("its panel arrives filled, its words laid out the first frame it shows (%s)" % came, came.begins_with("ok"))
	# YOUR SHIP IN THE ZOOMED SCENE IS THE ONE THE PARTS COME OFF: LOCAL's own
	# hull and the cutaway's (undrawn) one at the same place and scale
	var own := sc._view.ship_view()
	var a0 := own.get_global_transform() * own.canvas_to_local(Vector2.ZERO)
	var b0 := cut._ship.get_global_transform() * cut._ship.canvas_to_local(Vector2.ZERO)
	var sa := own.art_scale() * own.get_global_transform().get_scale().x
	var sb := cut._ship.art_scale() * cut._ship.get_global_transform().get_scale().x
	_ok("LOCAL's own ship, zoomed, is where the parts come off (%s vs %s, %.2fx vs %.2fx)" % [a0, b0, sa, sb],
		a0.distance_to(b0) <= 1.0 and is_equal_approx(sa, sb))
	# The esc menu's blur over the zoomed scene, with nothing of the cutaway under it.
	var scrim := cut._scrim
	var bar_top := sc.get_global_rect().end.y
	_ok("the blur is the Esc menu's own shader on a fresh copy of the screen, first under everything the cutaway draws, fully on (%.2f)" % float(cut._scrim_mat.get_shader_parameter(&"amount")),
		cut.get_child(0) is BackBufferCopy and cut.get_child(1) == scrim and cut._scrim_mat.shader == CutawayView.BACKDROP
		and is_equal_approx(float(cut._scrim_mat.get_shader_parameter(&"amount")), 1.0))
	_ok("it covers the scene, not the HUD above",
		scrim.get_global_rect().is_equal_approx(cut.get_global_rect()) and cut.get_global_rect().end.y <= bar_top + 0.5
		and cut.get_global_rect().position.y >= sc.get_global_rect().position.y)
	_ok("open, the left panel sits fully on screen at the cutaway's left edge (x %d)" % cut._hold_panel.position.x,
		is_equal_approx(cut._hold_panel.position.x, 0.0) and cut.get_global_rect().encloses(cut._hold_panel.get_global_rect()))
	_ok("the hull and its parts, the left panel and the card draw after it (crisp)",
		cut._stage.get_index() > scrim.get_index() and cut._hold_panel.get_index() > scrim.get_index()
		and cut._panel.get_index() > scrim.get_index())
	_ok("the scene's own ship is hidden under it, and the cutaway's hull drawn crisp in its place",
		not own.visible and cut._ship.visible and is_equal_approx(cut._ship.self_modulate.a, 1.0))
	# EVERY PART IN THE CUTAWAY: the weapon, the system and the utility alike
	await _settle()
	_ok("the cutaway draws every fitted part, systems and utilities too (%d of %d)" % [cut._mounts.drawn, Run.installed.size()],
		cut._mounts.drawn == Run.installed.size() and Run.installed.size() == 3)
	var slot := made[0] as EnemySlot
	# THE SCENE ZOOMED WITH IT: the wreck is drawn bigger, round your ship
	_ok("the wreck is zoomed with the scene (%.1fx)" % slot.get_global_transform().get_scale().x,
		slot.get_global_transform().get_scale().x > 1.5)
	# a point on the wreck's own metal, as the slot itself reads it, on screen
	# and not covered by the opened ship; at 2x the wreck may be off the screen
	var wreck_at := _wreck_point(slot, cut)
	if wreck_at.x < INF:
		await _click(wreck_at, sc)
		_ok("with it open, a click on the wreck opens nothing and shuts the cutaway",
			sc._transfer == null and (not is_instance_valid(cut) or not cut.is_open()))
	else:
		print("  --   (the wreck is off the screen at 2x: nothing of it to click)")
		cut.close()
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(cut) and Time.get_ticks_msec() - t0 < 3000:
		await _tree.process_frame
	await _settle()
	Router.animate_in_harness = false
	_ok("shut, the scene's own ship is back", own.visible)
	_ok("shut, the scene is back at its own size and place (row %s -> %s, ship %s -> %s)" % [row_was, sc._view._row.get_global_rect(), ship_was, sc._view.ship_view().get_global_rect()],
		is_equal_approx(slot.get_global_transform().get_scale().x, 1.0) and sc._view._row.get_global_rect().is_equal_approx(row_was)
		and sc._view.ship_view().get_global_rect().is_equal_approx(ship_was))
	await _parts_on_hull(sc, "LOCAL, after the cutaway opened and shut")
	wreck_at = _wreck_point(slot, null)
	await _click(wreck_at, sc)
	_ok("with it shut, a click on the wreck opens its own screen (TransferView)", sc._transfer != null)
	sc._close_transfer()
	await _settle()
	# a fight
	Router.start_combat(DB.enemies[&"cutter"], [], false, false)
	for i in 40:
		await _tree.process_frame
	var fs := Router.current as SectorScreen
	if not _ok("a fight is up", fs != null and fs.fighting()):
		return
	await _parts_on_hull(fs, "in a fight")
	var art := fs._view.ship_view()
	var ink := Rect2(art.ink_rect())
	var on := Vector2.INF
	var c0 := art.canvas_to_local(Vector2(ink.get_center().x, ink.get_center().y - float(art._bob_amp)))
	for rad in range(0, 200, 2):
		for p in [c0 + Vector2(rad, 0), c0 - Vector2(rad, 0), c0 + Vector2(0, rad), c0 - Vector2(0, rad)]:
			if on.x == INF and CutawayView.on_hull(art, p):
				on = art.get_global_transform() * p
	var was := fs.denied_clicks
	await _click(on, fs)
	_ok("in a fight, a click on your ship opens nothing and asks for the dead-button thud (%d)" % (fs.denied_clicks - was),
		fs._cutaway == null and fs.denied_clicks == was + 1)
	_ok("and it wears no outline", not fs._ship_outline.visible)


## Parts must stay on the hull after it moves in its view (Jon: why are the modules off the ship?).
func _parts_on_hull(sc: SectorScreen, where: String) -> void:
	var art := sc._view.ship_view()
	var mp: MountPoints = null
	for c in art.get_children():
		if c is MountPoints:
			mp = c
	if not _ok("%s: your ship carries its parts' layer" % where, mp != null):
		return
	# ONLY THE GUNS ON THE HULL (Jon, Oct 23, from Geno): the system and the
	# utility stay fitted and are not drawn; counted off the last redraw
	mp.refresh()
	await _settle()
	var guns := 0
	for m in Run.installed:
		if m.slot == ModuleData.Slot.WEAPON:
			guns += 1
	_ok("%s: the hull draws its weapons alone (%d drawn, %d weapons of %d fitted)" % [where, mp.drawn, guns, Run.installed.size()],
		mp.drawn == guns and guns == 1 and Run.installed.size() == 3)
	var off := mp.strays()
	_ok("%s: every part drawn is on the hull (%s)" % [where, ", ".join(off) if not off.is_empty() else "%d on" % mp.drawn], off.is_empty())
	var amp := art._bob_amp
	var bob := art._bob_off
	art._bob_amp = 0
	art._bob_off = 0
	# (the bob stopped and settled FIRST, so the move below is the only thing
	# that changes: a stopped bob step must not be what puts the parts back)
	for i in 3:
		await _tree.process_frame
	var was := art.size
	# (moved by a whole hull's width and depth, so a part left behind cannot
	# still touch some other piece of plating and pass)
	art.size = was + Vector2(float(art._w), float(art._h)) * float(art._k) * 2.0
	for i in 3:
		await _tree.process_frame
	var moved := mp.strays()
	_ok("%s: and still on it when the hull moves in its view, unbobbing (%s)" % [where, ", ".join(moved) if not moved.is_empty() else "on"], moved.is_empty())
	art.size = was
	art._bob_amp = amp
	art._bob_off = bob
	for i in 3:
		await _tree.process_frame


## The ship down to one weapon, one system and one utility, each on its first
## mount: what it has of a kind kept, a catalogue part where it has none.
func _one_of_each() -> void:
	var keep: Array[ModuleData] = []
	for s: ModuleData.Slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
		var have: ModuleData = null
		for m in Run.installed:
			if m.slot == s:
				have = m
				break
		if have == null:
			have = _module_of(s)
		if have == null:
			continue
		have.mount = 0
		keep.append(have)
	Run.installed.assign(keep)
	Sig.ship_changed.emit()


func _opaque_in(img: Image, r: Rect2) -> bool:
	if img == null:
		return false
	for y in range(maxi(0, int(floor(r.position.y))), mini(img.get_height(), int(ceil(r.end.y)))):
		for x in range(maxi(0, int(floor(r.position.x))), mini(img.get_width(), int(ceil(r.end.x)))):
			if img.get_pixel(x, y).a > 0.1:
				return true
	return false


func _finish() -> void:
	verdict("cutawaytest")
	_tree.quit(code())


func _settle() -> void:
	for i in 2:
		await _tree.process_frame


func _icons(g: Control) -> int:
	if g == null:
		return 0
	var n := 0
	for c in g.get_children():
		if c is ItemIcon and (c as Control).visible:
			n += 1
	return n


## R turns a material too: the hold asked `HoldGrid.icon_at`, which finds only modules.
func _check_turn_material() -> void:
	var crate := _material_shaped(Vector2i(2, 1))
	if not _ok("a 2x1 material to turn (%s)" % (crate.name if crate != null else "none"),
			crate != null and Run.place_in_hold(crate)):
		return
	_cut._refresh()
	await _settle()
	var ic := _icon_for(_cut._hold, crate)
	# (the icon is freed by the refresh the turn makes, so ask before it)
	var found := ic != null
	if found:
		ShipScreen.turn_in_hold(_cut._hold, ic.get_global_rect().get_center())
	await _settle()
	var now := _icon_for(_cut._hold, crate)
	_ok("R turns a material in the cutaway's hold (%s, 2x1 -> %dx%d, drawn %s)" % [crate.name,
		crate.footprint().x, crate.footprint().y, str(now.size) if now != null else "nowhere"],
		found and crate.turned and crate.footprint() == Vector2i(1, 2) and Run.cargo.has(crate)
		and now != null and now.size.round() == ModuleIcon.footprint_box(crate))
	Run.take_from_hold(crate)
	_cut._refresh()

	var pile := Run.sector_jetsam(_node, true)
	var loose := _material_shaped(Vector2i(3, 1))
	pile.items.append(loose)
	_cut.open_popup(pile, BAR_BUTTON)
	await _settle()
	var pic := _icon_for(_cut._pop_grid, loose) as ItemIcon
	if _ok("the loot popup draws a 3x1 material (%s)" % loose.name, pic != null):
		pic.force_drag({module = loose, origin = &"bag"}, pic._ghost())
		await _settle()
		var r := InputEventKey.new()
		r.keycode = KEY_R
		r.pressed = true
		_cut._input(r)
		var held := ItemIcon.carried
		# (sizes rounded: the quarter-turn tween leaves one off by 1e-5 now and then)
		_ok("R turns a material carried off the loot popup (%s, %dx%d in the hand, %s drawn)" % [loose.name,
			loose.footprint().x, loose.footprint().y,
			str(held.size) if held != null and is_instance_valid(held) else "nothing"],
			loose.turned and loose.footprint() == Vector2i(1, 3)
			and held != null and is_instance_valid(held) and held.size.round() == ModuleIcon.footprint_box(loose))
		_tree.root.gui_cancel_drag()
		await _settle()
	loose.turned = false
	pile.items.erase(loose)
	_cut.close_popup()
	await _settle()


## A fresh material of this authored shape from the catalogue, or null.
func _material_shaped(want: Vector2i) -> MaterialData:
	for row in MaterialTable.all():
		var m := MaterialData.of(row)
		if m != null and m.size == want:
			return m
	return null


## Jon, Nov 18: every grade rings its own sound on reveal, once; a take is the plain stow.
## Why: docs/why/CutawayTest.md#loot-sounds
func _check_loot_sounds() -> void:
	var wreck := Run.new_wreck(_node, DB.enemies[&"cutter"])
	wreck.items.clear()
	var w := ModuleData.Slot.WEAPON
	var base: ModuleData = null
	for sl in ModuleData.Slot.values():
		if base == null:
			base = _module_of(sl, Vector2i.ONE)
	if not _ok("a one-cell part to grade", base != null):
		return
	# the seven grades of the ladder; CONTRABAND borrows the artifact's sound
	for r in range(ModuleData.Rarity.COMMON, ModuleData.Rarity.ARTIFACT + 1):
		var m := base.duplicate(true) as ModuleData
		DB.regrade(m, int(r))
		wreck.items.append(m)
	wreck.items.append(CreditChit.of(25))
	var names: Dictionary = {}
	var missing: Array[String] = []
	for m: HoldItem in wreck.items:
		var n := String(TransferView.tier_sound(m))
		names[n] = true
		if not ResourceLoader.exists(Audio.SFX_PATH % n):
			missing.append(n)
	_ok("every grade and the credits are a different sound, each on disk (%d for %d, missing %s)"
		% [names.size(), wreck.items.size(), missing], names.size() == wreck.items.size() and missing.is_empty())
	Audio.taping = true
	Audio.tape.clear()
	# what lands, when (game time, as the tape's), and whether it was drawn as it rang
	var landed: Array = []
	_cut.open_popup(wreck, BAR_BUTTON)
	var g: SalvageGrid = _cut._pop_grid
	g.revealed.connect(func(m: HoldItem, _i: int) -> void:
		var shown := false
		for c in g.get_children():
			if c is ItemIcon and (c as ItemIcon).held_item() == m:
				shown = (c as Control).visible
		landed.append([m, GameClock.now(), shown]))
	var reading: Array = wreck.items.duplicate()
	reading.sort_custom(func(a: HoldItem, b: HoldItem) -> bool:
		var pa: Vector2i = g._at[a]
		var pb: Vector2i = g._at[b]
		return pa.y < pb.y or (pa.y == pb.y and pa.x < pb.x))
	_ok("on opening nothing is shown yet (%d)" % _icons(g), g.revealing() and _icons(g) == 0)
	var t0 := Time.get_ticks_msec()
	while _rings().size() < 3 and Time.get_ticks_msec() - t0 < 20000:
		await _tree.process_frame
	await _settle()
	var rows := _ring_rows()
	var want: Array[String] = []
	var got: Array = []
	for k in 3:
		want.append(String(TransferView.tier_sound(reading[k])))
	for k in landed.size():
		got.append(landed[k][0])
	_ok("the first three land in reading order, each ringing its own grade (%s)" % [_rings()],
		got.size() == 3 and got == reading.slice(0, 3) and _rings() == want)
	var gaps: Array[float] = []
	for k in range(1, rows.size()):
		gaps.append(snappedf(float(rows[k][4]) - float(rows[k - 1][4]), 0.01))
	_ok("one at a time, about a second apart (%s s)" % [gaps],
		gaps.size() == 2 and gaps.all(func(x: float) -> bool: return absf(x - SalvageGrid.REVEAL_STEP) <= 0.1))
	var on_cue := landed.size() == rows.size()
	for k in mini(landed.size(), rows.size()):
		on_cue = on_cue and bool(landed[k][2]) and absf(float(landed[k][1]) - float(rows[k][4])) <= 0.05
	_ok("each sound plays as its thing appears, and it is drawn then", on_cue)
	_ok("and the fourth is still hidden", not g.shown(reading[3]))
	# a click on the grid (on a hidden cell) reveals the rest at once, with one sound: the best left
	Audio.tape.clear()
	var last: HoldItem = reading[reading.size() - 1]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = (Vector2(g._at[last]) + Vector2(0.5, 0.5)) * float(SalvageGrid.CELL)
	g._gui_input(click)
	# (the ring queue may still be spacing the last one: wait for the skip's ring; then nothing
	# else may be waiting in the queue, which is every ring still to come)
	t0 = Time.get_ticks_msec()
	while _rings().is_empty() and Time.get_ticks_msec() - t0 < 3000:
		await _tree.process_frame
	var queued: int = (g.get_meta(&"rings", []) as Array).size()
	var best: StringName = &""
	var best_g := -2
	for m: HoldItem in reading.slice(3):
		var gr := -1 if m is CreditChit else int((m as ModuleData).rarity)
		if gr > best_g:
			best_g = gr
			best = TransferView.tier_sound(m)
	_ok("a click on the grid shows the rest at once (%d of %d) with one sound, the best grade left (%s)"
		% [_icons(g), wreck.items.size(), _rings()],
		not g.revealing() and _icons(g) == wreck.items.size() and _rings() == [String(best)] and queued <= 1)
	Audio.tape.clear()
	_cut.open_popup(wreck, BAR_BUTTON)
	for i in 30:
		await _tree.process_frame
	_ok("opened again it rings nothing (%s)" % [_rings()], _rings().is_empty())
	# a take, to the hold and onto a ring: the stow, never the grade
	Audio.tape.clear()
	var top: ModuleData = wreck.items[ModuleData.Rarity.ARTIFACT]
	await _cut._on_hold_drop({module = top, origin = &"bag"}, _free_cell(top))
	await _settle()
	var said := _taped()
	_ok("taking the artifact to the hold plays the stow and no grade (%s)" % [said],
		Run.cargo.has(top) and said.has("hold_stow") and _rings().is_empty())
	var gun := _module_of(w)
	DB.regrade(gun, int(ModuleData.Rarity.LEGENDARY))
	wreck.items.append(gun)
	_cut._refresh()
	Audio.tape.clear()
	# (taken whether the ring then fits it or not: the claim comes first)
	await _cut._on_mount_drop({module = gun, origin = &"bag"}, w, 0)
	await _settle()
	said = _taped()
	_ok("taking a legendary straight onto a ring plays the stow and no grade (%s)" % [said],
		(Run.installed.has(gun) or Run.cargo.has(gun)) and said.has("hold_stow") and _rings().is_empty())
	# SECTOR LOOT: a fresh thing in the pile rings; the opened wreck's leftovers rang already
	_cut.close_popup()
	var pile := Run.sector_jetsam(_node, true)
	var fresh := base.duplicate(true) as ModuleData
	DB.regrade(fresh, int(ModuleData.Rarity.EPIC))
	pile.items.append(fresh)
	pile.scanned = false
	Audio.tape.clear()
	_cut.open_popup(Run.sector_loot(_node), BAR_BUTTON)
	t0 = Time.get_ticks_msec()
	while _cut._pop_grid != null and _cut._pop_grid.revealing() and Time.get_ticks_msec() - t0 < 20000:
		await _tree.process_frame
	for i in 10:
		await _tree.process_frame
	_ok("SECTOR LOOT rings the pile's new thing and not the opened wreck's leftovers (%s)" % [_rings()],
		_rings() == ["take_epic"] and Run.jetsam_left(_node, wreck) > 0)
	Audio.taping = false
	Audio.tape.clear()
	_cut.close_popup()
	pile.items.erase(fresh)
	_node.jetsam.erase(wreck)
	await _settle()


## Waits out a container's reveal (a second a thing), with a generous deadline.
func _until_revealed(g: SalvageGrid) -> void:
	var t0 := Time.get_ticks_msec()
	while g != null and is_instance_valid(g) and g.revealing() and Time.get_ticks_msec() - t0 < 30000:
		await _tree.process_frame


## Every sound on the tape since it was cleared, by the name asked for.
func _taped() -> Array[String]:
	var out: Array[String] = []
	for row in Audio.tape:
		out.append(str((row as Array)[6]))
	return out


## The tape's rows that are the rarity ladder.
func _ring_rows() -> Array[Array]:
	var out: Array[Array] = []
	for row in Audio.tape:
		if str((row as Array)[6]).begins_with("take_"):
			out.append(row)
	return out


## Just the rarity ladder's sounds on the tape.
func _rings() -> Array[String]:
	var out: Array[String] = []
	for n in _taped():
		if n.begins_with("take_"):
			out.append(n)
	return out


func _free_cell(m: HoldItem) -> Vector2i:
	var g := Run.hold_grid()
	for y in g.y:
		for x in g.x:
			if Run.can_place(m, Vector2i(x, y)):
				return Vector2i(x, y)
	return -Vector2i.ONE


## A part the reactor cannot carry is refused in the cutaway and not lit; it once bolted on.
## Why: docs/why/CutawayTest.md#reactor-rule
func _check_power() -> void:
	seed_run(4242)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	Run.cargo.clear()
	var host := Control.new()
	host.size = Vector2(960, 459)
	_tree.root.add_child(host)
	var cut := CutawayView.open_over(host, null)
	for i in 4:
		await _tree.process_frame
	var w := ModuleData.Slot.WEAPON
	# an empty weapon mount: the first one's part taken off the ship altogether
	var off := Run.module_at(w, 0)
	if off != null:
		Run.installed.erase(off)
		off.mount = -1
	var free := Run.power_cap() - Run.power_draw()
	# a weapon the reactor cannot carry: a real one, drawn a cell longer than
	# the room left (it raises no reactor of its own)
	var heavy := _module_of(w)
	heavy.reactor = 0
	heavy.affixes.clear()
	heavy.size = Vector2i(1, maxi(1, free + 1))
	heavy.hold_at = -Vector2i.ONE
	_ok("a weapon of %d cells is past the reactor's %d free" % [heavy.cells(), free],
		not Run.can_power(heavy) and Run.module_at(w, 0) == null)
	var said: Array[String] = []
	var hear := func(t: String, _k: StringName) -> void: said.append(t)
	Sig.log_line.connect(hear)
	_ok("its mount is not lit for it while it is carried",
		not cut._mounts.takes(heavy, &"cargo", w, 0))
	var before := Run.installed.duplicate()
	await cut._on_mount_drop({module = heavy, origin = &"cargo"}, w, 0)
	await _settle()
	_ok("dropped there, it is refused and nothing moves", Run.installed == before and Run.module_at(w, 0) == null)
	_ok("and the log says why (%s)" % ", ".join(said),
		said.has("The reactor cannot carry %s." % heavy.name))
	Sig.log_line.disconnect(hear)
	# the same refusal through the ship's other door: off the dock
	Run.pad.append(heavy)
	_ok("the transfer screen's rule agrees: off the dock it is refused too",
		not Run.pad_to_mount(heavy, w, 0) and Run.module_at(w, 0) == null)
	Run.pad.erase(heavy)
	# a part it can carry, on the same mount
	var light := _module_of(w)
	light.reactor = 0
	light.affixes.clear()
	light.size = Vector2i.ONE
	light.hold_at = -Vector2i.ONE
	if _ok("the reactor has a free cell for a one-cell part (%d)" % free, free >= 1):
		_ok("a one-cell weapon is lit for the same mount", cut._mounts.takes(light, &"cargo", w, 0))
		await cut._on_mount_drop({module = light, origin = &"cargo"}, w, 0)
		await _settle()
		_ok("and fitted there", Run.module_at(w, 0) == light)
	cut.close()
	host.queue_free()
	for i in 3:
		await _tree.process_frame


func _module_of(s: ModuleData.Slot, want: Vector2i = Vector2i.ZERO) -> ModuleData:
	for id in DB.modules:
		var m: ModuleData = DB.modules[id]
		if m.slot != s or m.starter_only:
			continue
		if want != Vector2i.ZERO and m.size != want:
			continue
		return m.duplicate(true) as ModuleData
	return null


## The perk rows' hovers, one string.
func _perk_tips(cut: CutawayView) -> String:
	var out: PackedStringArray = []
	for r in cut._perks.get_children():
		out.append((r as Control).tooltip_text)
	return "|".join(out)


## THE REFIT VIEW'S MALFUNCTIONS EXPLAINED (Jon, Dec 17, "Refit view too": yes): beside the cards, each word they print
## with its sentence, once, in a box as tall as its lines; its x2 beside the card.
func _dross_words(wname: String, cut: CutawayView) -> void:
	var said: Array[String] = []
	for l in cut._panel_box.find_children("*", "Label", true, false):
		said.append((l as Label).text)
	var card := DB.malfunction(Run.dross[0])
	var missing: Array[String] = []
	for kw: Array in card.keywords():
		if said.count(String(kw[0]).to_upper()) != 1 or not said.has(String(kw[1])):
			missing.append(String(kw[0]))
	var box := cut._panel_box.find_children("*", "PanelContainer", true, false)
	var ro := box[0] as Control if not box.is_empty() else null
	_ok("%s: its words beside it, each once (%s; missing %s), the count %s" % [wname, ", ".join(card.keyword_terms()),
		missing, "x2" if said.has("x2") else "gone"], not card.keywords().is_empty() and missing.is_empty() and said.has("x2")
		and ro != null and ro.size.y <= ro.get_combined_minimum_size().y + 1.0)
