extends Node

## The title over every kind of save (Jon's picks, Dec 14): a live run puts its galaxy and path
## on the title, clear of the wordmark and the menu; no run, a dead or won run and a save that
## cannot be read each give a first-run spiral. Why: docs/why/TitleRun.md#what-ships

var h := Harness.new()
var _tree: SceneTree
## Run.galaxy_kind set to this before each title, so a spiral there is the title's own write.
var _not_spiral := -1


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await _tree.process_frame
	for k in GalaxyGen.count():
		if not k in Ladder.kinds_of(0):
			_not_spiral = k
			break
	await _saved_run()
	await _no_run()
	await _dead_run()
	await _won_run()
	await _bad_saves()
	await _finish()


## A run flown eight jumps, saved: its galaxy, its trail and the ship's place on the title.
func _fly(seed_n: int, jumps: int) -> void:
	h.seed_run(seed_n)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	for j in jumps:
		var here := Run.node_at()
		var to: MapGen.MapNode = null
		for c in Run.in_range():
			var n: MapGen.MapNode = c
			if not n.visited and n.index != here.index:
				to = n
				break
		if to == null:
			break
		Run.at = to.index
		Run.trail.append(to.index)
		to.visited = true
		Run.chart_from(to)
		Run.jumps += 1
	SaveGame.save()


func _saved_run() -> void:
	print("-- a saved run")
	_fly(7311, 8)
	var kind := Run.galaxy_kind
	var sd := Run.galaxy_seed
	var spin := Run.galaxy_spin
	var params := Run.galaxy.duplicate(true)
	var trail := PackedVector2Array()
	for i in Run.trail:
		trail.append(Run.map[i].gal)
	var at := Run.node_at().gal
	var ls := await _title()
	h._ok("the title shows the run's galaxy: its kind, seed and arm angle",
		Run.galaxy_kind == kind and Run.galaxy_seed == sd and is_equal_approx(Run.galaxy_spin, spin))
	var same := Run.galaxy.size() == params.size()
	for k: Variant in params:
		var a: Variant = params[k]
		var b: Variant = Run.galaxy.get(k)
		if typeof(a) == TYPE_FLOAT:
			same = same and typeof(b) == TYPE_FLOAT and is_equal_approx(a, b)
		else:
			same = same and str(a) == str(b)
	h._ok("and its shape's every number", same)
	var path_ok := TitleRun.path.size() == trail.size() and trail.size() > 2
	for i in mini(trail.size(), TitleRun.path.size()):
		path_ok = path_ok and TitleRun.path[i].is_equal_approx(trail[i])
	h._ok("the path is the run's trail, %d systems in flight order" % trail.size(), path_ok)
	h._ok("and the ship is where the run is", TitleRun.here.is_equal_approx(at))
	var marks := ls._run_marks
	var up := marks != null and await _shown(marks)
	if not h._ok("its marks are over the sky and shown", up):
		return
	h._ok("its save is still there (the title only read it)", SaveGame.has_save())
	await _clear_of_menu(ls, marks)
	_dots_ride(ls, marks)
	_hop_takes(ls, marks)


func _shown(marks: TitleRun) -> bool:
	for i in 600:
		if marks.visible:
			return true
		await _tree.process_frame
	return false


## Through a whole turn of the sky: no line, dot or the ship's dot under the wordmark or the menu,
## and the path drawn (so this is not passing on nothing).
func _clear_of_menu(ls: LauncherScreen, marks: TitleRun) -> void:
	var keep := marks.keep_out()
	h._ok("the wordmark and the menu are both kept out", keep.size() == 2)
	# (the marks stop at CLEAR; half a pixel less is the test, so a cut's own end is not under)
	var hard: Array[Rect2] = []
	for r in keep:
		hard.append(r.grow(-0.5))
	# (a dot fading at a cut lights up to 4 px past it: still 8 px off the wordmark and the menu)
	var soft: Array[Rect2] = []
	for r in keep:
		soft.append(r.grow(-4.0))
	var bad := 0
	var dots_under := 0
	var drawn := 0
	var cut := 0
	var period := TAU / (ChartSky.OMEGA * ls._sky.turn_speed)
	for s in 72:
		MapChart.clock_override = 100.0 + period * s / 72.0
		var m := marks.marks(keep)
		drawn += (m.lines as Array).size() + (m.stars as PackedVector2Array).size()
		for sp: PackedVector2Array in m.lines:
			var n := ceili(sp[0].distance_to(sp[1]) * 2.0)
			for k in range(1, n):
				if _in(sp[0].lerp(sp[1], float(k) / n), hard):
					bad += 1
					break
		for p: Vector2 in m.stars:
			bad += int(_box(p, TitleRun.DOT, hard))
		for p: Vector2 in m.here:
			bad += int(_box(p, TitleRun.DOT + 1.0, hard))
		# (take 1's dots too, `-- titlehop=1`)
		var ds := TitleRun.dots(m)
		ds.append_array(marks.sky_dots(m))
		for b in _lit(marks, ds):
			dots_under += int(_box(b.get_center(), 1.0, soft))
		cut += TitleRun.path.size() - (m.stars as PackedVector2Array).size() - (m.here as PackedVector2Array).size()
	MapChart.clock_override = -1.0
	h._ok("at 72 turns of the sky the path is drawn (%d marks)" % drawn, drawn > 72 * 4)
	h._ok("and no mark is under the wordmark or the menu (%d under)" % bad, bad == 0)
	h._ok("and no dot of a line lights a block under them (%d)" % dots_under, dots_under == 0)
	print("  (dots left out under them over the turn: %d)" % cut)


## The line's dots frame to frame at the title's own speed (Jon, Dec 16: "I love the dotted...
## but it jitters?", then "Too soft, make it sharper"): each dot keeps its place along its line,
## sits whole on a block most frames, crosses to the next over `TitleRun.cross` s and never jumps.
func _dots_ride(ls: LauncherScreen, marks: TitleRun) -> void:
	var keep := marks.keep_out()
	var turn := TAU / (ChartSky.OMEGA * ls._sky.turn_speed)
	var st := {"place": 0.0, "off": 0.0, "light": 0.0, "move": 0.0, "fade": 0.0, "seen": 0, "whole": 0, "read": 0}
	for q in 4:
		var was: Dictionary[int, Vector4] = {}
		var drew: Dictionary[int, Vector3] = {}
		for f in 61:
			MapChart.clock_override = 100.0 + turn * q / 4.0 + f / 30.0
			var m := marks.marks(keep)
			var now: Dictionary[int, Vector4] = {}
			var drawn_now: Dictionary[int, Vector3] = {}
			for d in TitleRun.dots(m):
				var id := int(d.w)
				var at := Vector2(d.x, d.y)
				st.place = maxf(st.place, absf(_start_of(m, id).distance_to(at) - (1.0 + TitleRun.DOT_EVERY * 2.0 * (id % 1000))))
				var v := TitleRun.speed(was.get(id, Vector4.INF), at, 1.0 / 30.0)
				now[id] = Vector4(at.x, at.y, v.x, v.y)
				var dr := _drawn(marks, at, d.z, TitleRun.crossing(v))
				drawn_now[id] = Vector3(dr.x, dr.y, d.z)
				st.light = maxf(st.light, absf(dr.z - d.z))
				st.seen += 1
				if f < 2 or d.z < 1.0:
					continue
				st.off = maxf(st.off, maxf(absf(dr.x - at.x), absf(dr.y - at.y)))
				st.read += 1
				st.whole += int(dr.w >= 0.9)
				if drew.has(id):
					st.move = maxf(st.move, Vector2(dr.x, dr.y).distance_to(Vector2(drew[id].x, drew[id].y)))
			if f > 0:
				for id: int in now:
					var w0: float = drew[id].z if drew.has(id) else 0.0
					st.fade = maxf(st.fade, absf(drawn_now[id].z - w0))
				for id: int in drew:
					if not drawn_now.has(id):
						st.fade = maxf(st.fade, drew[id].z)
			was = now
			drew = drawn_now
	MapChart.clock_override = -1.0
	var whole := float(st.whole) / maxf(1.0, st.read)
	h._ok("the line is dotted (%d dots over 244 frames)" % st.seen, st.seen > 244 * 4)
	h._ok("each dot stays its own distance along its line, frame to frame (%.4f px off at most)" % st.place,
		st.place < 0.001)
	h._ok("and is drawn with all its light, however it sits on the blocks (%.4f off at most)" % st.light,
		st.light < 0.01)
	h._ok("whole on one block (90%% of its light or more) in %.0f%% of frames, crossing %.3f s (%.1f frames at 30 fps)"
		% [100.0 * whole, TitleRun.cross, TitleRun.cross * 30.0], whole >= 0.6)
	h._ok("never a block from where it is (%.3f px off at most on an axis)" % st.off, st.off <= 1.01)
	h._ok("and never jumps a block: %.3f px a frame at most (a block is 2)" % st.move, st.move < 1.5)
	h._ok("and comes or goes by fading: %.3f of a dot a frame at most" % st.fade, st.fade < 0.1)


## The two takes behind `-- titlehop=1|2` (Jon, Dec 16: "still tooo jittery"), over 61 frames:
## take 1's dots each stay at their place in the galaxy; take 2's marks hold, all stepping on a beat.
func _hop_takes(ls: LauncherScreen, marks: TitleRun) -> void:
	var t0 := 100.0 + TAU / (ChartSky.OMEGA * ls._sky.turn_speed) * 0.3
	TitleRun.hop_take = 1
	var off := 0.0
	var ids := {}
	for f in 61:
		MapChart.clock_override = t0 + f / 30.0
		var m := marks.drawn()
		for d: Vector4 in m.dots:
			var i := floori(d.w / 1000.0)
			var g := TitleRun.path[i - 1].lerp(TitleRun.path[i], float(int(d.w) % 1000) / marks.parts(i, 0.0))
			var want := marks.chart.sky_pxs(PackedVector2Array([g]))[0] + marks.chart.position.floor()
			off = maxf(off, want.distance_to(Vector2(d.x, d.y)))
			ids[int(d.w)] = true
	h._ok("take 1: %d dots, each where its place in the galaxy is (%.4f px off at most)" % [ids.size(), off],
		ids.size() > 20 and off < 0.001)
	TitleRun.hop_take = 2
	marks._held_beat = -1
	var was: Array = []
	var steps := 0
	var off_beat := 0
	for f in 61:
		MapChart.clock_override = t0 + f / 30.0
		var m := marks.drawn()
		var now: Array = [m.dots, m.stars, m.here]
		var on_beat := floori((t0 + f / 30.0) * TitleRun.beat) != floori((t0 + (f - 1) / 30.0) * TitleRun.beat)
		if f > 0 and str(now) != str(was):
			steps += 1
			off_beat += int(not on_beat)
		was = now
	MapChart.clock_override = -1.0
	TitleRun.hop_take = 0
	h._ok("take 2: the marks step %d times in 2 s at %d beats a second, %d of them off the beat" % [
		steps, int(TitleRun.beat), off_beat], steps >= 14 and off_beat == 0)
	h._ok("and the takes' switches are a player's, so the game still reads his own run",
		not TestRun.active_for(PackedStringArray(["titlehop=2", "titlebeat=4", "titlefix=5", "titleline=2"])))
	_glide_takes()


## The glide's takes (`-- titlefix=1|4|5`, Jon, Dec 16, on round 6's take 1: "WAAAY BETTER. Still a
## lil jitter"): 1's stamp for a system as the marks' canvas draws it; 4's and 5's dot and stamp at
## the screen's pixels, a clear pixel round each so their edges are lit by what they cover.
func _glide_takes() -> void:
	var st: Image = TitleGlide._stamp(TitleRun.STAR, TitleRun.DOT * 0.5).get_image()
	var even := true
	for y in 5:
		for x in 5:
			even = even and absf(st.get_pixel(x, y).a - st.get_pixel(4 - x, 4 - y).a) < 0.01
	h._ok("take 1: a system's stamp is lit whole in its middle and evenly round it (corner %.2f)" % st.get_pixel(0, 0).a,
		st.get_pixel(2, 2).a > 0.99 and even and st.get_pixel(0, 0).a < 0.05)
	var dot: Image = TitleGlide._soft_dot(2).get_image()
	var big: Image = TitleGlide._soft_stamp(ImageTexture.create_from_image(st), 2).get_image()
	var off := 0
	for y in dot.get_height():
		for x in dot.get_width():
			var rim := x == 0 or y == 0 or x == dot.get_width() - 1 or y == dot.get_height() - 1
			off += int(absf(dot.get_pixel(x, y).a - (0.0 if rim else 1.0)) > 0.01)
	for y in big.get_height():
		for x in big.get_width():
			var rim := x == 0 or y == 0 or x == big.get_width() - 1 or y == big.get_height() - 1
			var want := 0.0 if rim else st.get_pixel(floori((x - 1) / 4.0), floori((y - 1) / 4.0)).a
			off += int(absf(big.get_pixel(x, y).a - want) > 0.01)
	h._ok("takes 4 and 5: a dot is a block (4 px at 2x) and a stamp its 5x5 blocks, each with a clear pixel round it (%dx%d, %dx%d; %d px off)"
		% [dot.get_width(), dot.get_height(), big.get_width(), big.get_height(), off],
		dot.get_width() == 6 and big.get_width() == 22 and off == 0)
	# (the marks' canvas is premultiplied: its colour is added whatever its alpha, so only all four at 0 hide it)
	h._ok("takes 4 and 5: the game's own marks draw nothing under the glide; take 1 keeps round 6's tint",
		TitleRun.own_tint(true, 4) == Color(0, 0, 0, 0) and TitleRun.own_tint(true, 5) == Color(0, 0, 0, 0)
		and TitleRun.own_tint(true, 1) == Color(1, 1, 1, 0) and TitleRun.own_tint(false, 4) == Color.WHITE)
	_line_take()


## The line (`-- titleline=1|2`, Jon, Dec 16, on take 5: "make it a line like a constellation"): a piece's
## strip reaches a pixel past its ends and sides, its corners carrying how far each is from the nearer
## end (`title_line` lights a pixel by that and by how far across); a piece under 2 px has no middle;
## an end at a system stops further short, an end at a cut does not.
func _line_take() -> void:
	var tri := {"pts": PackedVector2Array(), "uvs": PackedVector2Array(), "idx": PackedInt32Array()}
	TitleGlide._strip(Vector2(100, 50), Vector2(110, 50), 2.0, tri)
	var pts: PackedVector2Array = tri.pts
	var uvs: PackedVector2Array = tri.uvs
	var ends := PackedFloat32Array()
	for i in range(0, uvs.size(), 2):
		ends.append(uvs[i].x)
	var long_ok: bool = pts.size() == 8 and (tri.idx as PackedInt32Array).size() == 18 \
		and ends == PackedFloat32Array([-1.0, 1.0, 1.0, -1.0]) and absf(uvs[0].y) == 2.0 \
		and pts[0].x == 99.0 and pts[7].x == 111.0 and absf(pts[0].y - 50.0) == 2.0
	var short := {"pts": PackedVector2Array(), "uvs": PackedVector2Array(), "idx": PackedInt32Array()}
	TitleGlide._strip(Vector2(0, 0), Vector2(0, 1.5), 1.0, short)
	var su: PackedVector2Array = short.uvs
	var short_ok: bool = su.size() == 6 and is_equal_approx(su[2].x, 0.75) and absf(su[0].y) == 1.5
	# (the game-pixel lines' strips reach further, to hold any pixel they light: `pad`)
	var wide := {"pts": PackedVector2Array(), "uvs": PackedVector2Array(), "idx": PackedInt32Array()}
	TitleGlide._strip(Vector2(100, 50), Vector2(130, 50), 6.0, wide, 4.0)
	var wp: PackedVector2Array = wide.pts
	short_ok = short_ok and wp.size() == 8 and wp[0] == Vector2(96, 43) and wp[7] == Vector2(134, 57)
	var sys := PackedVector2Array([Vector2(10, 10)])
	var trims: bool = TitleGlide._at_system(Vector2(10 + TitleRun.GAP, 10), sys) \
		and not TitleGlide._at_system(Vector2(10 + TitleRun.GAP + 2.0, 10), sys)
	h._ok("the line: a piece's strip a pixel past its ends and sides (further when asked), each corner how far from its nearer end (%s); a piece under 2 px has no middle; only an end at a system stops further short"
		% str(ends), long_ok and short_ok and trims)


func _start_of(m: Dictionary[String, Variant], id: int) -> Vector2:
	var ids: PackedInt32Array = m.ids
	for n in ids.size():
		if ids[n] == floori(id / 1000.0):
			return (m.starts as PackedVector2Array)[n]
	return Vector2.INF


## Where `TitleRun.cells` puts a dot at `at` (this control's px) crossing `x`: the light-weighted
## centre of its blocks (x, y), their light summed (z) and the share of it its biggest block holds (w).
func _drawn(marks: TitleRun, at: Vector2, w: float, x: Vector2) -> Vector4:
	var seg := PackedVector2Array()
	var cols := PackedColorArray()
	TitleRun.cells(at * 0.5 - marks._vo * 0.5, w, x, seg, cols)
	var sum := Vector2.ZERO
	var light := 0.0
	var most := 0.0
	for i in cols.size():
		var share := pow(cols[i].a / TitleRun.LINE.a, 1.0 / TitleRun.LIGHT)
		sum += Vector2(seg[i * 2].x + 0.5, seg[i * 2].y) * share
		light += share
		most = maxf(most, share)
	var p := (sum / maxf(light, 0.000001) + marks._vo * 0.5) * 2.0
	return Vector4(p.x, p.y, light, most / maxf(light, 0.000001))


## The blocks `dots` could light, as rects in this control's px: every block each overlaps (a soft
## crossing's; a sharp one lights some of them).
func _lit(marks: TitleRun, dots: Array[Vector4]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for d in dots:
		var seg := PackedVector2Array()
		var cols := PackedColorArray()
		TitleRun.cells(Vector2(d.x, d.y) * 0.5 - marks._vo * 0.5, d.z, Vector2.ONE, seg, cols)
		for i in cols.size():
			out.append(Rect2(Vector2(seg[i * 2].x, seg[i * 2].y - 0.5) * 2.0 + marks._vo, Vector2(2.0, 2.0)))
	return out


func _in(p: Vector2, rects: Array[Rect2]) -> bool:
	for r in rects:
		if r.has_point(p):
			return true
	return false


func _box(c: Vector2, r: float, rects: Array[Rect2]) -> bool:
	var b := Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
	for k in rects:
		if k.intersects(b):
			return true
	return false


func _no_run() -> void:
	print("-- no run")
	SaveGame.clear()
	var kinds: Array[int] = []
	var seeds_seen: Array[int] = []
	for n in 6:
		LauncherScreen._sky_kind = -1
		seed(5000 + n)
		await _spiral("launch %d" % (n + 1))
		kinds.append(Run.galaxy_kind)
		seeds_seen.append(Run.galaxy_seed)
	var differ := false
	for s in seeds_seen:
		differ = differ or s != seeds_seen[0]
	h._ok("each launch rolls its own spiral (kinds %s)" % [kinds], differ)
	var k0 := Run.galaxy_kind
	var s0 := Run.galaxy_seed
	await _title()
	h._ok("back on the title in the same launch, the same spiral", Run.galaxy_kind == k0 and Run.galaxy_seed == s0)


## The title with no run to show: a first-run spiral and no marks.
func _spiral(what: String) -> void:
	var ls := await _title()
	h._ok("%s: a spiral a first run can fly (%s)" % [what, GalaxyGen.type_name(Run.galaxy_kind)],
		Run.galaxy_kind in Ladder.kinds_of(0))
	h._ok("%s: no path and no marks" % what, TitleRun.path.is_empty() and ls._run_marks == null)


func _dead_run() -> void:
	print("-- a dead run")
	_fly(7322, 5)
	Run.die("The title test's death.")
	h._ok("death took the save", not SaveGame.has_save())
	await _spiral("dead")


func _won_run() -> void:
	print("-- a won run")
	_fly(7333, 5)
	Run.won = true
	SaveGame.save_core_won()
	h._ok("the won run's last save is on disk", SaveGame.has_save())
	await _spiral("won")
	Run.won = false


## Saves the title cannot show: each the spiral, and none stops the title.
func _bad_saves() -> void:
	print("-- saves it cannot read")
	_fly(7344, 6)
	var good := FileAccess.get_file_as_string(SaveGame.path)
	var d: Dictionary = JSON.parse_string(good)
	var cases: Dictionary[String, String] = {
		"text that is not a save": "this is not a save {",
		"a save cut off halfway": good.substr(0, good.length() / 2),
		"a save from version %d, older than this build reads" % (SaveGame.OLDEST_READ - 1):
			_with(d, "version", SaveGame.OLDEST_READ - 1),
		"a save from a newer build": _with(d, "version", SaveGame.VERSION + 1),
		"a save whose trail is not a list": _with(d, "trail", "12"),
		"a save whose map is not a list": _with(d, "map", 5),
		"a save with no trail": _with(d, "trail", []),
		"an empty file": "",
	}
	for what in cases:
		_write(cases[what])
		await _spiral(what)
	# a save this build still loads, from an older version: its run, as CONTINUE would load it
	_write(_with(d, "version", SaveGame.OLDEST_READ))
	var ls := await _title()
	h._ok("a save from version %d (still loaded) shows its run" % SaveGame.OLDEST_READ,
		TitleRun.path.size() > 2 and ls._run_marks != null)


func _with(d: Dictionary, key: String, v: Variant) -> String:
	var c := d.duplicate(true)
	c[key] = v
	return JSON.stringify(c)


func _write(text: String) -> void:
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## The title shown again, as after a quit, with Run's galaxy first set to a kind no spiral is.
func _title() -> LauncherScreen:
	Run.galaxy_kind = _not_spiral
	Router.show_launcher()
	await _tree.process_frame
	await _tree.process_frame
	return Router.current as LauncherScreen


## Tear down first, as `QuitTest._finish` does: a headless quit with a live Control tree reads as leaking.
func _finish() -> void:
	SaveGame.clear()
	if Router.current != null:
		var last := Router.current
		Router.current = null
		last.get_parent().remove_child(last)
		last.free()
	await _tree.process_frame
	print("")
	h.verdict("titleruntest")
	_tree.quit(h.code())
