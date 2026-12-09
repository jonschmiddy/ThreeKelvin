extends Node

## The hull pick's first-visit hitches, on the wall clock (Jon, Dec 9: "lags a TON when loading
## a new manufacturer the first time"). Manual, not in the gate: times, never asserts.
## `-- sheet=YardLagBench [laps=2] [settle=1.2] [enter=4] [runs=1] [via=title] [wins=korvan,...] [asrelease] [baketime] [out=<json>]` through
## `tools/dev/render.sh`, WITHOUT --fixed-fps (a fixed clock hides the stall). Vsync and the cap off.
## Why: docs/tests.md

var _rows: Array = []
var _mark := {"proc": 0, "pre": 0}


func _ready() -> void:
	set_process(false)
	_run.call_deferred()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	if OS.get_cmdline_user_args().has("baketime"):
		await _bake_times()
		tree.quit()
		return
	if DisplayServer.get_name() == "headless":
		print("yardlag: needs a window")
		tree.quit(1)
		return
	tree.root.gui_disable_input = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	tree.process_frame.connect(func() -> void: _mark.proc = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func() -> void: _mark.pre = Time.get_ticks_usec())
	print("yardlag: %s; %s (%s); window %s; dev %s" % [BuildInfo.line(), RenderingServer.get_video_adapter_name(),
		RenderingServer.get_current_rendering_driver_name(), DisplayServer.window_get_size(), DevMode.enabled])
	# (`wins=korvan,solari`: those wins on the scratch profile's record, so an export opens their successors)
	for m in Harness.arg("wins", "").split(",", false):
		Run.start_new_run(StringName(m))
		RunHistory.record(RunHistory.Outcome.WON, "yardlag")
	# the title as a player sees it first, its own warm-up included
	await _watch("title", 3.0, Callable())
	# (`runs=2`: a second NEW RUN in the same session, every shader it draws already compiled)
	for run in int(Harness.arg("runs", "1")):
		var pre := "" if run == 0 else "run%d " % [run + 1]
		# (`via=title`: back to the title first, as a player starting over does)
		if run > 0 and Harness.arg("via") == "title":
			await _watch(pre + "title", 3.0, func() -> void: Router.show_launcher())
		await _watch(pre + "enter", float(Harness.arg("enter", "4")), func() -> void: Router.new_run(4242 + run))
		var cs := Router.current as ChassisSelect
		if cs == null or not cs._yard.ready_hall:
			print("yardlag: no banner shipyard")
			tree.quit(1)
			return
		print("    open: %s" % [DB.STARTABLE.filter(func(m: StringName) -> bool: return Unlocks.flyable(m))])
		await _laps(cs, pre)
	print("yardlag: caches: user://shader_cache %d files; LOCALAPPDATA/NVIDIA there: %s" % [_count("user://shader_cache"),
		DirAccess.dir_exists_absolute(OS.get_environment("LOCALAPPDATA") + "/NVIDIA")])
	var outp := Harness.arg("out")
	if outp != "":
		var f := FileAccess.open(outp, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(_rows, " "))
			print("wrote ", outp)
	tree.quit()


## Each banner clicked in order, `laps` times round: the room it shows, whether it was built and first seen.
func _laps(cs: ChassisSelect, pre: String) -> void:
	var settle := float(Harness.arg("settle", "1.2"))
	var seen := {}
	for lap in int(Harness.arg("laps", "2")):
		for i in range(1, DB.STARTABLE.size() + 1):
			var k := i % DB.STARTABLE.size()
			var b0 := ShipRoom.builds
			var r := await _watch("%slap%d %s" % [pre, lap + 1, DB.STARTABLE[k]], settle, func() -> void: cs._select(k))
			var rid: StringName = cs._yard.room.id
			r["room"] = String(rid)
			r["built"] = ShipRoom.builds - b0
			r["room_first"] = not seen.has(rid)
			seen[rid] = true
			print("    room %s built %d%s" % [rid, r.built, " (first time)" if r.room_first else ""])


var _bake_left := -1


## When each hull bake ahead is handed out and when the last is done (`ChassisSelect._bake_ahead`).
func _note_bakes(now: int) -> void:
	var cs := Router.current as ChassisSelect
	if cs == null:
		return
	var left := cs._to_bake.size() + (0 if HullGrade.ahead_idle() else 1)
	if left != _bake_left:
		_bake_left = left
		print("    bakes: %d to go at %.2f s" % [left, now / 1000000.0])


## Every frame for `secs` after `act` (run at the start of a frame's process, as a click is):
## the act's own time, the first frame's length, the worst frame and its script and draw halves.
func _watch(label: String, secs: float, act: Callable) -> Dictionary:
	await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	var act_ms := 0.0
	if act.is_valid():
		act.call()
		act_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	var prev := t0
	var frames: Array = []
	var until := Time.get_ticks_usec() + int(secs * 1000000.0)
	while Time.get_ticks_usec() < until:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append([float(now - prev) / 1000.0, float(int(_mark.pre) - maxi(int(_mark.proc), prev)) / 1000.0,
			float(now - int(_mark.pre)) / 1000.0])
		prev = now
		_note_bakes(now)
	var worst: Array = [0.0, 0.0, 0.0]
	var over := 0
	var excess := 0.0
	var lens: Array[float] = []
	for f: Array in frames:
		lens.append(f[0])
		if float(f[0]) > float(worst[0]):
			worst = f
		if float(f[0]) > 33.4:
			over += 1
		excess += maxf(0.0, float(f[0]) - 16.7)
	lens.sort()
	var r := {"label": label, "act": act_ms, "first": float(frames[0][0]) if not frames.is_empty() else 0.0,
		"worst": worst[0], "worst_script": worst[1], "worst_draw": worst[2], "over33": over, "excess": excess,
		"p50": lens[lens.size() / 2] if not lens.is_empty() else 0.0, "frames": frames.size(),
		"head": frames.slice(0, int(Harness.arg("head", "40"))).map(func(f: Array) -> Array: return [snappedf(float(f[0]), 0.1), snappedf(float(f[1]), 0.1), snappedf(float(f[2]), 0.1)])}
	_rows.append(r)
	print("  yardlag %-16s act %7.1f | first frame %7.1f | worst %7.1f (script %6.1f draw %6.1f) | %2d over 33 ms, %7.1f ms past 16.7 | p50 %5.2f, %d frames" % [
		label, act_ms, r.first, r.worst, r.worst_script, r.worst_draw, over, excess, r.p50, r.frames])
	return r


## Each open hull's graded picture baked on this thread, timed (`HullGrade.bake_mix`).
func _bake_times() -> void:
	Router.new_run(4242)
	await get_tree().process_frame
	HullGrade.finish_ahead()
	for m: StringName in DB.STARTABLE:
		if not Unlocks.flyable(m):
			continue
		for w: HullData.Weight in [HullData.Weight.HEAVY, HullData.Weight.MEDIUM, HullData.Weight.LIGHT]:
			var h := DB.at_tier(DB.hull_for(m, w), 0)
			var key := HullGrade.key_for(h)
			var full := HullGrade._full(h)
			var u := Time.get_ticks_usec()
			HullGrade.bake_mix(full, 0, HullGrade.SHIPPED, 7, key)
			print("    bake %s %d %s: %.1f ms" % [m, w, full.get_size(), (Time.get_ticks_usec() - u) / 1000.0])


static func _count(dir: String) -> int:
	var n := 0
	var d := DirAccess.open(dir)
	if d == null:
		return 0
	for f in d.get_files():
		n += 1
	for sub in d.get_directories():
		n += _count(dir.path_join(sub))
	return n
