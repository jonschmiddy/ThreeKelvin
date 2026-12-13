extends Node

## A.S.H. TEACHES NOTHING (Jon, Dec 8): her remarks after each first, once a profile, text only, on
## any screen, and none with TUTORIAL OFF. The hints' clock by hand.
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
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	Hints.reset()
	Ash.mark_intro(true)
	Ash.waiting.clear()
	_n = _system()
	if _ok("a system to stand in", _n != null):
		await _firsts()
		await _docked()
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


# ------------------------------------------------------------------ the remarks

## The part, the jump, the overheat, a fight won on the map: each first's remark once.
func _firsts() -> void:
	var sc := await _local()
	await _step(0.5)
	_ok("LOCAL at launch: no remark before a first", Hints.remark_log.is_empty())
	await _fit(sc)
	var p := Ash.portrait
	_ok("text only, no take (her re-voice is later)", p != null and p.voice == "")
	var fuel0 := Run.fuel
	Run.fuel -= 3
	Sig.jumped.emit(Run.at)
	var said := await _said_within(&"remark_jump", 10.0)
	_ok("the first jump: she says \"%s\"" % said, said == "That jump took 3 fuel.")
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
	if cut != null:
		cut.close_now()
	await Harness.frames(_tree, 6)
	var said := await _said_within(&"remark_fit", 10.0)
	_ok("your ship shut: \"%s\"" % said, said == "The new part put its cards in our deck.")


## The first dock: her remark at the station, once.
func _docked() -> void:
	var st := _a_station()
	if not _ok("a station to dock at", st != null):
		return
	Router.docked = false
	Router.park_at_station(st)
	Router.show_station()
	await Harness.frames(_tree, 60)
	await _step(0.2)
	var said := await _said_within(&"remark_dock", 12.0)
	_ok("at the station she says \"%s\"" % said, said == "The yard here can repair our hull and sell us fuel.")
	Router.docked = false
	Run.at = _n.index
	await _local()
	Router.docked = false
	Router.park_at_station(st)
	Router.show_station()
	await Harness.frames(_tree, 60)
	await _step(4.0)
	_ok("a second dock: no second dock remark (once a profile)", Hints.remark_log.count(&"dock") == 1)
	Router.docked = false
	Run.at = _n.index
	_ok("she said nothing that teaches (only her remarks)", Ash.said_log.all(func(e: Dictionary) -> bool:
		var k := String(e.kind)
		return not k.begins_with("tut_") or k.begins_with("tut_remark_")))


# ------------------------------------------------------------------ TUTORIAL OFF

func _off() -> void:
	Hints.reset()
	Hints.set_tutorial(false)
	var n0 := Ash.said_log.size()
	var r0 := Hints.remark_log.size()
	await _local()
	await _step(0.3)
	Run.fuel -= 2
	Sig.jumped.emit(Run.at)
	Sig.overheated.emit(2)
	await _step(6.0)
	_ok("TUTORIAL OFF: no remark", Ash.said_log.size() == n0 and Hints.remark_log.size() == r0)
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
