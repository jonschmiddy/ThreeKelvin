extends Node

## The close, timed: when the set goes dark, when the window goes, when the tree is freed.
## `part=checks` is the gate's (a fixed clock, headless); `part=lit` and the timing run need a window.
## Why: docs/why/QuitClock.md#quit-clock

## A frame counts as lit when a pixel of the dot is at least this bright (of 255).
const LIT := 3
## The middle of the glass read for the dot, in window px.
const BOX := Vector2i(320, 80)

var h := Harness.new()
var _t0 := 0.0
var _po_last := -1.0
var _closed := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().title = "tkq-%s" % Harness.arg("token", "quitclock")
	_run.call_deferred()


static func _ms() -> float:
	return Time.get_unix_time_from_system() * 1000.0


func _say(what: String) -> void:
	print("[quitclock] %s %.1f" % [what, _ms()])


func _process(_delta: float) -> void:
	if _t0 <= 0.0 or GameShell.instance == null:
		return
	var po := GameShell.instance.power_off_at()
	if po != _po_last:
		print("[quitclock] po %.4f %.1f" % [po, _ms()])
		_po_last = po


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# after `Router`'s, which comes first in the tree
		_say("wm_close_seen, save on disk %s" % SaveGame.has_save())
	elif what == NOTIFICATION_EXIT_TREE:
		_say("exit_tree")
	elif what == NOTIFICATION_PREDELETE:
		_say("predelete")


func _run() -> void:
	var tree := get_tree()
	if Harness.arg("part") == "checks":
		await _checks(tree)
		return
	if Harness.arg("part") == "lit":
		await _lit(tree)
		return
	await _timed(tree)


## The real close, end to end, timed from outside: `at=title|local|map via=menu|x token=<t> [wait=N]`.
## A watcher outside the game times the window and the process (the window's title carries the token).
func _timed(tree: SceneTree) -> void:
	var at := Harness.arg("at", "title")
	var via := Harness.arg("via", "menu")
	await Harness.frames(tree, 120)
	if at != "title":
		h.seed_run(6061)
		Router.new_run()
		# the hall is up and its rooms are built and kept
		await Harness.frames(tree, 120)
		if at == "map":
			Router.show_system()
		else:
			Router.show_local()
		await Harness.frames(tree, 180)
		_say("on %s, kept rooms %s" % [_screen(), ShipRoom.keeping()])
		if via == "menu":
			# the pause menu's SAVE & EXIT TO TITLE, then the title's QUIT
			get_parent().call(&"toggle_menu", false)
			await Harness.frames(tree, 10)
			var menu := Harness.first(tree.root, func(n: Node) -> bool: return n is PauseMenu) as PauseMenu
			menu.save_and_quit_requested.emit()
			await Harness.frames(tree, 120)
	# `wait=N`: frames more on the screen first (the title bakes on workers for its first seconds)
	await Harness.frames(tree, int(Harness.arg("wait", "0")))
	_say("screen %s" % _screen())
	_t0 = _ms()
	if via.begins_with("x"):
		# a run's save taken away first, so one there after is the close's own
		if at != "title":
			SaveGame.clear()
		_say("ask_x, save on disk %s" % SaveGame.has_save())
		# the watcher posts WM_CLOSE when the title says X
		_say("ask_x")
		get_window().title = get_window().title + " X"
		return
	_say("shut_down")
	GameShell.shut_down(tree)


static func _screen() -> String:
	var sc := Router.current
	return String(sc.get_script().get_global_name()) if sc != null and sc.get_script() != null else "none"


## Headless on a fixed clock (`--fixed-fps 60`): the close comes AFTER_S after the dark, never
## before it, and at once with reduced motion. The dark points are the windowed `lit` run's.
func _checks(tree: SceneTree) -> void:
	await Harness.frames(tree, 30)
	var shell := GameShell.instance
	if not h._ok("the game is inside the shell", shell != null):
		return _done(tree)
	var d1 := GameShell.dark_at(540.0)
	var d2 := GameShell.dark_at(1080.0)
	var d3 := GameShell.dark_at(1620.0)
	# 1X (Dec 10): the dot last drawn at 1.650 s, gone from 1.667 s; 3X: under 3/255 from 2.833 s
	h._ok("1X is dark at %.3f s, as the dot drops under a pixel (last drawn 1.650 s, gone 1.667 s)" % d1,
		d1 > 1.650 and d1 <= 1.667 + 0.001)
	h._ok("2X and 3X are dark at %.3f and %.3f s, as the dot fades out (under %d/255 from 2.833 s)" % [
		d2, d3, LIT], is_equal_approx(d2, d3) and d3 >= 2.80 and d3 <= 2.84)
	var tall := shell.frame_rect().size.y
	var dark := GameShell.dark_at(tall)
	GameShell.on_close = func() -> void: _closed = Engine.get_process_frames()
	var f0 := Engine.get_process_frames()
	GameShell.shut_down(tree)
	var po_at_close := -1.0
	for i in 400:
		await tree.process_frame
		if _closed >= 0:
			po_at_close = shell.power_off_at()
			break
	var secs := (_closed - f0) / 60.0
	h._ok("QUIT closes %.3f s after the press, %.3f s after the glass (%d px tall) goes dark" % [
		secs, secs - dark, int(tall)], _closed >= 0 and secs - dark >= 0.2 and secs - dark <= 0.3)
	h._ok("and the set is dark when it does (power_off %.3f, dark from %.3f)" % [po_at_close,
		dark / GameShell.OFF_S], po_at_close >= dark / GameShell.OFF_S)
	# let the switch-off finish, then put the set back on for the next case
	await Harness.frames(tree, int(GameShell.OFF_S * 60.0) + 5)
	shell.hold_off(0.0)
	var was := DisplaySettings.reduced_motion
	DisplaySettings.reduced_motion = true
	_closed = -1
	f0 = Engine.get_process_frames()
	GameShell.shut_down(tree)
	h._ok("reduced motion closes on the press (frame %d)" % (_closed - f0), _closed == f0)
	DisplaySettings.reduced_motion = was
	_done(tree)


func _done(tree: SceneTree) -> void:
	GameShell.on_close = Callable()
	h.verdict("quitclock")
	tree.quit(h.code())


## Windowed on a fixed clock: at 1X, 2X and 3X, the last frame with the dot lit comes before
## `GameShell.dark_at` and none after it, read off the window's own pixels.
func _lit(tree: SceneTree) -> void:
	var shell := GameShell.instance
	if not h._ok("the game is inside the shell", shell != null):
		return _done(tree)
	GameShell.on_close = func() -> void: _closed = Engine.get_process_frames()
	for k in [1, 2, 3]:
		DisplaySettings.set_scale(k)
		await Harness.frames(tree, 4)
		# past the screen's own cap: the hidden desktop is one 1080 screen
		DisplayServer.window_set_size(GameShell.BASE * k)
		await Harness.frames(tree, 60)
		var tall := shell.frame_rect().size.y
		var dark := GameShell.dark_at(tall)
		var last_lit := -1.0
		var after := 0
		_closed = -1
		var f0 := Engine.get_process_frames()
		GameShell.shut_down(tree)
		for i in int((GameShell.OFF_S + GameShell.AFTER_S) * 60.0) + 10:
			await RenderingServer.frame_post_draw
			var t := (Engine.get_process_frames() - f0) / 60.0
			var lit := _brightest(tree, shell) >= LIT
			if lit and t >= 1.0:
				last_lit = t
			if lit and t > dark:
				after += 1
		var closed := (_closed - f0) / 60.0
		h._ok("%dX (glass %d px tall): the dot last lit at %.3f s, dark from %.3f s, closed at %.3f s" % [
			k, int(tall), last_lit, dark, closed], last_lit > 0.0 and last_lit <= dark and after == 0
			and closed >= dark + 0.2 and closed <= dark + 0.3 + 1.0 / 60.0)
		shell.hold_off(0.0)
		await Harness.frames(tree, 10)
	_done(tree)


## The brightest channel in the middle of the glass, 0 to 255.
static func _brightest(tree: SceneTree, shell: GameShell) -> int:
	var img := tree.root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var c := Vector2i(shell.frame_rect().get_center())
	var crop := img.get_region(Rect2i(c - BOX / 2, BOX))
	var top := 0.0
	for y in BOX.y:
		for x in BOX.x:
			var p := crop.get_pixel(x, y)
			top = maxf(top, maxf(p.r, maxf(p.g, p.b)))
	return roundi(top * 255.0)
