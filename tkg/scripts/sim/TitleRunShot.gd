extends Node

## The title (`TitleRun`, `LauncherScreen`) on safe test saves: make a save, film or still the
## title over it, or time it. Why: docs/why/TitleRun.md#proof-harness

var _args: Dictionary = {}
## `dump`: the marks a frame, written beside the frames as marks.json.
var _dump: Array[Dictionary] = []
## The title's marks being filmed, so a frame is what the shell shows (`TitleRun.glide_texture`).
var _marks: TitleRun = null


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		var i := s.find("=")
		_args[s.substr(0, i) if i > 0 else s] = s.substr(i + 1) if i > 0 else ""
	get_viewport().gui_disable_input = true
	if _args.has("cross"):
		TitleRun.cross = float(_args.cross) / 30.0
	# (`skydiag=N`: the sky's tuning switch, `ChartSky.diag`: 16 no sparkles, 32 no plane stars)
	if _args.has("skydiag"):
		ChartSky.diag = int(_args.skydiag)
	# (`linegam=G`: the line's part-lit pixels lifted to 1 / G, `TitleGlide.line_gam`)
	if _args.has("linegam"):
		TitleGlide.line_gam = float(_args.linegam)
	_run.call_deferred()


func _run() -> void:
	await _frames(5)
	# (the glide differs only at the screen's own pixels: a 1920x1080 window, the shell at 2x)
	if TitleRun.fix() > 0:
		DisplayServer.window_set_size(GameShell.BASE * 2)
		await _frames(30)
	if _args.has("make"):
		_make(String(_args.make))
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


## `saves=name=<file>,...` each save into out/<name>; `rollseeds=a,b,c` a launch at each roll of
## the global generator (the spiral's), into out/r<seed>; else the one `save=`.
func _title() -> void:
	var out := ProjectSettings.globalize_path(String(_args.get("out", "user://titlerun")))
	var save := String(_args.get("save", "none"))
	if _args.has("rollseeds"):
		for r in String(_args.rollseeds).split(","):
			await _one(save, out.path_join("r" + r), int(r))
	elif _args.has("saves"):
		for pair in String(_args.saves).split(","):
			var kv := pair.split("=")
			await _one(kv[1], out.path_join(kv[0]))
	else:
		await _one(save, out)


func _one(save: String, out: String, roll := -1) -> void:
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
	if roll >= 0:
		seed(roll)
	Router.show_launcher()
	var ls := Router.current as LauncherScreen
	var waited := 0
	while waited < 900 and not (ls._sky.visible and ls._sky.sky_drawn()):
		await get_tree().process_frame
		waited += 1
	await _frames(40)
	print("TITLERUN %s seed %d over %s, %d systems flown, pan %s zoom %.3f, ready after %d frames, window %s" % [
		GalaxyGen.type_name(Run.galaxy_kind), Run.galaxy_seed, save.get_file(),
		TitleRun.path.size(), ls._sky.pan, ls._sky.zoom, waited, GameShell.instance.get_viewport_rect().size])
	_marks = ls._run_marks
	if _args.has("cost"):
		await _cost(ls)
		return
	if _args.has("stills"):
		for k in [0.0, 100.0, 200.0]:
			MapChart.clock_override = t0 + k - 2.0 / 30.0
			await _frames(4)
			# (two frames stepped in at true speed, so the line's dots know their speed)
			for f in [-1, 0]:
				MapChart.clock_override = t0 + k + f / 30.0
				await RenderingServer.frame_post_draw
			_grab().save_png(out.path_join("still_t%03d.png" % int(k)))
		return
	var n := int(float(_args.get("secs", "8")) * 30.0)
	# (two frames before the first, so the line's dots know their speed on it)
	for f in range(-2, 0):
		MapChart.clock_override = t0 + f / 30.0
		await RenderingServer.frame_post_draw
	for f in n:
		MapChart.clock_override = t0 + f / 30.0
		await RenderingServer.frame_post_draw
		_grab().save_png(out.path_join("f%04d.png" % f))
		# (`views`: the game's own frame too, where the shell shows another: the glide)
		if _args.has("views"):
			GameShell.instance.view.get_texture().get_image().save_png(out.path_join("v%04d.png" % f))
		if _args.has("dump") and ls._run_marks != null:
			_dump.append(_marks_row(ls._run_marks))
	if not _dump.is_empty():
		var fd := FileAccess.open(out.path_join("marks.json"), FileAccess.WRITE)
		fd.store_string(JSON.stringify(_dump))
		fd.close()
		_dump = []
	print("TITLERUN wrote %d frames to %s" % [n, out])


## `dump`: what the marks are this frame, for the proof's measures: each line's pieces and its place in
## the path (`ids`), the systems' and the ship's dots (`here`), the line's dots as drawn (`TitleRun.drawn`:
## x, y, weight, id), where the sky has each
## system now (`sys`), the canvas's offset and where the marks' control sits in the frame, all in px.
func _marks_row(tr: TitleRun) -> Dictionary[String, Variant]:
	var m := tr.drawn()
	var ln := []
	for sp: PackedVector2Array in m.lines:
		ln.append([sp[0].x, sp[0].y, sp[1].x, sp[1].y])
	var st := []
	for q: Vector2 in m.stars:
		st.append([q.x, q.y])
	var dd := []
	for q: Vector4 in m.dots:
		dd.append([q.x, q.y, q.z, q.w])
	# (every system where the sky has it this frame, and the ship last: held or not, take 2's marks)
	var at := []
	for q: Vector2 in tr.marks(tr.keep_out()).at:
		at.append([q.x, q.y])
	var hp := []
	for q: Vector2 in m.here:
		hp.append([q.x, q.y])
	var row: Dictionary[String, Variant] = {"lines": ln, "ids": Array(m.ids), "stars": st, "here": hp, "dots": dd,
		"vo": [tr._vo.x, tr._vo.y], "sys": at, "at": [tr.global_position.x, tr.global_position.y]}
	return row


func _grab() -> Image:
	if _marks != null and is_instance_valid(_marks) and _marks.glide_texture() != null:
		return _marks.glide_texture().get_image()
	return GameShell.instance.view.get_texture().get_image()


## The read of the save at the title's open (`TitleRun.pick`), the marks' own work a frame
## (`TitleRun.marks`), and the game view's GPU time and wall time over 600 frames with vsync
## off; run it alone on the machine, holding COST_LOCK.
func _cost(ls: LauncherScreen) -> void:
	var t0 := Time.get_ticks_usec()
	for i in 10:
		TitleRun.pick()
	var read_ms := (Time.get_ticks_usec() - t0) / 10000.0
	var marks_ms := 0.0
	if ls._run_marks != null:
		t0 = Time.get_ticks_usec()
		for i in 100:
			ls._run_marks.marks(ls._run_marks.keep_out())
		marks_ms = (Time.get_ticks_usec() - t0) / 100000.0
	print("TITLERUN cost: the title's pick %.2f ms (the save read, when there is one), marks %.3f ms a frame" % [
		read_ms, marks_ms])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var rid := GameShell.instance.view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	# (the glide's canvas too, `titlefix=`: the game's frame again, the marks, take 5's sparkles)
	var gv := ls._run_marks.glide_view() if ls._run_marks != null else null
	if gv != null:
		RenderingServer.viewport_set_measure_render_time(gv.get_viewport_rid(), true)
	await _frames(60)
	var gpu := 0.0
	var ggpu := 0.0
	var calls := 0.0
	var n := 600
	var w0 := Time.get_ticks_usec()
	for f in n:
		MapChart.clock_override = 100.0 + f / 30.0
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		if gv != null:
			ggpu += RenderingServer.viewport_get_measured_render_time_gpu(gv.get_viewport_rid())
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	print("TITLERUN cost: GPU game view %.3f ms a frame, glide canvas %.3f, %.1f draw calls, wall %.2f ms a frame, marks %s" % [
		gpu / n, ggpu / n, calls / n, (Time.get_ticks_usec() - w0) / 1000.0 / n,
		ls._run_marks != null and ls._run_marks.visible])
