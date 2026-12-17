extends Node

## The title over every kind of save (Jon's picks, Dec 14): a live run puts its galaxy and path
## on the title, clear of the wordmark and the menu, its line a staircase of the sky's blocks riding
## with it and drawn at the screen's own pixels; no run, a dead or won run and a save that cannot be
## read each give a first-run spiral. Why: docs/why/TitleRun.md#what-ships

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
	_the_line()
	await _the_glide(ls, marks)


func _shown(marks: TitleRun) -> bool:
	for i in 600:
		if marks.visible:
			return true
		await _tree.process_frame
	return false


## Through a whole turn of the sky: no line, system or the ship's dot under the wordmark or the menu,
## the path drawn (so this is not passing on nothing), and every piece of it given to the line.
func _clear_of_menu(ls: LauncherScreen, marks: TitleRun) -> void:
	var keep := marks.keep_out()
	h._ok("the wordmark and the menu are both kept out", keep.size() == 2)
	# (the marks stop at CLEAR; half a pixel less is the test, so a cut's own end is not under)
	var hard: Array[Rect2] = []
	for r in keep:
		hard.append(r.grow(-0.5))
	var bad := 0
	var drawn := 0
	var cut := 0
	var given := true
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
		given = given and (m.lines as Array).size() <= TitleGlide.PIECES
		cut += TitleRun.path.size() - (m.stars as PackedVector2Array).size() - (m.here as PackedVector2Array).size()
	MapChart.clock_override = -1.0
	h._ok("at 72 turns of the sky the path is drawn (%d marks)" % drawn, drawn > 72 * 4)
	h._ok("and no mark is under the wordmark or the menu (%d under)" % bad, bad == 0)
	# (a block reaches a block to its piece's side and half a block past its end, half the band more, and
	# a pixel's width: half a game pixel in the shell's canvas, two in the title's own)
	var side := TitleGlide.CELL + TitleGlide.BAND * 0.5 + 2.0
	var end := TitleGlide.CELL * 0.5 + TitleGlide.BAND * 0.5 + 2.0
	h._ok("and the line's blocks reach %.1f px at most past its pieces, inside the %d px kept clear and its rectangles"
		% [side, int(TitleRun.CLEAR)], side <= TitleRun.CLEAR * 0.5 and side <= TitleGlide.PAD_SIDE and end <= TitleGlide.PAD_END)
	h._ok("every piece of every line fits the line shader's %d" % TitleGlide.PIECES, given)
	print("  (systems left out under them over the turn: %d)" % cut)


## The line (Jon, Dec 16, picked 6: "staircase in the sky's blocks"): each piece a rectangle round it
## that holds every block it lights; an end at a system stops further short, one at a cut does not; its
## grid's corner a block's middle on the middle of its two systems, so as the sky carries the line, the
## grid goes with it and the staircase does not crawl.
func _the_line() -> void:
	var pts := TitleGlide._quad(Vector2(100, 50), Vector2(130, 50), 7.0, 4.0)
	h._ok("a piece's rectangle reaches past its ends and sides; none for no length (%s)" % str(pts),
		pts == PackedVector2Array([Vector2(96, 43), Vector2(96, 57), Vector2(134, 43), Vector2(134, 57)])
		and TitleGlide._quad(Vector2(10, 10), Vector2(10, 10), 7.0, 4.0).is_empty())
	var a := Vector2(10, 10)
	var b := Vector2(50, 30)
	var u := (b - a).normalized()
	var cut := a.lerp(b, 0.6)
	var o := Vector2(100, 200)
	var m := {"at": PackedVector2Array([a, b]), "ids": PackedInt32Array([1, 1]),
		"lines": [PackedVector2Array([a + u * TitleRun.GAP, cut]), PackedVector2Array([cut + u * 3.0, b - u * TitleRun.GAP])]}
	var g := TitleGlide.line_pieces(m, o)
	var pc: PackedVector4Array = g.pieces
	var an: PackedVector4Array = g.anchors
	var clear := TitleRun.GAP + TitleGlide.LINE_CLEAR
	var trims := pc.size() == 2 \
		and Vector2(pc[0].x, pc[0].y).is_equal_approx(o + a + u * clear) and Vector2(pc[0].z, pc[0].w).is_equal_approx(o + cut) \
		and Vector2(pc[1].x, pc[1].y).is_equal_approx(o + cut + u * 3.0) and Vector2(pc[1].z, pc[1].w).is_equal_approx(o + b - u * clear)
	var mid := o + (a + b) * 0.5
	var grid := Vector2(an[0].x, an[0].y) + Vector2.ONE * TitleGlide.CELL * 0.5
	h._ok("an end at a system stops %.1f px short, one at a cut does not; the grid's corner a block's middle on the line's middle"
		% clear, trims and grid.is_equal_approx(mid) and an[1] == an[0])
	var sh := Vector2(0.3, 0.7)
	var moved := {"at": PackedVector2Array([a + sh, b + sh]), "ids": m.ids,
		"lines": [PackedVector2Array([a + sh + u * TitleRun.GAP, cut + sh])]}
	var g2 := TitleGlide.line_pieces(moved, o)
	var p2: PackedVector4Array = g2.pieces
	var a2: PackedVector4Array = g2.anchors
	var rel0 := Vector4(pc[0].x - an[0].x, pc[0].y - an[0].y, pc[0].z - an[0].x, pc[0].w - an[0].y)
	var rel1 := Vector4(p2[0].x - a2[0].x, p2[0].y - a2[0].y, p2[0].z - a2[0].x, p2[0].w - a2[0].y)
	h._ok("carried a fraction of a pixel, the line and its grid move together: the staircase is the same",
		rel0.is_equal_approx(rel1) and Vector2(a2[0].x, a2[0].y).is_equal_approx(Vector2(an[0].x, an[0].y) + sh))
	var sys := PackedVector2Array([Vector2(10, 10)])
	h._ok("an end counts as at a system within the gap only",
		TitleGlide._at_system(Vector2(10 + TitleRun.GAP, 10), sys) and not TitleGlide._at_system(Vector2(10 + TitleRun.GAP + 2.0, 10), sys))


## The glide (Jon, Dec 16, on round 7's take 5): the shell shows the glide's canvas over the title, the
## title's own marks drawing nothing under it (`TitleRun.own_tint`: the canvas is premultiplied, so all
## four at 0); a system's stamp lit whole in its middle and evenly round it, at 2x its 5x5 blocks with a
## clear pixel round them; nothing in it takes the pointer; with the settings open it gives way, and back.
func _the_glide(ls: LauncherScreen, marks: TitleRun) -> void:
	var st: Image = TitleGlide._stamp(TitleRun.STAR, TitleRun.DOT * 0.5).get_image()
	var even := true
	for y in 5:
		for x in 5:
			even = even and absf(st.get_pixel(x, y).a - st.get_pixel(4 - x, 4 - y).a) < 0.01
	var big: Image = TitleGlide._soft_stamp(ImageTexture.create_from_image(st), 2).get_image()
	var off := 0
	for y in big.get_height():
		for x in big.get_width():
			var rim := x == 0 or y == 0 or x == big.get_width() - 1 or y == big.get_height() - 1
			var want := 0.0 if rim else st.get_pixel(floori((x - 1) / 4.0), floori((y - 1) / 4.0)).a
			off += int(absf(big.get_pixel(x, y).a - want) > 0.01)
	h._ok("a system's stamp is lit whole in its middle and evenly round it; at 2x its blocks with a clear pixel round (%dx%d, %d px off)"
		% [big.get_width(), big.get_height(), off], st.get_pixel(2, 2).a > 0.99 and even and st.get_pixel(0, 0).a < 0.05
		and big.get_width() == 22 and off == 0)
	h._ok("under the glide the title's own marks draw nothing; without it, all of them",
		TitleRun.own_tint(true) == Color(0, 0, 0, 0) and TitleRun.own_tint(false) == Color.WHITE)
	var gl := marks._glide
	var shown := false
	if gl != null:
		shown = await _until(func() -> bool: return gl.on and GameShell.covered() and marks.self_modulate == Color(0, 0, 0, 0))
	if not h._ok("the shell shows the glide's canvas over the title", shown):
		return
	h._ok("its line drawn with the title's line shader", (gl._line.material as ShaderMaterial).shader.resource_path
		== "res://shaders/title_line.gdshader")
	# (headless, the tag layer finds what is under the pointer by walking every canvas: LaunchTierTest's tag)
	var hit := TagLayer.under(_tree.root, Vector2(GameShell.BASE) * 0.5)
	h._ok("nothing in the glide's canvas takes the pointer (%s under the middle)" % (hit.name if hit != null else "nothing"),
		hit == null or not gl._vp.is_ancestor_of(hit))
	ls._open_settings()
	var gave := await _until(func() -> bool: return not gl.on and not GameShell.covered() and marks.self_modulate == Color.WHITE)
	h._ok("with the settings open it gives way: the title's own canvas shows, its line drawn as the glide's",
		gave and (marks._line.material as ShaderMaterial).shader == (gl._line.material as ShaderMaterial).shader)
	ls.close_settings(false)
	var back := await _until(func() -> bool: return gl.on and GameShell.covered())
	h._ok("and comes back when they close", back)


## Waits up to 60 frames for `ok` to hold.
func _until(ok: Callable) -> bool:
	for i in 60:
		if bool(ok.call()):
			return true
		await _tree.process_frame
	return false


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
