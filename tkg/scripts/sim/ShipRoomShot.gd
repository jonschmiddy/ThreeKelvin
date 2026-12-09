extends Node

## The ship-select rooms as a player meets them, to lay beside the approved films:
## `room=korvan|solari|old|probate at=0,5,10 out=<dir> [pick=medium] [film=S] [set=calyx]`, with `--fixed-fps 30`
## so the room's clock steps as the films' did; needs a window (render.sh). docs/tests.md. Banners: `bt=` `strip=1` `state=1` `banners=off` `events=<json>` `perf=1` `dev=1` `dress=` `dim=A|B`; a lift: `launch=1`, `sink=1`; the hangar hall: `hallprobe=1` (docs/tests.md).
## The room's air: `atmos=off` or `atmos=haze:0,metal:100` (`RoomAtmosDials`); `frames=N [from=S]` a still a frame.
## `batch=<json>` many clips in one run (`_batch`). `hover=light|medium|heavy [hover_at=S]` points at a ship (the pick light). `hulldbg=1..4`: Korvan's depot lights its hulls with one source switched off (ship_room_korvan.gdshader `dbg`).

var _out := ""
var _events: Array = []
var _ev := 0
var _yard: YardFront = null


func _ready() -> void:
	_out = Harness.arg("out", "user://shiproom")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_run.call_deferred()


func _run() -> void:
	await Harness.frames(get_tree(), 2)
	# `dev=1`: developer mode on, every manufacturer's banner open
	if DevMode.available:
		DevMode.enabled = Harness.arg("dev") == "1"
	# `look=flat`: no tube's curve or scanlines, so a capture lies pixel for pixel on the film
	if Harness.arg("look") == "flat":
		DisplaySettings.set_look(DisplaySettings.Look.FLAT)
	var room := Harness.arg("room", "korvan")
	_dress(Harness.arg("dress"))
	# `dim=A|B`: the chosen banner's look (`YardCloth.dim_look`)
	if Harness.arg("dim") != "":
		YardCloth.dim_look = StringName(Harness.arg("dim"))
	var cs := await _pick_screen()
	# Solari's casting bed needs Solari open: a won Korvan flight on the scratch record opens it
	if room == "solari" and cs != null and not Unlocks.unlocked(&"solari"):
		Run.fit_chassis(&"korvan", HullData.Weight.MEDIUM, 0)
		Run.launched_as = &"korvan"
		RunHistory.record(RunHistory.Outcome.WON, "ShipRoomShot")
		# (the first pick's room goes before the second's is built: two Korvan rooms at once overrun
		# the shader instance buffer)
		Router.show_launcher()
		await Harness.frames(get_tree(), 3)
		cs = await _pick_screen()
	if cs == null:
		print("shiproomshot: no hull pick")
		get_tree().quit(1)
		return
	# `cycle=N`: N banner clicks across the three rooms first, as a player browsing would
	for k in int(Harness.arg("cycle", "0")):
		cs._select([0, 1, 2][k % 3])
		for f in 20:
			await get_tree().process_frame
	# `set=calyx`: that manufacturer's banner instead (a locked one's tarps in the Old hangar)
	var firm := Harness.arg("set", "")
	if firm == "" and room == "probate":
		firm = "probate"
	cs._select(maxi(0, DB.STARTABLE.find(StringName(firm))) if firm != "" else (0 if room == "korvan" else 1))
	# (should the record still not open it, its set stands in its room anyway: Solari's, Probate's)
	if room in ["solari", "probate"] and cs._yard.room.id != StringName(room):
		cs._yard.show_set(StringName(room), true, 0)
	var pick := Harness.arg("pick", "")
	if pick != "":
		cs._pick_weight({"light": HullData.Weight.LIGHT, "medium": HullData.Weight.MEDIUM,
			"heavy": HullData.Weight.HEAVY}[pick])
	var y := cs._yard
	# `hover=light|medium|heavy [hover_at=S]`: that ship pointed at (from the room's second S), as the pointer
	# would, for the pick light (the hover is not on the room's clock)
	var hv := Harness.arg("hover", "")
	if hv != "":
		_hover_at(y, {"light": HullData.Weight.LIGHT, "medium": HullData.Weight.MEDIUM, "heavy": HullData.Weight.HEAVY}[hv],
			float(Harness.arg("hover_at", "0")))
	_banner_args(y)
	# `hulldbg=N`: Korvan's depot lights its hulls with one source off (`ShipRoomKorvan.hull_debug`)
	if y.room is ShipRoomKorvan:
		(y.room as ShipRoomKorvan).hull_debug(int(Harness.arg("hulldbg", "0")))
	print("shiproomshot: %s room, %s set" % [y.room.id, y.manufacturer])
	for w: HullData.Weight in y.sets:
		var s: YardStandSet = y.sets[w]
		print("  %-6s thing %s posts %s top %d feet %d guns %s" % [HullData.weight_name(w), s.thing, s.post_x,
			s.post_top, s.feet, s.guns])
	# `frames=N [from=S]`: N stills named by the room's own frame (its clock x 30), for judging motion frame by
	# frame (the room's air, `atmos=` to set its dials or turn it off)
	if Harness.arg("batch") != "":
		await _batch(y, Harness.arg("batch"))
		await _quit()
		return
	if Harness.arg("frames") != "":
		await _frame_shots(y, int(Harness.arg("frames")))
		await _quit()
		return
	var film := float(Harness.arg("film", "0"))
	# `hallprobe=1`: the hangar's hall measured instead of the room (`HangarSound.probe`)
	if Harness.arg("hallprobe") == "1":
		HangarSound.shared().probe()
	if film > 0.0:
		var t0 := y.room.t
		# where the room's clock and the cloth's start in the movie, to cut a loop on them
		print("shiproomshot: film from frame %d, room clock %.4f, cloth clock %.4f" % [Engine.get_process_frames(), t0,
			y.cloth.clock])
		while y.room.t - t0 < film:
			await get_tree().process_frame
		print("shiproomshot: filmed %.1f s" % film)
		await _quit()
		return
	if Harness.arg("perf") == "1":
		await _perf(y)
		await _quit()
		return
	if Harness.arg("launch") == "1":
		await _launch_shots(cs, room)
		await _quit()
		return
	# `sink=1`: every berth's columns at 0, 6 and 12 rows down (`retract`), a still each: the Old hangar has no launch
	if Harness.arg("sink") == "1":
		for r in [0, ShipLift.SINK_ROWS / 2, ShipLift.SINK_ROWS]:
			for st: YardStandSet in y.sets.values():
				st.retract = r
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			_shot("%s_sink_%02d" % [room, r])
		await _quit()
		return
	if Harness.arg("bt") != "":
		await _banner_shots(y, room)
		await _quit()
		return
	var ats: Array[float] = []
	for a in Harness.arg("at", "0,5,10").split(",", false):
		ats.append(float(a))
	ats.sort()
	for a in ats:
		while y.room.t < a:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_shot("%s_%05.1f" % [room, a])
		print("  at %.1f: the room's clock %.4f s" % [a, y.room.t])
	print("shiproomshot: done, %s" % _out)
	await _quit()


## `batch=<json>`: many clips from one start, each [{"atmos": "pick:25", "from": S, "frames": N, "out": DIR,
## "hover": "heavy", "pre": 2}]: the room built again with those dials, its clock set `pre` s before `from` (the
## room is a function of its clock; the air's births need the run-up), then a still a frame.
func _batch(y: YardFront, file: String) -> void:
	var jobs: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	for j: Dictionary in jobs:
		RoomAtmosDials.set_override(PackedStringArray(["atmos=" + str(j.get("atmos", ""))]))
		var m := y.manufacturer
		var open := not y.locked
		if y.hover_w >= 0:
			y._on_hover(y.hover_w as HullData.Weight, false)
		# the old room goes first, a frame before the next is built: two Korvan rooms at once overrun the shader
		# instance buffer (every other clip's life drew black)
		var rid := y.room.id
		await _drop_room(y)
		y._set_room(rid)
		y.show_set(m, open, 0)
		var from := float(j.get("from", 0.0))
		y.room.t = maxf(0.0, from - float(j.get("pre", 2.0)))
		var hv := str(j.get("hover", ""))
		if hv != "":
			y._on_hover({"light": HullData.Weight.LIGHT, "medium": HullData.Weight.MEDIUM,
				"heavy": HullData.Weight.HEAVY}[hv], true)
		while y.room.t < from - 0.001:
			await get_tree().process_frame
		_out = str(j["out"])
		DirAccess.make_dir_recursive_absolute(_out)
		for k in int(j.get("frames", 90)):
			await RenderingServer.frame_post_draw
			_shot("f%05d" % roundi(y.room.t * 30.0))
			await get_tree().process_frame
		print("shiproomshot: batch %s done" % _out)


func _drop_room(y: YardFront) -> void:
	if y.room.atmos != null:
		for n: CanvasItem in [y.room.atmos.ghost_lit, y.room.atmos.get(&"ghost_wake") as CanvasItem]:
			if is_instance_valid(n):
				n.queue_free()
	y.room.under.queue_free()
	y.room.above.queue_free()
	y.room = null
	for f in 3:
		await get_tree().process_frame


func _hover_at(y: YardFront, w: HullData.Weight, at: float) -> void:
	while y.room.t < at:
		await get_tree().process_frame
	y._on_hover(w, true)


func _frame_shots(y: YardFront, n: int) -> void:
	var from := float(Harness.arg("from", "0"))
	while y.room.t < from:
		await get_tree().process_frame
	for k in n:
		await RenderingServer.frame_post_draw
		_shot("f%05d" % roundi(y.room.t * 30.0))
		await get_tree().process_frame


## The hangar's voices hushed and stopped before quitting, so none is still playing at exit (a playing voice's
## stream was reported in use at exit).
func _quit() -> void:
	HangarSound.shared().show_room(null, null)
	for f in 20:
		await get_tree().process_frame
	get_tree().quit()


func _banner_args(y: YardFront) -> void:
	_yard = y
	if Harness.arg("banners") == "off":
		y.cloth.show_cloth(false)
	var ev := Harness.arg("events")
	if ev != "":
		_events = JSON.parse_string(FileAccess.get_file_as_string(ev))
	get_tree().process_frame.connect(_drive)


## The pointer's script, pushed before the cloth's frame `f` (its clock at f / 30 s): moves, clicks, a leave.
func _drive() -> void:
	if _yard == null or _yard.cloth == null:
		return
	var f := roundi(_yard.cloth.clock * 30.0)
	while _ev < _events.size() and int(_events[_ev][0]) <= f:
		var e: Array = _events[_ev]
		_ev += 1
		var at := _yard.get_global_transform_with_canvas() * Vector2(float(e[2]), float(e[3]))
		# a pushed pointer never enters a control (the window has no mouse), so the banner pointed at is set here
		for b in _yard.banners:
			b.hover = e[1] != "leave" and b._has_point(b.get_global_transform_with_canvas().affine_inverse() * at)
		if e[1] == "leave":
			_yard.cloth.leave()
			continue
		if e[1] == "move":
			var mm := InputEventMouseMotion.new()
			mm.position = at
			mm.global_position = at
			get_viewport().push_input(mm)
		else:
			for pressed in [true, false]:
				var mb := InputEventMouseButton.new()
				mb.position = at
				mb.global_position = at
				mb.button_index = MOUSE_BUTTON_LEFT
				mb.pressed = pressed
				get_viewport().push_input(mb)


## Stills at the cloth's own clock (`bt`), each with the banners' crop and the GPU state if asked.
func _banner_shots(y: YardFront, room: String) -> void:
	var bts: Array[float] = []
	for a in Harness.arg("bt").split(",", false):
		bts.append(float(a))
	bts.sort()
	for a in bts:
		while y.cloth.clock < a - 1e-4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var name := "%s_b%05.2f" % [room, a]
		var img := get_tree().root.get_texture().get_image()
		img.save_png("%s/%s.png" % [_out, name])
		if Harness.arg("strip") == "1":
			var k := img.get_width() / ShipRoom.W
			img.get_region(Rect2i(0, 0, ShipRoom.W * k, YardCloth.WALL.y * k)).save_png("%s/%s_strip.png" % [_out, name])
		var st := y.cloth.state_image() if Harness.arg("state") == "1" else null
		if st != null:
			st.save_png("%s/%s_state.png" % [_out, name])
		print("  wrote %s (cloth clock %.4f, steps %d, t %.4f)" % [name, y.cloth.clock, y.cloth.steps, y.cloth.t_sim])
	print("shiproomshot: done, %s" % _out)


## What the banners cost a frame: the cloth's own process time, and each of its viewports' render time
## on the CPU and the GPU, over 300 frames (run without --fixed-fps).
func _perf(y: YardFront) -> void:
	var vps := y.cloth.viewports()
	for v in vps:
		RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
	var root := y.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(root, true)
	await Harness.frames(get_tree(), 30)
	var cpu := PackedFloat64Array([0.0, 0.0, 0.0])
	var gpu := PackedFloat64Array([0.0, 0.0, 0.0])
	var proc := 0.0
	var air := 0.0
	var frames := 300
	# the whole frame too: the screen's render, and every _process (the room's life is in YardFront's)
	var all := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var gaps := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	for f in frames:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		gaps.append((now - last) / 1000.0)
		last = now
		for i in vps.size():
			cpu[i] += RenderingServer.viewport_get_measured_render_time_cpu(vps[i].get_viewport_rid())
			gpu[i] += RenderingServer.viewport_get_measured_render_time_gpu(vps[i].get_viewport_rid())
		proc += y.cloth.last_us
		air += y.room.atmos.last_us if y.room.atmos != null else 0
		all[0] += RenderingServer.viewport_get_measured_render_time_cpu(root)
		all[1] += RenderingServer.viewport_get_measured_render_time_gpu(root)
		var p := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		all[2] += p
		all[3] = maxf(all[3], p)
	for i in vps.size():
		print("  perf %-5s cpu %.3f ms gpu %.3f ms" % [["sim", "lit", "wall"][i], cpu[i] / frames, gpu[i] / frames])
	print("  perf YardCloth._process %.3f ms a frame, %d fps" % [proc / frames / 1000.0, Engine.get_frames_per_second()])
	print("  perf RoomAtmos.tick %.3f ms a frame" % [air / frames / 1000.0])
	print("  perf %s room, whole frame: render cpu %.3f ms gpu %.3f ms, process %.3f ms (worst %.3f)" % [y.room.id,
		all[0] / frames, all[1] / frames, all[2] / frames, all[3]])
	gaps.sort()
	var over := 0
	for g in gaps:
		over += 1 if g > 1000.0 / 60.0 + 1.0 else 0
	print("  perf %s room, frame to frame: median %.2f ms, 95th %.2f ms, worst %.2f ms, %d of %d over a 60 Hz frame" % [
		y.room.id, gaps[frames / 2], gaps[int(frames * 0.95)], gaps[frames - 1], over, frames])


## `launch=1` (with `pick=`): LAUNCH, and a still every `every=0.1` s of the lift's own clock until the hull
## is off and the posts are in (`ShipLift.SINK_FROM` + `SINK_S` + 0.3 s at least), for the posts' wells.
func _launch_shots(cs: ChassisSelect, room: String) -> void:
	var y := cs._yard
	var every := float(Harness.arg("every", "0.1"))
	var until := float(Harness.arg("until", str(ShipLift.SINK_FROM + ShipLift.SINK_S + 0.3)))
	cs._launch()
	if y.lift == null:
		print("shiproomshot: no lift (nothing picked, or reduced motion)")
		return
	var k := 0
	while Router.current == cs and y.lift != null and y._lift_t <= until + 1e-4:
		if y._lift_t >= k * every - 1e-4:
			await RenderingServer.frame_post_draw
			_shot("%s_launch_%05.2f" % [room, k * every])
			k += 1
		await get_tree().process_frame
	print("shiproomshot: %d launch stills" % k)


## `dress=korvan:guidon,korvan:stepped,...`: the hall's banners, left to right, as those manufacturers with those
## feet (`YardFeet`), to lay a manufacturer's feet side by side; `-` leaves a banner as it is.
func _dress(arg: String) -> void:
	YardBanner.dress.clear()
	var i := 0
	for d in arg.split(",", false):
		var p := d.split(":")
		if p.size() == 2:
			YardBanner.dress[i] = [StringName(p[0]), StringName(p[1])]
		i += 1


## A new run's hull pick, once its room is up.
func _pick_screen() -> ChassisSelect:
	Router.new_run(4242)
	for i in 600:
		var cs := Router.current as ChassisSelect
		if cs != null and cs._yard != null and cs._yard.room != null:
			return cs
		await get_tree().process_frame
	return null


func _shot(name: String) -> void:
	var img := get_tree().root.get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
	print("  wrote %s/%s.png (%dx%d)" % [_out, name, img.get_width(), img.get_height()])
