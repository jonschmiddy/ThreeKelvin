extends Node

## Audit of moves between distances (Jon, Oct 17: disorienting), filmed at true speed by
## driving wall-clock overrides.
## Why: docs/why/NavFilm.md#navigation-audit

var _dir := ""
var _t := 0.0
var _marks: Array = []
var _ptr := Vector2(480, 300)
var _ptr_down := false
var _cursor: Ptr = null
var _log: FileAccess = null
var _live := true
var _hop_n := 0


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
				var ch := r[x]
				if ch == "X":
					draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), Color("#05070a"))
				elif ch == "W":
					draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), Color("#f2f4f6"))


func _ready() -> void:
	process_priority = 1000000
	process_mode = Node.PROCESS_MODE_ALWAYS
	var early := _Early.new()
	early.process_priority = -1000000
	early.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(early)
	_run.call_deferred()


# ------------------------------------------------------------------ the log

func _scr(s: Control) -> String:
	if s == null or not is_instance_valid(s):
		return "-"
	if s is SectorScreen:
		return "L"
	if s is SystemMapScreen:
		return "M"
	if s is StarchartScreen:
		return "C"
	if s is StationScreen:
		return "S"
	var n: String = s.get_script().get_global_name() if s.get_script() != null else s.get_class()
	return n


func _v(p: Vector2) -> Array:
	return [snappedf(p.x, 0.1), snappedf(p.y, 0.1)]


## Where the ship is per screen: LOCAL hull ink, map marker, chart star, or the yard
## stands.
func _ship_on(s: Control) -> Variant:
	if s == null or not is_instance_valid(s):
		return null
	if s is SectorScreen:
		var sc := s as SectorScreen
		if sc._view == null or sc._view.ship_view() == null or not sc._view.ship_view().is_visible_in_tree():
			return null
		return _v(sc._ladder_ship())
	if s is SystemMapScreen:
		var mp := s as SystemMapScreen
		if not mp.ladder_ready():
			return null
		return _v(mp._ladder_origin() + mp.overlay.ship_rel())
	if s is StarchartScreen:
		var ch := s as StarchartScreen
		if not ch.ladder_ready():
			return null
		return _v(ch.ladder_anchor(1, 1, "A"))
	if s is StationScreen:
		var st := s as StationScreen
		if st._mine_view != null and is_instance_valid(st._mine_view) and st._mine_view.is_visible_in_tree():
			return _v(st._mine_view.get_global_rect().get_center())
	return null


func _lit(b: Button) -> int:
	if b == null or not is_instance_valid(b):
		return -1
	return 1 if b.has_theme_stylebox_override("normal") else 0


## Runs before every other node a frame: the wall-clock readers on the map and
## the chart put on the game's clock for this frame (see the header).
class _Early extends Node:
	func _process(delta: float) -> void:
		var g := GameClock.now()
		MapChart.clock_override = g
		for s: Variant in [Router.current, ZoomLadder.prebuilt]:
			if s is SystemMapScreen and is_instance_valid(s):
				var mp := s as SystemMapScreen
				if mp.view != null:
					mp.view.hclock = g
				if not mp._glide.is_empty():
					var wall := float(Time.get_ticks_msec()) / 1000.0
					if not mp._glide.has("_g0"):
						# first sight: it began last frame, on the game's clock
						mp._glide["_g0"] = g - delta
					mp._glide["t0"] = wall - (g - float(mp._glide["_g0"]))


func _process(delta: float) -> void:
	if not _live:
		return
	_t += delta
	var cur := Router.current
	if _cursor != null:
		_cursor.at = _ptr
		_cursor.queue_redraw()
	_log_frame(cur)


func _log_frame(cur: Control) -> void:
	if _log == null:
		return
	var o := {"f": Engine.get_process_frames(), "d": Engine.get_frames_drawn(), "t": snappedf(GameClock.now(), 0.0001),
		"s": _scr(cur), "ptr": _v(_ptr), "down": _ptr_down}
	if _measuring:
		_log_cost(o, cur)
		var fz: FieldZoom = Router.field.zoom if Router.field != null else null
		if fz != null:
			o["fz"] = [snappedf(fz.z, 0.0001), _v(fz.b)]
		# (the field's slide and how far the wheel has moved it in: `NavField.pan`, `sky_in`)
		if Router.field != null:
			o["fp"] = [_v(Router.field.pan), snappedf(float(Router.field.get("sky_in") if Router.field.get("sky_in") != null else 0.0), 0.0001)]
		if cur is StarchartScreen and (cur as StarchartScreen)._chart != null:
			o["czoom"] = [snappedf((cur as StarchartScreen)._chart.zoom, 0.0001), _v((cur as StarchartScreen)._chart.pan)]
		# (a gravitational wave on the map's grid: its clock, while one rolls)
		if cur is SystemMapScreen and (cur as SystemMapScreen).view._fabric != null:
			var gw: Variant = (cur as SystemMapScreen).view._fabric._mat.get_shader_parameter("gw")
			if gw is Vector4 and (gw as Vector4).w > 0.0:
				o["gw"] = snappedf((gw as Vector4).z, 0.01)
	o["ship"] = _ship_on(cur)
	if ZoomLadder.busy():
		var L := ZoomLadder.active
		o["ph"] = int(L.phase)
		o["seam"] = L.seam
		o["dz"] = L.design
		o["fade"] = L._fade
		o["from"] = L.r_old
		o["to"] = L.r_new
		if L._black != null and is_instance_valid(L._black):
			o["black"] = snappedf(L._black.color.a, 0.001)
		if L._rect.visible:
			var m := L._mat
			o["held_t"] = snappedf(1.0 - L.held_alpha(), 0.001)
			o["held_from"] = _v(m.get_shader_parameter(&"from_pt"))
			o["held_to"] = _v(m.get_shader_parameter(&"to_pt"))
			o["held_scl"] = snappedf((m.get_shader_parameter(&"scl") as Vector2).x, 0.0001)
		# the screen being left, while it is still up (its camera moving)
		if L.old != null and is_instance_valid(L.old) and L.old != cur:
			o["old"] = _scr(L.old)
	else:
		o["ph"] = -1
	if Router.hud != null and is_instance_valid(Router.hud):
		var h := Router.hud
		o["tabs"] = [_lit(h._tab_sector), _lit(h._tab_system), _lit(h._tab_chart)]
		o["tab0"] = h._tab_sector.text if h._tab_sector != null else ""
	var sd := ZoomLadder.side_of(cur)
	if sd != null and is_instance_valid(sd):
		o["side"] = [snappedf(sd.modulate.a, 0.01), snappedf(sd.get_global_rect().position.x, 0.1), sd.is_visible_in_tree()]
	var br := ZoomLadder.bar_of(cur)
	if br != null and is_instance_valid(br):
		o["bar"] = [snappedf(br.modulate.a, 0.01), br.is_visible_in_tree()]
	if cur is SystemMapScreen and (cur as SystemMapScreen).view != null:
		o["zoom"] = snappedf((cur as SystemMapScreen).view.zoom, 0.0001)
		var fl = (cur as SystemMapScreen).flight
		if fl != null:
			o["fly"] = String(fl.mode)
	if cur is SectorScreen:
		var sc := cur as SectorScreen
		o["fight"] = sc.fighting()
	o["sw"] = SideSwap.live.size()
	o["cs"] = ChromeSlide.live.size()
	o["modal"] = snappedf(cur.modulate.a, 0.01) if cur != null and is_instance_valid(cur) else -1.0
	_log.store_line(JSON.stringify(o))


func _mark(name: String, extra: Dictionary = {}) -> void:
	var d := {name = name, f = Engine.get_process_frames(), d = Engine.get_frames_drawn(), t = snappedf(_t, 0.001),
		screen = _scr(Router.current)}
	d.merge(extra)
	_marks.append(d)
	print("mark %s %d %.3f %s" % [name, Engine.get_frames_drawn(), _t, JSON.stringify(extra) if not extra.is_empty() else ""])
	if _log != null:
		_log.store_line(JSON.stringify({"mark": name, "f": Engine.get_process_frames(), "d": Engine.get_frames_drawn(), "x": extra}))


# ------------------------------------------------------------------ hands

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


func _settled() -> bool:
	return not ZoomLadder.busy() and ZoomLadder.chain == &"" and SideSwap.live.is_empty() and ChromeSlide.live.is_empty()


func _settle(extra: float = 1.5, max_s: float = 20.0) -> void:
	await _until(_settled, max_s)
	_mark("settled")
	await _wait(extra)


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
	var n := maxi(1, int(s * 60.0))
	for i in n:
		var u := float(i + 1) / float(n)
		var e := u * u * (3.0 - 2.0 * u)
		_push(from.lerp(to, e).round(), false, false)
		await get_tree().process_frame


## A click on a control, as a hand makes it: the pointer there, a moment's
## hover, down, up. Falls back to `pressed` if the pushed press missed.
func _click(c: Control, why: String, glide_s: float = 0.45) -> bool:
	if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
		_mark("click_missing", {why = why})
		return false
	var at := c.get_global_rect().get_center().round()
	await _glide(at, glide_s)
	c.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await _wait(0.15)
	var fired := [false]
	var b := c as Button
	var on_press := func() -> void: fired[0] = true
	if b != null:
		b.pressed.connect(on_press)
	_mark("click", {why = why, what = b.text if b != null else c.get_class(), at = _v(at)})
	_push(at, true, true)
	await get_tree().process_frame
	await get_tree().process_frame
	_push(at, false, true)
	await get_tree().process_frame
	if b != null and is_instance_valid(b):
		b.notification(Control.NOTIFICATION_MOUSE_EXIT)
		if not fired[0] and not b.disabled and b.is_visible_in_tree():
			_mark("click_fallback", {why = why})
			b.pressed.emit()
		if b.pressed.is_connected(on_press):
			b.pressed.disconnect(on_press)
	return true


func _click_at(at: Vector2, why: String, glide_s: float = 0.45) -> void:
	await _glide(at.round(), glide_s)
	await _wait(0.15)
	_mark("click", {why = why, at = _v(at)})
	_push(at.round(), true, true)
	await get_tree().process_frame
	await get_tree().process_frame
	_push(at.round(), false, true)
	await get_tree().process_frame


func _key(code: Key, why: String) -> void:
	_mark("key", {why = why, key = OS.get_keycode_string(code)})
	var down := InputEventKey.new()
	down.keycode = code
	down.physical_keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().process_frame
	var up := InputEventKey.new()
	up.keycode = code
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame


func _wheel(at: Vector2, up: bool, n: int, why: String, gap_s: float = 0.07) -> void:
	await _glide(at.round(), 0.3)
	_mark("wheel", {why = why, dir = "in" if up else "out", n = n})
	var vp := GameShell.input_target(get_tree())
	for i in n:
		for down in [true, false]:
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
			mb.pressed = down
			mb.factor = 1.0
			mb.position = at
			mb.global_position = at
			vp.push_input(mb)
		await _wait(gap_s)


func _tab(which: String) -> Button:
	var h := Router.hud
	match which:
		"LOCAL":
			return h._tab_sector
		"SECTOR":
			return h._tab_system
		"STARCHART":
			return h._tab_chart
	return null


## One hop by a HUD tab, named for the film: `<from>_<to>_<route>`.
func _hop_tab(which: String, label: String, settle_s: float = 2.0) -> void:
	_hop_n += 1
	_mark("hop", {n = _hop_n, label = label, route = "tab", from = _scr(Router.current)})
	await _click(_tab(which), "tab " + which)
	await _settle(settle_s)


func _hop_key(label: String, settle_s: float = 2.0) -> void:
	_hop_n += 1
	_mark("hop", {n = _hop_n, label = label, route = "key", from = _scr(Router.current)})
	await _key(KEY_TAB, "Tab")
	await _settle(settle_s)


# ------------------------------------------------------------------ setup

func _overlay() -> void:
	var vp := GameShell.input_target(get_tree())
	var layer := CanvasLayer.new()
	layer.layer = 127
	vp.add_child(layer)
	_cursor = Ptr.new()
	_cursor.size = Vector2(960, 540)
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_cursor)


## No ladder for a set-up step (a teleport the film does not show).
func _quietly(call: Callable) -> void:
	ZoomLadder.hold_off = true
	call.call()
	ZoomLadder.hold_off = false


## Your ship parked in orbit of the first world of system `sys`.
func _park(sys: int) -> int:
	var lay := SystemLayout.of(Run.map[sys])
	for b in lay.bodies:
		if b.world != &"" and b.kind != &"belt":
			ParkedShips.spots[sys] = {"at": b.index, "mode": &"rail"}
			return b.index
	return -1


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	_dir = Harness.arg("out", "user://navfilm")
	DirAccess.make_dir_recursive_absolute(_dir)
	_log = FileAccess.open(_dir + "/frames.jsonl", FileAccess.WRITE)
	Router.animate_in_harness = true
	Audio.taping = true
	Rng.forced = Harness.seed_arg(4242)
	# (`style=painted|radiant`: the reel in another rendering style)
	if Harness.arg("style", "") != "":
		DisplaySettings.render_style = StringName(Harness.arg("style", ""))
	# (`rm`: reduced motion, the hops cut)
	if "rm" in OS.get_cmdline_user_args():
		DisplaySettings.reduced_motion = true
	Run.start_new_run(&"graevor", HullData.Weight.MEDIUM)
	StarchartScreen._primed_for = Run.galaxy_seed
	_overlay()
	# (`at=nebula`: the run moved to the first system that sits in a cloud, so a
	# reel films the map's and LOCAL's gas)
	if Harness.arg("at", "") == "nebula":
		for n: MapGen.MapNode in Run.map:
			if n.in_nebula and n.type == MapGen.NodeType.SYSTEM:
				Run.at = n.index
				break
	# (`at=twin`: the run moved to its first system with two suns, for the grid's twin wells)
	if Harness.arg("at", "") == "twin":
		for n: MapGen.MapNode in Run.map:
			if n.type == MapGen.NodeType.SYSTEM and SystemLayout.of(n).twin:
				Run.at = n.index
				break
	# (`at=sysK`: the run moved to its K-th system, a map's clouds another stretch's)
	if Harness.arg("at", "").begins_with("sys"):
		var k := int(Harness.arg("at", "").substr(3))
		for n: MapGen.MapNode in Run.map:
			if n.type == MapGen.NodeType.SYSTEM:
				k -= 1
				if k < 0:
					Run.at = n.index
					break
	# (`skyseed=N`: the sky of run seed N in place of this run's, `FieldZoom.seed_override`)
	if Harness.arg("skyseed", "") != "":
		FieldZoom.seed_override = int(Harness.arg("skyseed", ""))
	Sig.screen_changed.connect(func() -> void: _mark("screen", {screen = _scr(Router.current)}))
	var sys := Run.at
	_park(sys)
	SectorScreen._approached_at = sys
	Run.map[sys].visited = true
	_quietly(Router.show_local)
	await _wait(3.0)
	_mark("start", {seed = Rng.forced, sys = sys})
	match Harness.arg("reel", "ladder"):
		"ladder":
			await _reel_ladder()
		"short":
			await _reel_short()
		"drift":
			await _reel_drift()
		"depth":
			await _reel_depth()
		"map":
			await _reel_map()
		"skies":
			await _reel_skies()
		"tour":
			await _reel_tour()
		"parallax":
			await _reel_parallax()
		"grid":
			await _reel_grid()
		"wheel":
			await _reel_wheel()
		"title":
			await _reel_title()
		"stylecost":
			await _reel_stylecost()
		"takes":
			await _reel_takes()
		"takecost":
			await _reel_takecost()
		"motion":
			await _reel_motion()
		"journey":
			await _reel_journey()
		"dock":
			await _reel_dock()
		"session":
			await _reel_session()
		"probe":
			await _wait(2.0)
	_mark("end")
	await _wait(0.5)
	_finish()


func _finish() -> void:
	_live = false
	var fa := FileAccess.open(_dir + "/marks.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(_marks, "  "))
	fa.close()
	if _log != null:
		_log.close()
	print("navfilm: %d marks" % _marks.size())
	get_tree().quit()


# ------------------------------------------------------------------ reels

## Every hop between the three distances by tab, then by Tab, then the wheel at
## the end of each zoom, then moves interrupted and doubled.
func _reel_ladder() -> void:
	# BY TAB, each way
	await _hop_tab("SECTOR", "L_M_tab")
	await _hop_tab("STARCHART", "M_C_tab")
	await _hop_tab("SECTOR", "C_M_tab")
	await _hop_tab("LOCAL", "M_L_tab")
	await _hop_tab("STARCHART", "L_C_tab")
	await _hop_tab("LOCAL", "C_L_tab")
	# BY TAB KEY, round the ring (it only goes one way)
	await _glide(Vector2(470, 300), 0.4)
	await _hop_key("L_M_key")
	await _hop_key("M_C_key")
	await _hop_key("C_L_key")
	# THE WHEEL on each, past the end of its zoom
	_mark("wheel_local")
	await _wheel(Vector2(470, 280), false, 8, "LOCAL wheel out")
	await _wait(1.2)
	await _wheel(Vector2(470, 280), true, 8, "LOCAL wheel in")
	await _wait(1.5)
	await _hop_tab("SECTOR", "L_M_tab_b")
	_mark("wheel_map_out")
	await _wheel(Vector2(380, 280), false, 14, "map wheel out to the end")
	await _wait(2.0)
	# (zoomed out to the end: the chart from here)
	await _hop_tab("STARCHART", "M_C_tab_zoomedout")
	_mark("wheel_chart")
	await _wheel(Vector2(380, 280), true, 12, "chart wheel in to the end")
	await _wait(2.0)
	await _wheel(Vector2(380, 280), false, 12, "chart wheel out to the end")
	await _wait(2.0)
	await _hop_tab("SECTOR", "C_M_tab_b")
	_mark("wheel_map_in")
	await _wheel(Vector2(380, 280), true, 16, "map wheel in to the end")
	await _wait(2.0)
	# (zoomed in to the end: LOCAL from here)
	await _hop_tab("LOCAL", "M_L_tab_zoomedin")
	# INTERRUPTED: Tab twice quickly (LOCAL -> map, cut short, -> chart)
	_hop_n += 1
	_mark("hop", {n = _hop_n, label = "L_M_C_doubletab", route = "key2", from = _scr(Router.current)})
	await _key(KEY_TAB, "Tab")
	await _wait(0.45)
	await _key(KEY_TAB, "Tab again")
	await _settle(2.0)
	# CHANGED MIND: SECTOR clicked, then LOCAL half a second later
	_hop_n += 1
	_mark("hop", {n = _hop_n, label = "C_M_L_changemind", route = "tab2", from = _scr(Router.current)})
	await _click(_tab("SECTOR"), "tab SECTOR", 0.35)
	await _wait(0.3)
	await _click(_tab("LOCAL"), "tab LOCAL", 0.25)
	await _settle(2.0)


## The ladder reel's tab and Tab hops and the double Tab only: for another
## flow (`flow=legacy`) or design (`flow2=A`) beside today's.
func _reel_short() -> void:
	await _hop_tab("SECTOR", "L_M_tab")
	await _hop_tab("STARCHART", "M_C_tab")
	await _hop_tab("SECTOR", "C_M_tab")
	await _hop_tab("LOCAL", "M_L_tab")
	await _hop_tab("STARCHART", "L_C_tab")
	await _hop_tab("LOCAL", "C_L_tab")
	await _glide(Vector2(470, 300), 0.4)
	await _hop_key("L_M_key")
	await _hop_key("M_C_key")
	await _hop_key("C_L_key")
	_hop_n += 1
	_mark("hop", {n = _hop_n, label = "L_M_C_doubletab", route = "key2", from = _scr(Router.current)})
	await _key(KEY_TAB, "Tab")
	await _wait(0.45)
	await _key(KEY_TAB, "Tab again")
	await _settle(2.0)


## THE FIELD'S ZOOM (Dec 10, `fieldzoom=K|off`): LOCAL, the map, the chart, a hold,
## the map, LOCAL; a still of each at rest and each frame's cost in frames.jsonl.
func _reel_depth() -> void:
	_measuring = true
	# (`rest=S`: S seconds at each distance, to film what moves at rest: PAINTED's twinkles)
	var rest := float(Harness.arg("rest", "0"))
	await _still("local")
	await _wait(rest)
	await _depth_hop("SECTOR", "L_M_tab")
	await _still("map")
	await _wait(rest)
	await _depth_hop("STARCHART", "M_C_tab")
	await _still("chart")
	await _wait(rest)
	await _depth_hop("SECTOR", "C_M_tab")
	await _depth_hop("LOCAL", "M_L_tab")


## The map at rest: LOCAL, then the map, a still of each (`at=sysK` for another system's clouds).
func _reel_map() -> void:
	await _still("local")
	await _depth_hop("SECTOR", "L_M_tab")
	await _still("map")


## MANY RUNS' SKIES (Jon, Dec 10: "different every time"): a still of each
## distance's sky for `skies=N` run seeds (`sky_<distance>_<k>.png`), the sky
## seed set in place of the run's (`FieldZoom.seed_override`).
func _reel_skies() -> void:
	var n := int(Harness.arg("skies", "12"))
	for which: String in ["", "SECTOR", "STARCHART"]:
		if which != "":
			await _depth_hop(which, which)
		for k in n:
			await _sky(1000 + k * 37, "sky_%s_%d" % [_scr(Router.current), k])
	FieldZoom.seed_override = -1


## Six runs' skies, each a trip out to the chart and back.
func _reel_tour() -> void:
	_measuring = true
	for k in int(Harness.arg("skies", "6")):
		FieldZoom.seed_override = 1000 + k * 37
		_mark("sky", {seed = FieldZoom.seed_override})
		await _wait(1.0)
		await _depth_hop("SECTOR", "L_M_tab")
		await _depth_hop("STARCHART", "M_C_tab")
		await _depth_hop("SECTOR", "C_M_tab")
		await _depth_hop("LOCAL", "M_L_tab")
	FieldZoom.seed_override = -1


## DEPTH (Jon: "is the depth? Is there parallax?"): LOCAL, the map with a slow
## drag there and back, the chart the same, and home; a still of each at rest.
## Run once a `fielddepth=` for films side by side (the same frames each time).
func _reel_parallax() -> void:
	_measuring = true
	await _still("local")
	await _depth_hop("SECTOR", "L_M_tab")
	await _still("map")
	await _drag(Vector2(380, 300), Vector2(200, 250), 2.4, "drag_map")
	await _drag(Vector2(200, 250), Vector2(380, 300), 2.4, "drag_map_back")
	await _depth_hop("STARCHART", "M_C_tab")
	await _still("chart")
	await _drag(Vector2(420, 300), Vector2(240, 350), 2.4, "drag_chart")
	await _drag(Vector2(240, 350), Vector2(420, 300), 2.4, "drag_chart_back")
	await _depth_hop("SECTOR", "C_M_tab")
	await _depth_hop("LOCAL", "M_L_tab")


## THE SKY UNDER A MOVING VIEW (round 2's takes, Dec 12): the map and the chart each dragged there and
## back and wheeled in and out at the middle, to see that nothing in the sky crawls as the view moves.
func _reel_motion() -> void:
	_measuring = true
	for which: String in ["SECTOR", "STARCHART"]:
		await _depth_hop(which, which)
		var r: Rect2 = Router.current.call(&"ladder_picture")
		var a := r.position + r.size * Vector2(0.62, 0.55)
		var b := r.position + r.size * Vector2(0.38, 0.42)
		await _drag(a, b, 2.4, "drag_" + which)
		await _drag(b, a, 2.4, "drag_back_" + which)
		await _glide(r.get_center().round(), 0.3)
		await _wheel(r.get_center(), true, 5, "wheel in", 0.2)
		await _wait(1.2)
		await _wheel(r.get_center(), false, 5, "wheel out", 0.2)
		await _wait(1.0)
	await _depth_hop("LOCAL", "LOCAL")


## THE MAP'S GRID (Dec 10): the map at its opening zoom, the wheel in beside the sun to about
## 1.0, a held breath; a still at each end, the pointer aside.
func _reel_grid() -> void:
	_measuring = true
	await _depth_hop("SECTOR", "L_M_tab")
	var mp := Router.current as SystemMapScreen
	if mp == null:
		return
	await _glide(Vector2(820, 430), 0.3)
	await _wait(1.0)
	_mark("grid_open", {zoom = mp.view.zoom})
	_grid_wave(mp)
	await _still("open")
	# (`hold=S`: S seconds at rest at the opening view first, to see the grid breathe)
	await _wait(float(Harness.arg("hold", "0")))
	var n := roundi(log(1.0 / maxf(float(mp.view.zoom), 0.01)) / log(SystemMapScreen.ZOOM_STEP))
	# (`near=K`: in on body K in place of the sun; `holdin=S`: S seconds at rest in there)
	var near := int(Harness.arg("near", "-1"))
	var at: Vector2 = mp._ladder_origin() + (mp.overlay.place_rel(near) if near >= 0 else Vector2(0, 20))
	await _wheel(at, true, n, "map wheel in just under the sun" if near < 0 else "map wheel in on body %d" % near, 0.12)
	await _settle(1.2)
	await _glide(Vector2(820, 430), 0.3)
	await _wait(0.5)
	_mark("grid_in", {zoom = mp.view.zoom})
	_grid_wave(mp)
	await _still("in")
	await _wait(maxf(2.0, float(Harness.arg("holdin", "0"))))


## THE WHEEL'S PARALLAX (Jon, Dec 12: "All the stars move in one direction"): on the map and
## the chart, the wheel in and out toward the top-left, the middle and the bottom-right.
func _reel_wheel() -> void:
	_measuring = true
	for which: String in ["SECTOR", "STARCHART"]:
		await _depth_hop(which, which)
		var r: Rect2 = Router.current.call(&"ladder_picture")
		var n := int(Harness.arg("notches", "6"))
		for spot: String in ["tl", "mid", "br"]:
			var at: Vector2 = {"tl": r.position + r.size * 0.18, "mid": r.get_center(), "br": r.position + r.size * 0.82}[spot]
			await _glide(at.round(), 0.3)
			await _wait(0.3)
			await _still("%s_%s_0" % [_scr(Router.current), spot])
			await _wheel(at, true, n, "wheel in at " + spot, 0.12)
			await _wait(0.8)
			await _still("%s_%s_in" % [_scr(Router.current), spot])
			await _wheel(at, false, n, "wheel out at " + spot, 0.12)
			await _wait(0.8)


## THE TITLE BESIDE THE CHART (Jon, Dec 12: "the title menu should match the starchart, right?"):
## the chart at rest and at the title's zoom, then the title on the run's own galaxy at the
## chart's angle, its sky alone and with its menu, then `turn=S` seconds of it turning.
func _reel_title() -> void:
	_measuring = true
	await _depth_hop("STARCHART", "STARCHART")
	await _wait(1.0)
	await _still("chart")
	var cs := Router.current as StarchartScreen
	var ch := cs._chart
	# (the galaxy as big on the screen as the title draws it: `LauncherScreen.SKY_FILL` of the short side)
	var gal_px := LauncherScreen.SKY_FILL * 270.0
	ch.zoom = gal_px / (ch.chart_radius() * MapChart.DISC)
	ch.pan = Vector2.ZERO
	ch.set_sky_rotation(ch.sky_angle)
	await _wait(1.0)
	_mark("chart_title_zoom", {zoom = ch.zoom, px = gal_px})
	await _still("chart_titlezoom")
	LauncherScreen._sky_kind = Run.galaxy_kind
	LauncherScreen._sky_seed = Run.galaxy_seed
	LauncherScreen._sky_params = Run.galaxy.duplicate(true)
	LauncherScreen._sky_spin = Run.galaxy_spin
	Router.show_launcher()
	var ls := Router.current as LauncherScreen
	await _until(func() -> bool: return ls._sky != null and ls._sky.sky_drawn(), 30.0)
	# (at the chart's own angle for the still: the chart's turn speed a moment)
	ls._sky.turn_speed = 1.0
	await _wait(1.5)
	_mark("title", {zoom = ls._sky.zoom, size = _v(ls._sky.size)})
	var shown: Array[CanvasItem] = []
	for c in ls.get_children():
		if c != ls._sky and c is CanvasItem and (c as CanvasItem).visible and c.get_script() != NavField:
			shown.append(c)
	for c in shown:
		c.visible = false
	await _wait(0.2)
	await _still("title_sky")
	for c in shown:
		c.visible = true
	await _wait(0.2)
	await _still("title")
	ls._sky.turn_speed = LauncherScreen.TITLE_TURN
	_mark("title_turn")
	await _wait(float(Harness.arg("turn", "8")))
	# (`restyle=<style>`, run with no `style=`: the style picked as Settings picks it, the title redrawn in it)
	if Harness.arg("restyle", "") != "":
		DisplaySettings.set_render_style(StringName(Harness.arg("restyle", "")))
		await _until(func() -> bool: return ls._sky.sky_drawn(), 30.0)
		await _wait(1.5)
		for c in shown:
			c.visible = false
		await _wait(0.2)
		await _still("title_sky_restyled")
		for c in shown:
			c.visible = true


## THE FIELD'S STYLE, TIMED (`-- stylefield=on`): at LOCAL, the map and the chart the field's own
## pictures drawn every frame, today's hand and the style's in turn (`cycles=N` of 20 frames each), each
## frame's GPU time logged with which (`ab`), and the medians printed (`STYLECOST`). One process, in
## turns, so a card shared with other work slows both alike.
func _reel_stylecost() -> void:
	var n := int(Harness.arg("cycles", "15"))
	await _style_ab("local", n)
	await _depth_hop("SECTOR", "L_M_tab")
	await _wait(1.0)
	await _style_ab("map", n)
	await _depth_hop("STARCHART", "M_C_tab")
	await _wait(1.0)
	await _style_ab("chart", n)


func _style_ab(where: String, cycles: int) -> void:
	var code := FieldZoom.style_code()
	var deep: Variant = null
	var scene: Variant = null
	var glow: Variant = null
	var f: NavField = Router.field
	if where == "local":
		var sky := NavField.live_local_sky()
		if sky != null:
			deep = sky.deep_mat
			scene = sky.get("_scene")
	elif f != null:
		var pf: Variant = f.get("_painted")
		if pf is LocalSky and is_instance_valid(pf):
			deep = (pf as LocalSky).deep_mat
			scene = (pf as LocalSky).get("_scene")
		else:
			deep = f.get("_deep_mat")
			scene = f.get("_scene")
			glow = f.get("_glow")
	if not deep is ShaderMaterial or not scene is SubViewport:
		print("STYLECOST %s: nothing to time" % where)
		return
	var vps: Array[SubViewport] = [scene as SubViewport]
	if glow is SubViewport:
		vps.append(glow as SubViewport)
	var modes: Array[int] = []
	for v in vps:
		modes.append(v.render_target_update_mode)
		RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
	var got := {false: [], true: []}
	for c in cycles * 2:
		var on := c % 2 == 1
		(deep as ShaderMaterial).set_shader_parameter("fs_style", code if on else 0)
		(scene as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if glow is SubViewport:
			(glow as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
		for i in 20:
			await get_tree().process_frame
			# (the timer reads a frame or two behind: the first frames of a turn are the last's)
			if i < 4:
				continue
			var ms := 0.0
			for v in vps:
				ms += RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())
			(got[on] as Array).append(ms)
			if _log != null:
				_log.store_line(JSON.stringify({"ab": where, "on": on, "ms": snappedf(ms, 0.0001)}))
	(deep as ShaderMaterial).set_shader_parameter("fs_style", code)
	for k in vps.size():
		vps[k].render_target_update_mode = modes[k] as SubViewport.UpdateMode
	if f != null and where != "local":
		f.call(&"_redraw")
	var med := func(a: Array) -> float:
		var b := a.duplicate()
		b.sort()
		return b[b.size() / 2] if not b.is_empty() else 0.0
	var mean := func(a: Array) -> float:
		var t := 0.0
		for x: float in a:
			t += x
		return t / maxf(a.size(), 1)
	var r := {where = where, style = String(LocalSky.style_now()), code = code, glow = glow is SubViewport,
		off_med = snappedf(med.call(got[false]), 0.001), on_med = snappedf(med.call(got[true]), 0.001),
		off_mean = snappedf(mean.call(got[false]), 0.001), on_mean = snappedf(mean.call(got[true]), 0.001), n = (got[true] as Array).size()}
	_mark("stylecost", r)
	print("STYLECOST %s" % JSON.stringify(r))


## ROUND 2'S TAKES (`-- stylefield=P1,R1` or any, so the repaints are built): today and the style's
## three takes in turn at LOCAL, the map, the chart and the title, a still each (`still_<where>_t<k>`, 0 today).
func _reel_takes() -> void:
	await _take_stills("local")
	await _depth_hop("SECTOR", "L_M_tab")
	await _take_stills("map")
	await _depth_hop("STARCHART", "M_C_tab")
	await _take_stills("chart")
	LauncherScreen._sky_kind = Run.galaxy_kind
	LauncherScreen._sky_seed = Run.galaxy_seed
	LauncherScreen._sky_params = Run.galaxy.duplicate(true)
	LauncherScreen._sky_spin = Run.galaxy_spin
	Router.show_launcher()
	var ls := Router.current as LauncherScreen
	await _until(func() -> bool: return ls._sky != null and ls._sky.sky_drawn(), 30.0)
	await _wait(1.5)
	await _take_stills("title")


## The style's take `k` on every repaint up (0 none), and the fields drawn again.
func _set_take(k: int) -> void:
	if LocalSky.style_now() == &"painted":
		FieldZoom.set_takes(k, FieldZoom.radiant_take)
	else:
		FieldZoom.set_takes(FieldZoom.painted_take, k)
	var fs: Array = [Router.field]
	if Router.current is LauncherScreen:
		fs.append((Router.current as LauncherScreen)._field)
	for f: Variant in fs:
		if f is NavField and is_instance_valid(f):
			(f as NavField).set(&"_lights_drawn", Vector4(INF, 0.0, 0.0, 0.0))
			(f as NavField).call(&"_redraw")


func _take_stills(where: String) -> void:
	var k0: int = FieldZoom.painted_take if LocalSky.style_now() == &"painted" else FieldZoom.radiant_take
	for k in 4:
		_set_take(k)
		await _wait(0.6)
		_mark("take", {where = where, k = k})
		await _still("%s_t%d" % [where, k])
	_set_take(k0)
	await _wait(0.3)


## ROUND 2'S TAKES, TIMED: at LOCAL, the map and the chart the sky's picture drawn every frame without
## and with each of the style's takes in turn (`cycles=N` of 20 frames each), the medians printed (`TAKECOST`).
## `takeset=R` in PAINTED times RADIANT's three hands on PAINTED's sky, whose timer holds steadier.
func _reel_takecost() -> void:
	var n := int(Harness.arg("cycles", "10"))
	await _take_ab("local", n)
	await _depth_hop("SECTOR", "L_M_tab")
	await _wait(1.0)
	await _take_ab("map", n)
	await _depth_hop("STARCHART", "M_C_tab")
	await _wait(1.0)
	await _take_ab("chart", n)


func _take_ab(where: String, cycles: int) -> void:
	var scene: Variant = null
	var f: NavField = Router.field
	if where == "local":
		var sky := NavField.live_local_sky()
		scene = sky.get("_scene") if sky != null else null
	elif f != null:
		var pf: Variant = f.get("_painted")
		scene = (pf as LocalSky).get("_scene") if pf is LocalSky and is_instance_valid(pf) else f.get("_scene")
	if not scene is SubViewport:
		print("TAKECOST %s: nothing to time" % where)
		return
	var vp := scene as SubViewport
	var k0: int = FieldZoom.painted_take if LocalSky.style_now() == &"painted" else FieldZoom.radiant_take
	var mode := vp.render_target_update_mode
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var med := func(a: Array) -> float:
		var b := a.duplicate()
		b.sort()
		return b[b.size() / 2] if not b.is_empty() else 0.0
	# (RADIANT's hands, 4-6, drawn on PAINTED's sky: `takeset=R`)
	var rset: bool = Harness.arg("takeset", "") == "R" and LocalSky.style_now() == &"painted"
	var r := {where = where, style = "radiant" if rset else String(LocalSky.style_now()), timer = String(LocalSky.style_now())}
	for k: int in [1, 2, 3]:
		var got := {false: [], true: []}
		for c in cycles * 2:
			var on := c % 2 == 1
			_set_take((k + (3 if rset else 0)) if on else 0)
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			for i in 20:
				await get_tree().process_frame
				# (the timer reads a frame or two behind: the first frames of a turn are the last's)
				if i < 4:
					continue
				var ms := RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
				(got[on] as Array).append(ms)
				if _log != null:
					_log.store_line(JSON.stringify({"tab": where, "k": k, "on": on, "ms": snappedf(ms, 0.0001)}))
		r["off_%d" % k] = snappedf(med.call(got[false]), 0.001)
		r["on_%d" % k] = snappedf(med.call(got[true]), 0.001)
		r["d_%d" % k] = snappedf(float(r["on_%d" % k]) - float(r["off_%d" % k]), 0.001)
	_set_take(k0)
	vp.render_target_update_mode = mode
	if f != null and where != "local":
		f.call(&"_redraw")
	_mark("takecost", r)
	print("TAKECOST %s" % JSON.stringify(r))


## `wave=on`: the rare gravitational wave rolled across the map's grid now, so it is filmed for sure.
func _grid_wave(mp: SystemMapScreen) -> void:
	if Harness.arg("wave", "") == "on":
		var why: String = mp.view._weather.force(&"gwave")
		_mark("wave", {why = why})


## The sky of run seed `seed`, drawn, as a still.
func _sky(seed: int, name: String) -> void:
	FieldZoom.seed_override = seed
	for i in 3:
		await get_tree().process_frame
	await _still(name)


## A hop by its tab, settled only once the move has begun and ended, then a held second and a half.
func _depth_hop(which: String, label: String) -> void:
	_hop_n += 1
	_mark("hop", {n = _hop_n, label = label, route = "tab", from = _scr(Router.current)})
	var was := Router.current
	await _click(_tab(which), "tab " + which)
	await _until(func() -> bool: return ZoomLadder.busy() or Router.current != was, 2.0)
	await _settle(1.5)


## The screen as drawn, at the window's size (`out=`/still_<name>.png).
func _still(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_png(_dir + "/still_%s.png" % name)
	# (and the field alone, behind everything: `still_<name>_field.png`)
	var fp: Variant = Router.field.picture() if Router.field != null and Router.field.visible else null
	if fp is Texture2D:
		var fi := (fp as Texture2D).get_image()
		if fi != null and not fi.is_empty():
			fi.save_png(_dir + "/still_%s_field.png" % name)
	# (and whether this system's sky has the galaxy's band: the field's copy of LOCAL's)
	var fm: Variant = Router.field.get("_far_mat") if Router.field != null else null
	var bw: Variant = (fm as ShaderMaterial).get_shader_parameter("band_w") if fm is ShaderMaterial else null
	_mark("still", {name = name, w = img.get_width() if img != null else 0, band = bw})


var _measuring := false
var _last_us := 0
var _measured: Dictionary = {}


## Each frame's cost: real time since the last (`rt`, ms), and the GPU time of
## the window, the field's picture and LOCAL's sky (`g_root`, `g_field`, `g_sky`).
func _log_cost(o: Dictionary, cur: Control) -> void:
	var now := Time.get_ticks_usec()
	if _last_us > 0:
		o["rt"] = snappedf(float(now - _last_us) / 1000.0, 0.001)
	_last_us = now
	var vps := {"g_root": get_viewport()}
	var f: NavField = Router.field
	if f != null and f.get("_scene") is SubViewport:
		vps["g_field"] = f.get("_scene")
	# (RADIANT's glow round the field's picture, PAINTED's field's own sky: `-- stylefield=on`)
	if f != null and f.get("_glow") is SubViewport:
		vps["g_glow"] = f.get("_glow")
	var pf: Variant = f.get("_painted") if f != null else null
	if pf is LocalSky and is_instance_valid(pf) and (pf as LocalSky).get("_scene") is SubViewport:
		vps["g_pfield"] = (pf as LocalSky).get("_scene")
	# (the map's own picture, where its grid is drawn)
	if is_instance_valid(cur) and cur is SystemMapScreen and cur.get("_vp") is SubViewport:
		vps["g_map"] = cur.get("_vp")
	for s: Variant in [cur, ZoomLadder.prebuilt]:
		if is_instance_valid(s) and s is SectorScreen and (s as SectorScreen)._view != null:
			var b: LocalSky = (s as SectorScreen)._view.backdrop
			if b != null and is_instance_valid(b) and b.get("_scene") is SubViewport:
				vps["g_sky"] = b.get("_scene")
				break
	for k: String in vps.keys():
		var rid: RID = (vps[k] as Viewport).get_viewport_rid()
		if not _measured.has(rid):
			_measured[rid] = true
			RenderingServer.viewport_set_measure_render_time(rid, true)
			continue
		o[k] = snappedf(RenderingServer.viewport_get_measured_render_time_gpu(rid), 0.001)


## The field's drift: slow drags and wheel on chart, map and LOCAL (Jon: where did parallax
## go?).
func _reel_drift() -> void:
	await _hop_tab("STARCHART", "L_C_tab")
	await _drag(Vector2(420, 300), Vector2(250, 340), 1.6, "drag_chart")
	await _drag(Vector2(250, 340), Vector2(430, 260), 1.6, "drag_chart_back")
	await _wheel(Vector2(400, 300), true, 4, "chart wheel in", 0.12)
	await _wait(0.6)
	await _wheel(Vector2(400, 300), false, 4, "chart wheel out", 0.12)
	await _settle(1.0)
	await _hop_tab("SECTOR", "C_M_tab")
	await _drag(Vector2(380, 300), Vector2(220, 260), 1.6, "drag_map")
	await _drag(Vector2(220, 260), Vector2(400, 330), 1.6, "drag_map_back")
	await _wheel(Vector2(380, 300), true, 4, "map wheel in", 0.12)
	await _wait(0.6)
	await _wheel(Vector2(380, 300), false, 4, "map wheel out", 0.12)
	await _settle(1.0)
	await _hop_tab("LOCAL", "M_L_tab")
	await _settle(1.0)


## A drag, as a hand makes one: down at `from`, an eased slide to `to` over `s`,
## up, a breath after.
func _drag(from: Vector2, to: Vector2, s: float, name: String) -> void:
	await _glide(from.round(), 0.35)
	await _wait(0.1)
	_push(from.round(), true, true)
	await get_tree().process_frame
	_mark(name, {from = _v(from), to = _v(to), s = s})
	await _glide(to.round(), s)
	_push(to.round(), false, true)
	_mark(name + "_end")
	await _wait(0.5)


## Flight across a system, GO on an event, a chart jump and a fight entered and left.
func _reel_journey() -> void:
	await _rich_system()
	await _hop_tab("SECTOR", "L_M_tab")
	await _journey_rest()


## (a system with two worlds or more and an event that is not a fight, near
## where the run starts: moved there quietly, parked at its first world)
func _rich_system() -> void:
	var here0 := Run.node_at()
	var best := INF
	var pick0 := -1
	for raw in Run.map:
		var n: MapGen.MapNode = raw
		if n.type != MapGen.NodeType.SYSTEM:
			continue
		var worlds := 0
		for b in SystemLayout.of(n).bodies:
			if b.world != &"" and b.kind != &"belt":
				worlds += 1
		OptionTable.ensure(n)
		var calm := false
		for oid in n.options:
			if EncounterDrawer.lead_tag(OptionTable.by_id(oid)) != &"fight":
				calm = true
		var dd: float = (n.gal - here0.gal).length()
		if worlds >= 2 and calm and dd < best:
			best = dd
			pick0 = n.index
	if pick0 >= 0 and pick0 != Run.at:
		Run.at = pick0
		Run.map[pick0].visited = true
		SectorScreen._approached_at = pick0
		_park(pick0)
		_quietly(Router.show_local)
		await _wait(3.0)
	_mark("system_at", {sys = Run.at})


func _journey_rest() -> void:
	var mp := Router.current as SystemMapScreen
	# FLY TO ANOTHER WORLD: click it, then click it again (F-C, Nov 11)
	var here := mp._ladder_body()
	var to := -1
	for b in mp.view.layout.bodies:
		if b.index != here and b.world != &"" and b.kind != &"belt":
			to = b.index
			break
	if to >= 0:
		var at: Vector2 = mp._ladder_origin() + mp.overlay.place_rel(to)
		await _click_at(at, "a world on the map")
		await _wait(1.2)
		await _click_at(mp._ladder_origin() + mp.overlay.place_rel(to), "the world again: fly")
		if not SystemLayout.is_place(mp.flight.heading_to()):
			_mark("fly_fallback")
			mp.fly_to_body(to)
		_mark("flying")
		await _wait(1.6)
		# LOCAL mid-flight, and back
		await _hop_tab("LOCAL", "M_L_tab_midflight", 1.5)
		await _hop_tab("SECTOR", "L_M_tab_midflight", 0.5)
		mp = Router.current as SystemMapScreen
		# (the rest of the flight at 8x: cut from the films)
		await _wait(1.0)
		_mark("warp_on")
		Engine.time_scale = 8.0
		await _until(func() -> bool: return mp == null or not is_instance_valid(mp) or mp.flight.mode == &"rail", 300.0)
		Engine.time_scale = 1.0
		_mark("warp_off")
		_mark("arrived_world")
		await _wait(1.5)
		await _hop_tab("LOCAL", "M_L_tab_arrived")
		await _hop_tab("SECTOR", "L_M_tab_2")
	# GO ON AN EVENT: the flight and the zoom down by itself
	mp = Router.current as SystemMapScreen
	if mp != null:
		var go := await _open_event(mp, false)
		if go != null:
			_hop_n += 1
			_mark("hop", {n = _hop_n, label = "M_L_go", route = "go", from = "M"})
			await _click(go, "GO")
			await _until(func() -> bool:
				var s := Router.current as SectorScreen
				return s != null and _settled(), 40.0)
			_mark("settled")
			await _wait(3.0)
			# put the event away: the first choice that is not a fight
			var sc := Router.current as SectorScreen
			if sc != null and sc._events != null and is_instance_valid(sc._events):
				await _until(func() -> bool: return sc._events.text == null or sc._events.text.done, 10.0)
				await _wait(1.0)
				await _leave_event(sc)
	# A JUMP: the chart, a star with a fight, JUMP
	await _hop_tab("STARCHART", "L_C_tab")
	var chart := Router.current as StarchartScreen
	var pick := _pick_star(true)
	if chart != null and pick != null:
		var mc: Control = chart._chart
		var at2: Vector2 = mc.get_global_transform() * mc.screen_pos(pick)
		await _click_at(at2, "a star")
		await _wait(0.4)
		if chart._selected != pick.index:
			chart._on_node_picked(pick.index)
			_mark("pick_fallback")
		await _wait(1.8)
		_hop_n += 1
		_mark("hop", {n = _hop_n, label = "C_jump", route = "jump", from = "C"})
		await _click(chart._jump, "JUMP")
		var j0 := Run.jumps
		await _until(func() -> bool:
			return Run.jumps > j0 and (_in_fight() or Router.current is SystemMapScreen) and _settled(), 60.0)
		_mark("arrived_system", {screen = _scr(Router.current), fighting = _in_fight()})
		await _wait(2.5)
		if Router.current is SystemMapScreen:
			# LOCAL at the edge, just arrived, and back
			await _hop_tab("LOCAL", "M_L_tab_edge")
			await _hop_tab("SECTOR", "L_M_tab_edge")
	# A FIGHT: GO on a fight, the fight, its end
	if not _in_fight():
		mp = Router.current as SystemMapScreen
		if mp == null:
			await _hop_tab("SECTOR", "L_M_tab_3")
			mp = Router.current as SystemMapScreen
		if mp != null:
			var go2 := await _open_event(mp, true)
			if go2 != null:
				_hop_n += 1
				_mark("hop", {n = _hop_n, label = "M_L_go_fight", route = "go", from = "M"})
				await _click(go2, "GO (fight)")
				await _until(func() -> bool:
					var s := Router.current as SectorScreen
					return s != null and s._events != null and is_instance_valid(s._events) and s._events.page == &"event" \
						and s._events.text != null and s._events.text.done, 40.0)
				await _wait(2.0)
				await _choose_fight(Router.current as SectorScreen)
	if _in_fight():
		await _fight()
	else:
		_mark("no_fight")


func _in_fight() -> bool:
	var s := Router.current as SectorScreen
	return s != null and s.fighting()


## The map's list: the first open event (a fight if `fight`), its page, its GO.
func _open_event(map: SystemMapScreen, fight: bool) -> Button:
	var pick_card: Control = null
	for c in map.find_children("*", "", true, false):
		if c is PanelContainer and c.has_method("set_doomed") and not c.get("doomed") and not c.get("finished") \
				and (c.get("press") as Callable).is_valid() and (c as Control).is_visible_in_tree():
			var is_fight: bool = c.get("stripe_col") == UITheme.LEAVE
			if fight and not is_fight:
				continue
			if not fight and is_fight:
				if pick_card == null:
					pick_card = c
				continue
			pick_card = c
			break
	if pick_card == null:
		_mark("no_event", {fight = fight})
		return null
	await _click(pick_card, "event card")
	await _until(func() -> bool: return _first_go(map) != null, 5.0)
	await _wait(2.0)
	return _first_go(map)


func _first_go(map: SystemMapScreen) -> Button:
	for c in map.find_children("Go", "Button", true, false):
		var b := c as Button
		if b != null and b.is_visible_in_tree() and not b.disabled:
			return b
	return null


func _leave_event(sc: SectorScreen) -> void:
	var d := sc._events
	var o := OptionTable.by_id(d.node.options[d.opt])
	var choices: Array = o.get("choices", [])
	var j := 0
	for k in choices.size():
		if not bool((choices[k] as Dictionary).get("fight", false)) and OptionResolve.affordable(choices[k]):
			j = k
			break
	var card := d.find_child("Choice%d" % j, true, false) as Control
	if card != null:
		await _click(card, "choice %d" % j)
	await _wait(0.5)
	if is_instance_valid(d) and d.page == &"event":
		d.choose(j)
	await _until(func() -> bool: return not is_instance_valid(d) or d.page == &"result" or _in_fight(), 10.0)
	if is_instance_valid(d) and d.page == &"result":
		await _until(func() -> bool: return d.text == null or d.text.done, 20.0)
		await _wait(2.0)
		var fire := d.find_child("TheyAreFiring", true, false) as Control
		if fire != null:
			await _click(fire, "THEY ARE FIRING")
			return
		# (the result stays on your ship until you fly on; here it is put down)
		d.continue_on()
	await _settle(1.0)


func _choose_fight(sc: SectorScreen) -> void:
	if sc == null or sc._events == null:
		return
	var d := sc._events
	var o := OptionTable.by_id(d.node.options[d.opt])
	var choices: Array = o.get("choices", [])
	var j := 0
	for k in choices.size():
		if bool((choices[k] as Dictionary).get("fight", false)) and OptionResolve.affordable(choices[k]):
			j = k
			break
	var card := d.find_child("Choice%d" % j, true, false) as Control
	await _click(card, "choice %d (fight)" % j)
	await _wait(0.5)
	if is_instance_valid(d) and d.page == &"event":
		d.choose(j)
	await _until(func() -> bool: return not is_instance_valid(d) or d.page == &"result" or _in_fight(), 10.0)
	if is_instance_valid(d) and d.page == &"result":
		await _until(func() -> bool: return d.text == null or d.text.done, 20.0)
		await _wait(2.5)
		var fire := d.find_child("TheyAreFiring", true, false) as Control
		if fire != null:
			_mark("fight_enter")
			await _click(fire, "THEY ARE FIRING")
			await _until(func() -> bool: return _in_fight(), 15.0)


func _pick_star(want_fight: bool) -> MapGen.MapNode:
	var pick: MapGen.MapNode = null
	var best := INF
	var here := Run.node_at()
	for raw in Run.in_range():
		var n: MapGen.MapNode = raw
		if n == here or not Run.can_jump_to(n) or n.type != MapGen.NodeType.SYSTEM:
			continue
		var dd: float = (n.gal - here.gal).length()
		OptionTable.ensure(n)
		var has_fight := false
		for oid in n.options:
			if EncounterDrawer.lead_tag(OptionTable.by_id(oid)) == &"fight":
				has_fight = true
		if want_fight and not has_fight:
			dd += 1000.0
		if dd < best:
			best = dd
			pick = n
	return pick


func _fight() -> void:
	var sc := Router.current as SectorScreen
	var cb: Combat = Router.combat
	_mark("fight_start")
	# the opening plays; then the bar and the hand
	await _until(func() -> bool: return cb.finished or (not sc._hold and not sc._opening and sc._end_button != null \
		and sc._end_button.is_visible_in_tree() and not sc._end_button.disabled), 30.0)
	_mark("hand_up")
	await _wait(2.0)
	# TAB IN A FIGHT, and the locked SECTOR tab clicked
	_hop_n += 1
	_mark("hop", {n = _hop_n, label = "fight_tab_key", route = "key", from = "L"})
	await _key(KEY_TAB, "Tab in a fight")
	await _wait(2.5)
	_hop_n += 1
	_mark("hop", {n = _hop_n, label = "fight_sector_tab", route = "tab", from = "L"})
	await _click(_tab("SECTOR"), "tab SECTOR (locked)")
	await _wait(2.0)
	sc = Router.current as SectorScreen
	# (shortened: every foe one hit from dead, so the film reaches the end)
	for e in cb.enemies:
		(e as Combat.EnemyState).hp = mini((e as Combat.EnemyState).hp, 1)
	var pol := Policy.new()
	var turns := 0
	while not cb.finished and turns < 6:
		await _until(func() -> bool: return cb.finished or (not sc._hold and not sc._opening and sc._end_button != null \
			and sc._end_button.is_visible_in_tree() and not sc._end_button.disabled), 30.0)
		if cb.finished:
			break
		var pick := pol.best_card(cb)
		if pick < 0:
			await _click(sc._end_button, "END TURN")
			turns += 1
			await _wait(1.5)
			continue
		await _play(sc, cb, pick)
		await _wait(0.8)
	_mark("fight_done", {result = String(cb.result)})
	await _until(func() -> bool: return Router.combat == null and Router.current is SectorScreen, 30.0)
	sc = Router.current as SectorScreen
	await _wait(2.0)
	var cont := Harness.button_with_text(sc, "CONTINUE", false, true)
	if cont != null:
		await _wait(2.0)
		_hop_n += 1
		_mark("hop", {n = _hop_n, label = "fight_leave_continue", route = "click", from = "L"})
		await _click(cont, "CONTINUE (victory)")
	await _wait(2.5)
	await _hop_tab("SECTOR", "L_M_tab_afterfight")


func _view_of(sc: SectorScreen, card: CardData) -> CardView:
	for v in sc._hand._views:
		if v != null and is_instance_valid(v) and v.card == card:
			return v
	return null


func _play(sc: SectorScreen, cb: Combat, pick: int) -> void:
	var card: CardData = cb.hand[pick]
	var v := _view_of(sc, card)
	if v == null:
		cb.play(pick, 0)
		return
	var aim_enemy := card.damage > 0 or card.damage_equals_heat or card.evoke > 0
	var target := Vector2.ZERO
	if aim_enemy:
		var tgt := 0
		for i in cb.enemies.size():
			if (cb.enemies[i] as Combat.EnemyState).hp > 0:
				tgt = i
				break
		target = sc._view.slot(tgt).holder_rect().get_center()
	else:
		target = sc._view.ship_view().get_global_rect().get_center()
	var r := v.get_global_rect()
	var on := Vector2(r.get_center().x, r.position.y + r.size.y * 0.55).round()
	await _glide(on, 0.4)
	v.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await _wait(0.4)
	if not is_instance_valid(v):
		return
	r = v.get_global_rect()
	on = Vector2(r.get_center().x, r.position.y + r.size.y * 0.55).round()
	_push(on, true, true)
	await _wait(0.1)
	await _glide(Vector2(on.x, sc._hand.get_global_rect().position.y - 30.0), 0.25)
	await _glide(target.round(), 0.4)
	await _wait(0.4)
	_push(_ptr, false, true)
	await _wait(0.1)
	await _glide(Vector2(_ptr.x, 470), 0.3)


## A station: DOCK on LOCAL, the yard, UNDOCK; docked, Tab round the ring; the
## map's DOCK (two distances in one).
func _reel_dock() -> void:
	var st := -1
	var best := INF
	for raw in Run.map:
		var n: MapGen.MapNode = raw
		if n.type == MapGen.NodeType.STATION:
			var dd: float = (n.gal - Run.node_at().gal).length()
			if dd < best:
				best = dd
				st = n.index
	if st < 0:
		_mark("no_station")
		return
	Run.at = st
	Run.map[st].visited = true
	SectorScreen._approached_at = st
	_quietly(Router.show_local)
	await _wait(3.0)
	_mark("at_station")
	var sc := Router.current as SectorScreen
	_hop_n += 1
	_mark("hop", {n = _hop_n, label = "L_S_dock", route = "click", from = "L"})
	await _click(Harness.button_with_text(sc, "DOCK", false, true), "DOCK")
	await _settle(3.0, 40.0)
	_hop_n += 1
	_mark("hop", {n = _hop_n, label = "S_L_undock", route = "click", from = "S"})
	await _click(Harness.button_with_text(Router.current, "UNDOCK", false, true), "UNDOCK")
	await _settle(2.5, 40.0)
	await _hop_tab("SECTOR", "L_M_tab_station")
	await _hop_tab("STARCHART", "M_C_tab_station")
	await _hop_tab("LOCAL", "C_L_tab_station")
	# docked again, quietly, then Tab round from the berth
	_quietly(Router.show_station)
	await _wait(3.0)
	await _glide(Vector2(470, 300), 0.3)
	await _hop_key("S_M_key")
	await _hop_key("M_C_key_docked")
	await _hop_key("C_S_key")
	# the map's DOCK: undock quietly, the map, its DOCK
	_quietly(Router.show_sector)
	await _wait(2.0)
	await _hop_tab("SECTOR", "L_M_tab_station2")
	var mp := Router.current as SystemMapScreen
	if mp != null:
		var dk := Harness.button_with_text(mp, "DOCK", false, true)
		if dk == null:
			# the station's place picked first, its page has DOCK
			for b in mp.view.layout.bodies:
				for bc in b.beacons:
					if bc.dock:
						mp.select_body(b.index)
			await _wait(1.5)
			dk = Harness.button_with_text(mp, "DOCK", false, true)
		if dk != null:
			_hop_n += 1
			_mark("hop", {n = _hop_n, label = "M_S_dock", route = "click", from = "M"})
			await _click(dk, "DOCK (map)")
			# (a flight to the station first, if any, at 8x: cut from the films)
			await _wait(1.0)
			if not ZoomLadder.busy() and Router.current is SystemMapScreen:
				_mark("warp_on")
				Engine.time_scale = 8.0
				await _until(func() -> bool: return ZoomLadder.busy() or not Router.current is SystemMapScreen, 300.0)
				Engine.time_scale = 1.0
				_mark("warp_off")
			await _until(func() -> bool: return Router.current is StationScreen and _settled(), 60.0)
			await _settle(3.0, 40.0)
		else:
			_mark("no_map_dock")


## A minute and a half as a player plays it: looking, hopping, flying.
func _reel_session() -> void:
	await _rich_system()
	_mark("session_start")
	var sc0 := Router.current as SectorScreen
	if sc0 != null:
		await _glide(Vector2(sc0._ladder_ship()).round(), 0.9)
	await _wait(2.5)
	await _glide(Vector2(600, 200), 0.7)
	await _wait(1.0)
	await _click(_tab("SECTOR"), "tab SECTOR")
	await _wait(3.0)
	var mp := Router.current as SystemMapScreen
	if mp != null:
		var here := mp._ladder_body()
		var bodies: Array = []
		for b in mp.view.layout.bodies:
			if b.world != &"" and b.kind != &"belt" and b.index != here:
				bodies.append(b.index)
		if not bodies.is_empty():
			# point at a couple of worlds
			for i in mini(2, bodies.size()):
				await _glide((mp._ladder_origin() + mp.overlay.place_rel(bodies[i])).round(), 0.6)
				await _wait(0.9)
		await _wheel(Vector2(400, 260), false, 3, "a look round", 0.12)
		await _wait(1.5)
	await _click(_tab("STARCHART"), "tab STARCHART")
	await _wait(2.0)
	var ch := Router.current as StarchartScreen
	if ch != null:
		var p := _pick_star(false)
		if p != null:
			var mc: Control = ch._chart
			await _glide((mc.get_global_transform() * mc.screen_pos(p)).round(), 0.7)
			await _wait(1.2)
	await _key(KEY_TAB, "Tab (to LOCAL)")
	await _wait(2.5)
	await _key(KEY_TAB, "Tab (to the map)")
	await _wait(2.0)
	mp = Router.current as SystemMapScreen
	if mp != null:
		var here2 := mp._ladder_body()
		var to := -1
		for b in mp.view.layout.bodies:
			if b.world != &"" and b.kind != &"belt" and b.index != here2:
				to = b.index
		if to >= 0:
			await _click_at(mp._ladder_origin() + mp.overlay.place_rel(to), "a world")
			await _wait(1.0)
			await _click_at(mp._ladder_origin() + mp.overlay.place_rel(to), "the world again: fly")
			if not SystemLayout.is_place(mp.flight.heading_to()):
				mp.fly_to_body(to)
			await _wait(2.0)
	# LOCAL mid-flight, a look, back to the map
	await _click(_tab("LOCAL"), "tab LOCAL")
	await _wait(3.5)
	await _key(KEY_TAB, "Tab (to the map)")
	await _wait(3.0)
	await _wheel(Vector2(400, 260), true, 3, "a closer look", 0.12)
	await _wait(2.0)
	await _click(_tab("STARCHART"), "tab STARCHART")
	await _wait(3.0)
	await _click(_tab("SECTOR"), "tab SECTOR")
	await _wait(2.5)
	# quickly through: the chart, then LOCAL
	await _key(KEY_TAB, "Tab (to the chart)")
	await _wait(1.6)
	await _key(KEY_TAB, "Tab (to LOCAL)")
	await _wait(3.0)
	await _click(_tab("STARCHART"), "tab STARCHART")
	await _wait(2.5)
	await _click(_tab("LOCAL"), "tab LOCAL")
	await _wait(2.5)
	await _click(_tab("SECTOR"), "tab SECTOR")
	await _wait(2.5)
	await _click(_tab("LOCAL"), "tab LOCAL")
	await _wait(3.0)
	await _key(KEY_TAB, "Tab (to the map)")
	await _wait(3.0)
	await _click(_tab("LOCAL"), "tab LOCAL")
	await _wait(3.0)
	_mark("session_end")
