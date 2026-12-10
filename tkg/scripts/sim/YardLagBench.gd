extends Node

## The hull pick's first-visit hitches, on the wall clock (Jon, Dec 9: "lags a TON when loading
## a new manufacturer the first time"). Manual, not in the gate: times, never asserts.
## `-- sheet=YardLagBench [laps=2] [settle=1.2] [enter=4] [title=3] [extra=4] [runs=1] [via=title] [wins=korvan,...] [asrelease] [baketime] [grades [parts] [showwait=0]] [out=<json>]` through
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
	# (`cold`: every shader given an unused uniform of this run's own, so the driver's cache has none of them
	# and each compiles from nothing where it is first drawn, as on a first launch)
	if OS.get_cmdline_user_args().has("cold"):
		_cold("res://shaders")
		print("yardlag: %d shaders made cold" % _held.size())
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
	# (`extra=4`: four more sets of three bakes, Korvan's and Probate's hulls under other names,
	# standing in for manufacturers not yet drawn: seven open makes twenty-one)
	for i in int(Harness.arg("extra", "0")):
		for w: HullData.Weight in [HullData.Weight.HEAVY, HullData.Weight.MEDIUM, HullData.Weight.LIGHT]:
			var x := DB.hull_for(&"korvan" if i % 2 == 0 else &"probate", w).duplicate() as HullData
			x.name += " stand-in %d" % i
			ChassisSelect.extra.append(x)
	YardAhead.rooms_off = Harness.arg("rooms") == "0"
	# (the run's seed rolled early, as the title does, but known: the title bakes with it)
	Rng._next = 4242
	# the title as a player sees it first, its own warm-up included
	await _watch("title", float(Harness.arg("title", "3")), Callable())
	# (`runs=2`: a second NEW RUN in the same session, every shader it draws already compiled)
	for run in int(Harness.arg("runs", "1")):
		var pre := "" if run == 0 else "run%d " % [run + 1]
		# (`via=title`: back to the title first, as a player starting over does)
		if run > 0 and Harness.arg("via") == "title":
			Rng._next = 4242 + run
			await _watch(pre + "title", float(Harness.arg("title", "3")), func() -> void: Router.show_launcher())
		elif run > 0:
			Rng._next = 4242 + run
		await _watch(pre + "enter", float(Harness.arg("enter", "4")), func() -> void: Router.new_run())
		var cs := Router.current as ChassisSelect
		if cs == null or not cs._yard.ready_hall:
			print("yardlag: no banner shipyard")
			tree.quit(1)
			return
		print("    open: %s" % [DB.STARTABLE.filter(func(m: StringName) -> bool: return Unlocks.flyable(m))])
		if OS.get_cmdline_user_args().has("grades"):
			await _grades(cs, pre)
		else:
			await _laps(cs, pre)
	print("yardlag: caches: user://shader_cache %d files; LOCALAPPDATA/NVIDIA there: %s" % [_count("user://shader_cache"),
		DirAccess.dir_exists_absolute(OS.get_environment("LOCALAPPDATA") + "/NVIDIA")])
	await _kept_memory()
	var outp := Harness.arg("out")
	if outp != "":
		var f := FileAccess.open(outp, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"rows": _rows, "parts": _parts} if not _parts.is_empty() else _rows, " "))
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


## Each open banner, then its grade chips in turn (B, A, S, back to C), with nothing picked and then each weight
## picked: each switch's own time and its frames (Jon, Dec 10: "Swapping between C B A S hulls in the ship selection
## screen causes a LOT of lag for a second"). With `parts`, each banner's first visit to a grade split into what runs.
func _grades(cs: ChassisSelect, pre: String) -> void:
	var settle := float(Harness.arg("settle", "1.2"))
	var parts := OS.get_cmdline_user_args().has("parts")
	for k in DB.STARTABLE.size():
		var m: StringName = DB.STARTABLE[k]
		if not Unlocks.flyable(m):
			continue
		await _watch("%sshow %s" % [pre, m], settle, func() -> void: cs._select(k))
		# (`showwait=`: the hall left standing first, as a player looks before clicking a chip)
		var sw := float(Harness.arg("showwait", "0"))
		if sw > 0.0:
			await get_tree().create_timer(sw).timeout
		for pick: int in [-1, HullData.Weight.LIGHT, HullData.Weight.MEDIUM, HullData.Weight.HEAVY]:
			if pick < 0:
				cs.deselect()
			else:
				cs._pick_weight(pick as HullData.Weight)
			await _watch("%spick %s %d" % [pre, m, pick], settle * 0.5, Callable())
			for t: int in [1, 2, 3, 0]:
				var label := "%sgrade %s %s %s" % [pre, m, "none" if pick < 0 else HullData.weight_name(pick as HullData.Weight),
					HullData.TIER_NAMES[t]]
				var r: Dictionary
				if parts:
					r = await _watch(label, settle, func() -> void: _grade_parts(cs, t))
				else:
					r = await _watch(label, settle, func() -> void: cs._pick_tier(t))
				r["room"] = String(cs._yard.room.id)
				r["tier"] = t
				r["pick"] = pick


## `ChassisSelect._pick_tier` and `YardFront.show_set` step by step, as they run, each step timed (ms).
func _grade_parts(cs: ChassisSelect, t: int) -> void:
	var y := cs._yard
	var ms: Dictionary[String, float] = {}
	# (the clock in an array: a lambda keeps its own copy of a plain local)
	var c: Array[int] = [Time.get_ticks_usec()]
	var lap := func(key: String) -> void:
		var now := Time.get_ticks_usec()
		ms[key] = float(ms.get(key, 0.0)) + (now - c[0]) / 1000.0
		c[0] = now
	cs._tier = t
	cs._band.mark_tier(t)
	lap.call("mark chips")
	cs._refit()
	lap.call("refit")
	var m := cs.manufacturer()
	var widths := {}
	for w: HullData.Weight in y.sets:
		widths[w] = YardFront._ink_width((DB.hull_for(m, w) as HullData).sprite)
	y.room.centres = ShipRoom.berths(widths)
	lap.call("widths")
	for w: HullData.Weight in y.sets:
		var hull := DB.at_tier(DB.hull_for(m, w), t)
		HullGrade.graded_tex(hull, false, HullWear.seed_for(hull, "", Rng.master))
		lap.call("hull bake")
		var kit := y._kit(m, w, t)
		lap.call("kit")
		var v := ShipView.new()
		v._engines_off = true
		v.setup_preview(hull, 0, 1)
		lap.call("view (sprite, wear)")
		var body := v.canvas()
		YardStandSet.undersides(body, 0, 0, YardStandSet.SOLID)
		lap.call("undersides")
		v.free()
		c[0] = Time.get_ticks_usec()
		(y.sets[w] as YardStandSet).setup(y.room, w, hull, kit, m)
		lap.call("stand set setup")
	var img := ShipRoom.contact_shadows(y.sets.values())
	lap.call("contact shadows")
	ImageTexture.create_from_image(img)
	lap.call("contact texture")
	c[0] = Time.get_ticks_usec()
	y.room.placed(y.sets.values())
	lap.call("room.placed")
	y.cloth.attach(y.room)
	lap.call("cloth")
	if y._sharp_set != null:
		y._ghost.set_source(y._sharp_set)
	lap.call("ghost")
	cs._show_band()
	lap.call("band")
	var line := PackedStringArray()
	for key: String in ms:
		line.append("%s %.1f" % [key, ms[key]])
	print("    parts %s %s: %s" % [m, HullData.TIER_NAMES[t], ", ".join(line)])
	_parts.append({"m": String(m), "tier": t, "ms": ms})


var _parts: Array = []
var _bake_left := -1


## When each hull bake ahead is handed out and when the last is done (`ChassisSelect._bake_ahead`).
func _note_bakes(now: int) -> void:
	var cs := Router.current as ChassisSelect
	var title := get_tree().root.get_node_or_null("YardAhead") as YardAhead
	if cs == null and title == null:
		return
	var left := HullGrade._ahead.size() + (cs._to_bake.size() if cs != null else 0) + (title._list.size() if title != null else 0)
	if left != _bake_left:
		_bake_left = left
		print("    bakes: %d to go at %.2f s" % [left, now / 1000000.0])


## Every frame for `secs` after `act` (run at the start of a frame's process, as a click is):
## the act's own time, the first frame's length, the worst frame and its script and draw halves.
func _watch(label: String, secs: float, act: Callable) -> Dictionary:
	await get_tree().process_frame
	var c0 := _compiles()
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
	var c1 := _compiles()
	r["compiles"] = [c1[0] - c0[0], c1[1] - c0[1]]
	_rows.append(r)
	print("    compiles: %d programs into user://shader_cache, %d pipelines counted" % r.compiles)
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


## What the rooms kept for the session hold: memory before and after freeing every one not on the screen.
func _kept_memory() -> void:
	var on := (Router.current as ChassisSelect)._yard.room if Router.current is ChassisSelect else null
	var m0 := _mem()
	var n := 0
	for k: String in ShipRoom._kept.keys():
		var r: ShipRoom = ShipRoom._kept[k]
		if r == on:
			continue
		for x in r.nodes():
			if is_instance_valid(x) and x.get_parent() == null:
				x.free()
		ShipRoom._kept.erase(k)
		n += 1
	for i in 10:
		await get_tree().process_frame
	var m1 := _mem()
	print("yardlag: %d kept rooms off the screen hold %.1f MB of memory and %.1f MB of video memory (textures %.1f MB)" % [n,
		(m0[0] - m1[0]) / 1048576.0, (m0[1] - m1[1]) / 1048576.0, (m0[2] - m1[2]) / 1048576.0])


static func _mem() -> Array[float]:
	return [float(OS.get_static_memory_usage()), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)]


## Programs in the shader cache (one written a compile) and the renderer's own pipeline count.
static func _compiles() -> Array[int]:
	var p := 0
	for i: int in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		p += int(RenderingServer.get_rendering_info(i))
	return [_count("user://shader_cache"), p]


var _held: Array[Shader] = []


func _cold(dir: String) -> void:
	var tag := "%d_%d" % [Time.get_unix_time_from_system(), randi() % 100000]
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gdshader"):
			var sh := load(dir.path_join(f)) as Shader
			if sh != null:
				sh.code += "\nuniform float cold_%s;\n" % tag
				_held.append(sh)
	for d in DirAccess.get_directories_at(dir):
		_cold(dir.path_join(d))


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
