class_name TitleRun
extends Control
## The title's saved run (Jon, Dec 14): its own galaxy turning, and the systems it flew joined
## in flight order, drawn as soft blocks. With no live run the title is a new spiral instead.
## Why: docs/why/TitleRun.md#what-ships

## The marks keep this far off the wordmark and the menu, px.
const CLEAR := 12.0
## A gap at each end of a line, so a star sits clear of its lines.
const GAP := 4.0
## The marks' sizes in screen px, set so each weighs on screen what a hard 1 px line and dot would.
const LINE_W := 1.0
const LINE := Color(0.76, 0.82, 0.89, 0.28)
const DOT := 2.6
const STAR := Color(0.66, 0.77, 0.9, 1.0)
const HERE := Color(1.0, 1.0, 1.0, 1.0)

## The line's look in takes (Jon, Dec 16: "Could the line be more pixelated?"), behind
## `-- titleline=1|2|3`: 1 hard 1 px, 2 hard 2 px blocks, 3 dotted blocks; 0 is today's soft
## line. The same line in the same place each frame. Why: docs/why/TitleRun.md#pixel-line-takes
static var line_take := -1
const LINE_HARD := Color(0.76, 0.82, 0.89, 0.7)
const LINE_BLOCK := Color(0.76, 0.82, 0.89, 0.36)
const LINE_DOTS := Color(0.76, 0.82, 0.89, 0.6)
## Take 3: a block on, then this many blocks off.
const DOT_EVERY := 3

static func line_look() -> int:
	if line_take < 0:
		line_take = 0
		for a in OS.get_cmdline_user_args():
			var s := String(a)
			if s.begins_with("titleline=") and int(s.substr(10)) in [1, 2, 3]:
				line_take = int(s.substr(10))
	return line_take

## The saved run's systems in flight order, and where its ship is (galaxy units); empty with no run.
static var path := PackedVector2Array()
static var here := Vector2.ZERO

## The saved run's galaxy into `Run` (as the title's own roll is) and its trail into `path`;
## false with no live run, so the title rolls its spiral. The save is only read.
static func pick() -> bool:
	path = PackedVector2Array()
	here = Vector2.ZERO
	return _flown(SaveGame.peek())

## False with no save, a damaged or unreadable one, or the won run's last save
## (`SaveGame.save_core_won`); a dead run has none.
static func _flown(d: Dictionary[String, Variant]) -> bool:
	if d.is_empty() or bool(d.get("core_won", false)):
		return false
	var mv: Variant = d.get("map", [])
	var tv: Variant = d.get("trail", [])
	if typeof(mv) != TYPE_ARRAY or typeof(tv) != TYPE_ARRAY:
		return false
	var map: Array = mv
	for i: Variant in (tv as Array):
		path.append(_gal(map, int(i)))
	if path.is_empty():
		return false
	var at := int(d.get("at", -1))
	here = _gal(map, at) if at >= 0 and at < map.size() else path[path.size() - 1]
	var kind := clampi(int(d.get("galaxy_kind", 0)), 0, GalaxyGen.count() - 1)
	var g := {}
	var saved := SaveGame.galaxy_of(kind, d.get("galaxy", {}))
	for k: StringName in saved:
		g[k] = saved[k]
	Run.galaxy_kind = kind
	Run.galaxy = g.duplicate(true)
	Run.galaxy_seed = int(d.get("galaxy_seed", 0))
	Run.galaxy_spin = float(d.get("galaxy_spin", 0.0))
	return true

static func _gal(map: Array, i: int) -> Vector2:
	if i < 0 or i >= map.size() or typeof(map[i]) != TYPE_DICTIONARY:
		return Vector2.ZERO
	var v: Variant = (map[i] as Dictionary).get("gal", null)
	if typeof(v) != TYPE_ARRAY or (v as Array).size() < 2:
		return Vector2.ZERO
	return Vector2(float((v as Array)[0]), float((v as Array)[1]))

# ------------------------------------------------------------------ the marks

var chart: MapChart = null
## The wordmark and the menu: no mark is ever drawn under them.
var avoid: Array[Control] = []
var _placed := false

## The marks are drawn antialiased at the sky's own 2 px blocks, half size in a canvas of
## their own, shown block for block over the sky's. Why: docs/why/TitleRun.md#soft-blocks
var _vp: SubViewport = null
var _paint: Node2D = null
## Where the canvas's first block sits, in this control's px (on the sky's block grid).
var _vo := Vector2.ZERO
## Take 1's lines, on the game's own pixels behind the canvas (null in the other takes).
var _hard: Control = null
## This frame's marks, worked out once for whichever draws first.
var _m: Dictionary[String, Variant] = {}
var _m_frame := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _process(_delta: float) -> void:
	if chart == null or path.is_empty() or not chart.visible:
		visible = false
		return
	if not _placed and not _place():
		return
	visible = true
	_blocks()

## The keep-out, in this control's px: each of `avoid` grown by `CLEAR`.
func keep_out() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for c in avoid:
		if c != null and is_instance_valid(c) and c.size.x > 0.0:
			var r := c.get_global_rect()
			r.position -= global_position
			out.append(r.grow(CLEAR))
	return out

## Once the menu is laid out, the galaxy moves right just enough that the ring the path
## reaches clears the wordmark and the menu at every turn.
func _place() -> bool:
	var keep := keep_out()
	if keep.size() < avoid.size() or size.x <= 0.0:
		return false
	_placed = true
	var sq := float(Run.galaxy.get("squash", 0.62))
	var rho := 0.0
	for g in path:
		rho = maxf(rho, Vector2(g.x, g.y / sq).length())
	var ring := PackedVector2Array()
	for i in 72:
		var a := TAU * i / 72.0
		ring.append(Vector2(cos(a), sin(a) * sq) * rho)
	var dx := 0.0
	while dx < 320.0 and _hits(ring, keep, dx):
		dx += 2.0
	chart.pan = Vector2(dx, 0.0)
	return true

func _hits(ring: PackedVector2Array, keep: Array[Rect2], dx: float) -> bool:
	for q in chart.sky_pxs(ring):
		var p := chart.position + q + Vector2(dx, 0.0)
		for r in keep:
			if r.has_point(p):
				return true
	return false

## What is drawn this frame, in this control's px: `lines` the pieces of each line clear of
## `keep` (gaps taken off), `stars` the systems flown, `here` the ship's (empty if under `keep`).
## A line is kept by its true length and the two systems it joins, so none pops as the sky turns.
func marks(keep: Array[Rect2]) -> Dictionary[String, Variant]:
	# The sky sits on whole pixels: at a half-pixel `chart.position` it shows half a pixel up and left.
	var cf := chart.position.floor()
	# (one projection for the path and the ship: the marks' work is most of the title's frame)
	var gs := path.duplicate()
	gs.append(here)
	var at := chart.sky_pxs(gs)
	for i in at.size():
		at[i] = cf + at[i]
	var lines: Array[PackedVector2Array] = []
	var done := {}
	for i in range(1, path.size()):
		var a := at[i - 1]
		var b := at[i]
		var p0 := path[i - 1]
		var p1 := path[i]
		var key := Vector4(p0.x, p0.y, p1.x, p1.y) if p0 < p1 else Vector4(p1.x, p1.y, p0.x, p0.y)
		if a.distance_to(b) <= GAP * 2.0 + 1.0 or done.has(key):
			continue
		done[key] = true
		var u := (b - a).normalized()
		lines.append_array(_cut(a + u * GAP, b - u * GAP, keep))
	var stars := PackedVector2Array()
	for i in path.size():
		if path[i] != here and not _under(at[i], DOT, keep):
			stars.append(at[i])
	var hp := at[path.size()]
	var shown := PackedVector2Array()
	if not _under(hp, DOT + 1.0, keep):
		shown.append(hp)
	return {"lines": lines, "stars": stars, "here": shown}

func _blocks() -> void:
	var cf := chart.position.floor()
	var vo := Vector2(fposmod(cf.x, 2.0), fposmod(cf.y, 2.0)) - Vector2(2.0, 2.0)
	var want := Vector2i(((size - vo) / 2.0).ceil())
	if _vp == null:
		_vp = SubViewport.new()
		_vp.transparent_bg = true
		_vp.disable_3d = true
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_vp)
		_paint = Node2D.new()
		_paint.draw.connect(_paint_blocks)
		_vp.add_child(_paint)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if line_look() == 1:
			_hard = Control.new()
			_hard.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_hard.mouse_filter = Control.MOUSE_FILTER_IGNORE
			# under the dots, as the canvas draws its lines under them
			_hard.show_behind_parent = true
			_hard.draw.connect(_paint_hard)
			add_child(_hard)
		# the canvas holds colour times alpha already
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		material = mat
		queue_redraw()
	if _vp.size != want or vo != _vo:
		_vp.size = want
		_vo = vo
		queue_redraw()
	_paint.queue_redraw()
	if _hard != null:
		_hard.queue_redraw()

## This frame's marks: the canvas and take 1's lines draw from the one working-out.
func _marks_now() -> Dictionary[String, Variant]:
	var f := Engine.get_frames_drawn()
	if f != _m_frame:
		_m_frame = f
		_m = marks(keep_out())
	return _m

## The canvas shown block for block; it is drawn again only when it moves or resizes.
func _draw() -> void:
	if _vp != null:
		draw_texture_rect(_vp.get_texture(), Rect2(_vo, Vector2(_vp.size) * 2.0), false)

func _paint_blocks() -> void:
	var m := _marks_now()
	var ko := -_vo * 0.5
	# (every line in one call: the same pixels as a call a line, measured)
	var seg := PackedVector2Array()
	var look := line_look()
	for sp: PackedVector2Array in m.lines:
		if look == 2:
			_runs(Vector2i((sp[0] * 0.5 + ko).floor()), Vector2i((sp[1] * 0.5 + ko).floor()), seg)
		elif look == 3:
			_dots(sp[0] * 0.5 + ko, sp[1] * 0.5 + ko, seg)
		elif look == 0:
			seg.append(sp[0] * 0.5 + ko)
			seg.append(sp[1] * 0.5 + ko)
	if not seg.is_empty():
		if look == 0:
			_paint.draw_multiline(seg, LINE, LINE_W, true)
		else:
			# (whole pixels as width-1 quads, no smoothing)
			_paint.draw_multiline(seg, LINE_BLOCK if look == 2 else LINE_DOTS, 1.0, false)
	for p: Vector2 in m.stars:
		_paint.draw_circle(p * 0.5 + ko, DOT * 0.5, STAR, true, -1.0, true)
	for p: Vector2 in m.here:
		_paint.draw_circle(p * 0.5 + ko, (DOT + 1.0) * 0.5, HERE, true, -1.0, true)

## Take 1: the lines on the game's own pixels.
func _paint_hard() -> void:
	var seg := PackedVector2Array()
	for sp: PackedVector2Array in _marks_now().lines:
		_runs(Vector2i(sp[0].floor()), Vector2i(sp[1].floor()), seg)
	if not seg.is_empty():
		_hard.draw_multiline(seg, LINE_HARD, 1.0, false)

## The pixels of a line from pixel p to pixel q (Bresenham), into `seg` as the runs along its
## long axis: each run a width-1 quad from one pixel edge to the other, so every pixel is whole.
static func _runs(p: Vector2i, q: Vector2i, seg: PackedVector2Array) -> void:
	var dx := absi(q.x - p.x)
	var dy := -absi(q.y - p.y)
	var sx := 1 if p.x < q.x else -1
	var sy := 1 if p.y < q.y else -1
	var wide := dx >= -dy
	var err := dx + dy
	var at := p
	var from := p
	while at != q:
		var nx := at
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			nx.x += sx
		if e2 <= dx:
			err += dx
			nx.y += sy
		if (wide and nx.y != at.y) or (not wide and nx.x != at.x):
			_run(from, at, seg)
			from = nx
		at = nx
	_run(from, at, seg)

static func _run(a: Vector2i, b: Vector2i, seg: PackedVector2Array) -> void:
	if a.y == b.y:
		seg.append(Vector2(mini(a.x, b.x), a.y + 0.5))
		seg.append(Vector2(maxi(a.x, b.x) + 1, a.y + 0.5))
	else:
		seg.append(Vector2(a.x + 0.5, mini(a.y, b.y)))
		seg.append(Vector2(a.x + 0.5, maxi(a.y, b.y) + 1))

## Take 3: a block every `DOT_EVERY` blocks along a to b, counted from a (as the chart's
## `_dotted` counts its routes), each on the block the line passes through there.
static func _dots(a: Vector2, b: Vector2, seg: PackedVector2Array) -> void:
	var span := a.distance_to(b)
	var step := (b - a) / maxf(span, 0.001)
	var i := 0.5
	while i < span:
		var q := (a + step * i).floor()
		seg.append(Vector2(q.x, q.y + 0.5))
		seg.append(Vector2(q.x + 1.0, q.y + 0.5))
		i += DOT_EVERY

## The pieces of a to b clear of `keep`, each [from, to]; none under a pixel long.
func _cut(a: Vector2, b: Vector2, keep: Array[Rect2]) -> Array[PackedVector2Array]:
	var spans: Array[Vector2] = [Vector2(0.0, 1.0)]
	for r in keep:
		var cut := _inside(a, b, r)
		if cut.x >= cut.y:
			continue
		var next: Array[Vector2] = []
		for sp in spans:
			if cut.y <= sp.x or cut.x >= sp.y:
				next.append(sp)
				continue
			if cut.x > sp.x:
				next.append(Vector2(sp.x, cut.x))
			if cut.y < sp.y:
				next.append(Vector2(cut.y, sp.y))
		spans = next
	var out: Array[PackedVector2Array] = []
	for sp in spans:
		if (sp.y - sp.x) * a.distance_to(b) >= 1.0:
			out.append(PackedVector2Array([a.lerp(b, sp.x), a.lerp(b, sp.y)]))
	return out

## Where along a to b the line is inside `r` (Liang-Barsky), as (from, to); from >= to if never.
static func _inside(a: Vector2, b: Vector2, r: Rect2) -> Vector2:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for k in 4:
		var p: float = d.x if k == 1 else (-d.y if k == 2 else (d.y if k == 3 else -d.x))
		var q: float = (r.end.x - a.x) if k == 1 else ((a.y - r.position.y) if k == 2 else \
			((r.end.y - a.y) if k == 3 else (a.x - r.position.x)))
		if is_zero_approx(p):
			if q < 0.0:
				return Vector2(1.0, 0.0)
			continue
		var t := q / p
		if p < 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
	return Vector2(t0, t1)

## Whether a dot of radius `r` about `c` would touch the wordmark or the menu.
static func _under(c: Vector2, r: float, keep: Array[Rect2]) -> bool:
	for k in keep:
		if k.intersects(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)):
			return true
	return false
