class_name TitleGlide
extends Node
## The title's marks at the screen's own pixels: the game's frame drawn k times over in a canvas the
## screen's size, the sky's sparkles and the marks over it each where it truly is, their edge pixels lit
## by how much they cover, and the shell shows the canvas in the game's place (`GameShell.cover`).
## The line is a staircase of the sky's 2 px blocks that rides with it (`put_line`).
## Why: docs/why/TitleRun.md#the-glide, docs/why/TitleRun.md#the-line

var marks: TitleRun = null
## Whether the shell shows the canvas now.
var on := false
var _vp: SubViewport = null
var _back: TextureRect = null
var _paint: Node2D = null
var _k := 0
## A system's dot and the ship's at k: 5x5 blocks, a clear pixel round them.
var _soft: Array[ImageTexture] = []
## The sky's sparkles drawn again, their own blocks covered, then each where it truly sits.
var _glide_stars: Array[ChartSky.MeshDraw] = []
var _uniforms := PackedStringArray()
## Whether the sparkles' passes are made: 0 not yet (the sky builds its own late), 1 made, -1 none to make.
var _stars_made := 0
## The line (`title_line`), under the marks.
var _line: Node2D = null
## The line's blocks, game px: the sky's.
const CELL := 2.0
## The most pieces the line draws (its shader's arrays), and how near a row's edge the line hands its
## block over to the next row, game px.
const PIECES := 96
const BAND := 0.2
## How far a piece's rectangle reaches past its sides and its ends, game px: past any block it lights.
const PAD_SIDE := 7.0
const PAD_END := 4.0
## A part-lit pixel of the line lifted to 1 / this: the canvas blends in sRGB, where two half-lit pixels
## show less light than one whole one, so a block between pixels would dim.
const LINE_GAM := 1.8
## How much further than the marks' gap the line stops short of a system, game px, so the stars stand
## clear: 1.5, and half a pixel more as a block reaches half a block past the line's end.
const LINE_CLEAR := 2.0
## This frame's marks: what was drawn, where the marks sat, their fade. The canvas holds the game's
## frame of the same moment (the proof harness measured it), so these go over it as they are.
var _now: Dictionary = {}

func _process(_delta: float) -> void:
	var want := marks != null and marks.is_visible_in_tree() and GameShell.instance != null \
		and not (marks.covered.is_valid() and bool(marks.covered.call()))
	if want:
		_build()
		if _stars_made == 0:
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
		# (a picture of the game, never a thing to point at: headless, `TagLayer.under` walks every canvas)
		_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vp.add_child(_back)
		_paint = Node2D.new()
		_paint.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_paint.draw.connect(_draw_marks)
		_line = Node2D.new()
		_line.material = line_material()
		_line.draw.connect(_draw_line)
		_vp.add_child(_line)
		_vp.add_child(_paint)
	_soft = [_soft_stamp(_stamp(TitleRun.STAR, TitleRun.DOT * 0.5), k),
		_soft_stamp(_stamp(TitleRun.HERE, (TitleRun.DOT + 1.0) * 0.5), k)]
	_vp.size = GameShell.BASE * k
	_back.size = Vector2(_vp.size)
	if on:
		GameShell.cover(_vp.get_texture())

## Two passes of the sky's own sparkles (`chart_b_stars`'s `glide`; none where the sky's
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
		_vp.move_child(md, _line.get_index())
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

## Each system and the ship its stamp, where it is, its edge pixels lit by what they cover.
func _draw_marks() -> void:
	if _now.is_empty():
		return
	var m: Dictionary = _now.m
	var o: Vector2 = _now.at
	var k := float(_k)
	var fade := Color(1.0, 1.0, 1.0, float(_now.a))
	for i in 2:
		for p: Vector2 in (m.stars if i == 0 else m.here):
			var at := (o + p) * k
			_paint.draw_texture_rect(_soft[i], Rect2(at - Vector2(k * 5.0 + 1.0, k * 5.0 + 1.0),
				Vector2(k, k) * 10.0 + Vector2(2, 2)), false, fade)

func _draw_line() -> void:
	if not _now.is_empty():
		put_line(_line, _now.m, _now.at, float(_k), float(_now.a))

## The line's material (`title_line`); `put_line` sets the rest each frame.
static func line_material() -> ShaderMaterial:
	var lm := ShaderMaterial.new()
	lm.shader = preload("res://shaders/title_line.gdshader")
	lm.set_shader_parameter("gam", LINE_GAM)
	lm.set_shader_parameter("band", BAND)
	lm.set_shader_parameter("cell", CELL)
	return lm

## The line of `m` (from `TitleRun.marks`) into `item`'s canvas, a point p drawn at (o + p) * k, in one
## call: each piece a rectangle round it wide enough for any block it lights, carrying where each corner
## is in game px and the piece's number in its colour's alpha. Why: docs/why/TitleRun.md#the-line
static func put_line(item: Node2D, m: Dictionary, o: Vector2, k: float, fade: float) -> void:
	var g := line_pieces(m, o)
	var pieces: PackedVector4Array = g.pieces
	var pts := PackedVector2Array()
	var idx := PackedInt32Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for n in pieces.size():
		var pc := pieces[n]
		var q := _quad(Vector2(pc.x, pc.y) * k, Vector2(pc.z, pc.w) * k, PAD_SIDE * k, PAD_END * k)
		if q.is_empty():
			continue
		var v := pts.size()
		pts.append_array(q)
		idx.append_array(PackedInt32Array([v, v + 1, v + 3, v, v + 3, v + 2]))
		for p in q:
			uvs.append(p / k)
			cols.append(Color(1.0, 1.0, 1.0, n / 255.0))
	var lm := item.material as ShaderMaterial
	var c := TitleRun.LINE
	c.a *= fade
	lm.set_shader_parameter("line_col", c)
	lm.set_shader_parameter("k", k)
	pieces.resize(PIECES)
	var anchors: PackedVector4Array = g.anchors
	anchors.resize(PIECES)
	lm.set_shader_parameter("pieces", pieces)
	lm.set_shader_parameter("anchors", anchors)
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), idx, pts, cols, uvs)

## Each piece of `m`'s lines (its ends, game px at o + p; an end at a system stopped `LINE_CLEAR`
## short, one at a cut not) and the corner of its grid: a block's middle on the middle of the line's
## two systems, so the staircase rides with the line. At most `PIECES`.
static func line_pieces(m: Dictionary, o: Vector2) -> Dictionary[String, PackedVector4Array]:
	var pieces := PackedVector4Array()
	var anchors := PackedVector4Array()
	var sys: PackedVector2Array = m.at
	var ids: PackedInt32Array = m.ids
	var lines: Array = m.lines
	for j in lines.size():
		var sp: PackedVector2Array = lines[j]
		var p0 := sp[0]
		var p1 := sp[1]
		var d := (p1 - p0).normalized()
		if _at_system(p0, sys):
			p0 += d * LINE_CLEAR
		if _at_system(p1, sys):
			p1 -= d * LINE_CLEAR
		if (p1 - p0).dot(d) <= 0.0 or pieces.size() >= PIECES:
			continue
		var mid := o + (sys[ids[j] - 1] + sys[ids[j]]) * 0.5 - Vector2(0.5, 0.5) * CELL
		pieces.append(Vector4(o.x + p0.x, o.y + p0.y, o.x + p1.x, o.y + p1.y))
		anchors.append(Vector4(mid.x, mid.y, 0.0, 0.0))
	var out: Dictionary[String, PackedVector4Array] = {"pieces": pieces, "anchors": anchors}
	return out

## The corners of a rectangle round a to b, `side` past each side and `end` past each end, as two
## triangles (0 1 3, 0 3 2); none for no length.
static func _quad(a: Vector2, b: Vector2, side: float, end: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var ln := a.distance_to(b)
	if ln <= 0.0:
		return out
	var u := (b - a) / ln
	var n := Vector2(-u.y, u.x)
	for s in [-end, ln + end]:
		for t in [-side, side]:
			out.append(a + u * s + n * t)
	return out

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
