extends "res://scripts/sim/NavFilm.gd"

## ONE's far galaxies (Jon, Dec 14: "real shaped galaxies that are believable... Not just grey specks"),
## `-- sheet=OneGalTest [seeds=4242,11,777]`. Headless: every colour `one_gal.gdshaderinc` draws in is a
## chart token, none grey. Windowed (`render.sh`, `style=one`), each seed's chart, the galaxies' pass alone
## against the sky: every pixel a token (nothing relit it), every galaxy its heart, and lone dots past the
## rims (the gas edges, Dec 16). Why: docs/why/OneStyle.md#far-galaxies, docs/why/OneStyle.md#gas-edges

const INC := "res://shaders/one_gal.gdshaderinc"
## the hearts' tokens: the bulge's cream and gold, the ball's peach
const HEARTS := ["#fff3d0", "#fbd27a", "#f1b583"]
## the fringe's tones past a rim (`ogHalo`): the arms' two darkest blues, the ball's violet
const FRINGE := ["#1d2a5c", "#2f4c91", "#50345a"]

var h := Harness.new()


static func _tokens() -> Array[Color]:
	var out: Array[Color] = []
	for ramp: Array in ChartPainted.RAMPS:
		for hx: String in ramp:
			out.append(Color(hx))
	return out


static func _near(c: Color, set: Array[Color], tol: float) -> bool:
	for t in set:
		if absf(c.r - t.r) <= tol and absf(c.g - t.g) <= tol and absf(c.b - t.b) <= tol:
			return true
	return false


## Every `vec3(...)` in the include's `const vec3 OG_` lines.
static func shader_colours() -> Array[Color]:
	var out: Array[Color] = []
	var re := RegEx.create_from_string("vec3\\(([0-9.]+), ([0-9.]+), ([0-9.]+)\\)")
	for line in FileAccess.get_file_as_string(INC).split("\n"):
		if not line.begins_with("const vec3 OG_"):
			continue
		for m in re.search_all(line):
			out.append(Color(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3))))
	return out


func _run() -> void:
	await get_tree().process_frame
	var cols := shader_colours()
	var toks := _tokens()
	var off: Array[String] = []
	var grey: Array[String] = []
	for c in cols:
		if not _near(c, toks, 1.5 / 255.0):
			off.append(c.to_html(false))
		# (a pale highlight may be near white; every other step keeps its hue, never the one light's slate)
		if c.v < 0.9 and c.s < 0.3:
			grey.append(c.to_html(false))
	h._ok("the galaxies' %d colours are all B's chart tokens (off: %s)" % [cols.size(), off], cols.size() >= 20 and off.is_empty())
	h._ok("none of them is a grey (%s)" % [grey], grey.is_empty())
	if DisplayServer.get_name() != "headless":
		await _drawn()
	h.verdict("onegaltest")
	get_tree().quit(h.code())


## Each seed's chart in ONE: the galaxies' pass shown, then hidden, the field's picture read both ways.
func _drawn() -> void:
	_dir = Harness.arg("out", "user://onegal")
	DirAccess.make_dir_recursive_absolute(_dir)
	Router.animate_in_harness = true
	Audio.taping = true
	DisplaySettings.render_style = DisplaySettings.ONE
	var toks := _tokens()
	var hearts: Array[Color] = []
	for hx: String in HEARTS:
		hearts.append(Color(hx))
	for s: String in Harness.arg("seeds", "4242,11,777").split(","):
		h.seed_run(int(s))
		Run.start_new_run(&"graevor", HullData.Weight.MEDIUM)
		StarchartScreen._primed_for = Run.galaxy_seed
		_quietly(Router.show_local)
		await _wait(2.0)
		await _depth_hop("SECTOR", "L_M_tab")
		await _depth_hop("STARCHART", "M_C_tab")
		await _wait(1.0)
		var sky: Variant = Router.field.get("_painted")
		if not h._ok("seed %s: the chart's field is ONE's painted sky" % s, sky is LocalSky and is_instance_valid(sky)):
			continue
		var deep: ShaderMaterial = (sky as LocalSky).deep_mat
		var twin: Variant = deep.get_meta(&"one_gal", null) if deep != null else null
		if not h._ok("seed %s: the galaxies have their own pass, after the one light" % s, twin is ShaderMaterial):
			continue
		var rect := _rect_of(sky as LocalSky, twin as ShaderMaterial)
		var rp := FieldZoom.repaint_of(deep)
		h._ok("seed %s: it is drawn after the one light" % s, rect != null and rp != null and rect.get_index() > rp.get_index())
		var with := await _picture(sky as LocalSky)
		rect.visible = false
		var without := await _picture(sky as LocalSky)
		rect.visible = true
		_judge(s, with, without, toks, hearts)


func _rect_of(sky: LocalSky, m: ShaderMaterial) -> ColorRect:
	for c in (sky.get("_scene") as Node).find_children("OneGalaxies", "ColorRect", true, false):
		if (c as ColorRect).material == m:
			return c as ColorRect
	return null


func _picture(sky: LocalSky) -> Image:
	var vp := sky.get("_scene") as SubViewport
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


## The pixels the pass changed: all tokens, and every galaxy (a patch of them) with a heart.
func _judge(s: String, with: Image, without: Image, toks: Array[Color], hearts: Array[Color]) -> void:
	var w := with.get_width()
	var ht := with.get_height()
	var mask := PackedByteArray()
	mask.resize(w * ht)
	var n := 0
	var off := 0
	for y in ht:
		for x in w:
			var a := with.get_pixel(x, y)
			if a.is_equal_approx(without.get_pixel(x, y)):
				continue
			mask[y * w + x] = 1
			n += 1
			if not _near(a, toks, 2.5 / 255.0):
				off += 1
	h._ok("seed %s: the pass draws galaxies (%d px)" % [s, n], n > 400)
	h._ok("seed %s: every galaxy pixel is drawn in its own token, nothing relit (%d of %d off)" % [s, off, n], off == 0)
	# (gas edges: past each rim its outer tone a step down, dithered ever sparser, so lone dots out in the sky)
	var fringe: Array[Color] = []
	for hx: String in FRINGE:
		fringe.append(Color(hx))
	var lone := 0
	for i in w * ht:
		if mask[i] == 0:
			continue
		var x := i % w
		var y := i / w
		var side := (x > 0 and mask[i - 1] == 1) or (x < w - 1 and mask[i + 1] == 1)
		if side or (y > 0 and mask[i - w] == 1) or (y < ht - 1 and mask[i + w] == 1):
			continue
		if _near(with.get_pixel(x, y), fringe, 2.5 / 255.0):
			lone += 1
	# (8-connected patches of 3 px or more; a patch with no heart is a lensed arc or a pair's tail, in the arms' blue)
	var seen := PackedByteArray()
	seen.resize(w * ht)
	var patches := 0
	var no_heart := 0
	for i in w * ht:
		if mask[i] == 0 or seen[i] == 1:
			continue
		var stack: Array[int] = [i]
		seen[i] = 1
		var size := 0
		var heart := false
		while not stack.is_empty():
			var k: int = stack.pop_back()
			size += 1
			if _near(with.get_pixel(k % w, k / w), hearts, 2.5 / 255.0):
				heart = true
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var xx: int = k % w + dx
					var yy: int = k / w + dy
					if xx < 0 or yy < 0 or xx >= w or yy >= ht:
						continue
					var j := yy * w + xx
					if mask[j] == 1 and seen[j] == 0:
						seen[j] = 1
						stack.append(j)
		if size >= 3:
			patches += 1
			if not heart:
				no_heart += 1
	h._ok("seed %s: every galaxy has its heart (%d patches, %d without: arcs and tails)" % [s, patches, no_heart],
		patches > 40 and no_heart <= patches / 10)
	# (Dec 16, seeds 4242, 11, 777: 2.6 to 3.4 a galaxy; the solid edges before it, 0.1 to 0.2)
	h._ok("seed %s: gas edges, a dithered fringe past the rims (%d lone dots, %d galaxies)" % [s, lone, patches],
		lone >= patches)
	with.save_png("%s/chart_%s.png" % [_dir, s])
