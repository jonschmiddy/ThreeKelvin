extends Node

## The deck in the refit view and the shipyard filmed with a drawn pointer, for Before | After films (Jon, Dec 16):
## `what=fit` a part fitted from the hold and taken off again; `what=swap` a part from the hold dropped on a fitted
## one (one out, one in); `what=deck` the refit view's stack pointed at and clicked; `what=yard` the shipyard's.
## `-- deckoff=1|2` picks the take-off (`DeckFly.off_take`). `measure=1` (no movie) prints frame costs at rest and while cards fly.
## Uses only what main has too, so the same file films today's game. Why: docs/why/DeckFly.md#the-films

var _ptr := Vector2(480, 300)
var _cursor: Ptr = null
var _measure := false


class Ptr extends Control:
	var at := Vector2.ZERO

	func _draw() -> void:
		var rows := [
			"X", "XX", "XWX", "XWWX", "XWWWX", "XWWWWX", "XWWWWWX", "XWWWWWWX",
			"XWWWWXXXX", "XWXWWX", "XX XWWX", "X   XWWX", "     XX",
		]
		for y in rows.size():
			var r: String = rows[y]
			for x in r.length():
				if r[x] == "X":
					draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), Color("#05070a"))
				elif r[x] == "W":
					draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), Color("#f2f4f6"))


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	DisplayServer.window_set_size(DisplaySettings.HARNESS_WINDOW)
	for i in 4:
		await RenderingServer.frame_post_draw
	Router.animate_in_harness = true
	_measure = Harness.arg("measure", "0") == "1"
	CutawayView.fixed_step = 0.0 if _measure else 1.0 / 30.0
	Rng.forced = Harness.seed_arg(4242)
	var top := CanvasLayer.new()
	top.layer = 127
	GameShell.input_target(tree).add_child(top)
	GameShell.input_target(tree).notification(Viewport.NOTIFICATION_VP_MOUSE_ENTER)
	_cursor = Ptr.new()
	_cursor.size = Vector2(960, 540)
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_cursor)
	match Harness.arg("what", "fit"):
		"fit":
			await _fit()
		"swap":
			await _swap()
		"deck":
			await _deck()
		"yard":
			await _yard()
	print("deckflyfilm: done at frame %d" % Engine.get_frames_drawn())
	tree.quit()


func _wait(s: float) -> void:
	for i in maxi(1, roundi(s * 30.0)):
		await get_tree().process_frame


func _push(at: Vector2, down: int = -1) -> void:
	var vp := GameShell.input_target(get_tree())
	if down >= 0:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down == 1
		mb.position = at
		mb.global_position = at
		vp.push_input(mb)
	else:
		var mm := InputEventMouseMotion.new()
		mm.position = at
		mm.global_position = at
		mm.relative = at - _ptr
		vp.push_input(mm)
	_ptr = at
	_cursor.at = at
	_cursor.queue_redraw()


func _glide(to: Vector2, s: float = 0.5) -> void:
	var from := _ptr
	var n := maxi(1, int(s * 30.0))
	for i in n:
		var u := float(i + 1) / float(n)
		_push(from.lerp(to, u * u * (3.0 - 2.0 * u)).round())
		await get_tree().process_frame


func _click_at(at: Vector2) -> void:
	await _glide(at.round())
	await _wait(0.3)
	_push(at.round(), 1)
	await _wait(0.1)
	_push(at.round(), 0)


## What the pointer is over, told so: on the hidden desktop a pushed motion moves the pointer but Godot's hover does
## not follow it, and a bare notification does not raise `mouse_entered` (CutawayTest emits it too).
var _over: Control = null


func _hover(c: Control) -> void:
	if _over == c:
		return
	if _over != null and is_instance_valid(_over):
		_over.mouse_exited.emit()
	_over = c
	if c != null:
		c.mouse_entered.emit()


func _wheel(at: Vector2, down: bool) -> void:
	var w := InputEventMouseButton.new()
	w.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	w.pressed = true
	w.position = at
	w.global_position = at
	w.factor = 1.0
	GameShell.input_target(get_tree()).push_input(w)


## LOCAL with your ship's refit view open on a fresh run, a part of `off` (if any) moved to the hold first.
func _open_refit(off: ModuleData = null) -> CutawayView:
	if off != null:
		Run.uninstall_module(off)
	var idx := -1
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM and not n.cleared:
			idx = n.index
			break
	Run.at = idx
	Run.map[idx].visited = true
	SectorScreen._approached_at = idx
	Router.show_local()
	await _wait(2.0)
	var sc := Router.current as SectorScreen
	var cut := sc.open_cutaway() if sc != null else null
	await _wait(1.5)
	return cut


func _start(default_mk: String, default_w: String) -> void:
	var mk := StringName(Harness.arg("manufacturer", default_mk))
	var w: int = {"light": 0, "medium": 1, "heavy": 2}.get(Harness.arg("weight", default_w), 1)
	Run.start_new_run(mk, w)
	var tier := int(Harness.arg("tier", "-1"))
	if tier >= 0:
		Run.fit_chassis(mk, w as HullData.Weight, tier)


# ------------------------------------------------------------------ a part fitted and taken off

## The ship's last weapon with two cards or more.
func _weapon() -> ModuleData:
	var m: ModuleData = null
	for im: ModuleData in Run.installed:
		if im.slot == ModuleData.Slot.WEAPON and im.resolved_cards().size() >= 2:
			m = im
	return m


func _fit() -> void:
	_start("graevor", "medium")
	var m := _weapon()
	var slot := m.slot
	var index := m.mount
	var cut := await _open_refit(m)
	if cut == null:
		print("deckflyfilm: the refit view would not open")
		return
	print("deckflyfilm: fitting %s (%d cards), from frame %d" % [m.name, m.resolved_cards().size(), Engine.get_frames_drawn()])
	# pointed at in the hold (its card shows), then the pointer to clear sky: the harness drops it through the
	# view's own handler, so no drag is drawn, and the part's card would cover what it does
	await _glide(_hold_icon(cut, m), 0.6)
	await _wait(0.8)
	var sky := cut.get_global_rect().position + Vector2(cut.size.x * 0.62, cut.size.y - 40.0)
	await _glide(sky.round(), 0.5)
	await _wait(0.4)
	var rest := _cost_start()
	await _wait(0.8)
	var rest_cost := _cost_end(rest)
	cut._on_mount_drop({"module": m, "origin": &"hold"}, slot, index)
	var fly := _cost_start()
	await _wait(1.4)
	var fly_cost := _cost_end(fly)
	await _wait(1.6)
	_report("at rest", rest_cost)
	_report("fitting, cards flying", fly_cost)
	# and off again, to the hold
	cut._on_lift(m)
	await _wait(0.1)
	cut._on_hold_drop({"module": m, "origin": &"hold"}, Run.find_hold_slot(m))
	var off := _cost_start()
	await _wait(1.1)
	_report("taking off, cards flying", _cost_end(off))
	await _wait(1.9)


## Another weapon of two cards or more put in the hold, then dropped on the fitted one: its cards go, the new ones come.
func _swap() -> void:
	_start("graevor", "medium")
	var m := _weapon()
	var other: ModuleData = null
	for id: StringName in DB.modules:
		var c := DB.modules[id] as ModuleData
		if c.slot != m.slot or c.id == m.id or c.starter_only or c.resolved_cards().size() < 2:
			continue
		var d := c.duplicate(true) as ModuleData
		if not Run.stow(d):
			continue
		if Run.refit_allowed(d, m.slot, m.mount):
			other = d
			break
		Run.take_from_hold(d)
	if other == null:
		print("deckflyfilm: no part to swap in")
		return
	var cut := await _open_refit()
	if cut == null:
		print("deckflyfilm: the refit view would not open")
		return
	print("deckflyfilm: swapping %s (%d cards) for %s (%d cards), from frame %d" % [m.name, m.resolved_cards().size(),
		other.name, other.resolved_cards().size(), Engine.get_frames_drawn()])
	await _glide(_hold_icon(cut, other), 0.6)
	await _wait(0.8)
	var sky := cut.get_global_rect().position + Vector2(cut.size.x * 0.62, cut.size.y - 40.0)
	await _glide(sky.round(), 0.5)
	await _wait(0.4)
	cut._on_mount_drop({"module": other, "origin": &"hold"}, m.slot, m.mount)
	await _wait(3.2)


func _hold_icon(cut: CutawayView, m: ModuleData) -> Vector2:
	for c in cut._hold.get_children():
		if c is ItemIcon and (c as ItemIcon).held_item() == m:
			return (c as Control).get_global_rect().get_center().round()
	return cut._hold.get_global_rect().get_center().round()


# ------------------------------------------------------------------ the stack clicked

func _deck() -> void:
	_start("graevor", "medium")
	# `dross=N` lodges N malfunctions, a deck long enough to scroll
	for i in int(Harness.arg("dross", "0")):
		Run.dross.append(DB.MALFUNCTIONS[i % DB.MALFUNCTIONS.size()][0])
	var cut := await _open_refit()
	if cut == null:
		print("deckflyfilm: the refit view would not open")
		return
	await _look_at_deck(cut, cut._deck_stack)


func _yard() -> void:
	DevMode.enabled = false
	Router.new_run(Harness.seed_arg(4242))
	await _wait(3.0)
	var cs := Router.current as ChassisSelect
	if cs == null:
		print("deckflyfilm: no ship select")
		return
	cs._pick_weight(HullData.Weight.MEDIUM)
	await _wait(1.5)
	var st: DeckStack = null
	for n in cs._band.find_children("*", "Control", true, false):
		if n is DeckStack:
			st = n as DeckStack
	await _look_at_deck(cs, st)


## Pointed at for a moment, then clicked; whatever opens is looked through (a card's lift, the wheel), then shut.
func _look_at_deck(screen: Control, st: DeckStack) -> void:
	print("deckflyfilm: the deck from frame %d" % Engine.get_frames_drawn())
	var at := st.get_global_rect().get_center().round()
	await _glide(at + Vector2(-60, -40), 0.4)
	await _wait(0.5)
	await _glide(at, 0.6)
	_hover(st)
	await _wait(1.6)
	await _click_at(at)
	_hover(null)
	await _wait(1.2)
	var pop: Control = null
	for c in screen.find_children("DeckPopup", "Control", false, false):
		pop = c as Control
	if pop == null:
		print("deckflyfilm: nothing opened")
		if is_instance_valid(st):
			_hover(st)
		await _wait(1.5)
		await _glide(at + Vector2(200, -60), 0.6)
		_hover(null)
		await _wait(1.5)
		return
	var cards: Array[Control] = []
	for c in pop.find_children("*", "CardView", true, false):
		cards.append(c as Control)
	print("deckflyfilm: the popup holds %d cards" % cards.size())
	for i in [0, 1, 2, 3]:
		if i < cards.size():
			await _glide(cards[i].get_global_rect().get_center().round() + Vector2(0, 30), 0.35)
			_hover(cards[i])
			await _wait(0.9)
	var mid := cards[0].get_global_rect().get_center().round() + Vector2(0, 30)
	for i in 6:
		_wheel(mid, true)
		await _wait(0.25)
	_hover(null)
	await _wait(0.8)
	await _glide(mid + Vector2(130, 0), 0.4)
	_hover(_card_at(cards, mid + Vector2(130, 0)))
	await _wait(1.0)
	_hover(null)
	for i in 6:
		_wheel(mid, false)
		await _wait(0.2)
	await _wait(0.6)
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	GameShell.input_target(get_tree()).push_input(key)
	await _wait(1.5)


func _card_at(cards: Array[Control], p: Vector2) -> Control:
	for c in cards:
		if c.get_global_rect().has_point(p):
			return c
	return null


# ------------------------------------------------------------------ frame cost

## Frames from now: how many, and each one's render times for the window (ms).
func _cost_start() -> Dictionary:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var d := {frames = [], live = true}
	_sample(d)
	return d


func _sample(d: Dictionary) -> void:
	var vp := get_viewport().get_viewport_rid()
	while d.live:
		await RenderingServer.frame_post_draw
		# Draw times only: TIME_PROCESS is a sampled monitor, one value for a whole run; cutawaytest times the step.
		(d.frames as Array).append([
			RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_gpu(vp)])


func _cost_end(d: Dictionary) -> Array:
	d.live = false
	return d.frames


func _report(what: String, frames: Array) -> void:
	if not _measure or frames.is_empty():
		return
	var sums := [0.0, 0.0]
	var tops := [0.0, 0.0]
	for f: Array in frames:
		for i in 2:
			sums[i] += float(f[i])
			tops[i] = maxf(tops[i], float(f[i]))
	var n := float(frames.size())
	print("deckflyfilm: cost %s over %d frames: render cpu %.2f ms (max %.2f), gpu %.2f ms (max %.2f)"
		% [what, frames.size(), sums[0] / n, tops[0], sums[1] / n, tops[1]])
