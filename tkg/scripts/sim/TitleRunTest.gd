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
		for b in _lit(marks, m):
			dots_under += int(_box(b.get_center(), 1.0, soft))
		cut += TitleRun.path.size() - (m.stars as PackedVector2Array).size() - (m.here as PackedVector2Array).size()
	MapChart.clock_override = -1.0
	h._ok("at 72 turns of the sky the path is drawn (%d marks)" % drawn, drawn > 72 * 4)
	h._ok("and no mark is under the wordmark or the menu (%d under)" % bad, bad == 0)
	h._ok("and no dot of a line lights a block under them (%d)" % dots_under, dots_under == 0)
	print("  (dots left out under them over the turn: %d)" % cut)


## The line's dots frame to frame at the title's own speed (Jon, Dec 16: "I love the dotted...
## but it jitters?"): each dot keeps its place along its line, is drawn where it truly is (its
## blocks' light centred on it, not snapped to one block), and comes and goes only by fading.
func _dots_ride(ls: LauncherScreen, marks: TitleRun) -> void:
	var keep := marks.keep_out()
	var turn := TAU / (ChartSky.OMEGA * ls._sky.turn_speed)
	var off_place := 0.0
	var off_drawn := 0.0
	var max_move := 0.0
	var max_fade := 0.0
	var light_off := 0.0
	var seen := 0
	for q in 4:
		var was: Dictionary[int, Vector3] = {}
		for f in 61:
			MapChart.clock_override = 100.0 + turn * q / 4.0 + f / 30.0
			var m := marks.marks(keep)
			var now: Dictionary[int, Vector3] = {}
			for d in TitleRun.dots(m):
				var id := int(d.w)
				var s := Vector2.INF
				for n in (m.ids as PackedInt32Array).size():
					if m.ids[n] == floori(id / 1000.0):
						s = m.starts[n]
				var at := Vector2(d.x, d.y)
				off_place = maxf(off_place, absf(s.distance_to(at) - (1.0 + TitleRun.DOT_EVERY * 2.0 * (id % 1000))))
				var drawn := _drawn(marks, at, d.z)
				off_drawn = maxf(off_drawn, Vector2(drawn.x, drawn.y).distance_to(at))
				light_off = maxf(light_off, absf(drawn.z - d.z))
				now[id] = Vector3(d.x, d.y, d.z)
				seen += 1
			if f > 0:
				for id: int in now:
					if was.has(id):
						max_move = maxf(max_move, Vector2(now[id].x, now[id].y).distance_to(Vector2(was[id].x, was[id].y)))
					max_fade = maxf(max_fade, absf(now[id].z - (was[id].z if was.has(id) else 0.0)))
				for id: int in was:
					if not now.has(id):
						max_fade = maxf(max_fade, was[id].z)
			was = now
	MapChart.clock_override = -1.0
	h._ok("the line is dotted (%d dots over 244 frames)" % seen, seen > 244 * 4)
	h._ok("each dot stays its own distance along its line, frame to frame (%.4f px off at most)" % off_place,
		off_place < 0.001)
	h._ok("each dot is drawn where it is, not on the block it falls in (%.4f px off at most)" % off_drawn,
		off_drawn < 0.01)
	h._ok("and with all its light, however it sits on the blocks (%.4f off at most)" % light_off, light_off < 0.01)
	h._ok("a dot moves %.3f px a frame at most (a block is 2)" % max_move, max_move < 0.5)
	h._ok("and comes or goes by fading: %.3f of a dot a frame at most" % max_fade, max_fade < 0.1)


## Where `TitleRun.cells` puts a dot at `at` (this control's px) and its light: the light-weighted
## centre of its blocks (x, y) and their light summed (z).
func _drawn(marks: TitleRun, at: Vector2, w: float) -> Vector3:
	var seg := PackedVector2Array()
	var cols := PackedColorArray()
	TitleRun.cells(at * 0.5 - marks._vo * 0.5, w, seg, cols)
	var sum := Vector2.ZERO
	var light := 0.0
	for i in cols.size():
		var share := pow(cols[i].a / TitleRun.LINE.a, 1.0 / TitleRun.LIGHT)
		var c := Vector2(seg[i * 2].x + 0.5, seg[i * 2].y)
		sum += c * share
		light += share
	var p := (sum / maxf(light, 0.000001) + marks._vo * 0.5) * 2.0
	return Vector3(p.x, p.y, light)


## The blocks the line's dots light in `m`, as rects in this control's px.
func _lit(marks: TitleRun, m: Dictionary[String, Variant]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for d in TitleRun.dots(m):
		var seg := PackedVector2Array()
		var cols := PackedColorArray()
		TitleRun.cells(Vector2(d.x, d.y) * 0.5 - marks._vo * 0.5, d.z, seg, cols)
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
