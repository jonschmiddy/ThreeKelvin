extends Node

## A new player's first minutes filmed at true speed, the tutorial of Jon's Dec 8 picks: a drawn
## pointer plays the player, stops to look, and does what lit. Dev only (a window, the movie writer).
## Why: docs/why/FirstRunFilm.md#first-run-film

## How long the bot watches a lit cue before it does the thing.
const LOOK_S := 2.5
## A co-op host's answer to the last END TURN, s: a LAN round trip and a frame's poll at each end.
const LAN_S := 0.1
## How long it sits still waiting for a cue before it does the row itself.
const STALL_MAX_S := 9.0

var _dir := ""
var _scene := "first"
var _t := 0.0
var _frame := 0
var _marks: Array[Dictionary] = []
var _ptr := Vector2(480, 300)
var _ptr_down := false
var _cursor: Ptr = null
var _live := true
var _fought := false
var _fitted := false
var _events := 0


class Ptr extends Control:
	var at := Vector2.ZERO
	var hide_it := false

	func _draw() -> void:
		if hide_it:
			return
		var rows := [
			"X", "XX", "XWX", "XWWX", "XWWWX", "XWWWWX", "XWWWWWX", "XWWWWWWX",
			"XWWWWXXXX", "XWXWWX", "XX XWWX", "X   XWWX", "     XX",
		]
		for y in rows.size():
			var r: String = rows[y]
			for x in r.length():
				var ch := r[x]
				if ch == "X":
					draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), Color("#05070a"))
				elif ch == "W":
					draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), Color("#f2f4f6"))


func _ready() -> void:
	_run.call_deferred()


func _process(delta: float) -> void:
	if not _live:
		return
	_t += delta
	_frame += 1
	if _cursor != null:
		_cursor.at = _ptr
		var sc := Router.current as SectorScreen
		_cursor.hide_it = sc != null and is_instance_valid(sc) and sc._cursor_off
		_cursor.queue_redraw()


func _mark(name: String, extra: Dictionary = {}) -> void:
	var d := {name = name, frame = _frame, t = snappedf(_t, 0.01)}
	d.merge(extra)
	_marks.append(d)
	print("mark %s %d %.2f %s" % [name, _frame, _t, JSON.stringify(extra) if not extra.is_empty() else ""])


func _wait(s: float) -> void:
	var until := _t + s
	while _t < until:
		await get_tree().process_frame


func _until(cond: Callable, max_s: float = 30.0) -> bool:
	var until := _t + max_s
	while _t < until:
		if cond.call():
			return true
		await get_tree().process_frame
	return false


# ------------------------------------------------------------------ the pointer

func _push(at: Vector2, down: bool, button: bool) -> void:
	var vp := GameShell.input_target(get_tree())
	if button:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.position = at
		mb.global_position = at
		mb.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		vp.push_input(mb)
		_ptr_down = down
	else:
		var mm := InputEventMouseMotion.new()
		mm.position = at
		mm.global_position = at
		mm.relative = at - _ptr
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT if _ptr_down else 0
		vp.push_input(mm)
	_ptr = at


func _glide(to: Vector2, s: float = 0.45) -> void:
	var from := _ptr
	var n := maxi(1, int(s * 30.0))
	for i in n:
		var u := float(i + 1) / float(n)
		_push(from.lerp(to, u * u * (3.0 - 2.0 * u)).round(), false, false)
		await get_tree().process_frame


## A click on a control, as a hand does it.
func _click(c: Control, why: String) -> void:
	if c == null or not is_instance_valid(c):
		_mark("click_missing", {why = why})
		return
	var at := c.get_global_rect().get_center().round()
	await _glide(at)
	c.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await _wait(0.25)
	var fired := [false]
	var b := c as Button
	var on_press := func() -> void: fired[0] = true
	if b != null:
		b.pressed.connect(on_press)
	_mark("click", {why = why})
	_push(at, true, true)
	await _wait(0.1)
	_push(at, false, true)
	if b != null and is_instance_valid(b):
		b.notification(Control.NOTIFICATION_MOUSE_EXIT)
		if not fired[0] and not b.disabled and b.is_visible_in_tree():
			b.pressed.emit()
		if b.pressed.is_connected(on_press):
			b.pressed.disconnect(on_press)
	await _wait(0.1)


func _click_at(at: Vector2, why: String) -> void:
	await _glide(at.round())
	await _wait(0.25)
	_mark("click", {why = why})
	_push(at.round(), true, true)
	await _wait(0.1)
	_push(at.round(), false, true)
	await _wait(0.1)


## The pointer parked on empty space, as a player who has stopped to look.
func _rest(at: Vector2 = Vector2(560, 330)) -> void:
	await _glide(at, 0.7)


func _overlay() -> void:
	# (the pointer is in the game's view, as a real one over the window is: hover follows the pushes)
	GameShell.input_target(get_tree()).notification(Viewport.NOTIFICATION_VP_MOUSE_ENTER)
	var top := CanvasLayer.new()
	top.layer = 127
	GameShell.input_target(get_tree()).add_child(top)
	_cursor = Ptr.new()
	_cursor.size = Vector2(960, 540)
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_cursor)


func _finish(code: int = 0) -> void:
	_mark("end", {screen = _screen_name()})
	_live = false
	if _dir != "":
		var fa := FileAccess.open(_dir + "/marks.json", FileAccess.WRITE)
		fa.store_string(JSON.stringify(_marks, "  "))
		fa.close()
	print("firstrunfilm: %s, %d marks, cues %s, remarks %s" % [_scene, _marks.size(), Hints.cue_log, Hints.remark_log])
	get_tree().quit(code)


func _screen_name() -> String:
	var cur := Router.current
	return String(cur.get_script().get_global_name()) if cur != null and cur.get_script() != null else "none"


# ------------------------------------------------------------------ the run

func _run() -> void:
	await get_tree().process_frame
	_dir = Harness.arg("out")
	_scene = Harness.arg("scene", "first")
	if _dir != "":
		DirAccess.make_dir_recursive_absolute(_dir)
	Router.animate_in_harness = true
	# the game's own doors (a harness takes the old ones unless it asks: `ZoomLadder.chosen`)
	ZoomLadder.force = 1
	# a player's build: no dev catalogues on the HUD
	DevMode.enabled = false
	if Router.hud != null and is_instance_valid(Router.hud):
		Router.hud._rebuild()
	Ash.forced = true
	Ash.set_on(true)
	Hints.forced = true
	Hints.reset()
	Hints.set_tutorial(_scene != "off")
	WelcomePopup.mark_seen(not (_scene in ["first", "off"]))
	SaveGame.clear()
	RunHistory.clear()
	Rng.forced = Harness.seed_arg(4242)
	_overlay()
	Sig.screen_changed.connect(func() -> void: _mark("screen", {screen = _screen_name()}))
	_mark("begin", {scene = _scene})
	match _scene:
		"first", "off":
			await _first_run()
		"fight":
			await _scene_fight()
		"heat":
			await _scene_heat()
		"hull":
			await _scene_hull()
		"beat":
			await _scene_beat()
		"salvage":
			await _scene_salvage()
		"deck":
			await _scene_deck()
		"coop":
			await _scene_coop()
		"rf":
			await _scene_rf()
	await _wait(1.0)
	_finish()


## Title, the letter skimmed and shut, NEW RUN, the yard, LAUNCH: LOCAL settled. `shown`: as a
## player does it, else as fast as the game allows (the setup before a later scene).
func _launch(shown: bool) -> SectorScreen:
	if shown:
		await _until(func() -> bool: return Router.current != null and Router.current.find_child("WelcomePopup", true, false) != null, 10.0)
		var wp := Router.current.find_child("WelcomePopup", true, false) as WelcomePopup if Router.current != null else null
		_mark("letter")
		await _wait(5.0)
		if wp != null:
			await _click(wp.button, "close the letter")
		await _wait(1.0)
	else:
		Router.show_launcher()
		await _until(func() -> bool: return Router.current is LauncherScreen, 10.0)
	var nr := Harness.button_with_text(Router.current, "NEW RUN")
	if shown:
		await _click(nr, "NEW RUN")
	elif nr != null:
		nr.pressed.emit()
	await _until(func() -> bool: return Router.current is ChassisSelect, 10.0)
	var cs := Router.current as ChassisSelect
	if shown:
		await _wait(2.5)
	cs._pick_weight(HullData.Weight.MEDIUM)
	if shown:
		await _wait(1.5)
		await _click(Harness.button_with_text(Router.current, "LAUNCH"), "LAUNCH")
	else:
		var lb := Harness.button_with_text(Router.current, "LAUNCH")
		if lb != null:
			lb.pressed.emit()
	await _until(func() -> bool:
		var s := Router.current as SectorScreen
		return s != null and s.cutaway_ready(), 40.0)
	_mark("local")
	return Router.current as SectorScreen


# ------------------------------------------------------------------ 1 and 6: the first run

## LOCAL to the first dock, following what lights: the bot parks the pointer and waits; with the
## tutorial on it does the lit thing after LOOK_S, off it waits as long and does the same row.
func _first_run() -> void:
	await _launch(true)
	var limit := float(Harness.arg("limit", "420"))
	while _t < limit and not (Router.current is StationScreen):
		await _step()
	if Router.current is StationScreen:
		_mark("docked")
		await _wait(7.0)


## One beat of the bot: a fight, a band, a victory panel, or a stall and the lit thing.
func _step() -> void:
	var sc := Router.current as SectorScreen
	if sc != null and sc.fighting():
		await _fight(sc)
		return
	var cont := Harness.button_with_text(Router.current, "CONTINUE", false, true) if Router.current != null else null
	if cont != null and cont.is_visible_in_tree():
		await _wait(2.0)
		await _click(cont, "CONTINUE")
		return
	if sc != null and sc._events != null and is_instance_valid(sc._events) and sc._events.page != &"":
		await _band(sc)
		return
	if sc != null and sc._cutaway == null and not _at_station():
		if not _fought and _events >= 1 and Hints.local_idle(sc):
			await _ambush()
			return
		if _fitted:
			await _to_dock()
			return
	await _rest(_rest_spot())
	var id := await _stall()
	await _act(id)


## Somewhere empty to park the pointer on the screen up now.
func _rest_spot() -> Vector2:
	if Router.current is StarchartScreen:
		return Vector2(420, 330)
	if Router.current is SystemMapScreen:
		return Vector2(380, 300)
	var sc := Router.current as SectorScreen
	if sc != null and sc._cutaway != null:
		return Vector2(620, 140)
	return Vector2(560, 330)


## Sits still until a cue lights (the tutorial on) or STALL_MAX_S passes; the row to act on.
func _stall() -> StringName:
	await _until(func() -> bool: return not ZoomLadder.busy(), 15.0)
	await _wait(0.5)
	_mark("stall", {row = String(_row())})
	if await _until(func() -> bool: return Hints.lit() != &"", STALL_MAX_S):
		_mark("cue_lit", {cue = String(Hints.lit())})
		await _wait(LOOK_S)
		return Hints.lit()
	return _row()


## The highest true row now, whether or not the tutorial is on to light it.
func _row() -> StringName:
	var c = Hints._pick()
	return c.id if c != null else &""


func _act(id: StringName) -> void:
	var sc := Router.current as SectorScreen
	match id:
		&"scan":
			await _click(Hints.ship_choices(sc).tag_named("ScanSector"), "BRIDGE: SCAN SECTOR")
		&"plot":
			await _click(Hints.ship_choices(sc).tag_named("PlotJump"), "BRIDGE: PLOT A JUMP")
		&"hold":
			await _click(Hints.ship_choices(sc).tag_named("FitPart"), "HOLD: FIT THE NEW PART")
		&"star":
			await _jump(Hints._easy_row(Router.current as StarchartScreen))
		&"event":
			await _event(Router.current as SystemMapScreen)
		&"wreck":
			await _wreck(sc)
		&"part":
			await _fit(sc)
		&"local":
			await _click(Router.hud._tab_sector, "LOCAL (lit)")
			await _until(func() -> bool: return Router.current is SectorScreen, 10.0)
		&"dock":
			await _click_at(sc._mouth.get_global_rect().get_center(), "the bay")
			await _until(func() -> bool: return Router.current is StationScreen, 15.0)
		_:
			await _no_row()
	await _until(func() -> bool: return not ZoomLadder.busy(), 15.0)


## Nothing to light: the bot shuts what is open, or heads for a dock.
func _no_row() -> void:
	var sc := Router.current as SectorScreen
	if sc != null and sc._cutaway != null:
		await _click(Harness.button_with_text(sc._cutaway, "DONE"), "DONE (your ship)")
		await _until(func() -> bool: return sc._cutaway == null, 5.0)
		return
	_mark("no_row", {screen = _screen_name(), fought = _fought})
	if _at_station() and sc == null:
		# (flying to the station on the map is not filmed: the ship is parked at it)
		if not Router.at_station():
			Router.park_at_station()
			_mark("harness_parks_at_station")
		await _click(Router.hud._tab_sector, "LOCAL")
	elif _fought and not _at_station():
		await _to_dock()
	elif not (Router.current is StarchartScreen):
		await _click(Router.hud._tab_chart, "STARCHART")


func _at_station() -> bool:
	var n := Run.node_at()
	return n != null and n.type == MapGen.NodeType.STATION


## A station in range on the chart jumped to.
func _to_dock() -> void:
	if not (Router.current is StarchartScreen):
		await _click(Router.hud._tab_chart, "STARCHART")
		await _until(func() -> bool: return Router.current is StarchartScreen and not ZoomLadder.busy(), 10.0)
	var ch := Router.current as StarchartScreen
	var row: Control = null
	for c in ch._neigh.get_children():
		var b := c as Button
		var i := int(b.get_meta(&"node", -1)) if b != null else -1
		if i >= 0 and (Run.map[i] as MapGen.MapNode).type == MapGen.NodeType.STATION and Run.can_jump_to(Run.map[i]):
			row = b
	if row == null:
		await _to_station()
		return
	await _jump(row)


## A row on the chart clicked, then JUMP; the arrival settled.
func _jump(row: Control) -> void:
	var ch := Router.current as StarchartScreen
	if ch == null or row == null:
		_mark("no_row")
		return
	await _click(row, "a star's row")
	var i := int(row.get_meta(&"node", -1))
	if ch._selected != i:
		ch._on_node_picked(i)
	await _wait(1.5)
	var j0 := Run.jumps
	await _click(ch._jump, "JUMP")
	_mark("jump")
	await _until(func() -> bool: return Run.jumps > j0 and not (Router.current is StarchartScreen) and not ZoomLadder.busy(), 45.0)
	_mark("arrived", {screen = _screen_name()})
	await _wait(1.0)


## The map's lit event: its card, then GO; the event on your ship.
func _event(map: SystemMapScreen) -> void:
	var first: Array[Variant] = []
	if map != null and map.panel != null:
		first = map.panel.first_open_card()
	if first.is_empty():
		_mark("no_event")
		return
	await _click(first[0] as Control, "the event's card")
	await _until(func() -> bool: return Harness.button_with_text(map.panel, "GO", true, true) != null, 5.0)
	await _wait(1.5)
	await _click(Harness.button_with_text(map.panel, "GO", true, true), "GO")
	await _until(func() -> bool:
		var s := Router.current as SectorScreen
		return s != null and s._events != null and is_instance_valid(s._events) and s._events.page != &"", 45.0)


## The event on your ship: read, then a fight's choice if it has one (the film's first fight),
## else the first; a result put down.
func _band(sc: SectorScreen) -> void:
	var d := sc._events
	await _until(func() -> bool: return not is_instance_valid(d) or d.text == null or d.text.done, 20.0)
	await _wait(2.5)
	if not is_instance_valid(d):
		return
	if d.page == &"result":
		var fire := d.find_child("TheyAreFiring", true, false) as Control
		if fire != null:
			await _click(fire, "THEY ARE FIRING")
		else:
			d.continue_on()
		_events += 1
		await _wait(1.0)
		return
	var o := OptionTable.by_id(d.node.options[d.opt])
	var choices: Array = o.get("choices", [])
	var j := 0
	for k in choices.size():
		if bool((choices[k] as Dictionary).get("fight", false)) and OptionResolve.affordable(choices[k]):
			j = k
	await _click(d.find_child("Choice%d" % j, true, false) as Control, "choice %d" % j)
	await _wait(0.6)
	if is_instance_valid(d) and d.page == &"event":
		d.choose(j)
	await _wait(1.0)


# ------------------------------------------------------------------ the fight

func _view_of(sc: SectorScreen, card: CardData) -> CardView:
	for v in sc._hand._views:
		if v != null and is_instance_valid(v) and v.card == card:
			return v
	return null


## A fight played out: the first turn's stall (the card lit and hopping, the tutorial on), the
## lit card first, then each card as a hand plays it; END TURN when nothing is playable.
func _fight(sc: SectorScreen) -> void:
	_fought = true
	_mark("fight")
	await _until(func() -> bool: return Router.combat == null or Hints.hand_settled(sc), 30.0)
	await _rest(Vector2(470, 250))
	_mark("stall", {row = "card"})
	if await _until(func() -> bool: return Hints.lit() == &"card", STALL_MAX_S):
		_mark("cue_lit", {cue = "card"})
		await _wait(LOOK_S + 0.5)
	var pol := Policy.new()
	var guard := 0
	while Router.combat != null and not Router.combat.finished and guard < 40:
		guard += 1
		var cb: Combat = Router.combat
		await _until(func() -> bool: return Router.combat == null or Router.combat.finished or Hints.hand_settled(sc), 30.0)
		if Router.combat == null or cb.finished:
			break
		var pick := _lit_card(sc, cb)
		if pick < 0:
			pick = pol.best_card(cb)
		if pick < 0:
			_mark("out_of_energy")
			await _wait(2.5)
			await _click(sc._end_button, "END TURN")
			await _wait(1.5)
			continue
		await _play(sc, cb, pick)
		await _wait(0.6)
	_mark("fight_done")
	await _until(func() -> bool: return Router.combat == null and Router.current is SectorScreen, 30.0)
	await _wait(1.5)
	# (a wreck with nothing in it lights nothing: a part for it, so the film has the wreck's cue)
	var n := Run.node_at()
	for raw in Run.wrecks_here(n) if n != null else []:
		var h: MapGen.Jetsam = raw
		if Run.jetsam_left(n, h) == 0:
			var m := _fitting_template()
			if m != null:
				h.items.append(m.duplicate(true))
				_mark("harness_loot", {part = m.name})


## No fight in the events flown: one starts on LOCAL, as an ambush would.
func _ambush() -> void:
	_mark("harness_ambush")
	Run.heat = 0
	Router.start_combat(DB.enemies[&"cutter"], [], false, false)
	await _until(func() -> bool:
		var s := Router.current as SectorScreen
		return s != null and s.fighting() and Router.combat != null, 20.0)
	# (a short fight for the film: the cutter at 14 hull)
	for e in Router.combat.enemies:
		(e as Combat.EnemyState).hp = mini((e as Combat.EnemyState).hp, 14)
	Sig.player_combat_state_changed.emit()
	_mark("harness_enemy_hull", {hull = 14})


## The hand index of the card the cue lit, or -1.
func _lit_card(sc: SectorScreen, cb: Combat) -> int:
	for v in sc._hand._views:
		var cv := v as CardView
		if cv != null and is_instance_valid(cv) and CueHop.of(cv) != null:
			return cb.hand.find(cv.card)
	return -1


## A card played as a hand does it: pressed (its energy blinks), dragged up and over its target
## (the aim line), held a beat, let go.
func _play(sc: SectorScreen, cb: Combat, pick: int) -> void:
	var card: CardData = cb.hand[pick]
	var v := _view_of(sc, card)
	if v == null:
		cb.play(pick, 0)
		return
	var target := sc._view.ship_view().get_global_rect().get_center()
	if card.damage > 0 or card.damage_equals_heat or card.evoke > 0:
		var tgt := 0
		var lo := 1 << 30
		for i in cb.enemies.size():
			var e: Combat.EnemyState = cb.enemies[i]
			if e.hp > 0 and e.hp < lo:
				lo = e.hp
				tgt = i
		target = sc._view.slot(tgt).holder_rect().get_center()
	var r := v.get_global_rect()
	await _glide(Vector2(r.get_center().x, r.position.y + r.size.y * 0.55).round(), 0.5)
	await _wait(0.5)
	if not is_instance_valid(v):
		return
	r = v.get_global_rect()
	var on := Vector2(r.get_center().x, r.position.y + r.size.y * 0.55).round()
	_push(on, true, true)
	_mark("card_held", {card = card.name})
	await _wait(0.6)
	await _glide(Vector2(on.x, sc._hand.get_global_rect().position.y - 30.0), 0.35)
	await _wait(0.4)
	await _glide(target.round(), 0.6)
	await _wait(0.8)
	_push(_ptr, false, true)
	await _wait(0.1)
	await _glide(Vector2(_ptr.x, 470), 0.33)


# ------------------------------------------------------------------ after the fight

## The lit wreck clicked, its parts taken, DONE; a part that fits put in the hold if it had none.
func _wreck(sc: SectorScreen) -> void:
	var sl := Hints.wreck_slot(sc)
	if sl == null:
		return
	await _click_at(sl.get_global_rect().get_center(), "the wreck")
	await _until(func() -> bool: return sc._transfer != null, 4.0)
	if sc._transfer == null:
		return
	await _wait(1.5)
	await _take_loot(sc._transfer)
	await _wait(1.0)
	if sc._transfer != null:
		await _click(Harness.button_with_text(sc._transfer, "DONE"), "DONE (the wreck)")
	await _wait(1.0)
	if Hints.fitting_part() == null:
		var m := _give_fitting_part()
		_mark("harness_part", {part = m.name if m != null else "none"})


func _take_loot(tv: TransferView) -> void:
	for k in 3:
		var icons := tv._loose.find_children("*", "ItemIcon", true, false)
		if icons.is_empty():
			break
		var it := icons[0] as Control
		var at := it.get_global_rect().get_center().round()
		await _glide(at, 0.5)
		await _wait(0.4)
		_mark("take", {what = (it as ItemIcon).held_item().name})
		var vp := GameShell.input_target(get_tree())
		for dbl in [false, true]:
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = true
			mb.double_click = dbl
			mb.position = at
			mb.global_position = at
			mb.button_mask = MOUSE_BUTTON_MASK_LEFT
			vp.push_input(mb)
			await get_tree().process_frame
			var up := mb.duplicate() as InputEventMouseButton
			up.pressed = false
			up.double_click = false
			up.button_mask = 0
			vp.push_input(up)
			await _wait(0.08)
		await _wait(0.8)


## A part that fits a free mount, put in the hold by the harness (as a wreck would give it).
func _give_fitting_part() -> ModuleData:
	var t := _fitting_template()
	var m := t.duplicate(true) as ModuleData if t != null else null
	return m if m != null and Run.stow(m) else null


## The first part (by id) a free mount of your ship takes, or null.
func _fitting_template() -> ModuleData:
	var ids := DB.modules.keys()
	ids.sort()
	for id in ids:
		var t: ModuleData = DB.modules[id]
		if not t.starter_only and Run.free_mount(t.slot) >= 0 and Run.refit_allowed(t, t.slot, Run.free_mount(t.slot), -1):
			return t
	return null


## The lit part dragged to a free mount: pressed (the mounts light for it), carried, dropped.
## (A pushed drag does not start Godot's; the drop is the game's own call.)
func _fit(sc: SectorScreen) -> void:
	var cut := sc._cutaway if sc != null else null
	var m := Hints.fitting_part()
	var icon := Hints.part_icon(cut, m) if cut != null and m != null else null
	var spot: Dictionary = {}
	if icon != null:
		for s: Dictionary in cut._mounts.spots():
			if s.held == null and int(s.slot) == int(m.slot):
				spot = s
				break
	if spot.is_empty():
		_mark("no_part_spot")
		return
	var from := icon.get_global_rect().get_center().round()
	await _glide(from, 0.6)
	await _wait(0.3)
	_push(from, true, true)
	cut._mounts.light(m, &"cargo")
	_mark("part_held", {part = m.name})
	await _wait(0.6)
	await _glide((cut._mounts.get_global_transform() * Vector2(spot.at)).round(), 0.9)
	await _wait(0.4)
	_push(_ptr, false, true)
	cut._mounts._unlight()
	cut._on_mount_drop({module = m, origin = &"cargo"}, spot.slot, int(spot.index))
	_fitted = Run.installed.has(m)
	_mark("fitted", {ok = _fitted})
	await _wait(2.5)


# ------------------------------------------------------------------ 2 to 5: one moment each

## A first fight against a ship made to last: the stall, the card lit and hopping, picked up (its
## energy blinking, the aim line), played; the rest of the energy spent, END TURN.
func _first_fight() -> SectorScreen:
	await _launch(false)
	await _wait(1.5)
	Run.heat = 0
	Router.start_combat(DB.enemies[&"cutter"], [], false, false)
	await _until(func() -> bool:
		var s := Router.current as SectorScreen
		return s != null and s.fighting() and Router.combat != null, 20.0)
	# (made to last the film: 40 hull)
	for e in Router.combat.enemies:
		(e as Combat.EnemyState).max_hp = 40
		(e as Combat.EnemyState).hp = 40
	Sig.player_combat_state_changed.emit()
	var sc := Router.current as SectorScreen
	await _until(func() -> bool: return Hints.hand_settled(sc), 30.0)
	return sc


func _scene_fight() -> void:
	var sc := await _first_fight()
	_mark("fight")
	await _rest(Vector2(470, 250))
	_mark("stall")
	await _until(func() -> bool: return Hints.lit() == &"card", STALL_MAX_S)
	_mark("cue_lit", {cue = String(Hints.lit())})
	await _wait(4.0)
	var cb: Combat = Router.combat
	var guard := 0
	while guard < 8:
		guard += 1
		var pick := _lit_card(sc, cb)
		if pick < 0:
			pick = Policy.new().best_card(cb)
		if pick < 0:
			break
		await _play(sc, cb, pick)
		await _until(func() -> bool: return Hints.hand_settled(sc), 6.0)
		await _wait(0.6)
	_mark("out_of_energy", {energy = cb.energy})
	await _rest(Vector2(470, 250))
	await _wait(3.0)
	await _click(sc._end_button, "END TURN")
	await _wait(4.0)


## END TURN's cost: a brace card played (+1 HEAT under the cap), heat set past the cap by the
## harness (-N HULL, +1 HEAT), its hover held to read, pressed; the burn and heat as it said.
func _scene_heat() -> void:
	var sc := await _first_fight()
	var cb: Combat = Router.combat
	var brace := -1
	for i in cb.hand.size():
		if (cb.hand[i] as CardData).brace > 0 and brace < 0:
			brace = i
	await _play(sc, cb, brace if brace >= 0 else Policy.new().best_card(cb))
	await _until(func() -> bool: return Hints.hand_settled(sc), 6.0)
	_mark("brace_under", {brace = cb.brace, heat = Run.heat, text = sc._end_button.text})
	await _rest(Vector2(780, 400))
	await _wait(3.5)
	Run.heat = Run.heat_cap() + 2
	Sig.resources_changed.emit()
	_mark("heat_set", {heat = Run.heat, cap = Run.heat_cap(), hull = cb.end_turn_hull(),
		add = cb.end_turn_heat(), text = sc._end_button.text})
	await _wait(3.5)
	var er := sc._end_button.get_global_rect()
	await _glide(Vector2(er.end.x - 8.0, er.position.y + 5.0).round(), 0.6)
	sc._end_button.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await _wait(TagLayer.DELAY)
	# (the game's own tag, asked for: a pushed pointer cannot hold a hover in the window, marked)
	var tags := TagLayer.instance
	if tags != null:
		tags.show_for(sc._end_button)
	_mark("end_hover", {rows = sc._end_button.costs.size(), tag = tags != null and tags.shown() != null,
		harness = "tag shown by TagLayer.show_for"})
	await _wait(6.5)
	if tags != null:
		tags.show_for(null)
	var paid: Array[int] = [0, -1]
	var heat0 := Run.heat
	var on_burn := func(amount: int, _cause: StringName) -> void: paid[0] += amount
	var on_over := func(_b: int) -> void: paid[1] = Run.heat - heat0
	Sig.hull_burned.connect(on_burn)
	Sig.overheated.connect(on_over)
	await _click(sc._end_button, "END TURN")
	Sig.hull_burned.disconnect(on_burn)
	Sig.overheated.disconnect(on_over)
	_mark("burned", {hull = paid[0], heat = paid[1]})
	await _rest(Vector2(780, 400))
	await _wait(7.0)


## The ship moved to the nearest station by the harness, LOCAL settled at it.
func _to_station() -> SectorScreen:
	var best: MapGen.MapNode = null
	var d := INF
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type == MapGen.NodeType.STATION and (m.gal - Run.node_at().gal).length() < d:
			d = (m.gal - Run.node_at().gal).length()
			best = m
	Run.at = best.index
	best.visited = true
	Router.park_at_station()
	Router.show_local()
	_mark("harness_moves_to_station", {station = MapGen.star_name(best)})
	await _until(func() -> bool:
		var s := Router.current as SectorScreen
		return s != null and s.settled_local(), 30.0)
	return Router.current as SectorScreen


## Your ship opened up: its HULL row under its stats.
func _scene_hull() -> void:
	var sc := await _launch(false)
	await _wait(2.0)
	await _click_at(sc._view.ship_view().get_global_rect().get_center(), "your ship")
	await _until(func() -> bool: return sc._cutaway != null and sc._cutaway.t >= 0.98, 6.0)
	await _wait(1.0)
	var at := sc._cutaway._attrs.get_global_rect()
	_mark("attrs", {rect = str(at)})
	await _glide(Vector2(at.end.x + 30.0, at.get_center().y).round(), 0.8)
	await _wait(6.0)


# ------------------------------------------------------------------ Dec 8: four more moments

## The cards played till none can be paid for, the pointer resting off them.
func _spend(sc: SectorScreen, cb: Combat) -> void:
	var guard := 0
	while guard < 8:
		guard += 1
		var pick := _lit_card(sc, cb)
		if pick < 0:
			pick = Policy.new().best_card(cb)
		if pick < 0:
			break
		await _play(sc, cb, pick)
		await _until(func() -> bool: return Hints.hand_settled(sc), 6.0)
		await _wait(0.6)
	await _rest(Vector2(470, 250))


## Out of energy: END TURN alone lit (the ember plate), then the press: your own cost (the harness sets heat past the cap), the beat, the shots.
func _scene_beat() -> void:
	var sc := await _first_fight()
	var cb: Combat = Router.combat
	_mark("fight")
	# (its next move an attack, so the press has shots to show)
	var e: Combat.EnemyState = cb.enemies[0]
	for it: IntentData in e.template.loop:
		if it.damage > 0:
			e.intent = it
			break
	Sig.enemy_changed.emit()
	_mark("harness_intent", {damage = e.intent.damage})
	await _spend(sc, cb)
	Run.heat = Run.heat_cap() + 2
	Sig.resources_changed.emit()
	_mark("harness_heat", {heat = Run.heat, cap = Run.heat_cap(), text = sc._end_button.text})
	await _until(func() -> bool: return sc.end_lit(), 4.0)
	_mark("lit", {lit = sc.end_lit()})
	await _wait(5.0)
	# (the brace a card gave would soak the shot: taken off, so the hull shows it land)
	cb.block = 0
	cb.brace = 0
	Sig.player_combat_state_changed.emit()
	_mark("harness_no_brace")
	var er := sc._end_button.get_global_rect()
	await _glide(er.get_center().round(), 0.6)
	await _wait(0.4)
	_mark("press", {hull = Run.hp, heat = Run.heat, cost = sc._end_button.text})
	await _click(sc._end_button, "END TURN")
	_mark("pressed")
	await _rest(Vector2(780, 400))
	await _until(func() -> bool: return not sc._hold and not sc._playing, 10.0)
	_mark("enemy_done", {hull = Run.hp, heat = Run.heat})
	await _wait(3.0)


## A wreck with three parts and a pile with one (both put there by the harness): SECTOR LOOT on
## LOCAL's tag, then the wreck opened, each part taken, DONE, the tag back counted.
func _scene_salvage() -> void:
	await _launch(false)
	# (the start is no system with a SECTOR LOOT door: the ship moved to the first that is)
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type == MapGen.NodeType.SYSTEM and not m.cleared and m.region != MapGen.Region.FAUNA:
			Run.at = m.index
			m.visited = true
			SectorScreen._approached_at = m.index
			break
	var n := Run.node_at()
	_mark("harness_moves", {system = MapGen.star_name(n)})
	var wreck := Run.new_wreck(n, DB.enemies[&"cutter"])
	var ids := DB.modules.keys()
	ids.sort()
	for id in ids:
		var t: ModuleData = DB.modules[id]
		if not t.starter_only and wreck.items.size() < 3 and (wreck.items.is_empty() or t.slot != (wreck.items[-1] as ModuleData).slot):
			wreck.items.append(t.duplicate(true))
	var pile := Run.sector_jetsam(n, true)
	pile.items.append(MaterialData.of(MaterialTable.all()[2]))
	Router.show_local()
	await _until(func() -> bool:
		var s := Router.current as SectorScreen
		return s != null and s.cutaway_ready(), 30.0)
	var sc := Router.current as SectorScreen
	_mark("harness_wreck", {parts = wreck.items.size(), pile = pile.items.size()})
	await _wait(3.0)
	var door := LocalTag.word_on(sc, "SectorLoot")
	_mark("tag", {says = door.verb if door != null else "none"})
	var sl: EnemySlot = sc._view.wreck_slot(wreck)
	await _click_at(sl.get_global_rect().get_center(), "the wreck")
	await _until(func() -> bool: return sc._transfer != null and sc._transfer.settled(), 4.0)
	await _wait(1.5)
	await _take_loot(sc._transfer)
	await _wait(1.5)
	if sc._transfer != null:
		await _click(Harness.button_with_text(sc._transfer, "DONE"), "DONE (the wreck)")
	await _until(func() -> bool: return sc._transfer == null, 4.0)
	await _rest(Vector2(560, 330))
	await _wait(1.0)
	door = LocalTag.word_on(sc, "SectorLoot")
	_mark("tag_back", {says = door.verb if door != null else "none"})
	await _wait(3.0)


## Your ship opened (a malfunction lodged by the harness): the deck's stack by DONE, pointed at,
## the deck spread over the picture; the pointer away, put back.
func _scene_deck() -> void:
	var sc := await _launch(false)
	var junk: Array[StringName] = [DB.MALFUNCTIONS[0][0]]
	Run.dross = junk
	_mark("harness_malfunction", {id = String(junk[0])})
	await _wait(1.5)
	await _click_at(sc._view.ship_view().get_global_rect().get_center(), "your ship")
	await _until(func() -> bool: return sc._cutaway != null and sc._cutaway.t >= 0.98, 6.0)
	var cut := sc._cutaway
	await _wait(2.5)
	_mark("at_rest", {cards = cut._deck_stack.n, line = cut._mount_line.text})
	await _glide(cut._deck_stack.get_global_rect().get_center().round(), 0.9)
	await _wait(0.3)
	if not cut._deck_strip.visible:
		cut._deck_stack.mouse_entered.emit()
		_mark("harness_hover", {why = "a pushed pointer did not enter the stack"})
	_mark("spread", {shown = cut._deck_strip.visible, cards = cut._deck_strip.count()})
	await _wait(7.0)
	await _glide(Vector2(560, 120), 0.8)
	if cut._deck_strip.visible:
		cut._deck_stack.mouse_exited.emit()
		_mark("harness_unhover")
	_mark("put_away", {shown = cut._deck_strip.visible})
	await _wait(2.5)


## THE KEYS, EACH WHILE IT WORKS (Jon, Dec 9: "Turns and Flips: Yes"): your ship opened, no line at rest; a long part
## in the hold picked up, R TURNS over the gap under the grid; R turns it and back; set down where it was, the line
## goes; then the pointer on a fitted part, F FLIPS; F mirrors it; the pointer away, the line goes.
func _scene_rf() -> void:
	var sc := await _launch(false)
	var long: ModuleData = null
	for id in DB.modules:
		var m: ModuleData = DB.modules[id]
		if not m.starter_only and m.size == Vector2i(2, 1):
			long = m.duplicate(true) as ModuleData
			break
	if long != null and Run.place_in_hold(long):
		_mark("harness_part", {part = long.name})
	await _wait(1.0)
	await _click_at(sc._view.ship_view().get_global_rect().get_center(), "your ship")
	await _until(func() -> bool: return sc._cutaway != null and sc._cutaway.t >= 0.98, 6.0)
	var cut := sc._cutaway
	await _glide(Vector2(560, 120), 0.5)
	await _wait(2.0)
	_mark("at_rest", {keys = cut._keys.visible})
	var ic: Control = null
	for c in cut._hold.get_children():
		if c is ItemIcon and (c as ItemIcon).held_item() == long:
			ic = c as Control
	if ic == null:
		_mark("no_part_icon")
		return
	var at := ic.get_global_rect().get_center().round()
	await _glide(at, 0.8)
	await _wait(0.3)
	_push(at, true, true)
	await _wait(0.1)
	await _glide(at + Vector2(14, -10), 0.35)
	# (the carried ghost follows the window's own pointer, which a film does not move: pinned to the film's)
	var ghost := ItemIcon.carried
	if ghost != null and is_instance_valid(ghost):
		_mark("harness_ghost", {vp = str(ghost.get_viewport()), target = str(GameShell.input_target(get_tree())),
			scale = str(ghost.get_global_transform_with_canvas().get_scale())})
		(ghost.get_parent() as Node).set_process(false)
		var pin := func() -> void:
			if is_instance_valid(ghost):
				ghost.global_position = (_ptr - ghost.size * 0.5).round()
		get_tree().process_frame.connect(pin)
	_mark("in_hand", {carrying = cut._carrying(), keys = cut._keys.text})
	await _wait(1.2)
	for i in 2:
		_key(&"hold_turn")
		_mark("key", {action = "hold_turn", turned = long.turned})
		await _wait(1.0)
	await _glide(at, 0.5)
	await _wait(0.2)
	_push(at, false, true)
	await _wait(0.3)
	_mark("set_down", {carrying = cut._carrying(), keys = cut._keys.visible, in_hold = Run.cargo.has(long)})
	await _wait(1.2)
	# the biggest fitted part that is not a gun drawn on its mount (that faces its side whatever F does), where it is drawn
	var fit: ModuleData = null
	var best := 0.0
	var on_part := Vector2.ZERO
	for d in cut._mounts.drawn_rects():
		var r: Rect2 = d.rect
		var m: ModuleData = cut._mounts.part_under(r.get_center()) if d.kind == "part" else null
		if m != null and cut._mounts.gun_for(m, m.slot) == null and r.get_area() > best:
			best = r.get_area()
			on_part = (cut._mounts.get_global_transform() * r.get_center()).round()
			fit = m
	if fit == null:
		_mark("no_fitted_part")
		return
	await _glide(on_part, 0.8)
	await _wait(1.2)
	_mark("on_part", {part = fit.name, keys = cut._keys.text})
	_key(&"part_flip")
	_mark("key", {action = "part_flip", flipped = fit.flipped})
	await _wait(1.6)
	await _glide(Vector2(560, 120), 0.6)
	await _wait(0.3)
	_mark("away", {keys = cut._keys.visible})
	await _wait(1.0)


## A key pressed and let go, as the game's binding for `action` sends it.
func _key(action: StringName) -> void:
	var evs := InputMap.action_get_events(action)
	for e in evs:
		if e is InputEventKey:
			var dn := (e as InputEventKey).duplicate() as InputEventKey
			dn.pressed = true
			GameShell.input_target(get_tree()).push_input(dn)
			var up := dn.duplicate() as InputEventKey
			up.pressed = false
			GameShell.input_target(get_tree()).push_input(up)
			return


## The fight's next roll lands a hit (your ship's dodge would miss it): the film shows the swing land.
func _land_next() -> void:
	var st := Rng.fight.state
	for i in 64:
		if Rng.fight.randf() >= Run.dodge():
			break
		st = Rng.fight.state
	Rng.fight.state = st
	_mark("harness_hit")


## A shared fight with the host's half played by the harness (one window cannot fly two ships):
## END TURN pressed, your cost at once, WAIT while the others finish, then the enemy's swing arrives
## and is held: the beat, then its shots.
func _scene_coop() -> void:
	var sc := await _first_fight()
	var cb: Combat = Router.combat
	cb.shared = SharedFight.new()
	cb.shared.turn = cb.turn
	cb.shared_at = Run.at
	_mark("harness_shared")
	await _spend(sc, cb)
	Run.heat = Run.heat_cap() + 2
	Sig.resources_changed.emit()
	_mark("harness_heat", {heat = Run.heat, cap = Run.heat_cap()})
	# (the brace a card gave would soak the swing: taken off, so the hull shows it land)
	cb.block = 0
	cb.brace = 0
	Sig.player_combat_state_changed.emit()
	_mark("harness_no_brace")
	await _wait(2.0)
	var pick := 0
	var e: Combat.EnemyState = cb.enemies[0]
	for i in e.template.loop.size():
		if (e.template.loop[i] as IntentData).damage > 0:
			pick = i
			break
	var shot := [-1.0, -1.0]
	var watch := func() -> void:
		var flying := sc._view != null and sc._view.fx.in_flight()
		if flying and shot[0] < 0.0:
			shot[0] = _t
		elif not flying and shot[0] >= 0.0 and shot[1] < 0.0:
			shot[1] = _t
	get_tree().process_frame.connect(watch)
	# THE HOST ANSWERS (the partner already ended), timed from END TURN's own press: its RPC to the
	# host, the host's swing at once (`NetSession._apply_end_turn` -> `_swing`, no tick), the swing
	# and the turn's push back; a LAN's few ms each way and a frame's poll at each end.
	var pressed := [-1.0, false]
	var answer := func() -> void:
		pressed[0] = _t
		_mark("pressed", {hull = Run.hp, heat = Run.heat, waiting = cb.waiting})
		await _wait(LAN_S)
		_mark("harness_swing", {after_press = snappedf(_t - float(pressed[0]), 0.01)})
		_land_next()
		cb._on_swing(Run.at, 0, SharedFight.Pick.LOOP, pick)
		cb.block = 0
		cb.turn += 1
		cb.shared.turn = cb.turn
		cb.waiting = false
		cb.begin_turn()
		pressed[1] = true
	sc._end_button.pressed.connect(answer, CONNECT_ONE_SHOT)
	await _click(sc._end_button, "END TURN")
	await _until(func() -> bool: return bool(pressed[1]) and not sc._hold and not sc._playing, 10.0)
	get_tree().process_frame.disconnect(watch)
	var p0 := float(pressed[0])
	_mark("enemy_done", {hull = Run.hp, fired = snappedf(shot[0] - p0, 0.01), landed = snappedf(shot[1] - p0, 0.01)})
	await _rest(Vector2(780, 400))
	await _wait(3.0)
	cb.shared = null
	cb.shared_at = -1
