extends "res://scripts/sim/NavFilm.gd"

## ONE's shadows (Jon's round 2 picks, Dec 14): one system's LOCAL and map as a player reaches them.
## `reel=stills|moon|map|cost|moonscan`. Why: docs/why/OneShadow.md


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	_dir = Harness.arg("out", "user://oneshadow")
	DirAccess.make_dir_recursive_absolute(_dir)
	Router.animate_in_harness = true
	Audio.taping = true
	Rng.forced = Harness.seed_arg(4242)
	if Harness.arg("style", "") != "":
		DisplaySettings.render_style = StringName(Harness.arg("style", ""))
	Run.start_new_run(&"graevor", HullData.Weight.MEDIUM)
	StarchartScreen._primed_for = Run.galaxy_seed
	_overlay()
	var sys := int(Harness.arg("node", str(Run.at)))
	Run.at = sys
	var body := int(Harness.arg("body", "-1"))
	if body >= 0:
		ParkedShips.spots[sys] = {"at": body, "mode": &"rail"}
	else:
		body = _park(sys)
	SectorScreen._approached_at = sys
	Run.map[sys].visited = true
	_quietly(Router.show_local)
	await _wait(3.0)
	_mark("start", {seed = Rng.forced, sys = sys, body = body, style = String(DisplaySettings.render_style)})
	match Harness.arg("reel", "stills"):
		"stills":
			await _reel_stills(body)
		"moon":
			await _reel_moon()
		"map":
			await _reel_mapfilm(body)
		"cost":
			await _reel_cost(body)
		"moonscan":
			_moon_scan()
	_mark("end")
	await _wait(0.3)
	_finish()


## LOCAL's sky, its moons and its world.
func _sky_now() -> LocalSky:
	var sc := Router.current as SectorScreen
	var view: EncounterView = sc._view if sc != null else null
	return view.backdrop as LocalSky if view != null else null


## Every moon that goes round set to the phases `moonph=a,b,c` (turns), so each take shows the same.
func _pose_moons(sky: LocalSky, phases: PackedStringArray) -> void:
	if sky == null or sky.life == null:
		return
	var k := 0
	for m: Dictionary in sky.life.moons:
		if not bool(m.held) and k < phases.size() and phases[k] != "":
			m.phase = float(phases[k]) * TAU
		k += 1
	sky.life.sync()


## LOCAL with the moons posed, then the map at its opening zoom and wheeled in on `body`.
func _reel_stills(body: int) -> void:
	var sky := _sky_now()
	if sky != null and sky.life != null:
		LocalLife.hide[&"traffic"] = true
		for m: Dictionary in sky.life.moons:
			print("oneshadow: moon held %s r %.1f a %.1f period %.1f phase %.3f" % [m.held, m.r, float(m.get("a", 0.0)),
				float(m.get("period", 0.0)), float(m.phase) / TAU])
	await _glide(Vector2(940, 520), 0.2)
	_pose_moons(sky, Harness.arg("moonph", "").split(","))
	await _wait(0.6)
	_pose_moons(sky, Harness.arg("moonph", "").split(","))
	await _still("local")
	await _depth_hop("SECTOR", "L_M_tab")
	var mp := Router.current as SystemMapScreen
	if mp == null:
		return
	await _glide(Vector2(820, 430), 0.3)
	await _wait(1.0)
	_hold_grid(mp)
	await _still("map_open")
	var n := int(Harness.arg("notches", "6"))
	await _wheel(mp._ladder_origin() + mp.overlay.place_rel(body), true, n, "map wheel in on body %d" % body, 0.12)
	await _settle(1.2)
	await _glide(Vector2(820, 430), 0.3)
	await _wait(0.5)
	_hold_grid(mp)
	await _still("map_in")


## The grid hidden before a map still (`nogrid=1`): its breath and swell run on clocks that drift a
## little run to run, so two runs' stills differ on its lines alone.
func _hold_grid(mp: SystemMapScreen) -> void:
	if Harness.arg("nogrid", "") != "" and mp.view != null and mp.view._fabric != null:
		mp.view._fabric.visible = false


## ONE MOON THROUGH THE SHADOW: moon `moon=K` stepped from `from=` to `to=` (turns) over `frames=N`,
## every frame saved (`moon/f_NNNN.png`), the clock held so every take films the same frames.
func _reel_moon() -> void:
	var sky := _sky_now()
	if sky == null or sky.life == null or sky.life.moons.is_empty():
		print("oneshadow: no moons here")
		return
	LocalLife.hide[&"traffic"] = true
	# (the pointer parked at `cursor=x,y`, off the pass being filmed)
	var cur := Harness.arg("cursor", "940,520").split(",")
	await _glide(Vector2(float(cur[0]), float(cur[1])), 0.2)
	var k := int(Harness.arg("moon", "0"))
	var m: Dictionary = sky.life.moons[k]
	var a := float(Harness.arg("from", "0.0"))
	var b := float(Harness.arg("to", "1.0"))
	var nf := int(Harness.arg("frames", "150"))
	DirAccess.make_dir_recursive_absolute(_dir + "/moon")
	# (the moons' own clock stopped: each frame poses them)
	m.period = 1e9
	for i in nf:
		m.phase = lerpf(a, b, float(i) / float(maxi(nf - 1, 1))) * TAU
		sky.life.sync()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/moon/f_%04d.png" % [_dir, i])
	_mark("moon_done", {frames = nf})


## Where each moon goes round, a line a hundredth of a turn: its place on the screen, its depth, and
## whether it is in its world's shadow and on the view (`MOONSCAN`), to choose a pass to film.
func _moon_scan() -> void:
	var sky := _sky_now()
	if sky == null or sky.life == null or not (sky._near_world is PlanetView):
		print("oneshadow: no moons here")
		return
	var pv := sky._near_world as PlanetView
	var wc := pv.position
	var R := float(sky._near[0][3])
	var Lw := (pv.get("_mat") as ShaderMaterial).get_shader_parameter("light") as Vector3
	print("MOONSCAN world at %s R %.0f light %s" % [wc, R, Lw])
	for k in sky.life.moons.size():
		var m: Dictionary = sky.life.moons[k]
		if bool(m.held):
			continue
		for i in 100:
			var oa := LocalLife.orbit_at(m, float(i) / 100.0 * TAU)
			var p: Vector2 = oa[0]
			var z := float(oa[1])
			var M3 := Vector3(p.x, p.y, z)
			var along := M3.dot(Lw)
			var miss := (M3 - Lw * along).length()
			var c := wc + p
			var shown := Rect2(0, 40, 960, 500).has_point(c) and not LocalLife.behind(p, z, R, float(m.r))
			print("MOONSCAN %d %.2f at (%.0f, %.0f) z %.0f %s%s" % [k, float(i) / 100.0, c.x, c.y, z,
				"SHADOW " if along < 0.0 and miss < R else "", "shown" if shown else ""])


## THE MAP MOVING: wheeled in on `body`, then `secs=` seconds of it as it runs (with `--write-movie`).
func _reel_mapfilm(body: int) -> void:
	await _depth_hop("SECTOR", "L_M_tab")
	var mp := Router.current as SystemMapScreen
	if mp == null:
		return
	await _wheel(mp._ladder_origin() + mp.overlay.place_rel(body), true, int(Harness.arg("notches", "6")), "in on %d" % body, 0.12)
	await _settle(1.2)
	await _glide(Vector2(820, 430), 0.3)
	_mark("film_in")
	await _wait(float(Harness.arg("secs", "6")))
	_mark("film_out")


## GPU ms a frame at LOCAL and then the map (wheeled in on `body`): every viewport shown drawn every
## frame, their times summed, the median of `frames=N` printed (`ONESHADOWCOST`).
func _reel_cost(body: int) -> void:
	var n := int(Harness.arg("frames", "240"))
	await _cost("local", n)
	await _depth_hop("SECTOR", "L_M_tab")
	await _cost("map", n)
	var mp := Router.current as SystemMapScreen
	if mp != null:
		await _wheel(mp._ladder_origin() + mp.overlay.place_rel(body), true, int(Harness.arg("notches", "6")), "in", 0.12)
		await _settle(1.2)
		await _cost("map_in", n)


func _shown(v: SubViewport) -> bool:
	var p: Node = v.get_parent()
	while p != null and not (p is CanvasItem):
		p = p.get_parent()
	return p != null and (p as CanvasItem).is_visible_in_tree()


func _cost(where: String, frames: int) -> void:
	var vps: Array[SubViewport] = []
	for root: Node in [Router.current, Router.field]:
		if root == null or not is_instance_valid(root):
			continue
		for c in root.find_children("*", "SubViewport", true, false):
			var v := c as SubViewport
			if v.size.x >= 16 and _shown(v):
				vps.append(v)
	var modes: Array = []
	for v in vps:
		modes.append(v.render_target_update_mode)
		RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var root := get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(root, true)
	var got: Array[float] = []
	for i in frames + 8:
		await get_tree().process_frame
		if i < 8:
			continue
		var ms := RenderingServer.viewport_get_measured_render_time_gpu(root)
		for v in vps:
			ms += RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())
		got.append(ms)
	for i in vps.size():
		vps[i].render_target_update_mode = modes[i]
	got.sort()
	var med := got[got.size() / 2] if not got.is_empty() else 0.0
	var p90 := got[int(got.size() * 0.9)] if not got.is_empty() else 0.0
	print("ONESHADOWCOST %s" % JSON.stringify({where = where, style = String(DisplaySettings.render_style), med = snappedf(med, 0.001),
		p90 = snappedf(p90, 0.001), n = vps.size()}))
