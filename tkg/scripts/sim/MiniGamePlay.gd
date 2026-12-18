class_name MiniGamePlay
extends Node

## A science mini game opened from the command line, on the desk in a real run: `-- minigame
## coolant depth=3 sensors=1` picks THE FIRST LOOK on LOCAL with that game forced. `auto=1` plays
## it by script through the glass (`fail=1` gives up), `out=<dir>` writes stills, `quit=1` quits.
## Why: docs/why/MiniGame.md#tests

const SITE := &"the_first_look"

var _tree: SceneTree
var _h := Harness.new()
var _out := ""


func _ready() -> void:
	_run.call_deferred()


## The game's id: the word after `minigame` (coolant when none).
func _id() -> StringName:
	var argv := OS.get_cmdline_user_args()
	var k := argv.find("minigame")
	if k >= 0 and k + 1 < argv.size() and not argv[k + 1].contains("="):
		return StringName(argv[k + 1])
	return &"coolant"


## A still: the window, or with `full=1` and the desk up, the desk's own 1920x1080 canvas.
func _shot(name: String) -> void:
	if _out == "":
		return
	await RenderingServer.frame_post_draw
	var d := _desk()
	if Harness.arg("full") != "" and d != null and d.canvas != null and d.ts >= DeskTimeline.A:
		d.canvas.get_texture().get_image().save_png(_out.path_join(name + ".png"))
		return
	_tree.root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _desk() -> DeskScene:
	for c: Node in _tree.root.find_children("*", "Control", true, false):
		if c is DeskScene and not (c as DeskScene)._done:
			return c as DeskScene
	return null


func _until(cond: Callable, limit: int = 2400) -> bool:
	for k in limit:
		if cond.call():
			return true
		await _tree.process_frame
	return bool(cond.call())


## Scene seconds on the desk's own clock (the game ticks on it).
func _wait(d: DeskScene, secs: float) -> void:
	var to := d.real + secs
	await _until(func() -> bool: return d.real >= to)


func _run() -> void:
	_tree = get_tree()
	_out = Harness.arg("out")
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	await Harness.frames(_tree, 2)
	# (the ladder unless `reveal=` names another, or `random`: the climb's check is the ladder's)
	MiniReveal.style = StringName(Harness.arg("reveal", "ladder"))
	Rng.forced = int(Harness.arg("seed", "4242"))
	var id := _id()
	var force := {id = id}
	for k: String in ["depth", "sensors", "top"]:
		if Harness.arg(k) != "":
			force[k] = int(Harness.arg(k))
	if Harness.arg("site") != "":
		force.site = StringName(Harness.arg("site"))
	MiniGames.force = force
	var wt := {"light": HullData.Weight.LIGHT, "heavy": HullData.Weight.HEAVY}.get(Harness.arg("weight"), HullData.Weight.MEDIUM) as int
	Run.start_new_run(&"graevor", wt)
	if Harness.arg("weight") == "salvage":
		# (no salvage frame starts a run since Dec 10; its room, the NOOK, is still the desk's)
		Run.hull = Run.hull.duplicate() as HullData
		Run.hull.manufacturer = &""
	var n := _system()
	if n == null:
		_h._fail("no system to read in")
		_end()
		return
	var sc := await _local_with_reading(n)
	if sc == null:
		_h._fail("LOCAL did not come up with the reading")
		_end()
		return
	var data0 := materials(n)
	var pile0 := OptionResolve.pile_now(n)
	sc._events.choose(0)
	await _until(func() -> bool: return _desk() != null, 30)
	var d := _desk()
	if not _h._ok("the reading opens the desk with %s" % id, d != null and String(d._deal.get("id", "")) == String(id)):
		_end()
		return
	# the boot screen's last line, typed just before the title card: the site being read
	await _until(func() -> bool: return d.ts >= DeskTimeline.A + d.room.life.title_u - 0.04)
	await _shot("0_boot")
	print("minigame: the boot screen types the site, %s" % LocalEventDrawer.place_name(n, 0))
	if Harness.arg("auto") == "":
		return
	await _play(d, n, sc, data0, pile0)


func _play(d: DeskScene, n: MapGen.MapNode, sc: SectorScreen, data0: int, _pile0: Array) -> void:
	await _until(func() -> bool: return d.ts >= DeskTimeline.A + d.room.life.title_u + 1.0)
	await _shot("1_card")
	d.tap()
	_h._ok("the tap starts the game, nothing taken yet", d.game != null and d.game.playing() and materials(n) == data0)
	await _wait(d, 1.6)
	await _shot("2_start")
	var g := d.game.game
	var fail := Harness.arg("fail") != ""
	await _drive(d, g, fail)
	# the pull (Nov 28): a still mid-climb, then landed
	await _until(func() -> bool: return d.game.spinning() and d.game.pull_u() >= float(Harness.arg("midat", "0.45")))
	print("minigame: the pull is %.2f s in at frame %d" % [d.game.pull_u(), Engine.get_frames_drawn()])
	await _shot("4a_ladder_mid")
	var climbed := MiniLadder.rung_at(d.game.pull_u(), d.game.card_tier())
	await _until(func() -> bool: return d.game.revealed)
	await _wait(d, 0.6)
	await _shot("4_result")
	if d.game.reveal is MiniLadder:
		_h._ok("the pull climbed (rung %d mid-way) and stopped on the won grade, %s" % [climbed, MiniKit.TIERS[d.game.card_tier()]],
			MiniLadder.rung_at(d.game.pull_u(), d.game.card_tier()) == d.game.card_tier() and climbed <= d.game.card_tier())
	var gained := materials(n) - data0
	print("minigame %s: score %.2f, tier %s, haul %s (%s)" % [g.id(), d.game.score,
		String(ScienceHaul.tier_key(d.game.tier)).to_upper(), d.game.haul, d.game.detail])
	# (a comet's reading pays up to the spot it was met at, `ScienceHaul.spot_ceiling`)
	_h._ok("the game's end took the reading once and paid one material into the hold (%d, %s)" % [gained, d.game.haul],
		gained == 1 and d.game.haul != "" and bool((d.result.get("haul", {}) as Dictionary).get("held", false)))
	_h._ok("the grade is under the place's ceiling (%s of %s)" % [MiniKit.TIERS[d.game.card_tier()], MiniKit.TIERS[d.game.ceiling()]],
		d.game.card_tier() <= d.game.ceiling() and d.game.ceiling() == int(d._deal.get("top", -1)))
	# the line on the glass is the row the take paid, from the site's own source (`site=` stands in another)
	var paid: Dictionary = d.result.get("haul", {})
	var site := StringName(MiniGames.force.get("site", OptionTable.by_id(StringName(Harness.arg("event", String(SITE)))).get("site", &"")))
	var row: Dictionary = {}
	for r: Dictionary in MaterialTable.all():
		if String(r.name) == String(paid.get("name", "")):
			row = r
	var drawn := "%s [%s]" % [d.game.haul, MiniKit.TIERS[d.game.card_tier()]]
	var want := "%s [%s]" % [paid.get("name", ""), String(paid.get("tier", &"")).to_upper()]
	_h._ok("the result card is up and reads the paid row, %s, a %s material (site %s)" % [drawn, ScienceHaul.source_of(site), site],
		d.game.card_up() and not paid.is_empty() and drawn == want and not row.is_empty() and StringName(row.source) == ScienceHaul.source_at(n, 0, site))
	# the reel ticks past the reading's own list at the grade paid, the paid row on it (Dec 17)
	var reel := ScienceHaul.reel(MaterialTable.TIERS.find(StringName(paid.get("tier", &""))), site, n, 0)
	_h._ok("the reel is the reading's own list at that grade (%s, profile %s)" % [", ".join(d.game.reel_names), ScienceHaul.profile_of(n, 0, site)],
		d.game.reel_names == reel and reel.has(String(paid.get("name", ""))))
	_h._ok("the card's word is the game's end (%s)" % d.game.end_text, d.game.end_text == (MiniShell.GAVE_UP if fail else g.end_text) and d.game.end_text != "")
	_h._ok("a %s run scores as it should (%.2f)" % ["given-up" if fail else "clean", d.game.score],
		d.game.score <= 0.2 if fail else d.game.score >= 0.95)
	if Harness.arg("quit") != "":
		# TAKE is a button (Jon, Nov 29): off it nothing; on it, it takes and leaves
		click_glass(d, Vector2(20, 110))
		_h._ok("a click on the landed card's glass, off TAKE, does nothing", not d.leaving)
		click_glass(d, Vector2(d.game.reveal.take_box().get_center()))
		_h._ok("a click on TAKE takes it and leaves", d.leaving)
		await _timed_leave(d)
		await Harness.frames(_tree, 90)
		await _shot("5_local")
		_h._ok("back on LOCAL with the result page", sc._events.page == &"result")
		_end()


## After TAKE: real seconds from the release to the screen starting to go (the room's `off_at`), to
## its going dark (the CRT's time, where the quit sound's click lands) and to LOCAL; TAKE stays down
## till the screen goes. Why: docs/why/DeskScene.md#take-leaves-at-once
func _timed_leave(d: DeskScene) -> void:
	var t0 := d.real
	var f0 := Engine.get_frames_drawn()
	var at := {}
	var down := true
	var life := d.room.life
	var nm: String = life.get_script().get_global_name()
	var e := 0.0
	for f in 1200:
		await _tree.process_frame
		if not is_instance_valid(d):
			break
		e = d.real - t0
		for k: String in ["collapse", "dark"]:
			if not at.has(k) and d.ts <= (life.off_at if k == "collapse" else life.crt_at):
				at[k] = e
		if not at.has("collapse") and not d._done:
			down = down and d.game.reveal.take_look == MiniKit.TAKE_DOWN
		if d._done:
			break
	at["local"] = e
	print("minigame: %s TAKE (frame %d) to collapse %.3f s, to dark %.3f s, to LOCAL %.3f s" % [nm, f0,
		at.get("collapse", -1.0), at.get("dark", -1.0), at.local])
	_h._ok("TAKE stays down till the screen goes", down)
	_h._ok("the screen starts to go within 0.3 s of TAKE (%.3f s)" % float(at.get("collapse", -1.0)),
		float(at.get("collapse", 9.0)) <= 0.3 + 1.5 / 60.0)


## The scripted player through the screen: a gesture (down to up) every 0.45 s (or its own longer wait) for a planned
## run, the pilots every frame; `fail` plays a plan's first gesture, then gives up with Esc 2 s in (A: no GIVE UP on the glass). Stills mid-way and, after a plan, a beat on.
func _drive(d: DeskScene, g: MiniGame, fail: bool) -> void:
	var sv := MiniSolver.for_game(g)
	var total := sv.plan.size()
	var queue: Array[Dictionary] = sv.plan.duplicate()
	var sent := 0
	var t0 := d.real
	var mid := false
	while not g.is_done() and d.real - t0 < 150.0:
		if fail and d.real - t0 > 2.0:
			for down: bool in [true, false]:
				var esc := InputEventAction.new()
				esc.action = &"ui_cancel"
				esc.pressed = down
				Input.parse_input_event(esc)
				await Harness.frames(_tree, 2)
			return
		if total > 0:
			if fail and sent > 0:
				# a give-up plays the plan's first gesture only, so a short plan (Pulsar's two) never wins
				# first and a game that pays for progress on a give-up (Anomaly) still pays little
				await _tree.process_frame
				continue
			if queue.is_empty():
				break
			var hold := 0.45
			while not queue.is_empty():
				var e: Dictionary = queue.pop_front()
				_send(d, e)
				sent += 1
				await _tree.process_frame
				if e.k == "up":
					# a plan's longer wait holds (Seismic's sweep and drill ignore taps while busy)
					hold = maxf(hold, float(e.get("wait", 0.0)))
					break
			await _wait(d, hold)
		else:
			for e in sv.act(g, 1.0 / 60.0):
				_send(d, e)
			await _tree.process_frame
		if not mid and ((total > 0 and sent >= total / 2) or (total == 0 and d.real - t0 > 6.0)):
			mid = true
			await _shot("3_mid")
	if total > 0 and not g.is_done():
		await _wait(d, 1.0)
		await _shot("3b_after")


## One scripted event onto the screen: a canvas point through the glass and the tube's curve.
func _send(d: DeskScene, e: Dictionary) -> void:
	if e.k == "key" or e.k == "keyup":
		var ev := InputEventKey.new()
		ev.physical_keycode = {&"w": KEY_W, &"a": KEY_A, &"d": KEY_D}[e.key]
		ev.pressed = e.k == "key"
		d._input(ev)
		return
	var at := screen_of(d, (e.p as Vector2) + Vector2(d.game.at))
	if e.k == "move":
		var mv := InputEventMouseMotion.new()
		mv.position = at
		d._gui_input(mv)
		return
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT if int(e.get("b", 0)) == 2 else MOUSE_BUTTON_LEFT
	ev.pressed = e.k == "down"
	ev.position = at
	d._gui_input(ev)


## The screen point over glass point `gp`: found through the tube's curve (`DeskRoom.glass_at_f`).
static func screen_of(d: DeskScene, gp: Vector2) -> Vector2:
	var c := Vector2(DeskRoom.GLASS_C.position) + gp * 5.0
	for k in 8:
		var got := d.room.glass_at_f(c)
		if (got - gp).length() < 0.05:
			break
		c += (gp - got) * 5.0
	return c * d.size / DeskRoom.CANVAS


## A left click at glass point `gp`, through the desk's own input.
static func click_glass(d: DeskScene, gp: Vector2) -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = screen_of(d, gp)
		d._gui_input(ev)


## Materials aboard and on this system's pile: a reading pays one, into the hold (Nov 28).
static func materials(n: MapGen.MapNode) -> int:
	var k := 0
	for raw in Run.cargo:
		k += 1 if raw is MaterialData else 0
	var pile := Run.sector_jetsam(n, false) if n != null else null
	if pile != null:
		for it in pile.items:
			k += 1 if it is MaterialData else 0
	return k


func _system() -> MapGen.MapNode:
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type == MapGen.NodeType.SYSTEM:
			OptionTable.ensure(m)
			return m
	return null


func _local_with_reading(n: MapGen.MapNode) -> SectorScreen:
	n.options.clear()
	n.options.append(StringName(Harness.arg("event", String(SITE))))
	n.taken.clear()
	n.results.clear()
	n.left.clear()
	Run.at = n.index
	Run.fuel = Run.FUEL_TANK
	# (a comet reading, with `cometpass`: the ship met the comet at spot K, as `CometCatch` leaves it)
	if Harness.arg("cometspot") != "":
		CometPath.set_caught(n, int(Harness.arg("cometspot")))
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


func _end() -> void:
	_h.verdict("minigame")
	_tree.quit(_h.code())
