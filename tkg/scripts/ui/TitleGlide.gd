class_name TitleGlide
extends Node
## The title's marks at the screen's own pixels (`-- titlefix=1|4|5`): the game's frame drawn k times
## over in a canvas the screen's size, the marks over it each where it is to the screen pixel, and the
## shell shows the canvas in the game's place (`GameShell.cover`). 4 and 5 light the marks' edge
## pixels by how much they cover; 5 glides the sky's sparkles too; `titleline=` draws a solid line in
## place of the dots. Why: docs/why/TitleRun.md#round-seven, docs/why/TitleRun.md#round-eight

var marks: TitleRun = null
## Whether the shell shows the canvas now.
var on := false
var _vp: SubViewport = null
var _back: TextureRect = null
var _paint: Node2D = null
var _k := 0
## A system's dot and the ship's, as the marks' canvas draws them on a block's middle (take 1's).
var _stamps: Array[ImageTexture] = []
## Takes 4 and 5: a line dot, a system's and the ship's at k, a clear pixel round each.
var _soft: Array[ImageTexture] = []
## Take 5: the sky's sparkles drawn again, their own blocks covered, then each where it truly sits.
var _glide_stars: Array[ChartSky.MeshDraw] = []
var _uniforms := PackedStringArray()
## Whether take 5's passes are made: 0 not yet (the sky builds its own late), 1 made, -1 none to make.
var _stars_made := 0
## `-- titleline=1|2`: the line's strips (`title_line`), under the marks, and its width in screen px;
## 3 to 6 draw it in game pixels (`title_line_px`), 6 in blocks of 2.
var _line: Node2D = null
var _line_w := 1.0
## The most pieces the game-pixel line draws (its shader's arrays), and how near a row's edge take 5
## hands its pixel over to the next row, game px.
const PX_PIECES := 96
const PX_BAND := 0.2
var _px_pieces := PackedVector4Array()
var _px_anchors := PackedVector4Array()
## A part-lit pixel of the line lifted to 1 / this (`title_line`'s `gam`): over the sky under the line
## (sRGB 13 to 45) 1.8 holds its light within 8% from on a pixel to between two; unlifted, a 1 px
## line's swings by half. (the proof harness films others: `TitleRunShot linegam=<g>`)
const LINE_GAM := 1.8
static var line_gam := LINE_GAM
## How much further than the dots' gap the line stops short of a system, px: so the stars stand clear.
const LINE_CLEAR := 1.5
## This frame's marks: what was drawn, where the marks sat, their fade. The canvas holds the game's
## frame of the same moment (the proof harness measured it), so these go over it as they are.
var _now: Dictionary = {}

func _process(_delta: float) -> void:
	var want := marks != null and marks.is_visible_in_tree() and GameShell.instance != null \
		and not (marks.covered.is_valid() and bool(marks.covered.call()))
	if want:
		_build()
		if TitleRun.fix() == 5 and _stars_made == 0:
			_build_stars(GameShell.instance)
	if want != on:
		on = want
		_now = {}
		GameShell.cover(_vp.get_texture() if on else null)
	if not on:
		return
	var fade := 1.0
	var n: Node = marks
	while n is CanvasItem:
		fade *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	_now = {"m": marks.drawn(), "at": marks.get_global_transform_with_canvas().origin, "a": fade}
	_paint.queue_redraw()
	if _line != null:
		_line.queue_redraw()

func _exit_tree() -> void:
	if on:
		GameShell.cover(null)
		on = false
	if RenderingServer.frame_pre_draw.is_connected(_mirror):
		RenderingServer.frame_pre_draw.disconnect(_mirror)
	if _vp != null:
		_vp.queue_free()

func texture() -> Texture2D:
	return _vp.get_texture() if on else null

func viewport() -> SubViewport:
	return _vp if on else null

## The canvas at the shell's whole-number size (`GameShell._fit`'s k), outside the game's frame so
## it never draws itself.
func _build() -> void:
	var gs := GameShell.instance
	var win := gs.get_viewport_rect().size
	var k := maxi(1, floori(minf(win.x / float(GameShell.BASE.x), win.y / float(GameShell.BASE.y))))
	if _vp != null and k == _k:
		return
	_k = k
	if _vp == null:
		_vp = SubViewport.new()
		_vp.disable_3d = true
		_vp.transparent_bg = false
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		gs.add_child(_vp)
		_back = TextureRect.new()
		_back.texture = gs.view.get_texture()
		_back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_back.stretch_mode = TextureRect.STRETCH_SCALE
		_back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_vp.add_child(_back)
		_paint = Node2D.new()
		_paint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if TitleRun.fix() == 1 \
			else CanvasItem.TEXTURE_FILTER_LINEAR
		_paint.draw.connect(_draw_marks)
		if TitleRun.line() > 0 and TitleRun.fix() != 1:
			_line = Node2D.new()
			var lm := ShaderMaterial.new()
			lm.shader = preload("res://shaders/title_line_px.gdshader") if TitleRun.line() >= 3 \
				else preload("res://shaders/title_line.gdshader")
			_line.material = lm
			_line.draw.connect(_draw_line)
			_vp.add_child(_line)
		_vp.add_child(_paint)
		_stamps = [_stamp(TitleRun.STAR, TitleRun.DOT * 0.5), _stamp(TitleRun.HERE, (TitleRun.DOT + 1.0) * 0.5)]
	_soft = [_soft_dot(k), _soft_stamp(_stamps[0], k), _soft_stamp(_stamps[1], k)]
	if _line != null:
		_line_w = 1.0 if TitleRun.line() == 1 else float(k)
		var lm := _line.material as ShaderMaterial
		lm.set_shader_parameter("width", _line_w)
		lm.set_shader_parameter("gam", line_gam)
		lm.set_shader_parameter("look", TitleRun.line())
		lm.set_shader_parameter("k", float(k))
		lm.set_shader_parameter("band", PX_BAND)
		lm.set_shader_parameter("cell", _px_cell())
	_vp.size = GameShell.BASE * k
	_back.size = Vector2(_vp.size)
	if on:
		GameShell.cover(_vp.get_texture())

## Take 5's two passes of the sky's own sparkles (`chart_b_stars`'s `glide`; none where the sky's
## sparkles are another shader's), under the marks and set as the sky's own each frame (`_mirror`).
func _build_stars(gs: GameShell) -> void:
	if not _glide_stars.is_empty():
		return
	var sky: ChartSky = marks.chart.chart_sky() if marks.chart != null else null
	var own := sky.sparkles() if sky != null else null
	if own == null or not (own.material is ShaderMaterial):
		return
	var sh := (own.material as ShaderMaterial).shader
	var names := PackedStringArray()
	for u: Dictionary in sh.get_shader_uniform_list():
		names.append(String(u.name))
	_stars_made = 1 if "glide" in names else -1
	if _stars_made < 0:
		return
	for u in names:
		if not u.begins_with("glide"):
			_uniforms.append(u)
	for pass_no in [1, 2]:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("glide", pass_no)
		m.set_shader_parameter("glide_frame", gs.view.get_texture())
		var md := ChartSky.MeshDraw.new()
		md.material = m
		md.mesh = own.mesh
		_vp.add_child(md)
		_vp.move_child(md, (_line if _line != null else _paint).get_index())
		_glide_stars.append(md)
	RenderingServer.frame_pre_draw.connect(_mirror)

## Just before the frame is drawn, after the sky's own late push: its sparkles' settings, its
## picture, and where its blocks sit in the canvas.
func _mirror() -> void:
	var sky: ChartSky = marks.chart.chart_sky() if marks != null and is_instance_valid(marks) else null
	if sky == null or sky.sparkles() == null:
		return
	var own := sky.sparkles().material as ShaderMaterial
	# (the sky is drawn at a half pixel; its blocks start where that rounds up, measured)
	var org := (sky.get_global_transform_with_canvas().origin + sky.blocks_origin() + Vector2(0.5, 0.5)).floor()
	var keep := PackedVector4Array()
	keep.resize(4)
	var keep_out := marks.keep_out()
	for i in mini(keep_out.size(), 4):
		var r: Rect2 = keep_out[i]
		r.position += marks.get_global_transform_with_canvas().origin
		keep[i] = Vector4(r.position.x, r.position.y, r.size.x, r.size.y)
	for md in _glide_stars:
		var m := md.material as ShaderMaterial
		for u in _uniforms:
			m.set_shader_parameter(u, own.get_shader_parameter(u))
		m.set_shader_parameter("glide_org", org)
		m.set_shader_parameter("glide_keep", keep)
		md.mesh = sky.sparkles().mesh
		md.position = org * float(_k)
		md.scale = Vector2(2.0, 2.0) * float(_k)

## Each dot a block (2 game px) square on the screen's pixels, each system and the ship its stamp:
## take 1 on whole screen pixels, takes 4 and 5 where they are, their edges lit by what they cover.
func _draw_marks() -> void:
	if _now.is_empty():
		return
	var q := _now
	var m: Dictionary = q.m
	var o: Vector2 = q.at
	var k := float(_k)
	var hard := TitleRun.fix() == 1
	for d: Vector4 in ([] if _line != null else m.dots):
		var c := TitleRun.LINE
		c.a *= pow(d.z, TitleRun.LIGHT) * float(q.a)
		var at := (o + Vector2(d.x, d.y)) * k
		if hard:
			_paint.draw_rect(Rect2((at - Vector2(k, k)).round(), Vector2(k, k) * 2.0), c)
		else:
			_paint.draw_texture_rect(_soft[0], Rect2(at - Vector2(k + 1.0, k + 1.0), Vector2(k, k) * 2.0 + Vector2(2, 2)),
				false, c)
	var fade := Color(1.0, 1.0, 1.0, float(q.a))
	for i in 2:
		for p: Vector2 in (m.stars if i == 0 else m.here):
			var at := (o + p) * k
			if hard:
				_paint.draw_texture_rect(_stamps[i], Rect2((at - Vector2(k, k) * 5.0).round(), Vector2(k, k) * 10.0),
					false, fade)
			else:
				_paint.draw_texture_rect(_soft[i + 1], Rect2(at - Vector2(k * 5.0 + 1.0, k * 5.0 + 1.0),
					Vector2(k, k) * 10.0 + Vector2(2, 2)), false, fade)

## The line (`-- titleline=1|2`): each piece of each line one strip `_line_w` wide, padded a pixel all
## round, its corners carrying how far each is from the piece's nearer end and from its middle, so
## `title_line` lights each pixel by how much the line covers it. One call for every line.
func _draw_line() -> void:
	if _now.is_empty():
		return
	if TitleRun.line() >= 3:
		_draw_px_line()
		return
	var m: Dictionary = _now.m
	var o: Vector2 = _now.at
	var k := float(_k)
	var c := TitleRun.LINE
	c.a *= float(_now.a)
	var tri := {"pts": PackedVector2Array(), "uvs": PackedVector2Array(), "idx": PackedInt32Array()}
	var sys: PackedVector2Array = m.at
	for sp: PackedVector2Array in m.lines:
		var p0 := sp[0]
		var p1 := sp[1]
		var d := (p1 - p0).normalized()
		# (an end at a system, not at a cut, stops further short)
		if _at_system(p0, sys):
			p0 += d * LINE_CLEAR
		if _at_system(p1, sys):
			p1 -= d * LINE_CLEAR
		if (p1 - p0).dot(d) > 0.0:
			_strip((o + p0) * k, (o + p1) * k, _line_w, tri)
	var idx: PackedInt32Array = tri.idx
	if not idx.is_empty():
		var cols := PackedColorArray()
		cols.resize((tri.pts as PackedVector2Array).size())
		cols.fill(c)
		RenderingServer.canvas_item_add_triangle_array(_line.get_canvas_item(), idx, tri.pts, cols, tri.uvs)

## The line in game pixels (`-- titleline=3|4|5|6`, `title_line_px`): each piece a strip wide enough for
## any game pixel it lights, its corners carrying where they are in game px, its piece's number in the
## colour's alpha; the pieces' ends (and, for 5, each whole line's middle) go to the shader.
func _draw_px_line() -> void:
	var m: Dictionary = _now.m
	var o: Vector2 = _now.at
	var k := float(_k)
	var lm := _line.material as ShaderMaterial
	var c := TitleRun.LINE
	c.a *= float(_now.a)
	lm.set_shader_parameter("line_col", c)
	_px_pieces.resize(PX_PIECES)
	_px_anchors.resize(PX_PIECES)
	var tri := {"pts": PackedVector2Array(), "uvs": PackedVector2Array(), "idx": PackedInt32Array()}
	var cols := PackedColorArray()
	var sys: PackedVector2Array = m.at
	var lines: Array = m.lines
	var ids: PackedInt32Array = m.ids
	var cell := _px_cell()
	# (6's blocks reach half a block past an end, half a pixel more than 5's: the gap kept as 5's)
	var clear := LINE_CLEAR + (cell - 1.0) * 0.5
	var n := 0
	for j in lines.size():
		var sp: PackedVector2Array = lines[j]
		var p0 := sp[0]
		var p1 := sp[1]
		var d := (p1 - p0).normalized()
		if _at_system(p0, sys):
			p0 += d * clear
		if _at_system(p1, sys):
			p1 -= d * clear
		if (p1 - p0).dot(d) <= 0.0 or n >= PX_PIECES:
			continue
		var g0 := o + p0
		var g1 := o + p1
		# (5's grid: the line through a pixel's middle at its middle, so a flat line is one row there)
		var mid := o + (sys[ids[j] - 1] + sys[ids[j]]) * 0.5 - Vector2(0.5, 0.5) * cell
		_px_pieces[n] = Vector4(g0.x, g0.y, g1.x, g1.y)
		_px_anchors[n] = Vector4(mid.x, mid.y, 0.0, 0.0)
		var first := (tri.pts as PackedVector2Array).size()
		_strip(g0 * k, g1 * k, 3.0 * cell * k, tri, 2.0 * cell * k)
		var pts: PackedVector2Array = tri.pts
		var uvs: PackedVector2Array = tri.uvs
		for v in range(first, pts.size()):
			uvs[v] = pts[v] / k
			cols.append(Color(1.0, 1.0, 1.0, n / 255.0))
		tri.uvs = uvs
		n += 1
	lm.set_shader_parameter("pieces", _px_pieces)
	lm.set_shader_parameter("anchors", _px_anchors)
	var idx: PackedInt32Array = tri.idx
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(_line.get_canvas_item(), idx, tri.pts, cols, tri.uvs)

## The game-pixel line's pixel size, game px: 6 draws 5 in the sky's 2 px blocks.
static func _px_cell() -> float:
	return 2.0 if TitleRun.line() == 6 else 1.0

## One piece from a to b (screen px), `w` wide, into `tri`'s triangles: across it, `pad` px past each
## side; along it, past each end `pad`, the end's own `pad`, then the middle (none under 2 `pad`). Each
## corner carries how far it is from the nearer end and from the middle (`title_line`'s UV).
static func _strip(a: Vector2, b: Vector2, w: float, tri: Dictionary, pad := 1.0) -> void:
	var ln := a.distance_to(b)
	if ln <= 0.0:
		return
	var pts: PackedVector2Array = tri.pts
	var uvs: PackedVector2Array = tri.uvs
	var idx: PackedInt32Array = tri.idx
	var u := (b - a) / ln
	var n := Vector2(-u.y, u.x)
	var hw := w * 0.5 + pad
	var cuts := PackedFloat32Array([-pad, ln * 0.5, ln + pad]) if ln < 2.0 * pad \
		else PackedFloat32Array([-pad, pad, ln - pad, ln + pad])
	var first := pts.size()
	for s in cuts:
		for t in [-hw, hw]:
			pts.append(a + u * s + n * t)
			uvs.append(Vector2(minf(s, ln - s), t))
	for i in cuts.size() - 1:
		var v := first + i * 2
		idx.append_array(PackedInt32Array([v, v + 1, v + 3, v, v + 3, v + 2]))
	tri.pts = pts
	tri.uvs = uvs
	tri.idx = idx

static func _at_system(p: Vector2, sys: PackedVector2Array) -> bool:
	for q in sys:
		if p.distance_squared_to(q) <= (TitleRun.GAP + 0.01) * (TitleRun.GAP + 0.01):
			return true
	return false

## A dot of `r` blocks round the middle of 5x5 blocks, each block lit by how much of it the dot covers
## (its edge eased over a block, as the marks' canvas draws a circle).
static func _stamp(col: Color, r: float) -> ImageTexture:
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	for by in 5:
		for bx in 5:
			var cov := 0.0
			for sy in 8:
				for sx in 8:
					var d := Vector2(bx + (sx + 0.5) / 8.0, by + (sy + 0.5) / 8.0).distance_to(Vector2(2.5, 2.5))
					cov += clampf(r + 0.5 - d, 0.0, 1.0)
			img.set_pixel(bx, by, Color(col.r, col.g, col.b, cov / 64.0))
	return ImageTexture.create_from_image(img)

## A line dot at k: a block (2k px) of white with a clear pixel round it, so that drawn at a fraction
## of a pixel and filtered, its edge pixels are lit by how much of them it covers.
static func _soft_dot(k: int) -> ImageTexture:
	var img := Image.create(2 * k + 2, 2 * k + 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	img.fill_rect(Rect2i(1, 1, 2 * k, 2 * k), Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(img)

## A stamp (5x5 blocks) at k, each block 2k px, with a clear pixel round it.
static func _soft_stamp(st: ImageTexture, k: int) -> ImageTexture:
	var src := st.get_image()
	var img := Image.create(10 * k + 2, 10 * k + 2, false, Image.FORMAT_RGBA8)
	var c0 := src.get_pixel(2, 2)
	img.fill(Color(c0.r, c0.g, c0.b, 0.0))
	for by in 5:
		for bx in 5:
			img.fill_rect(Rect2i(1 + bx * 2 * k, 1 + by * 2 * k, 2 * k, 2 * k), src.get_pixel(bx, by))
	return ImageTexture.create_from_image(img)
