extends Node

## A CLICK AWAY SHUTS THE QUESTS AND COMMS TABLES (Jon, Dec 8) and presses nothing under them.
##   tools/dev/godot.sh --headless --fixed-fps 60 --path tkg -- sheet=PopupAwayTest [film]
## Why: docs/why/PopupAwayTest.md#test-purpose

const Ptr := preload("res://scripts/sim/FirstRunFilm.gd").Ptr

var h := Harness.new()
var _tree: SceneTree
## Filmed: a drawn pointer glides at a hand's pace and stops to look.
var _film := false
var _ptr := Vector2(480, 300)
var _cursor: Control = null


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _process(_d: float) -> void:
	if _cursor != null:
		_cursor.set(&"at", _ptr)
		_cursor.queue_redraw()


func _run() -> void:
	_tree = get_tree()
	await Harness.frames(_tree, 2)
	_film = "film" in OS.get_cmdline_user_args()
	Router.animate_in_harness = _film
	# (the pointer is in the game's view, as a real one over the window is)
	GameShell.input_target(_tree).notification(Viewport.NOTIFICATION_VP_MOUSE_ENTER)
	if _film:
		_overlay()
	await _local()
	await _fight()
	Router.animate_in_harness = false
	h.verdict("popupawaytest")
	_tree.quit(h.code())


# ------------------------------------------------------------------ LOCAL

func _local() -> void:
	print("  [LOCAL]")
	Rng.forced = 4242
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	Router.show_local()
	# (the ship flown in and settled: a press during the arrival skips it, and goes no further)
	for i in 900:
		var sc := Router.current as SectorScreen
		if sc != null and sc._phase == SectorScreen.Phase.NONE and not ZoomLadder.busy() and Hints.local_idle(sc):
			break
		await _tree.process_frame
	await Harness.frames(_tree, 45 if _film else 10)
	var hud := Router.hud
	var qt: Button = hud._tab_quests
	var ct: Button = hud._tab_comms
	await _click_on(qt)
	_ok("the QUESTS tab opens the table", QuestPanel.is_open())
	await _click_on(qt)
	await Harness.frames(_tree, 6)
	_ok("its tab shuts it, and it does not open again", not QuestPanel.is_open())
	await _click_on(qt)
	if not _ok("open again", QuestPanel.is_open()):
		return
	await _click(QuestPanel._open.get_global_rect().get_center())
	_ok("a click inside the table leaves it open", QuestPanel.is_open())
	var away := _away(QuestPanel._open)
	await _click(away)
	_ok("a click away shuts it (at %s)" % away, not QuestPanel.is_open())

	await _click_on(ct)
	_ok("the COMMS tab opens its table", CommsPanel.is_open())
	await _click_on(qt)
	_ok("the QUESTS tab, with COMMS open, swaps the tables", QuestPanel.is_open() and not CommsPanel.is_open())
	await _click_on(ct)
	if not _ok("and back", CommsPanel.is_open() and not QuestPanel.is_open()):
		return
	await _wheel(_away(CommsPanel._open))
	_ok("the wheel away is not a click: COMMS stays open", CommsPanel.is_open())
	await _click(CommsPanel._open.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	_ok("a right-click shuts it, even on the table", not CommsPanel.is_open())

	await _click_on(qt)
	await _key(KEY_ESCAPE)
	_ok("Esc shuts the table", not QuestPanel.is_open())
	_ok("and does not also open the escape menu", not Hints.menu_up())
	await _key(KEY_ESCAPE)
	_ok("a second Esc opens the menu", Hints.menu_up())
	await _key(KEY_ESCAPE)
	await Harness.frames(_tree, 20)


# ------------------------------------------------------------------ a fight

func _fight() -> void:
	print("  [a fight]")
	Rng.forced = 4242
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var idx := -1
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM:
			idx = n.index
			break
	Run.at = idx
	SectorScreen._approached_at = idx
	for raw in Run.map:
		(raw as MapGen.MapNode).ambush_rolled = true
		(raw as MapGen.MapNode).ambush_pending = false
	Router.show_local()
	await Harness.frames(_tree, 10)
	Router.start_combat(DB.enemies[&"cutter"], [], false, false)
	var sc := Router.current as SectorScreen
	for i in 900:
		if sc != null and sc.fighting() and not sc._opening and not sc._hold and sc._hand._views.size() > 0 \
				and sc._end_button != null and sc._end_button.is_visible_in_tree():
			break
		await _tree.process_frame
	await Harness.frames(_tree, 90 if _film else 30)
	if not _ok("a fight is up, cards in hand", sc != null and sc.fighting() and sc._hand._views.size() > 0):
		return
	var hud := Router.hud
	var ends := 0
	var cards := 0
	for kind in [&"quests", &"comms"]:
		var tab: Button = hud._tab_quests if kind == &"quests" else hud._tab_comms
		# END TURN, where the table leaves it uncovered
		await _click_on(tab)
		var p := _table()
		if not _ok("%s: its tab opens it in a fight" % kind, p != null):
			continue
		var at: Variant = _bare(sc._end_button.get_global_rect(), p)
		if at != null:
			ends += 1
			var turn := sc.combat.turn
			await _click(at as Vector2, MOUSE_BUTTON_LEFT, sc._end_button)
			_ok("%s: a click on END TURN beside the table shuts it" % kind, _table() == null)
			await Harness.frames(_tree, 20)
			_ok("%s: and the turn does not end (turn %d, held %s)" % [kind, sc.combat.turn, sc._hold],
				sc.combat.turn == turn and not sc._hold)
		else:
			print("  %s covers END TURN whole" % kind)
			await _click_on(tab)
		# a card in the hand
		await _click_on(tab)
		p = _table()
		if not _ok("%s: and again" % kind, p != null):
			continue
		var card: Variant = null
		var cv: Control = null
		for v in sc._hand._views:
			card = _bare((v as Control).get_global_rect(), p)
			if card != null:
				cv = v
				break
		if card != null:
			cards += 1
			var held := sc.combat.hand.size()
			await _press(card as Vector2, true, MOUSE_BUTTON_LEFT, cv)
			_ok("%s: a press on a card beside the table shuts it" % kind, _table() == null)
			_ok("%s: and takes no card up" % kind, sc._grab_view == null and sc._aim_view == null)
			await _press(card as Vector2, false, MOUSE_BUTTON_LEFT, cv)
			_ok("%s: the hand is as it was" % kind, sc.combat.hand.size() == held)
			# the same press with no table up does take it: the spot was live
			await _press(card as Vector2, true, MOUSE_BUTTON_LEFT, cv)
			_ok("%s: with the table shut, the same press takes the card" % kind, sc._grab_view != null)
			await _press(card as Vector2, false, MOUSE_BUTTON_LEFT, cv)
		else:
			print("  %s covers every card" % kind)
			await _click_on(tab)
	_ok("END TURN tried beside a table (%d)" % ends, ends >= 1)
	_ok("a card tried beside a table (%d)" % cards, cards >= 1)
	# and with no table up, END TURN there ends the turn: the spot was live
	var t0 := sc.combat.turn
	await _click_on(sc._end_button)
	await Harness.frames(_tree, 10)
	_ok("with no table, END TURN ends the turn", sc._hold or sc.combat.turn != t0)
	await Harness.frames(_tree, 90 if _film else 4)


## The open table, if any.
func _table() -> Control:
	if QuestPanel.is_open():
		return QuestPanel._open
	if CommsPanel.is_open():
		return CommsPanel._open
	return null


## A point of `r` the table `p` does not cover, or null.
func _bare(r: Rect2, p: Control) -> Variant:
	var pr := p.get_global_rect() if p != null else Rect2()
	for fy in [0.5, 0.3, 0.7]:
		for fx in [0.5, 0.25, 0.75, 0.1, 0.9]:
			var at := (r.position + r.size * Vector2(fx, fy)).round()
			if not pr.has_point(at):
				return at
	return null


## Empty space on LOCAL beside the table: left of it, under the goal line's column.
func _away(p: Control) -> Vector2:
	var pr := p.get_global_rect() if p != null else Rect2(Vector2(290, 60), Vector2(660, 460))
	return Vector2(maxf(20.0, pr.position.x - 120.0), 470.0).round()


# ------------------------------------------------------------------ the hand

func _overlay() -> void:
	var vp := GameShell.input_target(_tree)
	var top := CanvasLayer.new()
	top.layer = 127
	vp.add_child(top)
	_cursor = Ptr.new()
	_cursor.size = Vector2(960, 540)
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_cursor)


## A game pixel as the window has it: where the shell draws it (`FightLogTest._click`), so a
## pushed event takes the real road in, through the window and the shell's container.
func _win(at: Vector2) -> Vector2:
	var sh := GameShell.instance
	if sh != null and sh._frame != null:
		return sh._frame.global_position + at * _k()
	return at


func _k() -> float:
	var sh := GameShell.instance
	return float(sh._frame.stretch_shrink) if sh != null and sh._frame != null else 1.0


func _glide(to: Vector2) -> void:
	var from := _ptr
	var n := 18 if _film else 1
	for i in n:
		var u := float(i + 1) / float(n)
		var mm := InputEventMouseMotion.new()
		var at := from.lerp(to, u * u * (3.0 - 2.0 * u)).round()
		mm.position = _win(at)
		mm.global_position = mm.position
		mm.relative = (at - _ptr) * _k()
		Input.parse_input_event(mm)
		_ptr = at
		await _tree.process_frame
	await Harness.frames(_tree, 15 if _film else 2)


## `c`, the control under the pointer, is told the pointer is on it: a headless view keeps no
## hover, and a Button lets go of a press it thinks the pointer has left.
func _press(at: Vector2, down: bool, button: MouseButton = MOUSE_BUTTON_LEFT, c: Control = null) -> void:
	if down:
		await _glide(at)
		if c != null and is_instance_valid(c):
			c.notification(Control.NOTIFICATION_MOUSE_ENTER)
	var mb := InputEventMouseButton.new()
	mb.button_index = button
	mb.pressed = down
	mb.position = _win(at)
	mb.global_position = mb.position
	mb.button_mask = (1 << (button - 1)) if down else 0
	Input.parse_input_event(mb)
	await Harness.frames(_tree, 6 if _film else 2)
	if not down and c != null and is_instance_valid(c):
		c.notification(Control.NOTIFICATION_MOUSE_EXIT)


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, c: Control = null) -> void:
	await _press(at, true, button, c)
	await _press(at, false, button, c)
	await Harness.frames(_tree, 24 if _film else 3)


func _click_on(c: Control) -> void:
	await _click(c.get_global_rect().get_center().round(), MOUSE_BUTTON_LEFT, c)


func _wheel(at: Vector2) -> void:
	await _glide(at)
	for down in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_WHEEL_DOWN
		mb.pressed = down
		mb.position = _win(at)
		mb.global_position = mb.position
		Input.parse_input_event(mb)
	await Harness.frames(_tree, 3)


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await Harness.frames(_tree, 2)
	await Harness.frames(_tree, 24 if _film else 4)
