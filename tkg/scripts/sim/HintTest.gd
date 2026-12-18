extends Harness

## THE SHIP SHOWS YOU (Jon, Dec 8): the stall cues, one at a time, retiring; the first fight's
## card and the hold's new part lit and hopping until picked up, never played or moved for the
## player; the interface fixes that stay with TUTORIAL OFF. Steps the hints' clock by hand.
## Why: docs/why/HintTest.md#test-overview

var _tree: SceneTree


func run(tree: SceneTree) -> void:
	_tree = tree
	await tree.process_frame
	Hints.forced = true
	Hints.set_process(false)
	Hints.set_tutorial(true)
	Rng.forced = 4242
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	Hints.reset()
	_ok("the hints' file is the harness's own (%s), not the player's" % Hints.store_path(),
		Hints.store_path() != DisplaySettings.PATH)
	var n := _system()
	if not _ok("a system to stand in", n != null):
		return _end()
	await _stall_rule(n)
	await _pointer_moving(n)
	await _clicking_nothing(n)
	await _one_at_a_time(n)
	await _retire(n)
	await _danger(n)
	await _chart()
	await _map(n)
	await _local_tab(n)
	await _loot(n)
	await _part(n)
	await _first_foe(n)
	await _fight()
	await _lock_first()
	await _heat()
	await _off(n)
	_end()


func _end() -> void:
	Hints.forced = false
	Hints.set_tutorial(true)
	Hints.reset()
	Hints.set_process(true)
	print("")
	verdict("hinttest")
	_tree.quit(1 if _fails > 0 else 0)


# ------------------------------------------------------------------ the stall

## Six seconds without progress and the row lights; progress starts the six again; using it puts it out.
func _stall_rule(n: MapGen.MapNode) -> void:
	var sc := await _local(n)
	if not _ok("LOCAL is up and idle", sc != null and Hints.local_idle(sc)):
		return
	await _until_any([&"scan", &"plot"])
	await _stall(0.3)
	var id := Hints.candidate()
	_ok("LOCAL at rest: the bridge's tag is the row (%s)" % id, id == &"scan" or id == &"plot")
	await _stall(5.4)
	_ok("5.7 s of nothing: not lit yet", Hints.lit() == &"")
	# (progress: the hold changed, as a part moved does)
	Sig.ship_changed.emit()
	await _stall(5.0)
	_ok("progress at 5.7 s: 5 s after it, still not lit", Hints.lit() == &"")
	await _stall(1.2)
	_ok("6 s after the last progress: lit (%s)" % Hints.lit(), Hints.lit() == id)
	var ch := Hints.ship_choices(sc)
	var tag := ch.tag_named("ScanSector" if id == &"scan" else "PlotJump") if ch != null else null
	var seen_k := 0.0
	for i in 20:
		await _stall(0.1)
		seen_k = maxf(seen_k, tag.cue if tag != null else 0.0)
	_ok("the bridge's tag wears the cue, breathing (peak %.2f)" % seen_k, tag != null and seen_k > 0.8)
	await _stall(30.0)
	_ok("ignored for 30 s more: still lit (it never rests)", Hints.lit() == id)
	if id == &"scan":
		Router.show_system()
	else:
		Router.show_starchart()
	await Harness.frames(_tree, 30)
	await _stall(0.1)
	_ok("its thing done: out, and not counted toward retiring it",
		Hints.lit() == &"" and Hints.unprompted(id) == 0 and (tag == null or not is_instance_valid(tag) or tag.cue == 0.0))


## The pointer moving every frame: the cue still lights at 6 s; progress starts the six again
## (Jon, Dec 15: "Inactivity and confusion are different player behaviors"; Dec 16, progress only).
func _pointer_moving(n: MapGen.MapNode) -> void:
	Hints.reset()
	var sc := await _local(n)
	if not _ok("(moving) LOCAL is up and idle", sc != null and Hints.local_idle(sc)):
		return
	# (timed from the row coming up, its clock at 0: LOCAL may take a moment to settle)
	await _row()
	var mm := InputEventMouseMotion.new()
	var lit_at := -1.0
	for i in 100:
		mm.relative = Vector2(3, -2) if i % 2 == 0 else Vector2(-2, 3)
		mm.position = _empty_spot() + mm.relative
		_tree.root.push_input(mm)
		await _stall(0.1)
		if lit_at < 0.0 and Hints.lit() != &"":
			lit_at = (i + 1) * 0.1
	_ok("the pointer moving every frame for 10 s: lit at 6 s (%.1f s, %s)" % [lit_at, Hints.lit()],
		absf(lit_at - Hints.STALL_S) < 0.05 and Hints.lit() != &"")
	Hints.reset()
	await _local(n)
	await _stall(5.0)
	Sig.ship_changed.emit()
	for i in 50:
		mm.relative = Vector2(3, 0)
		mm.position = _empty_spot() + mm.relative
		_tree.root.push_input(mm)
		await _stall(0.1)
	_ok("progress at 5 s, the pointer moving after it: 5 s on, still not lit", Hints.lit() == &"")
	await _stall(1.2)
	_ok("6 s after the progress: lit (%s)" % Hints.lit(), Hints.lit() != &"")
	Hints.reset()
	await _local(n)


## Clicking empty space every second is not progress: the cue lights at 6 s all the same (Jon, Dec 16).
## Why: docs/why/Hints.md#the-stall
func _clicking_nothing(n: MapGen.MapNode) -> void:
	Hints.reset()
	var sc := await _local(n)
	if not _ok("(clicking) LOCAL is up and idle", sc != null and Hints.local_idle(sc)):
		return
	var id := await _row()
	var lit_at := -1.0
	for i in 100:
		if i % 10 == 0:
			for down: bool in [true, false]:
				_tree.root.push_input(_click(_empty_spot(), down))
		await _stall(0.1)
		if lit_at < 0.0 and Hints.lit() != &"":
			lit_at = (i + 1) * 0.1
	_ok("a click on empty space every second for 10 s: lit at 6 s all the same (%.1f s, %s)" % [lit_at, Hints.lit()],
		absf(lit_at - Hints.STALL_S) < 0.05 and Hints.lit() == id and id != &"")
	_ok("and the clicks opened nothing: the same LOCAL, nothing up on it",
		Router.current == sc and Hints.visible_transfer(sc) == null and Hints._cut_of(sc) == null)
	Hints.reset()
	await _local(n)


## A left click on `at`, pressed or let go, as a real one comes in.
static func _click(at: Vector2 = Vector2.ZERO, down: bool = true) -> InputEventMouseButton:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = down
	mb.position = at
	mb.global_position = at
	return mb


## Open space on LOCAL, above your ship and below the goal line: nothing there takes a click.
func _empty_spot() -> Vector2:
	return _tree.root.get_visible_rect().size * Vector2(0.5, 0.3)


## Two rows true: only the higher lights; nothing else wears a cue.
func _one_at_a_time(n: MapGen.MapNode) -> void:
	var wreck := Run.new_wreck(n, DB.enemies[&"cutter"])
	wreck.items.append(CreditChit.of(40))
	var sc := await _local(n)
	await _until_row(&"wreck")
	await _stall(6.3)
	var sl := Hints.wreck_slot(sc)
	_ok("a wreck with something in it and the bridge's tag: the wreck's row wins (%s)" % Hints.lit(),
		Hints.lit() == &"wreck" and sl != null)
	var others := 0.0
	var ch := Hints.ship_choices(sc)
	for nm: String in ["ScanSector", "PlotJump", "FitPart"]:
		var t := ch.tag_named(nm) if ch != null else null
		if t != null:
			others = maxf(others, t.cue)
	var wk := 0.0
	for i in 10:
		await _stall(0.1)
		wk = maxf(wk, sl._cue if sl != null else 0.0)
	_ok("one cue at a time: the wreck's corners breathe (%.2f), no tag lit (%.2f)" % [wk, others],
		wk > 0.5 and others == 0.0 and sl != null and sl.mark.visible)
	# (emptied: the wreck's row is no longer true)
	wreck.items.clear()
	await _local(n)


## Done twice before it lit: retired, kept in the file, and the next row lights instead.
func _retire(n: MapGen.MapNode) -> void:
	Hints.reset()
	await _local(n)
	var id := await _row()
	for i in 2:
		# A visit counts only while its row is the candidate and once the screen is up (gate, Dec 17).
		await _until_row(id)
		if id == &"scan":
			Router.show_system()
		else:
			Router.show_starchart()
		await Harness.frames(_tree, 30)
		for k in 120:
			if Router.current is SystemMapScreen or Router.current is StarchartScreen:
				break
			await _tree.process_frame
		await _stall(0.1)
		await _local(n)
		await _stall(0.1)
	_ok("%s done twice before it lit: retired (%d)" % [id, Hints.unprompted(id)], Hints.retired(id))
	Hints.reload()
	_ok("retired across a reload of the file (the next run keeps it)", Hints.retired(id))
	await _stall(8.0)
	_ok("LOCAL at rest 8 s: the retired row does not light (%s)" % Hints.lit(), Hints.lit() != id)
	Hints.reset()
	_ok("REPLAY TUTORIAL unretires it", not Hints.retired(id))


## The danger tags: red, every run, and no stall cue under them on LOCAL.
func _danger(n: MapGen.MapNode) -> void:
	var fuel := Run.fuel
	Run.fuel = 3
	Sig.resources_changed.emit()
	var sc := await _local(n)
	var t := await _fuel_tag(sc)
	_ok("the tank under a third: ENGINES: FUEL LOW, a danger tag (%s)" % (t.verb if t != null else "none"),
		t != null and t.danger and t.verb.contains("FUEL LOW"))
	_ok("its second line names a dock or says none (%s)" % (t.cost if t != null else ""),
		t != null and (t.cost.begins_with("DOCK") or t.cost == "NO DOCK IN REACH"))
	await _stall(7.0)
	_ok("danger up: no stall cue lights on LOCAL (%s)" % Hints.lit(), Hints.lit() == &"")
	Run.fuel = fuel
	Sig.resources_changed.emit()
	var hp := Run.hp
	Run.hp = maxi(1, Run.max_hp() / 5)
	Sig.resources_changed.emit()
	sc = await _local(n)
	var h: ShipChoices.Tag = null
	for i in 90:
		await _tree.process_frame
		var ch := Hints.ship_choices(sc)
		h = ch.tag_named("HullLow") if ch != null else null
		if h != null:
			break
	_ok("the hull under a quarter: PLATING: HULL LOW / REPAIR AT A DOCK",
		h != null and h.danger and h.cost == "REPAIR AT A DOCK")
	Run.hp = hp
	Sig.resources_changed.emit()
	await _local(n)


# ------------------------------------------------------------------ SECTOR LOOT

## SECTOR LOOT's door (Jon, Dec 8: "the tutorial could have it glow or something"): under a wreck
## with parts left and STORAGE: FIT THE NEW PART; lit in the cue look on the door; its press is done;
## the pile opened twice unprompted retires it; a danger tag outranks it; the LOCAL tab's row too.
func _loot(n: MapGen.MapNode) -> void:
	Hints.reset()
	var pile := Run.sector_jetsam(n, true)
	pile.items.append(CreditChit.of(30))
	var wreck := Run.new_wreck(n, DB.enemies[&"cutter"])
	wreck.items.append(CreditChit.of(40))
	var gun: ModuleData = null
	for x in Run.installed:
		if x.slot == ModuleData.Slot.WEAPON:
			gun = x
	if gun != null:
		Run.uninstall_module(gun)
	var sc := await _local(n)
	_ok("loose things, a wreck with parts and a part to fit: the wreck's row (%s)" % await _row(), Hints.candidate() == &"wreck")
	wreck.items.clear()
	sc = await _local(n)
	# STORAGE's cue needs its FIT THE NEW PART tag; without it the row falls to SECTOR LOOT (gate, Dec 17).
	await _ship_tag(sc, "FitPart")
	await _stall(0.1)
	_ok("the wreck emptied: STORAGE: FIT THE NEW PART's row, over SECTOR LOOT's (%s, LOCAL's next %s)" % [
		Hints.candidate(), Hints.local_next()],
		Hints.candidate() == &"hold" and Hints.fitting_part() != null and Hints.local_next() == &"hold")
	if gun != null:
		Run.install_module(gun)
	sc = await _local(n)
	await _stall(0.1)
	_ok("the part fitted: SECTOR LOOT's row (%s)" % Hints.candidate(), Hints.candidate() == &"loot")
	await _stall(5.8)
	_ok("5.9 s: not lit yet", Hints.lit() == &"")
	await _stall(0.4)
	var door := LocalTag.word_on(sc, "SectorLoot")
	var mk: Hints.CueMark = Hints._mark
	_ok("6 s: the door lit in the cue look, round the door (%s, %s)" % [Hints.lit(), mk.rect if mk != null else Rect2()],
		Hints.lit() == &"loot" and door != null and mk != null and mk.rect == door.get_global_rect() and mk.level > 0.0)
	var ch := Hints.ship_choices(sc)
	var others := 0.0
	for nm: String in ["ScanSector", "PlotJump", "FitPart"]:
		var t := ch.tag_named(nm) if ch != null else null
		if t != null:
			others = maxf(others, t.cue)
	_ok("one cue at a time: no tag lit (%.2f)" % others, others == 0.0)
	door.pressed.emit()
	await Harness.frames(_tree, 10)
	await _stall(0.1)
	_ok("its press: out, and not counted toward retiring it (%d)" % Hints.unprompted(&"loot"),
		Hints.lit() == &"" and Hints.unprompted(&"loot") == 0)
	await _shut_pile(sc)
	# DANGER OUTRANKS IT
	Run.fuel = 3
	Sig.resources_changed.emit()
	sc = await _local(n)
	await _stall(7.0)
	_ok("danger up: the door stays dark (%s)" % Hints.lit(), Hints.lit() == &"")
	Run.fuel = Run.fuel_cap()
	Sig.resources_changed.emit()
	# THE LOCAL TAB: on the sector map, LOCAL's next row is SECTOR LOOT
	_ok("from the map, LOCAL's next is SECTOR LOOT (%s)" % Hints.local_next(), Hints.local_next() == &"loot")
	# DONE TWICE BEFORE IT LIT: retired, and STORAGE: FIT THE NEW PART lights in its place
	for i in 2:
		sc = await _local(n)
		# (LOCAL just opened, which is progress: the door is not lit when it is pressed)
		await _stall(0.1)
		_ok("opened by hand, not lit (%s)" % Hints.lit(), Hints.lit() == &"")
		sc._open_loose()
		await Harness.frames(_tree, 10)
		await _stall(0.1)
		await _shut_pile(sc)
	_ok("the pile opened twice before it lit: retired (%d)" % Hints.unprompted(&"loot"), Hints.retired(&"loot"))
	sc = await _local(n)
	# The bridge's tag can come late on ONE's LOCAL, and the clock counts only once it is the row (gate, Dec 17).
	await _until_any([&"scan", &"plot"])
	await _stall(6.3)
	_ok("retired: the next row down, the bridge's, lights instead (%s)" % Hints.lit(),
		Hints.lit() == &"scan" or Hints.lit() == &"plot")
	pile.items.clear()
	Hints.reset()
	await _local(n)


func _shut_pile(sc: SectorScreen) -> void:
	if sc._transfer != null:
		sc._transfer._done.pressed.emit()
	for i in 120:
		await _tree.process_frame
		if sc._transfer == null:
			break
	await Harness.frames(_tree, 4)
	await _stall(0.1)


# ------------------------------------------------------------------ the chart and the map

func _chart() -> void:
	Hints.reset()
	Router.show_starchart()
	await Harness.frames(_tree, 40)
	var ch := Router.current as StarchartScreen
	if not _ok("the chart is up", ch != null):
		return
	_ok("nothing picked: the grey plate says PICK A STAR (%s)" % ch._jump.text,
		ch._jump.text == "PICK A STAR" and ch._jump.disabled)
	var off := ch._jump.get_theme_stylebox("disabled")
	_ok("PICK A STAR sits in the middle of its plate (margins %d over, %d under)" % [off.content_margin_top, off.content_margin_bottom],
		off.content_margin_top == off.content_margin_bottom and ch._jump_to.text == "")
	var heads: Node = ch._neigh.get_child(0) if ch._neigh.get_child_count() > 0 else null
	_ok("DANGER and FUEL head the in-range list", heads is StarchartScreen.ListHeads)
	await _stall(6.3)
	_ok("6 s on the chart: the easiest star's row lights (%s)" % Hints.lit(), Hints.lit() == &"star")
	for c in ch._neigh.get_children():
		if (c as Node).has_meta(&"node"):
			(c as Button).pressed.emit()
			break
	await Harness.frames(_tree, 4)
	await _stall(0.1)
	_ok("a star picked: out, and the plate no longer says PICK A STAR (%s)" % ch._jump.text,
		Hints.lit() == &"" and ch._jump.text != "PICK A STAR")


func _map(n: MapGen.MapNode) -> void:
	Hints.reset()
	if n.options.is_empty():
		_plant_event(n)
	Router.show_system()
	await Harness.frames(_tree, 40)
	var map := Router.current as SystemMapScreen
	if not _ok("the sector map is up on its list", map != null and map.panel != null and map.panel.mode == &"list"):
		return
	var ev := -1
	var facts := -1
	var kids: Array[Node] = map.panel._box.get_children()
	for i in kids.size():
		var k: Node = kids[i]
		if ev < 0 and k is Label and String((k as Label).text).begins_with("EVENTS"):
			ev = i
		if facts < 0 and k is HBoxContainer and k.get_child_count() > 0 and k.get_child(0) is Label \
				and (k.get_child(0) as Label).text == "CLASS":
			facts = i
	_ok("the star's facts stand above the events (CLASS at %d, events at %d)" % [facts, ev], facts >= 0 and ev > facts)
	var first: Array[Variant] = map.panel.first_open_card()
	_ok("an open event card to point at", not first.is_empty())
	await _stall(6.3)
	_ok("6 s on the map: the first open event lights (%s)" % Hints.lit(), Hints.lit() == &"event")


# ------------------------------------------------------------------ the LOCAL tab

## The sector map with no event and the bay waiting on LOCAL: the HUD's LOCAL tab lights after
## the stall; clicking it uses it and the bay lights next. Dark under danger, with TUTORIAL OFF,
## with nothing on LOCAL but the bridge; retires as the others do.
func _local_tab(n: MapGen.MapNode) -> void:
	Hints.reset()
	var st: MapGen.MapNode = null
	for raw in Run.map:
		if (raw as MapGen.MapNode).type == MapGen.NodeType.STATION:
			st = raw
			break
	if not _ok("a station system to arrive at", st != null):
		return
	Run.at = st.index
	st.visited = true
	SectorScreen._approached_at = st.index
	var hud := Router.hud
	# (arrived alongside the station, as a jump in does; the game's own doors, `DockMouth.live`)
	Router.park_at_station(st)
	ZoomLadder.force = 1
	await _map_up()
	print("  at the station's bay: %s, doors %s" % [Router.at_station(st), ZoomLadder.chosen()])
	_ok("arrived: the map has no event of its own, the bay is LOCAL's next thing (%s)" % Hints.local_next(),
		not ShipChoices.open_event_here() and Hints.local_next() == &"dock")
	await _stall(5.7)
	_ok("5.7 s: not lit yet", Hints.lit() == &"")
	await _stall(0.6)
	_ok("6 s on the map with nothing to light: the LOCAL tab lights (%s)" % Hints.lit(), Hints.lit() == &"local")
	var peak := 0.0
	for i in 20:
		await _stall(0.1)
		if Hints._mark != null and Hints._mark.rect == hud.tab_rect(&"local"):
			peak = maxf(peak, Hints._mark.level)
	_ok("the tab wears the cue look, breathing (peak %.2f)" % peak, peak > 0.8)
	hud._tab_sector.pressed.emit()
	await Harness.frames(_tree, 40)
	await _stall(0.1)
	_ok("clicked: LOCAL up, the tab's cue used, not counted toward retiring it",
		Router.current is SectorScreen and Hints.lit() == &"" and Hints.unprompted(&"local") == 0)
	await _stall(6.3)
	_ok("then the bay lights (%s)" % Hints.lit(), Hints.lit() == &"dock")

	# a danger tag up: dark
	Run.fuel = 3
	Sig.resources_changed.emit()
	await _map_up()
	await _stall(6.3)
	_ok("a danger tag up: the LOCAL tab stays dark (%s)" % Hints.lit(), Hints.lit() == &"")
	Run.fuel = Run.fuel_cap()
	Sig.resources_changed.emit()
	# TUTORIAL OFF: dark
	Hints.set_tutorial(false)
	await _map_up()
	await _stall(6.3)
	_ok("TUTORIAL OFF: the LOCAL tab stays dark", Hints.lit() == &"")
	Hints.set_tutorial(true)
	# done twice before it lit: retired
	Hints.reset()
	for i in 2:
		await _map_up()
		await _stall(0.5)
		hud._tab_sector.pressed.emit()
		await Harness.frames(_tree, 40)
		await _stall(0.1)
	_ok("LOCAL clicked twice before the tab lit: retired (%d)" % Hints.unprompted(&"local"), Hints.retired(&"local"))
	await _map_up()
	await _stall(8.0)
	_ok("retired: 8 s on the map, the tab stays dark (%s)" % Hints.lit(), Hints.lit() != &"local")
	# a system with nothing left on the map or on LOCAL but the bridge: dark
	Hints.reset()
	Run.at = n.index
	SectorScreen._approached_at = n.index
	OptionTable.ensure(n)
	for i in n.options.size():
		if not n.taken.has(MapGen.OPTION_SITE + i):
			n.taken.append(MapGen.OPTION_SITE + i)
		n.results[i] = MapGen.R_DONE
	await _map_up()
	await _stall(8.0)
	_ok("no event and only the bridge on LOCAL (%s): the tab stays dark (%s)" % [Hints.local_next(), Hints.lit()],
		Hints.local_next() == &"" and Hints.lit() == &"")
	n.taken.clear()
	n.results.clear()
	ZoomLadder.force = -1


func _map_up() -> void:
	Router.show_system()
	await Harness.frames(_tree, 40)
	await _stall(0.1)


# ------------------------------------------------------------------ the hold's new part

## Lit and hopping after 6 s, out on a pickup, never moved; again only once the ship reopens.
func _part(n: MapGen.MapNode) -> void:
	Hints.reset()
	var sc := await _local(n)
	var m: ModuleData = null
	for x in Run.installed:
		if x.slot == ModuleData.Slot.WEAPON:
			m = x
	if not _ok("a gun to take off, so the hold has a part a free mount takes", m != null and Run.uninstall_module(m)):
		return
	_ok("the part fits a free mount (`Hints.fitting_part`)", Hints.fitting_part() == m)
	var cut := await _open_ship(sc)
	if not _ok("your ship opens", cut != null):
		return
	_ok("open: the new part is the row (%s)" % await _row(), Hints.candidate() == &"part")
	await _stall(5.8)
	var icon := Hints.part_icon(cut, m)
	_ok("5.8 s with your ship open: the part is not lit yet", icon != null and CueHop.of(icon) == null)
	await _stall(0.4)
	_ok("6 s: the new part lit (%s)" % Hints.lit(), Hints.lit() == &"part" and icon != null and CueHop.of(icon) != null)
	if icon == null:
		return
	var y0 := icon.position.y
	var lo := y0
	for i in 60:
		await _tree.process_frame
		lo = minf(lo, icon.position.y)
	_ok("it hops (rose %.0f px)" % (y0 - lo), y0 - lo >= 3.0)
	await _stall(20.0)
	_ok("20 s more: the game moved nothing (in the hold, mounts unlit)",
		Run.cargo.has(m) and not Run.installed.has(m) and cut._mounts._lit == null and CueHop.of(icon) != null)
	cut._mounts.light(m, &"cargo")
	await _stall(0.1)
	_ok("picked up (the mounts lit for it): out", Hints.lit() == &"" and CueHop.of(icon) == null)
	cut._mounts.light(null)
	await _stall(8.0)
	_ok("put back: it does not light again while your ship is open", Hints.lit() == &"")
	cut.close_now()
	await Harness.frames(_tree, 6)
	await _stall(0.1)
	cut = await _open_ship(sc)
	await _stall(6.3)
	_ok("your ship opened again: it lights again", Hints.lit() == &"part")
	Run.install_module(m)
	await _stall(0.1)
	_ok("fitted: out", Hints.lit() == &"")
	if cut != null:
		cut.close_now()
	await Harness.frames(_tree, 6)


func _open_ship(sc: SectorScreen) -> CutawayView:
	var cut := sc.open_cutaway()
	for i in 180:
		await _tree.process_frame
		if cut != null and cut.t >= 0.98:
			break
	return cut


# ------------------------------------------------------------------ the first fight

## The first attack card lit and hopping after 6 s, out on a pickup; never aimed or played for you.
func _fight() -> void:
	Hints.reset()
	var fs := await _start_fight()
	if fs == null:
		return
	var cb: Combat = Router.combat
	var hand0 := cb.hand.size()
	await _stall(5.8)
	_ok("5.8 s into the first fight: no card lit", _cued(fs) == null)
	await _stall(0.4)
	var v := _cued(fs)
	_ok("6 s: the first attack card lit (%s)" % (v.card.name if v != null else "none"),
		v != null and v.card.damage > 0 and v.card.aims_at_enemy() and CueHop.of(v) != null)
	if v == null:
		await _leave_fight()
		return
	var lo := v.position.y
	for i in 60:
		await _tree.process_frame
		lo = minf(lo, v.position.y)
	_ok("it hops (rose %.0f px)" % (v._base_y - lo), v._base_y - lo >= 3.0)
	await _stall(20.0)
	_ok("20 s more: still lit, nothing aimed, nothing played",
		_cued(fs) == v and fs._aim_view == null and (fs._aim_line == null or not fs._aim_line.visible) and cb.hand.size() == hand0)
	var other: CardView = v
	for w in fs._hand._views:
		if w != v and is_instance_valid(w):
			other = w
	fs._on_card_grabbed(other, other.global_position)
	await _stall(0.1)
	_ok("another card picked up: out", _cued(fs) == null and CueHop.of(v) == null)
	await Harness.frames(_tree, 2)
	var c := other.card
	_ok("held: its energy blinks on the gauge (%d cells for %d)" % [fs._energy._spend, c.energy],
		fs._energy._spend == mini(c.energy, fs._energy.value))
	fs._end_aim(false)
	await Harness.frames(_tree, 2)
	_ok("put down: no blink", fs._energy._spend == 0)
	await _stall(10.0)
	_ok("put down, 10 s: it does not light again this fight", _cued(fs) == null)
	await _leave_fight()
	fs = await _start_fight()
	if fs != null:
		await _stall(8.0)
		_ok("a second fight: no card cue", _cued(fs) == null)
	await _leave_fight()


## THE FIRST FIGHT IS THE CUTTER (Jon, Dec 16): an event's whale as the profile's first fight comes as a
## lone Rustjaw Cutter, the card cue's fight; the next is the one rolled; REPLAY TUTORIAL brings it back.
func _first_foe(n: MapGen.MapNode) -> void:
	Hints.reset()
	await _local(n)
	_ok("a fresh profile: the first fight is due", Router.first_fight_due())
	var whale: EnemyTemplate = DB.enemies[&"whale"]
	var pack := Router.first_fight_pack([whale, DB.enemies[&"lancer"]])
	_ok("a pack as the first fight: the lone Cutter (%d, %s)" % [pack.size(), (pack[0] as EnemyTemplate).id],
		pack.size() == 1 and (pack[0] as EnemyTemplate).id == Router.FIRST_FOE)
	_ok("the Custodian is left alone", Router.first_fight_pack([DB.core_boss()])[0] == DB.core_boss())
	Run.heat = 0
	Router.start_ambush(&"whale")
	await Harness.frames(_tree, 20)
	Hints.poll(0.0)
	var cb: Combat = Router.combat
	var ids := cb.foe_ids() if cb != null else PackedStringArray()
	_ok("an event's whale, the first fight: a lone Rustjaw Cutter (%s)" % ", ".join(ids),
		ids == PackedStringArray(["cutter"]))
	_ok("and it is the card cue's fight", cb != null and Hints._first_fight == cb and Hints.seen(&"first_fight"))
	await _leave_fight()
	_ok("after it, not due", not Router.first_fight_due())
	Router.start_ambush(&"whale")
	await Harness.frames(_tree, 20)
	ids = Router.combat.foe_ids() if Router.combat != null else PackedStringArray()
	_ok("the next fight is the one asked for (%s)" % ", ".join(ids), ids == PackedStringArray(["whale"]))
	await _leave_fight()
	Hints.reset()
	_ok("REPLAY TUTORIAL: due again", Router.first_fight_due())
	Hints.set_tutorial(false)
	_ok("TUTORIAL OFF: never swapped", not Router.first_fight_due()
		and Router.first_fight_pack([whale])[0] == whale)
	Hints.set_tutorial(true)
	Hints.reset()


## LOCK ON FIRST (Jon, Dec 15): a free Range in the first hand lights before the Slug beside it, its
## play leaves the cue on and lights the Slug at once, and the Slug's pickup uses it; no Range, the Slug.
func _lock_first() -> void:
	Hints.reset()
	var fs := await _start_fight()
	if fs == null:
		return
	var cb: Combat = Router.combat
	var rng := _test_card("Range", 0, 0, 0, 2)
	var slug := _test_card("Slug", 1, 4, 2, 0)
	await _deal(fs, cb, [slug, rng, _test_card("Slug", 1, 4, 2, 0)])
	await _stall(5.8)
	_ok("(lock) 5.8 s: no card lit", _cued(fs) == null)
	await _stall(0.4)
	var v := _cued(fs)
	_ok("(lock) Slug, Range, Slug: 6 s lights Range, not the Slug before it (%s)" % (v.card.name if v != null else "none"),
		v != null and v.card == rng)
	if v == null or v.card != rng:
		await _leave_fight()
		return
	fs._on_card_grabbed(v, v.global_position)
	await _stall(0.1)
	_ok("(lock) Range picked up: the cue is not used, still the row (%s, %d)" % [Hints.candidate(), Hints.unprompted(&"card")],
		Hints.unprompted(&"card") == 0 and Hints.candidate() == &"card")
	fs._end_aim(true)
	cb.play(cb.hand.find(rng))
	await _settle_hand(fs)
	await _stall(0.1)
	var w := _cued(fs)
	_ok("(lock) Range played: the Slug lights at once, the lock-on waiting for it (%s, lock %d)" % [
		w.card.name if w != null else "none", cb.lock_on], w != null and w.card == slug and cb.lock_on == 2)
	if w != null:
		fs._on_card_grabbed(w, w.global_position)
		await _stall(0.1)
		_ok("(lock) the Slug picked up: out, used, not counted (%d)" % Hints.unprompted(&"card"),
			_cued(fs) == null and Hints.lit() == &"" and Hints.unprompted(&"card") == 0)
		fs._end_aim(false)
	await _leave_fight()
	Hints.reset()
	fs = await _start_fight()
	if fs == null:
		return
	cb = Router.combat
	var plain := _test_card("Slug", 1, 4, 2, 0)
	await _deal(fs, cb, [_test_card("Hold Fast", 1, 0, 0, 0), plain])
	await _stall(6.2)
	v = _cued(fs)
	_ok("(lock) no Lock On in hand: the Slug lights as before (%s)" % (v.card.name if v != null else "none"),
		v != null and v.card == plain)
	await _leave_fight()


static func _test_card(nm: String, energy: int, damage: int, hits: int, lock_on: int) -> CardData:
	var c := CardData.new()
	c.name = nm
	c.energy = energy
	c.damage = damage
	c.hits = hits
	c.lock_on = lock_on
	if nm == "Hold Fast":
		c.block = 7
	return c


## The hand replaced by `cards`, 3 energy, laid out and settled.
func _deal(fs: SectorScreen, cb: Combat, cards: Array) -> void:
	cb.hand.assign(cards)
	cb.energy = 3
	Sig.hand_changed.emit()
	await _settle_hand(fs)


func _settle_hand(fs: SectorScreen) -> void:
	await Harness.frames(_tree, 2)
	for i in 600:
		await _tree.process_frame
		Hints.poll(0.0)
		if Hints.hand_settled(fs):
			break
	await Harness.frames(_tree, 20)


## END TURN says what the turn's end costs, hull then heat (Jon, Dec 8), in the tall button
## without growing it; its hover is a table, a row per cause; the top bar's heat bills the burn
## alone; a real END TURN costs what they said.
func _heat() -> void:
	var fs := await _start_fight()
	if fs == null:
		return
	var cb: Combat = Router.combat
	var cap := Run.heat_cap()
	var ghost := DB.malfunction(&"ghost")
	var slag := DB.malfunction(&"slag")
	await _end_says(fs, "plain", 0, 0, [], ["END TURN"], [], -1)
	await _end_says(fs, "brace, under the cap", 0, 4, [], ["END TURN", "+1 HEAT"], ["Brace|+1 HEAT"], -1)
	await _end_says(fs, "a hull card, under the cap", 0, 0, [ghost], ["END TURN", "-2 HULL"],
		["Ghost Signal|-2 HULL"], -1)
	await _end_says(fs, "a heat card, under the cap", 0, 0, [slag], ["END TURN", "+3 HEAT"], ["Slag|+3 HEAT"], -1)
	await _end_says(fs, "2 over the cap", cap + 2, 0, [], ["END TURN", "-2 HULL"], ["Overheat|-2 HULL"], 2)
	await _end_says(fs, "brace, 2 over", cap + 2, 4, [], ["END TURN", "-3 HULL", "+1 HEAT"],
		["Overheat|-3 HULL", "Brace|+1 HEAT"], 3)
	var ghost2 := DB.malfunction(&"ghost")
	await _end_says(fs, "all four, two of one card", cap + 2, 4, [ghost, slag, ghost2],
		["END TURN", "-10 HULL", "+4 HEAT"], ["Overheat|-6 HULL", "Ghost Signal|-2 HULL",
		"Ghost Signal|-2 HULL", "Brace|+1 HEAT", "Slag|+3 HEAT"], 6)
	await _stall(8.0)
	_ok("past the cap: no card cue under it", _cued(fs) == null)
	# A REAL END TURN: the hull it burns (junk, then the overheat) and the heat it adds
	var burned: Array[int] = [0]
	var added: Array[int] = [-1]
	var heat0 := Run.heat
	var on_burn := func(amount: int, _cause: StringName) -> void: burned[0] += amount
	var on_over := func(_b: int) -> void: added[0] = Run.heat - heat0
	Sig.hull_burned.connect(on_burn)
	Sig.overheated.connect(on_over)
	Run.hp = Run.max_hp()
	cb.end_turn()
	Sig.hull_burned.disconnect(on_burn)
	Sig.overheated.disconnect(on_over)
	_ok("END TURN then burns 10 hull and adds 4 heat, as it said (%d, %d)" % [burned[0], added[0]],
		burned[0] == 10 and added[0] == 4)
	await _leave_fight()


## One END TURN state: `heat`, `brace`, `cards` held; the button reads the lines `want` at its own
## size; its hover's table has the rows `rows` ("cause|amount", in order, none: the plain END_TIP)
## over END_TIP's sentence, summing to the button's; the top bar's heat bills `bar` (-1: none).
func _end_says(fs: SectorScreen, why: String, heat: int, brace: int, cards: Array, want: Array,
		rows: Array, bar: int) -> void:
	var cb: Combat = Router.combat
	Run.heat = heat
	cb.brace = brace
	for c in cb.hand.duplicate():
		if (c as CardData).hand_damage > 0 or (c as CardData).hand_heat > 0:
			cb.hand.erase(c)
	for c in cards:
		cb.hand.append(c)
	Sig.resources_changed.emit()  # (as Run's own changes do)
	Sig.hand_changed.emit()
	await Harness.frames(_tree, 3)
	var b := fs._end_button
	var shown := (Router.hud as HudBar)._heat_text.text
	_ok("%s: END TURN reads %s, the button %dx%d (needs %d), the bar \"%s\"" % [why,
		str(b.text.split("\n")), int(b.size.x), int(b.size.y), int(b.get_combined_minimum_size().y), shown],
		b.text == "\n".join(PackedStringArray(want)) and b.get_combined_minimum_size().y <= SectorScreen.END_H
		and is_equal_approx(b.size.y, SectorScreen.END_H)
		and (shown.ends_with("— %d HULL" % bar) if bar > 0 else not shown.ends_with("HULL")))
	var got := _tip_rows(b)
	_ok("%s: the hover's rows are %s, and they sum to the button's" % [why, str(got)],
		str(got) == str(rows) and b.tooltip_text == Widgets.tip(SectorScreen.END_TIP)
		and SectorScreen.end_words(cb.end_turn_costs()) == b.text)


## END TURN's hover table as "cause|amount" rows, read off `_make_custom_tooltip` as CutawayTest
## reads a part's; empty for the plain hover. It also checks the table ends on END_TIP's sentence.
func _tip_rows(b: EndTurnButton) -> Array[String]:
	var out: Array[String] = []
	var tip := b._make_custom_tooltip("") as Control
	if tip == null:
		return out
	var grid := tip.find_child("Costs", true, false) as GridContainer
	for i in range(0, grid.get_child_count() if grid != null else 0, 2):
		out.append("%s|%s" % [(grid.get_child(i) as Label).text, (grid.get_child(i + 1) as Label).text])
	var last := tip.get_child(tip.get_child_count() - 1) as Label
	if last == null or last.text != Widgets.tip(SectorScreen.END_TIP.split("\n\n", true, 1)[1]):
		out.append("(no END_TIP sentence last)")
	tip.free()
	return out


# ------------------------------------------------------------------ TUTORIAL OFF

## Off: no stall cue; the tags, the danger tag, END TURN's cost and the blink stay.
func _off(n: MapGen.MapNode) -> void:
	Hints.reset()
	Hints.set_tutorial(false)
	var sc := await _local(n)
	await _stall(10.0)
	var ch := Hints.ship_choices(sc)
	_ok("TUTORIAL OFF: 10 s on LOCAL, nothing lit", Hints.lit() == &"")
	_ok("TUTORIAL OFF: your ship's tags are still there",
		ch != null and (ch.tag_named("ScanSector") != null or ch.tag_named("PlotJump") != null))
	Run.fuel = 3
	Sig.resources_changed.emit()
	sc = await _local(n)
	_ok("TUTORIAL OFF: the danger tag still shows", (await _fuel_tag(sc)) != null)
	Run.fuel = Run.fuel_cap()
	Sig.resources_changed.emit()
	var fs := await _start_fight()
	if fs != null:
		await _stall(8.0)
		_ok("TUTORIAL OFF, a first fight: no card cue", _cued(fs) == null)
		Run.heat = Run.heat_cap() + 2
		fs._refresh_hand()
		_ok("TUTORIAL OFF: END TURN still says its hull cost", fs._end_button.text.ends_with("HULL"))
		Run.heat = 0
		fs._refresh_hand()
		var v: CardView = fs._hand._views[0]
		fs._on_card_grabbed(v, v.global_position)
		await Harness.frames(_tree, 2)
		_ok("TUTORIAL OFF: a held card's energy still blinks", v.card.energy == 0 or fs._energy._spend > 0)
		fs._end_aim(false)
	await _leave_fight()
	Hints.set_tutorial(true)


# ------------------------------------------------------------------ helpers

## Polls at no time cost until `id` is the row (up to 90 frames): ONE's LOCAL can dress its tags late.
func _until_row(id: StringName) -> void:
	await _until_any([id])


## As `_until_row`, for any of `ids`.
func _until_any(ids: Array[StringName]) -> void:
	for i in 90:
		Hints.poll(0.0)
		if Hints.candidate() in ids:
			return
		await _tree.process_frame


## The row once one is true (up to 3 s of steps), or &"".
func _row() -> StringName:
	for i in 30:
		if Hints.candidate() != &"":
			break
		await _stall(0.1)
	return Hints.candidate()


## The ship's FUEL LOW tag, waited for as the hull's is (up to 90 frames): ONE's LOCAL can take more than
## the 4 frames this once allowed to dress the ship (the gate's hinttest, Dec 17).
func _fuel_tag(sc: SectorScreen) -> ShipChoices.Tag:
	return await _ship_tag(sc, "FuelLow")


## One of the ship's tags by name, once LOCAL has dressed the ship (up to 90 frames), or null.
func _ship_tag(sc: SectorScreen, tag_name: String) -> ShipChoices.Tag:
	for i in 90:
		await _tree.process_frame
		var ch := Hints.ship_choices(sc)
		var t := ch.tag_named(tag_name) if ch != null else null
		if t != null:
			return t
	return null


## The hints' clock stepped `s` seconds, a frame each tenth.
func _stall(s: float) -> void:
	for i in int(roundf(s / 0.1)):
		Hints.poll(0.1)
		await _tree.process_frame


func _local(n: MapGen.MapNode) -> SectorScreen:
	LocalEventDrawer._auto[n.index] = LocalEventDrawer.visit_key(n)
	Router.show_local()
	await Harness.frames(_tree, 40)
	return Router.current as SectorScreen


## A fight, its hand up and yours, the enemies made to last.
func _start_fight() -> SectorScreen:
	Run.heat = 0
	Router.start_combat(DB.enemies[&"cutter"], [], false, false)
	await Harness.frames(_tree, 20)
	Hints.poll(0.0)
	var fs := Router.current as SectorScreen
	if not _ok("a fight is up", fs != null and fs.fighting() and Router.combat != null):
		return null
	for e in Router.combat.enemies:
		(e as Combat.EnemyState).max_hp = 999
		(e as Combat.EnemyState).hp = 999
	for i in 600:
		await _tree.process_frame
		Hints.poll(0.0)
		if Hints.hand_settled(fs):
			break
	await Harness.frames(_tree, 30)
	return fs


func _leave_fight() -> void:
	if Router.combat != null:
		Router.combat.release()
	Router.combat = null
	Router.show_local()
	await Harness.frames(_tree, 40)
	await _stall(0.2)


## The card wearing the cue now, or null.
func _cued(fs: SectorScreen) -> CardView:
	for v in fs._hand._views:
		if v != null and is_instance_valid(v) and v.cued:
			return v
	return null


func _system() -> MapGen.MapNode:
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type == MapGen.NodeType.SYSTEM and not m.cleared:
			Run.at = m.index
			m.visited = true
			SectorScreen._approached_at = m.index
			OptionTable.ensure(m)
			return m
	return null


func _plant_event(n: MapGen.MapNode) -> int:
	for o in OptionTable.all():
		if (o.get("choices", []) as Array).size() >= 2 and not (o.get("tags", []) as Array).has(&"fight"):
			n.options.append(StringName(o.id))
			return n.options.size() - 1
	return -1
