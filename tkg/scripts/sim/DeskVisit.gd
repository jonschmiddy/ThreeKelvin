extends Node

## The science desk end to end, windowed (`render.sh`): a reading on LOCAL, the push in, the room, the
## card, the tap (the site's mini game, given up: taken once, its one material into the hold), the
## pull (a click skips it), back to LOCAL; then a visit left with Esc before the tap. `-- sheet=DeskVisit [out=<dir>] [weight=light|medium|heavy]
## [manufacturer=<id>] [salvage=1]` writes a still of each beat; the hull picks the room.
## Why: docs/why/DeskScene.md#the-hook

const SITE := &"the_first_look"

var _tree: SceneTree
var _h := Harness.new()
var _out := ""


func _ready() -> void:
	_run.call_deferred()


func _arg(k: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(k + "="):
			return a.substr(k.length() + 1)
	return ""


func _shot(name: String) -> void:
	if _out == "":
		return
	await RenderingServer.frame_post_draw
	_tree.root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _desk() -> DeskScene:
	for c: Node in _tree.root.find_children("*", "Control", true, false):
		if c is DeskScene and not (c as DeskScene)._done:
			return c as DeskScene
	return null


## Frames until `cond` holds, at most `limit`; whether it did.
func _until(cond: Callable, limit: int = 2400) -> bool:
	for k in limit:
		if cond.call():
			return true
		await _tree.process_frame
	return bool(cond.call())


func _system() -> MapGen.MapNode:
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type == MapGen.NodeType.SYSTEM:
			OptionTable.ensure(m)
			return m
	return null


func _local_with_reading(n: MapGen.MapNode) -> SectorScreen:
	n.options.clear()
	n.options.append(SITE)
	n.taken.clear()
	n.results.clear()
	n.left.clear()
	Run.at = n.index
	Run.fuel = Run.FUEL_TANK
	Router.show_local()
	await Harness.frames(_tree, 150)
	var sc := Router.current as SectorScreen
	if sc == null:
		return null
	sc._events.open(0)
	await Harness.frames(_tree, 120)
	if sc._events.text != null and not sc._events.text.done:
		sc._events.text.skip()
	await Harness.frames(_tree, 30)
	return sc


func _run() -> void:
	_tree = get_tree()
	_out = _arg("out")
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	await Harness.frames(_tree, 2)
	# (its mid-climb checks are the ladder's; the random reveals are MiniGameTest's)
	MiniReveal.style = &"ladder"
	Rng.forced = 4242
	var wt := {"light": HullData.Weight.LIGHT, "heavy": HullData.Weight.HEAVY}.get(_arg("weight"), HullData.Weight.MEDIUM) as int
	var mf := StringName(_arg("manufacturer")) if _arg("manufacturer") != "" else &"graevor"
	Run.start_new_run(mf, wt)
	if _arg("salvage") != "":
		# a salvage frame is unbranded (Jon's ruling: the NOOK)
		Run.hull = Run.hull.duplicate() as HullData
		Run.hull.manufacturer = &""
	var want := DeskScene.room_for(Run.hull)
	var n := _system()
	if not _h._ok("a system to read in", n != null):
		_end()
		return
	var sc := await _local_with_reading(n)
	if not _h._ok("LOCAL is up with the reading's band", sc != null and sc._events.page == &"event"):
		_end()
		return
	await _shot("1_local")
	var mats0 := MiniGamePlay.materials(n)
	var held0 := Science.hold_materials().size()
	var fuel_want := Run.fuel - OptionTable.science_fuel()
	sc._events.choose(0)
	var up := await _until(func() -> bool: return _desk() != null, 30)
	_h._ok("picking the reading opens the desk", up)
	var d := _desk()
	if d == null:
		_end()
		return
	_h._ok("the room is the hull's, %s (Jon's ruling)" % want, d.room.id == want)
	print("deskvisit: pushing into the ship at %s" % str(d._ship))
	await _until(func() -> bool: return d.ts >= 1.6)
	await _shot("2_push_in")
	await _until(func() -> bool: return d.ts >= DeskTimeline.A + 2.0)
	_h._ok("in the room the shell shows the desk's canvas", GameShell.instance == null or GameShell.covered())
	await _shot("3_desk_power_on")
	var title_up := DeskTimeline.A + d.room.life.title_u + 1.0
	await _until(func() -> bool: return d.ts >= title_up)
	await _shot("4_title_card")
	_h._ok("nothing is taken before the tap", MiniGamePlay.materials(n) == mats0 and not d.taken)
	d.tap()
	if d.game != null:
		# the reading plays as a mini game: nothing taken while it plays, Esc gives up (it still pays)
		await Harness.frames(_tree, 90)
		_h._ok("the tap starts the site's game, nothing taken yet", d.game.playing() and MiniGamePlay.materials(n) == mats0)
		var esc := InputEventAction.new()
		esc.action = &"ui_cancel"
		esc.pressed = true
		Input.parse_input_event(esc)
		await Harness.frames(_tree, 3)
		_h._ok("Esc in the game gives up, the desk stays", not d.game.playing() and not d.leaving)
	if d.game != null:
		# the pull (Nov 28): mid-climb a click skips it to the landed card, which a click then takes
		await _until(func() -> bool: return d.game.spinning() and d.game.pull_u() >= 0.4, 600)
		await _shot("5_ladder_mid")
		_h._ok("after the give-up the pull runs (%s), nothing leaves" % d.game.end_text,
			d.game.spinning() and d.game.end_text == MiniShell.GAVE_UP and not d.game.leave_hit(Vector2(75, 70)))
		MiniGamePlay.click_glass(d, Vector2(75, 70))
		_h._ok("a click mid-pull skips it to the landed card (%s)" % d.game.haul, d.game.revealed and not d.leaving)
	await _until(func() -> bool: return d._shown_at >= 0.0, 600)
	await _until(func() -> bool: return d.ts >= d._shown_at + 1.0)
	await _shot("5_outcome")
	var haul: Dictionary = d.result.get("haul", {})
	_h._ok("the tap took the reading once: its fuel, one material (%s, %s) into the hold" % [haul.get("name", "?"), haul.get("tier", "?")],
		Run.fuel == fuel_want and MiniGamePlay.materials(n) == mats0 + 1 and Science.hold_materials().size() == held0 + 1 and bool(haul.get("held", false)))
	if d.game != null:
		# TAKE IS A BUTTON (Jon, Nov 29): a click off it does nothing; a click on it takes and leaves
		MiniGamePlay.click_glass(d, Vector2(20, 110))
		_h._ok("a click on the landed card's glass, off TAKE, does nothing", not d.leaving)
		# (Esc once landed takes, as TAKE does, Jon Nov 29; MiniGamePlay's quit=1 clicks TAKE itself)
		var esc := InputEventAction.new()
		esc.action = &"ui_cancel"
		esc.pressed = true
		Input.parse_input_event(esc)
		await Harness.frames(_tree, 3)
		_h._ok("Esc on the landed card takes it and leaves, as TAKE does", d.leaving)
	else:
		d.tap()
		_h._ok("a tap after the outcome leaves", d.leaving)
	await _until(func() -> bool: return d.leaving and d.ts <= 4.0)
	await _shot("6_leaving")
	await _until(func() -> bool: return d.ts <= 1.4)
	await _shot("7_push_out")
	var gone := await _until(func() -> bool: return _desk() == null, 1200)
	_h._ok("the visit ends back on LOCAL", gone and Router.current == sc)
	_h._ok("the shell shows the game again", GameShell.instance == null or not GameShell.covered())
	await Harness.frames(_tree, 90)
	await _shot("8_back_on_local")
	_h._ok("LOCAL shows the reading's result", sc._events.page == &"result")
	_h._ok("and only once (%d material)" % (MiniGamePlay.materials(n) - mats0), MiniGamePlay.materials(n) - mats0 == 1)
	# a second visit, left with Esc before the tap
	sc = await _local_with_reading(n)
	var mats1 := MiniGamePlay.materials(n)
	sc._events.choose(0)
	await _until(func() -> bool: return _desk() != null, 30)
	d = _desk()
	if d != null:
		await _until(func() -> bool: return d.ts >= DeskTimeline.A + 3.0)
		var esc := InputEventAction.new()
		esc.action = &"ui_cancel"
		esc.pressed = true
		Input.parse_input_event(esc)
		await Harness.frames(_tree, 3)
		_h._ok("Esc leaves the desk", d.leaving)
		await _until(func() -> bool: return _desk() == null, 1200)
	_h._ok("left before the tap: nothing taken (%+d material), the event still up" % (MiniGamePlay.materials(n) - mats1),
		MiniGamePlay.materials(n) == mats1 and n.taken.is_empty() and sc._events.page == &"event")
	_end()


func _end() -> void:
	_h.verdict("deskvisit")
	_tree.quit(1 if _h._fails > 0 else 0)
