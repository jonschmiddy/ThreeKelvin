extends "res://scripts/sim/NavFilm.gd"

## LOCAL's foreground dust (`LocalDust`, its takes behind `-- localdust=`) filmed at rest by a world or
## mid-fight, timed, or the systems listed by how many round motes today shows. `reel=film|fight|cost|scan`.
## Why: docs/why/LocalDustShot.md


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	_dir = Harness.arg("out", "user://dustshot")
	DirAccess.make_dir_recursive_absolute(_dir)
	Router.animate_in_harness = true
	Audio.taping = true
	Rng.forced = Harness.seed_arg(4242)
	if Harness.arg("style", "") != "":
		DisplaySettings.render_style = StringName(Harness.arg("style", ""))
	LocalDust.off = "nodust" in OS.get_cmdline_user_args()
	DisplaySettings.reduced_motion = "reduced" in OS.get_cmdline_user_args()
	Run.start_new_run(&"graevor", HullData.Weight.MEDIUM)
	StarchartScreen._primed_for = Run.galaxy_seed
	if Harness.arg("reel", "film") == "scan":
		await _scan()
		_finish()
		return
	await _show(int(Harness.arg("node", str(Run.at))), int(Harness.arg("body", "-1")))
	_mark("start", {seed = Rng.forced, sys = Run.at, style = String(DisplaySettings.render_style), take = LocalDust.take()})
	match Harness.arg("reel", "film"):
		"film":
			await _reel_film()
		"fight":
			await _reel_fight()
		"cost":
			await _reel_cost()
	_mark("end")
	_finish()


## LOCAL at system `sys`, parked by body `body` (the first world when -1), its events left standing.
func _show(sys: int, body: int) -> void:
	Run.at = sys
	if body >= 0:
		ParkedShips.spots[sys] = {"at": body, "mode": &"rail"}
	else:
		_park(sys)
	SectorScreen._approached_at = sys
	Run.map[sys].visited = true
	ShipView.shot_clock = 0.0
	_quietly(Router.show_local)
	await _wait(float(Harness.arg("warm", "3.0")))
	_calm()


func _view() -> EncounterView:
	var cur := Router.current
	return cur.get("_view") as EncounterView if cur != null and cur.get("_view") != null else null


## No hover outline on your ship wherever the hidden desktop's pointer sits (as `LocalLifeShot`), and
## the pointer put in the corner, so no tooltip opens.
func _calm() -> void:
	Input.warp_mouse(Vector2(958, 538))
	_push(Vector2(958, 538), false, false)
	var sc := Router.current as SectorScreen
	if sc == null or sc._view == null:
		return
	var art := sc._view.ship_view()
	if art != null and art.get_parent() is Control:
		(art.get_parent() as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if sc._ship_outline != null:
		sc._ship_outline.visible = false
		sc._ship_outline.view = null


## Every frame of the window saved (`f_####.png`), `frames=` of them; `still=K` saves only frame K;
## `dustonly`: the view's other layers hidden first (the dust over the plain wash, for `flipback.py`).
func _reel_film() -> void:
	var nf := int(Harness.arg("frames", "300"))
	var only := int(Harness.arg("still", "-1"))
	var view := _view()
	if "dustonly" in OS.get_cmdline_user_args() and view != null:
		for c in view.get_children():
			if c is CanvasItem and c != view.dust:
				(c as CanvasItem).visible = false
	for k in nf:
		await RenderingServer.frame_post_draw
		ShipView.shot_clock += 1.0 / 30.0
		if only < 0 or k == only:
			get_viewport().get_texture().get_image().save_png("%s/f_%04d.png" % [_dir, k])
		if (k == only or "motesall" in OS.get_cmdline_user_args()) and view != null:
			_motes_out(view.dust, "%s/motes_%04d.json" % [_dir, k])
	_mark("film_done", {frames = nf})


## Every mote shown, where it is drawn (game px) and as what, for `chips.py` to crop.
func _motes_out(dust: LocalDust, path: String) -> void:
	var out: Array = []
	for m: Dictionary in dust._motes:
		if float(m.v_shown) > 0.0 and not is_nan(float(m.sx)):
			out.append({kind = int(m.kind), x = float(m.sx), y = float(m.sy), r = float(m.r), l = float(m.l_shown),
				v = float(m.v_shown), g = float(m.gl_shown), pose = float(m.get("pose", 0.0)), a = float(m.a_shown), t = dust._t})
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))


## A fight on LOCAL's layout: a card played every half second, every frame saved, and what the dust's
## boxes overlapped of the ships' pictures and the labels printed (as `LocalShot dustcheck`).
func _reel_fight() -> void:
	Run.hand_size_override = 5
	Router.start_combat(DB.enemies[&"cutter"], [], false)
	await _wait(float(Harness.arg("fwarm", "2.0")))
	var view := _view()
	if view == null or view.dust == null:
		print("dustshot: no fight view")
		return
	var dust := view.dust
	dust.worst_step = 0.0
	dust.abrupt = 0
	var cb: Variant = Router.current.get("combat")
	var nf := int(Harness.arg("frames", "300"))
	var worst := [0.0, 0.0]
	var most := 0
	for k in nf:
		if k % 15 == 0 and cb != null:
			for i in (cb.hand as Array).size():
				if cb.can_play(cb.hand[i]):
					cb.play(i, 0)
					break
		await RenderingServer.frame_post_draw
		ShipView.shot_clock += 1.0 / 30.0
		get_viewport().get_texture().get_image().save_png("%s/f_%04d.png" % [_dir, k])
		var ships: Array[Rect2] = []
		var labels: Array[Rect2] = []
		_rects(view, ships, labels)
		var at := dust.get_global_rect().position
		var ds: Array[Rect2] = []
		for bx: Rect2 in dust.boxes:
			ds.append(Rect2(at + bx.position, bx.size))
		most = maxi(most, ds.size())
		worst[0] = maxf(worst[0], _cover(ds, ships))
		worst[1] = maxf(worst[1], _cover(ds, labels))
	print("dustshot: fight take %d: up to %d motes showing; boxes overlap at worst %.4f of the ships, %.4f of the labels; largest visibility step %.3f, abrupt frames %d"
		% [LocalDust.take(), most, worst[0], worst[1], dust.worst_step, dust.abrupt])


const LocalShotS := preload("res://scripts/sim/LocalShot.gd")


## Every ship's picture and every label and gauge in the view, in the game's px (as `LocalShot`).
func _rects(n: Node, ships: Array[Rect2], labels: Array[Rect2]) -> void:
	for c in n.get_children():
		if not (c is CanvasItem) or not (c as CanvasItem).visible or c is LocalDust or c is LocalSky:
			continue
		if c is ShipView:
			var sr := (c as ShipView).ship_rect()
			ships.append(Rect2(sr.position + (c as Control).global_position, sr.size))
		elif c is EnemyArt:
			var er := Rect2((c as EnemyArt).used_rect())
			ships.append(Rect2(er.position + (c as Control).global_position, er.size))
		elif c is Label and (c as Label).text.strip_edges() != "":
			labels.append(LocalShotS._text_rect(c as Label))
		elif c is ProgressBar:
			labels.append((c as Control).get_global_rect())
		_rects(c, ships, labels)


## The share of the rects' area the boxes cover.
func _cover(boxes: Array[Rect2], rects: Array[Rect2]) -> float:
	var area := 0.0
	var hit := 0.0
	for r in rects:
		area += r.get_area()
		for b in boxes:
			hit += r.intersection(b).get_area()
	return hit / maxf(area, 1.0)


## The dust's CPU (its `_process`, called here with the engine's own stopped) and the game view's GPU,
## with the dust drawn and hidden in turns: `DUSTCOST` lines, medians of `frames=` per turn, `reps=` turns.
func _reel_cost() -> void:
	var view := _view()
	if view == null or view.dust == null:
		return
	var dust := view.dust
	dust.set_process(false)
	var vp := GameShell.input_target(get_tree()).get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var n := int(Harness.arg("frames", "120"))
	var gpu := {0: [], 1: []}
	var cpu := {0: [], 1: []}
	for rep in int(Harness.arg("reps", "4")):
		for v in 2:
			dust.visible = v == 1
			for i in 6:
				await get_tree().process_frame
			for i in n:
				var t0 := Time.get_ticks_usec()
				if v == 1:
					dust._process(1.0 / 30.0)
				(cpu[v] as Array).append(float(Time.get_ticks_usec() - t0) / 1000.0)
				await get_tree().process_frame
				(gpu[v] as Array).append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	# (the keep-out search alone, once a frame whatever the take: the part of the dust's CPU no take changes)
	var ko: Array = []
	for i in n:
		var t1 := Time.get_ticks_usec()
		dust._keep_out()
		ko.append(float(Time.get_ticks_usec() - t1) / 1000.0)
	ko.sort()
	print("DUSTCOST keep_out_med %.3f ms" % float(ko[ko.size() / 2]))
	for v in 2:
		var g: Array = gpu[v]
		var c: Array = cpu[v]
		g.sort()
		c.sort()
		print("DUSTCOST %s" % JSON.stringify({take = LocalDust.take(), dust = v == 1, style = String(DisplaySettings.render_style),
			motes = dust._motes.size(), gpu_med = snappedf(float(g[g.size() / 2]), 0.001), gpu_p90 = snappedf(float(g[int(g.size() * 0.9)]), 0.001),
			cpu_med = snappedf(float(c[c.size() / 2]), 0.001), cpu_p90 = snappedf(float(c[int(c.size() * 0.9)]), 0.001), n = g.size()}))


## Each system with a world, LOCAL parked by it: how many of today's round motes (a near mote 3 px
## across or more, an out-of-focus disc, a clump) show over 4 s, and a still of the moment most did.
func _scan() -> void:
	var nmax := int(Harness.arg("max", "12"))
	var seen := 0
	for n: MapGen.MapNode in Run.map:
		if seen >= nmax:
			break
		if n.type != MapGen.NodeType.SYSTEM:
			continue
		var body := -1
		for b in SystemLayout.of(n).bodies:
			if b.world != &"" and b.kind == &"planet":
				body = b.index
				break
		if body < 0:
			continue
		seen += 1
		await _show(n.index, body)
		var best := -1
		for k in 120:
			await RenderingServer.frame_post_draw
			var view := _view()
			if view == null or view.dust == null:
				break
			var round := 0
			for m: Dictionary in view.dust._motes:
				var kind := int(m.kind)
				if float(m.v_shown) > 0.5 and (kind == 1 or kind == 4 or (kind == 0 and float(m.r) >= 3.0)):
					round += 1
			if round > best:
				best = round
				get_viewport().get_texture().get_image().save_png("%s/scan_%03d.png" % [_dir, n.index])
		print("SCAN node %d body %d %s: up to %d round motes showing" % [n.index, body, MapGen.star_name(n), best])
