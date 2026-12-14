extends "res://scripts/sim/NavFilm.gd"

## The takes of Jon's four Dec 14 LOCAL ideas (`LocalLifeTakes`) filmed on one clock, or timed, or the
## systems that have the right worlds listed. `reel=scan|film|cost`. Why: docs/why/LocalLifeTakesShot.md

var _idea: StringName = &"sats"


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	_dir = Harness.arg("out", "user://lifetakes")
	DirAccess.make_dir_recursive_absolute(_dir)
	Router.animate_in_harness = true
	Audio.taping = true
	Rng.forced = Harness.seed_arg(4242)
	if Harness.arg("style", "") != "":
		DisplaySettings.render_style = StringName(Harness.arg("style", ""))
	Run.start_new_run(&"graevor", HullData.Weight.MEDIUM)
	StarchartScreen._primed_for = Run.galaxy_seed
	if Harness.arg("reel", "film") == "scan":
		_scan()
		_finish()
		return
	_idea = StringName(Harness.arg("idea", "sats"))
	LocalLifeTakes.parse()
	LocalLifeTakes.harness = true
	LocalLifeTakes.takes[_idea] = 0
	var sys := int(Harness.arg("node", str(Run.at)))
	Run.at = sys
	var body := int(Harness.arg("body", "-1"))
	if body >= 0:
		ParkedShips.spots[sys] = {"at": body, "mode": &"rail"}
	else:
		body = _park(sys)
	SectorScreen._approached_at = sys
	Run.map[sys].visited = true
	# (`noevent=1`: the system's events all taken, so no subject stands in LOCAL and the takes show)
	if Harness.arg("noevent", "") != "":
		OptionTable.ensure(Run.map[sys])
		for i in Run.map[sys].options.size():
			Run.map[sys].taken.append(MapGen.OPTION_SITE + i)
	ShipView.shot_clock = 0.0
	_quietly(Router.show_local)
	await _wait(float(Harness.arg("warm", "3.0")))
	_calm()
	_mark("start", {seed = Rng.forced, sys = sys, body = body, style = String(DisplaySettings.render_style), idea = String(_idea)})
	match Harness.arg("reel", "film"):
		"film":
			await _reel_film()
		"cost":
			await _reel_cost()
	_mark("end")
	Engine.time_scale = 1.0
	await _wait(0.2)
	_finish()


func _sky_now() -> LocalSky:
	var sc := Router.current as SectorScreen
	var view: EncounterView = sc._view if sc != null else null
	return view.backdrop as LocalSky if view != null else null


## No hover outline on your ship wherever the hidden desktop's pointer sits (as `LocalLifeShot`).
func _calm() -> void:
	var sc := Router.current as SectorScreen
	if sc == null or sc._view == null:
		return
	var art := sc._view.ship_view()
	if art != null and art.get_parent() is Control:
		(art.get_parent() as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if sc._ship_outline != null:
		sc._ship_outline.visible = false
		sc._ship_outline.view = null


## Every frame as today and in takes 1-3 on one clock: the game steps once as today, then draws each
## take with its clock stopped (`Engine.time_scale` 0). `t0=` sets the sky's clock first; for the
## eclipse `ecl_in=` puts it that many seconds in.
func _reel_film() -> void:
	var sky := _sky_now()
	if sky == null or sky.life == null:
		print("lifetakes: no sky")
		return
	if Harness.arg("t0", "") == "auto":
		sky.t = _busy_start(sky.life.get("_takes"), float(Harness.arg("frames", "450")) / 30.0)
	elif Harness.arg("t0", "") != "":
		sky.t = float(Harness.arg("t0", "0"))
	if _idea == &"eclipse":
		LocalLifeTakes.eclipse_at = sky.pose(sky.t, 8.0) + float(Harness.arg("ecl_in", "1.0"))
	var nf := int(Harness.arg("frames", "450"))
	for v in 4:
		DirAccess.make_dir_recursive_absolute("%s/v%d" % [_dir, v])
	var tk: LocalLifeTakes = sky.life.get("_takes")
	print("lifetakes: node %d world %s R %.0f settled %s icy %s eclipse %s limb %d night %d sky t %.2f" % [sky.node.index,
		tk.world if tk != null else &"-", tk.R if tk != null else 0.0, tk.settled() if tk != null else false,
		tk.icy() if tk != null else false, tk.can_eclipse() if tk != null else false,
		tk.limb.size() if tk != null else 0, tk.night_face.size() if tk != null else 0, sky.t])
	for k in nf:
		LocalLifeTakes.takes[_idea] = 0
		Engine.time_scale = 1.0
		await RenderingServer.frame_post_draw
		ShipView.shot_clock += 1.0 / 30.0
		_save(0, k)
		Engine.time_scale = 0.0
		for v in [1, 2, 3]:
			LocalLifeTakes.takes[_idea] = v
			await RenderingServer.frame_post_draw
			_save(v, k)
	LocalLifeTakes.takes[_idea] = 0
	Engine.time_scale = 1.0
	_mark("film_done", {frames = nf})


## `t0=auto`: the first sky clock (to 10 min) at which every take of the idea has the most going on
## over the film's `secs`, so no take films an empty stretch.
func _busy_start(tk: LocalLifeTakes, secs: float) -> float:
	if tk == null or not LocalLifeTakes.SCHED.has(_idea):
		return 3.0
	var best := 3.0
	var score := -1.0
	var t0 := 3.0
	while t0 < 600.0:
		var worst := 1e9
		for v in [1, 2, 3]:
			var on := 0.0
			var x := 0.5
			while x < secs:
				on += 1.0 if not tk.events_of(_idea, v, t0 + x).is_empty() else 0.0
				x += 0.5
			worst = minf(worst, on)
		if worst > score:
			score = worst
			best = t0
		t0 += 1.0
	print("lifetakes: t0 auto %.1f (the least busy take has something on %.0f half-seconds)" % [best, score])
	return best


func _save(v: int, k: int) -> void:
	get_viewport().get_texture().get_image().save_png("%s/v%d/f_%04d.png" % [_dir, v, k])


## GPU ms a frame (the root and every shown viewport) and LocalLife's CPU, today and each take, in turns:
## `LIFECOST` lines, median of `frames=` per turn, `reps=` turns. Run alone.
func _reel_cost() -> void:
	var sky := _sky_now()
	if sky == null:
		return
	var n := int(Harness.arg("frames", "90"))
	var g := {0: [], 1: [], 2: [], 3: []}
	var cpu := {0: 0, 1: 0, 2: 0, 3: 0}
	var vps := _viewports()
	for rep in int(Harness.arg("reps", "4")):
		for v in 4:
			LocalLifeTakes.takes[_idea] = v
			if _idea == &"eclipse":
				# (in the middle of one, the moon over the sun)
				LocalLifeTakes.eclipse_at = sky.pose(sky.t, 8.0) - 9.0
			for i in 6:
				await get_tree().process_frame
			LocalLife.cpu_us = 0
			for i in n:
				await get_tree().process_frame
				var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_tree().root.get_viewport_rid())
				for vp in vps:
					ms += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
				(g[v] as Array).append(ms)
			cpu[v] = int(cpu[v]) + LocalLife.cpu_us
	for v in 4:
		var xs: Array = g[v]
		xs.sort()
		print("LIFECOST %s" % JSON.stringify({idea = String(_idea), take = v, style = String(DisplaySettings.render_style),
			med = snappedf(float(xs[xs.size() / 2]), 0.001), p90 = snappedf(float(xs[int(xs.size() * 0.9)]), 0.001),
			cpu_ms = snappedf(float(cpu[v]) / 1000.0 / float(xs.size()), 0.001), n = xs.size()}))


func _viewports() -> Array[SubViewport]:
	var out: Array[SubViewport] = []
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
	for c in Router.current.find_children("*", "SubViewport", true, false):
		var v := c as SubViewport
		if v.size.x >= 16:
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
			out.append(v)
	return out


## Every world of the run's systems a take could stand at: `SCAN` lines with S (settled ground in a
## settled system), I (ice) and E (a moon, and a sun in view clear of the world).
func _scan() -> void:
	for n: MapGen.MapNode in Run.map:
		if n.type != MapGen.NodeType.SYSTEM:
			continue
		var Lo := SystemLayout.of(n)
		var sun := Vector2(roundf(lerpf(LocalSky.SUN_X.x, LocalSky.SUN_X.y, LocalSky.SkyBakeS.hash2(n.index, 401)) / 2.0) * 2.0, LocalSky.HORIZON)
		for b in Lo.bodies:
			if b.world == &"" or b.kind == &"belt":
				continue
			var spec := Worlds.spec(b.world, b.seed, 100.0)
			var pl := LocalSky.near_place(n, b, LocalSky.near_side(n))
			var R := float(pl.R)
			var at: Vector2 = pl.at
			var f := ""
			if int(n.development) >= int(MapGen.Development.SETTLEMENT) and b.world in LocalLifeTakes.SETTLED_GROUND:
				f += "S"
			if b.world in LocalLifeTakes.ICY:
				f += "I"
			if int(spec.get("moons", 0)) > 0 and int(Lo.star) < int(SystemLayout.StarKind.PULSAR) and sun.distance_to(at) > R + 40.0:
				f += "E"
			if f == "":
				continue
			print("SCAN node %d body %d %s dev %d star %d twin %s moons %d R %.0f at %s sun %s line_up %s %s" % [n.index, b.index,
				b.world, int(n.development), int(Lo.star), Lo.twin, int(spec.get("moons", 0)), R, at, sun,
				LocalSky.SkyBakeS.hash2(n.index, 977) < LocalLifeTakes.LINE_UP, f])
