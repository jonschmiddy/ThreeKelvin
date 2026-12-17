extends "res://scripts/sim/NavFilm.gd"

## The life round the world you orbit (`LocalLifeOrbit`, `LocalEclipse`) filmed as played, or with none of
## it (`before=1`, LOCAL as before), or timed, or the systems it stands at listed. `reel=film|cost|scan`.
## Why: docs/why/LocalLifeOrbitShot.md

var _idea: StringName = &"sats"


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	_dir = Harness.arg("out", "user://lifeorbit")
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
	LocalLifeOrbit.off = Harness.arg("before", "") != ""
	if Harness.arg("mid", "") != "":
		LocalEclipse.mid_in = float(Harness.arg("mid", "0"))
	var sys := int(Harness.arg("node", str(Run.at)))
	Run.at = sys
	var body := int(Harness.arg("body", "-1"))
	if body >= 0:
		ParkedShips.spots[sys] = {"at": body, "mode": &"rail"}
	else:
		body = _park(sys)
	SectorScreen._approached_at = sys
	Run.map[sys].visited = true
	# (`noevent=1`: the system's events all taken, so no subject stands in LOCAL and the moons go round)
	if Harness.arg("noevent", "") != "":
		OptionTable.ensure(Run.map[sys])
		for i in Run.map[sys].options.size():
			Run.map[sys].taken.append(MapGen.OPTION_SITE + i)
	ShipView.shot_clock = 0.0
	_quietly(Router.show_local)
	await _wait(float(Harness.arg("warm", "3.0")))
	_calm()
	_mark("start", {seed = Rng.forced, sys = sys, body = body, style = String(DisplaySettings.render_style), idea = String(_idea),
		before = LocalLifeOrbit.off})
	match Harness.arg("reel", "film"):
		"film":
			await _reel_film()
		"cost":
			await _reel_cost()
	_mark("end")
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


## Every frame saved (`f_####.png`), from `t0=` (`_set_t0`).
func _reel_film() -> void:
	var sky := _sky_now()
	if sky == null or sky.life == null:
		print("lifeorbit: no sky")
		return
	var nf := int(Harness.arg("frames", "450"))
	_set_t0(sky, float(nf) / 30.0)
	var e := sky.life.eclipse_moon()
	print("lifeorbit: node %d sky t %.2f crossing %s moon %s" % [sky.node.index, sky.t, sky.life.crossing(), e])
	for k in nf:
		await RenderingServer.frame_post_draw
		ShipView.shot_clock += 1.0 / 30.0
		get_viewport().get_texture().get_image().save_png("%s/f_%04d.png" % [_dir, k])
	_mark("film_done", {frames = nf})


## `t0=S` sets the sky's clock (the life is worked from it alone, so this picks the moment); `auto` the
## busiest start for `idea` over `secs`.
func _set_t0(sky: LocalSky, secs: float) -> void:
	if Harness.arg("t0", "") == "auto":
		sky.t = _busy_start(sky, secs)
	elif Harness.arg("t0", "") != "":
		sky.t = float(Harness.arg("t0", "0"))


## `t0=auto`: the first sky clock (to 10 min) at which the idea's events are on for the most of the film.
func _busy_start(sky: LocalSky, secs: float) -> float:
	var orb: LocalLifeOrbit = sky.life.get("_orbit")
	if orb != null and _idea == &"landing":
		return _landing_start(orb)
	if orb == null or not (_idea == &"plumes" or _idea == &"launch"):
		return 3.0
	var o: Array = [LocalLifePlumesS.EVERY, LocalLifePlumesS.LASTS, LocalLifePlumesS.USED, 301] if _idea == &"plumes" \
		else [LocalLifeLaunchS.EVERY, LocalLifeLaunchS.LASTS, LocalLifeLaunchS.USED, 401]
	var best := 3.0
	var score := -1.0
	var t0 := 3.0
	while t0 < 600.0:
		var on := 0.0
		var x := 0.5
		while x < secs:
			on += 1.0 if not orb.events(t0 + x, float(o[0]), float(o[1]), float(o[2]), int(o[3])).is_empty() else 0.0
			x += 0.5
		if on > score:
			score = on
			best = t0
		t0 += 1.0
	print("lifeorbit: t0 auto %.1f (something on %.0f half-seconds)" % [best, score])
	return best


## `idea=landing t0=auto`: a second before the first landing (to 10 min) whose craft is in view the whole
## way down and touches down in sunlight, so one landing is filmed start to finish.
func _landing_start(orb: LocalLifeOrbit) -> float:
	var L := LocalLifeLaunchS
	for j in range(0, int(600.0 / L.EVERY)):
		var id: int = j * 13 + 401
		if orb.h(id, 1) > L.USED or orb.h(id, 80) < 0.55:
			continue
		var s: Array[Vector3] = L._limb_site(orb, id)
		if s.is_empty():
			continue
		var seen := 0
		for k in 21:
			if not orb.hidden(L.climb(orb, s[0], -s[1], 1.0 - float(k) / 20.0, 0.6)):
				seen += 1
		var down := L.climb(orb, s[0], -s[1], 0.0, 0.6)
		if seen == 21 and orb.lit(down):
			var t0 := (float(j) + 0.45 * orb.h(id, 2)) * L.EVERY
			var path: Array[String] = []
			for k in 16:
				path.append(str((orb.at(L.climb(orb, s[0], -s[1], 1.0 - float(k) / 15.0, 0.6)) * 2.0).round()))
			print("lifeorbit: landing %d starts at sky t %.2f, the craft each second (frame px): %s" % [id, t0, " ".join(path)])
			return maxf(t0 - 1.0, 0.0)
	print("lifeorbit: no landing seen whole in 10 min")
	return 3.0


const LocalLifePlumesS := preload("res://scripts/ui/LocalLifePlumes.gd")
const LocalLifeLaunchS := preload("res://scripts/ui/LocalLifeLaunch.gd")


## GPU ms a frame (the root and every shown viewport) and LocalLife's CPU, with the life drawn and hidden
## (`LocalLife.hide` orbit) in turns: `LIFECOST` lines, median of `frames=` per turn, `reps=` turns. With
## `mid=` set so the moon is over the sun, the eclipse is timed. Run alone.
func _reel_cost() -> void:
	var sky := _sky_now()
	if sky == null:
		return
	var n := int(Harness.arg("frames", "90"))
	_set_t0(sky, 12.0)
	var g := {0: [], 1: []}
	var cpu := {0: 0, 1: 0}
	var vps := _viewports()
	for rep in int(Harness.arg("reps", "4")):
		for v in 2:
			if v == 0:
				LocalLife.hide[&"orbit"] = true
			else:
				LocalLife.hide.erase(&"orbit")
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
	var orb: LocalLifeOrbit = sky.life.get("_orbit")
	var ecl := orb != null and not orb.eclipse_now().is_empty()
	for v in 2:
		var xs: Array = g[v]
		xs.sort()
		print("LIFECOST %s" % JSON.stringify({idea = String(_idea), life = v == 1, style = String(DisplaySettings.render_style),
			med = snappedf(float(xs[xs.size() / 2]), 0.001), p90 = snappedf(float(xs[int(xs.size() * 0.9)]), 0.001),
			cpu_ms = snappedf(float(cpu[v]) / 1000.0 / float(xs.size()), 0.001), n = xs.size(), eclipse_at_end = ecl}))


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


## Every world of the run's systems the life could stand at: `SCAN` lines with S (settled ground in a
## settled system), I (ice), M (no moon, no ice, no settlement: none of it), and E where the moon crosses
## the sun (`near_plan`'s eclipse), with the sun's radius.
func _scan() -> void:
	for n: MapGen.MapNode in Run.map:
		if n.type != MapGen.NodeType.SYSTEM:
			continue
		var Lo := SystemLayout.of(n)
		for b in Lo.bodies:
			if b.world == &"" or b.kind == &"belt":
				continue
			var spec := Worlds.spec(b.world, b.seed, 100.0)
			var f := ""
			if int(n.development) >= int(MapGen.Development.SETTLEMENT) and b.world in LocalLifeOrbit.SETTLED_GROUND:
				f += "S"
			if b.world in LocalLifeOrbit.ICY:
				f += "I"
			ParkedShips.spots[n.index] = {"at": b.index, "mode": &"rail"}
			var sky := LocalSky.new()
			sky.setup(n)
			var plan := sky.near_plan()
			var ec: Dictionary = plan.get("eclipse", {})
			if not ec.is_empty():
				f += "E"
			if f == "" and int(spec.get("moons", 0)) == 0:
				f = "M"
			print("SCAN node %d body %d %s dev %d star %d moons %d sun_r %.1f %s" % [n.index, b.index, b.world,
				int(n.development), int(Lo.star), int(spec.get("moons", 0)), float(ec.get("sr", 0.0)), f])
			sky.free()
