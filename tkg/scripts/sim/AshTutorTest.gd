extends Node

## A.S.H. TEACHES NOTHING (Jon, Dec 8): her remarks after each first, once a profile, text only, on
## any screen; and the shakedown slip under GOAL: its handover, its hover sentences and doors, its
## ticks in any order, a tick off LOCAL as one line, SIGNED OFF once. The hints' clock by hand.
## Why: docs/why/AshTutorTest.md#test-overview

var _tree: SceneTree
var harness := Harness.new()
var _n: MapGen.MapNode = null
const DT := 1.0 / 60.0


func _ok(what: String, c: bool) -> bool:
	return harness._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await Harness.frames(_tree, 2)
	Hints.forced = true
	Hints.set_process(false)
	Hints.set_tutorial(true)
	Ash.forced = true
	Ash.set_on(true)
	Rng.forced = 4242
	Run.start_new_run(&"korvan", int(HullData.Weight.MEDIUM))
	Hints.reset()
	Ash.mark_intro(true)
	Ash.waiting.clear()
	_n = _system()
	if _ok("a system to stand in", _n != null):
		await _handover()
		await _hover()
		await _ticks()
		await _signed()
		await _off()
	_end()


func _end() -> void:
	Hints.forced = false
	Hints.reset()
	Hints.set_process(true)
	Ash.forced = false
	print("")
	harness.verdict("ashtutortest")
	_tree.quit(harness.code())


# ------------------------------------------------------------------ the slip handed over

func _handover() -> void:
	var sc := await _local()
	var gl := _goal()
	await _step(0.5)
	_ok("LOCAL: the slip under GOAL, nothing ticked", gl != null and gl.slip().visible
		and gl.slip().mode == &"slip" and ShakedownSlip.ticked_count() == 0)
	var said := await _said_within(&"remark_slip", 12.0)
	_ok("she hands the slip over: \"%s\"" % said, said == String(Hints.REMARKS[&"slip"]))
	var p := Ash.portrait
	_ok("text only, no take (her re-voice is later)", p != null and p.voice == "")
	_ok("her box stands clear of the slip (%s / %s)" % [p.rect() if p != null else Rect2(), gl.step_rect()],
		p != null and not p.rect().intersects(gl.step_rect()))
	_ok("the slip stands clear of your ship and its tags", _clear_of_ship(sc, gl.step_rect()))
	for l: StringName in Hints.SLIP:
		var how := String(ShakedownSlip.HOW[l])
		_ok("%s's sentence is short (%d words): %s" % [l, how.split(" ").size(), how], how.split(" ").size() <= 9)


# ------------------------------------------------------------------ pointing at a line

func _hover() -> void:
	await _local()
	var gl := _goal()
	var slip := gl.slip()
	_point(slip, 0)
	await _step(0.1)
	var tab: Rect2 = Router.hud.tab_rect(&"chart")
	_ok("pointing at JUMP: its sentence beside the slip (%s)" % slip.how_rect(),
		Hints.slip_hover == &"jump" and slip.how_rect().has_area())
	_ok("and the STARCHART tab lit, steady (%s)" % Hints._door.rect if Hints._door != null else "none",
		Hints._door != null and Hints._door.rect == tab and Hints._door.level == 1.0)
	_ok("the sentence stands clear of the HUD", not (slip.get_global_transform() * slip.how_rect()).intersects(Router.hud.get_global_rect()))
	_point(slip, 3)
	await _step(0.1)
	_ok("pointing at FIT A PART: a door on your ship lit",
		Hints.slip_hover == &"fit" and Hints._door_cue != null)
	slip._notification(Control.NOTIFICATION_MOUSE_EXIT)
	await _step(0.1)
	_ok("the pointer off the slip: no door, no sentence", Hints.slip_hover == &"" and Hints._door_cue == null
		and not slip.how_rect().has_area())


func _point(slip: ShakedownSlip, row: int) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = Vector2(20, 3.0 + ShakedownSlip.ROW * float(row + 1) + 5.0)
	slip._gui_input(mm)


# ------------------------------------------------------------------ the ticks and the remarks

## Out of order: salvage, the part, the jump, the fight (on the map), each first's remark.
func _ticks() -> void:
	var sc := await _local()
	var wreck := Run.new_wreck(_n, DB.enemies[&"cutter"])
	wreck.items.append(CreditChit.of(40))
	sc = await _local()
	await _step(0.2)
	wreck.opened = true
	await _step(0.2)
	_ok("a wreck opened: SALVAGE ticked first, 1/5", Hints.slip_ticked(&"salvage") and ShakedownSlip.ticked_count() == 1)
	_ok("on LOCAL it shows ticked in the slip, fresh", _goal().slip().mode == &"slip" and Hints.slip_news() == &"salvage")
	await _fit(sc)
	var fuel0 := Run.fuel
	Run.fuel -= 3
	Sig.jumped.emit(Run.at)
	var said := await _said_within(&"remark_jump", 10.0)
	_ok("JUMP ticked; she says \"%s\"" % said, Hints.slip_ticked(&"jump") and said == "That jump took 3 fuel.")
	var t_jump := Ash.now
	Sig.overheated.emit(4)
	said = await _said_within(&"remark_heat", 10.0)
	_ok("the first overheat: \"%s\", said without the 40 s quiet (%.1f s after)" % [said, Ash.now - t_jump],
		said == "Running that hot cost us 4 hull." and Ash.now - t_jump < Ash.COOLDOWN_S)
	Run.fuel = fuel0
	Sig.jumped.emit(Run.at)
	await _step(4.0)
	_ok("a second jump: no second jump remark (once a profile)", Hints.remark_log.count(&"jump") == 1)
	Router.show_system()
	await Harness.frames(_tree, 40)
	Sig.combat_ended.emit(&"victory", "")
	await _step(0.2)
	var gl := _goal()
	_ok("a fight won on the map: FIGHT ticked, shown as one line under GOAL (%s)" % gl.slip().mode,
		Hints.slip_ticked(&"fight") and gl.slip().mode == &"line" and gl.step_rect().has_area())
	await _step(Hints.NEWS_S + 0.5)
	_ok("a few seconds on: the line is gone off LOCAL", not gl.slip().visible)
	var w2 := Run.new_wreck(_n, DB.enemies[&"cutter"])
	w2.items.append(CreditChit.of(20))
	await _local()
	said = await _said_within(&"remark_kill", 10.0)
	_ok("back on LOCAL with the wreck: \"%s\"" % said, said == "That wreck still has parts in it.")


## The part fitted with your ship open; her remark once it shuts.
func _fit(sc: SectorScreen) -> void:
	var m: ModuleData = null
	for x in Run.installed:
		if x.slot == ModuleData.Slot.WEAPON:
			m = x
	if not _ok("a gun taken off to fit again", m != null and Run.uninstall_module(m)):
		return
	var cut := sc.open_cutaway()
	for i in 180:
		await _tree.process_frame
		if cut != null and cut.t >= 0.98:
			break
	await _step(0.2)
	Run.install_module(m)
	await _step(0.2)
	_ok("FIT A PART ticked, 2/5", Hints.slip_ticked(&"fit") and ShakedownSlip.ticked_count() == 2)
	if cut != null:
		cut.close_now()
	await Harness.frames(_tree, 6)
	var said := await _said_within(&"remark_fit", 10.0)
	_ok("your ship shut: \"%s\"" % said, said == "The new part put its cards in our deck.")


## The last line at the station: her dock remark there, SIGNED OFF, then never again.
func _signed() -> void:
	var st := _a_station()
	if not _ok("a station to dock at", st != null):
		return
	Router.docked = false
	Router.park_at_station(st)
	Router.show_station()
	await Harness.frames(_tree, 60)
	await _step(0.2)
	_ok("docked: DOCK ticked, all five, signed off", Hints.slip_ticked(&"dock") and Hints.seen(&"slip_signed"))
	var said := await _said_within(&"remark_dock", 12.0)
	_ok("at the station she says \"%s\"" % said, said == "The yard here can repair our hull and sell us fuel.")
	said = await _said_within(&"remark_signed", 20.0)
	_ok("and \"%s\"" % said, said == "That's the yard's list done.")
	Router.docked = false
	Run.at = _n.index
	await _local()
	await _step(0.2)
	var gl := _goal()
	_ok("back on LOCAL: the slip, 5/5, SIGNED OFF stamped", gl.slip().visible and ShakedownSlip.signed_now()
		and ShakedownSlip.ticked_count() == 5)
	await _step(Hints.SIGNED_S + 0.5)
	_ok("a few seconds on: gone", not gl.slip().visible and not Hints.slip_on())
	Sig.jumped.emit(Run.at)
	await _step(1.0)
	await _local()
	_ok("never again: nothing under GOAL, signed once", not _goal().slip().visible and Hints.remark_log.count(&"signed") == 1)
	_ok("she said nothing that teaches (only her remarks)", Ash.said_log.all(func(e: Dictionary) -> bool:
		var k := String(e.kind)
		return not k.begins_with("tut_") or k.begins_with("tut_remark_")))


# ------------------------------------------------------------------ TUTORIAL OFF

func _off() -> void:
	Hints.reset()
	Hints.set_tutorial(false)
	var n0 := Ash.said_log.size()
	await _local()
	await _step(0.3)
	_ok("TUTORIAL OFF: no slip", not _goal().slip().visible)
	Run.fuel -= 2
	Sig.jumped.emit(Run.at)
	Sig.overheated.emit(2)
	await _step(6.0)
	_ok("TUTORIAL OFF: no remark, no tick", Ash.said_log.size() == n0 and not Hints.slip_ticked(&"jump"))
	Hints.set_tutorial(true)


# ------------------------------------------------------------------ helpers

## The hints' clock and frames stepped `s` seconds (A.S.H. runs on her own clock, a frame each).
func _step(s: float) -> void:
	for i in int(roundf(s / DT)):
		Hints.poll(DT)
		await _tree.process_frame


## The line she said of `kind` within `s` seconds, or "".
func _said_within(kind: StringName, s: float) -> String:
	var n0 := Ash.said_log.size()
	for i in int(roundf(s / DT)):
		Hints.poll(DT)
		await _tree.process_frame
		for j in range(n0, Ash.said_log.size()):
			var e: Dictionary = Ash.said_log[j]
			if StringName(e.kind) == kind or StringName(e.kind) == StringName("tut_" + String(kind)):
				return String(e.line)
	for e: Dictionary in Ash.said_log:
		if StringName(e.kind) == kind or StringName(e.kind) == StringName("tut_" + String(kind)):
			return String(e.line)
	return ""


func _local() -> SectorScreen:
	LocalEventDrawer._auto[_n.index] = LocalEventDrawer.visit_key(_n)
	Router.show_local()
	await Harness.frames(_tree, 40)
	return Router.current as SectorScreen


func _goal() -> GoalLine:
	return Router.hud.goal as GoalLine if Router.hud != null else null


func _clear_of_ship(sc: SectorScreen, r: Rect2) -> bool:
	if sc == null or sc._view == null:
		return false
	var ship := sc._view.ship_view()
	if ship != null and ship.is_visible_in_tree() and (ship.get_global_transform() * ship.ship_rect()).intersects(r):
		return false
	var ch := Hints.ship_choices(sc)
	if ch != null:
		for d: Rect2 in ch.drawn_rects():
			if d.intersects(r):
				return false
	return true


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


func _a_station() -> MapGen.MapNode:
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type == MapGen.NodeType.STATION:
			Run.at = m.index
			m.visited = true
			return m
	return null
