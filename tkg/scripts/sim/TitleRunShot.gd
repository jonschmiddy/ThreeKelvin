extends Node

## The title takes (`TitleRun`) on safe test saves, filmed for Jon's pick page: make a save,
## film or still the title over it, time it, pick `fixed`'s seed, or show the run's own chart.
## Why: docs/why/TitleRun.md#proof-harness

var _args: Dictionary = {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		var i := s.find("=")
		_args[s.substr(0, i) if i > 0 else s] = s.substr(i + 1) if i > 0 else ""
	get_viewport().gui_disable_input = true
	_run.call_deferred()


func _run() -> void:
	await _frames(5)
	if _args.has("make"):
		_make(String(_args.make))
	elif _args.has("chart"):
		await _chart()
	elif _args.has("seeds"):
		await _seeds()
	else:
		await _title()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## A run flown toward the core at a player's pace (the rim to the core in about 22 jumps):
## each jump to one of the three systems in range nearest the next step in, by the run's seed.
func _make(dest: String) -> void:
	Rng.forced = int(_args.get("runseed", "1234"))
	Run.start_new_run()
	var pick := RandomNumberGenerator.new()
	pick.seed = Rng.forced
	var sq := float(Run.galaxy.squash)
	var r0 := Vector2(Run.node_at().gal.x, Run.node_at().gal.y / sq).length()
	for j in int(_args.get("jumps", "3")):
		var want := lerpf(r0, 0.12, minf(1.0, (j + 1) / 22.0))
		var here := Run.node_at()
		var cands: Array = []
		for c in Run.in_range():
			var n: MapGen.MapNode = c
			if not n.visited and n.index != here.index:
				cands.append(n)
		if cands.is_empty():
			break
		cands.sort_custom(func(a: MapGen.MapNode, b: MapGen.MapNode) -> bool:
			return absf(Vector2(a.gal.x, a.gal.y / sq).length() - want) \
				< absf(Vector2(b.gal.x, b.gal.y / sq).length() - want))
		var to: MapGen.MapNode = cands[pick.randi() % mini(3, cands.size())]
		Run.at = to.index
		Run.trail.append(to.index)
		to.visited = true
		Run.chart_from(to)
		Run.jumps += 1
	SaveGame.save()
	var src := ProjectSettings.globalize_path(SaveGame.path)
	DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
	var err := DirAccess.copy_absolute(src, dest)
	var rim := Run.node_at().gal
	print("TITLERUN made %s: %s (%s), %d jumps, ends %.2f from the core, copy %s" % [
		dest, GalaxyGen.type_name(Run.galaxy_kind), Run.galaxy_name, Run.jumps,
		Vector2(rim.x, rim.y / sq).length(), error_string(err)])


func _title() -> void:
	var out := ProjectSettings.globalize_path(String(_args.get("out", "user://titlerun")))
	if _args.has("fixedseed"):
		TitleRun.fixed_seed = int(_args.fixedseed)
	TitleRun.parts = String(_args.get("parts", ""))
	if not _args.has("saves"):
		await _one(TitleRun.take(), String(_args.get("save", "none")), out)
		return
	# takes=A,B,C saves=short=<file>,middle=<file>: each take over each save, into out/<take>_<name>
	# smooths=0,1,2,3: each of A's jitter takes too, into out/<take><smooth>_<name>
	for t in String(_args.get("takes", TitleRun.take())).split(","):
		TitleRun._take = t
		for sm in String(_args.get("smooths", "-")).split(","):
			if sm != "-":
				TitleRun._smooth = int(sm)
			for pair in String(_args.saves).split(","):
				var kv := pair.split("=")
				await _one(t, kv[1], out.path_join("%s%s_%s" % [t, sm if sm != "-" else "", kv[0]]))


func _one(take: String, save: String, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	if save == "none" or save == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
	else:
		var err := DirAccess.copy_absolute(save, ProjectSettings.globalize_path(SaveGame.path))
		if err != OK:
			print("TITLERUN could not copy %s: %s" % [save, error_string(err)])
	var t0 := 100.0
	MapChart.clock_override = t0
	LauncherScreen._sky_kind = -1
	Router.show_launcher()
	var ls := Router.current as LauncherScreen
	var waited := 0
	while waited < 900 and not (ls._sky.visible and ls._sky.sky_drawn()):
		await get_tree().process_frame
		waited += 1
	await _frames(40)
	print("TITLERUN %s smooth %d %s seed %d over %s, %d systems flown, pan %s zoom %.3f, ready after %d frames" % [
		take, TitleRun.smooth(), GalaxyGen.type_name(Run.galaxy_kind), Run.galaxy_seed, save.get_file(),
		TitleRun.path.size(), ls._sky.pan, ls._sky.zoom, waited])
	# `black`: the marks alone over a dark screen, to measure them frame to frame
	if _args.has("black"):
		ls._sky.modulate = Color.BLACK
		if ls._field != null:
			ls._field.visible = false
	if _args.has("cost"):
		await _cost(ls)
		return
	if _args.has("stills"):
		for k in [0.0, 100.0, 200.0]:
			MapChart.clock_override = t0 + k
			await _frames(4)
			await RenderingServer.frame_post_draw
			_grab().save_png(out.path_join("still_t%03d.png" % int(k)))
		return
	var n := int(float(_args.get("secs", "8")) * 30.0)
	# `trace`: where the take put each mark and where the sky has it, a JSON line a frame
	var tr: FileAccess = FileAccess.open(out.path_join("trace.jsonl"), FileAccess.WRITE) \
		if _args.has("trace") else null
	for f in n:
		MapChart.clock_override = t0 + f / 30.0
		await RenderingServer.frame_post_draw
		_grab().save_png(out.path_join("f%04d.png" % f))
		if tr != null:
			tr.store_line(JSON.stringify(_trace(ls._run_marks.layout())))
	if tr != null:
		tr.close()
	print("TITLERUN wrote %d frames to %s" % [n, out])


func _trace(l: Dictionary[String, Variant]) -> Dictionary[String, Variant]:
	var segs: Array = []
	for sg: PackedVector2Array in l.segs:
		segs.append([sg[0].x, sg[0].y, sg[1].x, sg[1].y])
	return {"true": _xy(l["true"]), "dots": _xy(l.dots), "here": [l.here.x, l.here.y],
		"here_true": [l.here_true.x, l.here_true.y], "segs": segs}


func _xy(v: PackedVector2Array) -> Array[Array]:
	var out: Array[Array] = []
	for p in v:
		out.append([p.x, p.y])
	return out


func _grab() -> Image:
	return GameShell.instance.view.get_texture().get_image()


## The run's own chart at the title's first turn, to hold the title's marks against.
func _chart() -> void:
	var out := ProjectSettings.globalize_path(String(_args.get("out", "user://titlerun")))
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.copy_absolute(String(_args.save), ProjectSettings.globalize_path(SaveGame.path))
	SaveGame.load_into_run()
	MapChart.clock_override = 100.0 * LauncherScreen.TITLE_TURN
	Router.show_starchart()
	await _frames(60)
	var sc := Router.current as StarchartScreen
	sc._chart.zoom = MapChart.ZOOM_MIN
	sc._chart.pan = Vector2.ZERO
	sc._chart.queue_redraw()
	await _frames(60)
	await RenderingServer.frame_post_draw
	_grab().save_png(out.path_join("chart.png"))


## The read of the save at the title's open (`TitleRun.pick`), and the game view's GPU time over
## 600 frames with vsync off; run it with and without the switch, alone on the machine.
func _cost(ls: LauncherScreen) -> void:
	var t0 := Time.get_ticks_usec()
	for i in 10:
		TitleRun.pick()
	print("TITLERUN cost: the title's pick %.2f ms (the save read, when there is one)" % [
		(Time.get_ticks_usec() - t0) / 10000.0])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var rid := GameShell.instance.view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	await _frames(60)
	var gpu := 0.0
	var calls := 0.0
	var n := 600
	var w0 := Time.get_ticks_usec()
	for f in n:
		MapChart.clock_override = 100.0 + f / 30.0
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	print("TITLERUN cost: %s GPU game view %.3f ms a frame, %.1f draw calls, wall %.2f ms a frame, marks %s" % [
		TitleRun.take() if TitleRun.take() != "" else "today", gpu / n, calls / n,
		(Time.get_ticks_usec() - w0) / 1000.0 / n, ls._run_marks != null and ls._run_marks.visible])


func _seeds() -> void:
	var out := ProjectSettings.globalize_path(String(_args.get("out", "user://titlerun")))
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
	MapChart.clock_override = 100.0
	for sd in String(_args.seeds).split(","):
		TitleRun.fixed_seed = int(sd)
		Router.show_launcher()
		var ls := Router.current as LauncherScreen
		var waited := 0
		while waited < 900 and not (ls._sky.visible and ls._sky.sky_drawn()):
			await get_tree().process_frame
			waited += 1
		await _frames(30)
		await RenderingServer.frame_post_draw
		_grab().save_png(out.path_join("seed_%s.png" % sd))
		print("TITLERUN seed %s: %s" % [sd, GalaxyGen.type_name(Run.galaxy_kind)])
