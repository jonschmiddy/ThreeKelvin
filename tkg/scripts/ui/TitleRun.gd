class_name TitleRun
extends Control
## Jon's Dec 14 title idea in takes, behind `-- titlerun=A|B|C` and `-- titlespiral=fixed|new`:
## no run, a spiral; a saved run, its own galaxy and the systems it flew. Draws the marks.
## Why: docs/why/TitleRun.md#takes

## The spiral `fixed` shows at every launch: a Grand-Design Spiral, seed 42 picked by eye of 12 (Dec 14).
const FIXED_KIND := 0
const FIXED_SEED := 42
## The marks keep this far off the wordmark and the menu, px.
const CLEAR := 12.0
## C: how much closer than the title's framing, at most and at least.
const C_MAX := 2.5
const C_MIN := 2.0
## C: the share of the free box's half width the last systems may swing through as it turns.
const C_FILL := 0.72
## C: how many of the last systems flown it frames; the older ones run off the screen.
const C_RECENT := 6
## A gap at each end of a line, so a star sits clear of its lines.
const GAP := 4.0
## Takes 2 and 3: the antialiased marks' sizes, set so each weighs on screen what A's does.
const SOFT_LINE := Color(0.76, 0.82, 0.89, 0.56)
const BLOCK_LINE_W := 1.0
const BLOCK_LINE := Color(0.76, 0.82, 0.89, 0.28)
const BLOCK_DOT := 2.6
const LINE := Color(0.76, 0.82, 0.89, 0.7)
const STAR := Color(0.66, 0.77, 0.9, 1.0)
const HERE := Color(1.0, 1.0, 1.0, 1.0)

static var _read := false
static var _take := ""
static var _spiral := ""
## A's jitter takes (Jon, Dec 14: "it jitters kinda bad when the galaxy rotates"), behind
## `-- titlesmooth=1|2|3`; 0 is A as built. Why: docs/why/TitleRun.md#smooth-takes
static var _smooth := 0
## A harness draws only "dots" or only "lines" to measure each; empty draws both.
static var parts := ""
## A harness may try other seeds for `fixed`.
static var fixed_seed := FIXED_SEED
## The `new` spiral, rolled once a process as today's title galaxy is.
static var _new_kind := -1
static var _new_seed := 0
## The saved run's systems in flight order, and where its ship is (galaxy units); empty with no run.
static var path := PackedVector2Array()
static var here := Vector2.ZERO

static func _args() -> void:
	if _read:
		return
	_read = true
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if s.begins_with("titlerun="):
			var t := s.substr(9).to_upper()
			if t in ["A", "B", "C"]:
				_take = t
		elif s.begins_with("titlespiral="):
			var m := s.substr(12).to_lower()
			if m in ["fixed", "new"]:
				_spiral = m
		elif s.begins_with("titlesmooth="):
			var n := int(s.substr(12))
			if n in [1, 2, 3]:
				_smooth = n

static func take() -> String:
	_args()
	return _take

## The jitter take A is drawn with; 0 (as built) for B and C, which it leaves alone.
static func smooth() -> int:
	_args()
	return _smooth if _take == "A" else 0

static func on() -> bool:
	_args()
	return _take != "" or _spiral != ""

## The galaxy the switches ask for, into `Run` as the title's own roll is; false without them.
## The save is only read: a dead or won run has none, so it is the spiral.
static func pick() -> bool:
	path = PackedVector2Array()
	here = Vector2.ZERO
	if not on():
		return false
	if _take != "" and _flown(SaveGame.peek()):
		return true
	if _spiral == "fixed":
		_put_rolled(FIXED_KIND, fixed_seed)
		return true
	# (cosmetic, so the global generator, as the title's roll is)
	if _new_kind < 0:
		var kinds := Ladder.kinds_of(0)
		_new_kind = kinds[randi() % kinds.size()]
		_new_seed = randi()
	_put_rolled(_new_kind, _new_seed)
	return true

## The saved run's galaxy into `Run` and its trail into `path`, read off the file and nothing
## else; false with no run, or the won run's last save (`SaveGame.save_core_won`).
static func _flown(d: Dictionary[String, Variant]) -> bool:
	if d.is_empty() or bool(d.get("core_won", false)):
		return false
	var map: Array = d.get("map", [])
	for i: Variant in d.get("trail", []):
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
	_put(kind, g, int(d.get("galaxy_seed", 0)), float(d.get("galaxy_spin", 0.0)))
	return true

static func _gal(map: Array, i: int) -> Vector2:
	if i < 0 or i >= map.size() or typeof(map[i]) != TYPE_DICTIONARY:
		return Vector2.ZERO
	var v: Variant = (map[i] as Dictionary).get("gal", null)
	if typeof(v) != TYPE_ARRAY or (v as Array).size() < 2:
		return Vector2.ZERO
	return Vector2(float((v as Array)[0]), float((v as Array)[1]))

static func _put_rolled(kind: int, sd: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var g := GalaxyGen.roll(kind, r)
	_put(kind, g, sd, r.randf() * TAU)

static func _put(kind: int, g: Dictionary, sd: int, spin: float) -> void:
	Run.galaxy_kind = kind
	Run.galaxy = g.duplicate(true)
	Run.galaxy_seed = sd
	Run.galaxy_spin = spin

# ------------------------------------------------------------------ the marks

var chart: MapChart = null
## The wordmark and the menu: no mark is ever drawn under them.
var avoid: Array[Control] = []
var _placed := false
## C: the middle of the path, and where on the screen it is held.
var _focus := Vector2.ZERO
var _hold := Vector2.ZERO
var _zoom := -1.0
var _framed := -1.0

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
	if _take == "C":
		_follow()
	visible = true
	queue_redraw()
	if smooth() == 3:
		_blocks()

## The keep-out, in this control's px: each of `avoid` grown by `CLEAR`.
func _keep_out() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for c in avoid:
		if c != null and is_instance_valid(c) and c.size.x > 0.0:
			var r := c.get_global_rect()
			r.position -= global_position
			out.append(r.grow(CLEAR))
	return out

## Once the menu is laid out: A and B move the galaxy right just enough that the ring the
## path reaches clears the menu at every turn; C picks its zoom and where to hold the path.
func _place() -> bool:
	var keep := _keep_out()
	if keep.size() < avoid.size() or size.x <= 0.0:
		return false
	_placed = true
	if _take == "C":
		_place_close(keep)
		return true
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
	for g in ring:
		var p := chart.position + chart.sky_px(g) + Vector2(dx, 0.0)
		for r in keep:
			if r.has_point(p):
				return true
	return false

## C: the free box right of the menu and under the wordmark; the middle of the last
## `C_RECENT` systems is held at its centre, as close as lets them turn inside it.
func _place_close(keep: Array[Rect2]) -> void:
	var left := 0.0
	var top := 0.0
	for r in keep:
		if r.end.y > size.y * 0.5:
			left = maxf(left, r.end.x)
		else:
			top = maxf(top, r.end.y)
	var box := Rect2(Vector2(left, top), Vector2(size.x - 24.0 - left, size.y - 24.0 - top))
	_hold = box.get_center().floor()
	var sq := float(Run.galaxy.get("squash", 0.62))
	var recent: Array[Vector2] = []
	for i in range(path.size() - 1, -1, -1):
		if not path[i] in recent:
			recent.append(path[i])
		if recent.size() >= C_RECENT:
			break
	_focus = Vector2.ZERO
	for g in recent:
		_focus += g
	_focus /= float(recent.size())
	var d := 0.0
	for g in recent:
		d = maxf(d, Vector2(g.x - _focus.x, (g.y - _focus.y) / sq).length())
	var s0 := chart.chart_radius() * MapChart.DISC * chart.zoom
	var k := C_MAX
	if d > 0.0 and s0 > 0.0:
		k = clampf(minf(box.size.x, box.size.y / ChartSky.TILT) * 0.5 * C_FILL / (d * s0), C_MIN, C_MAX)
	_framed = chart.zoom
	_zoom = chart.zoom * k
	chart.zoom = _zoom

## C: the zoom kept (a resize frames the sky again) and the path's middle held where it was put.
func _follow() -> void:
	if not is_equal_approx(chart.zoom, _zoom):
		_framed = chart.zoom
		_placed = false
		_place()
	var p := chart.position + chart.sky_px(_focus)
	chart.pan += _hold - p

## A point of the galaxy as the sky draws it, on its 2 px block, in this control's px.
func _px(g: Vector2) -> Vector2:
	return chart.position + (chart.sky_px(g) / 2.0).floor() * 2.0

func _draw() -> void:
	if chart == null or path.is_empty():
		return
	if smooth() != 0:
		_draw_take()
		return
	var keep := _keep_out()
	var at := PackedVector2Array()
	for g in path:
		at.append(_px(g))
	var hp := _px(here)
	if _take != "B" and parts != "dots":
		var done := {}
		for i in range(1, at.size()):
			var a := at[i - 1] + Vector2.ONE
			var b := at[i] + Vector2.ONE
			var key := [a, b] if a < b else [b, a]
			if a.distance_to(b) <= GAP * 2.0 + 1.0 or done.has(key):
				continue
			done[key] = true
			var u := (b - a).normalized()
			_line_clear(a + u * GAP, b - u * GAP, keep)
	if parts == "lines":
		return
	for p in at:
		if p != hp:
			_dot(p + Vector2.ONE, 3.0, STAR, keep)
	_dot(hp + Vector2.ONE, 4.0, HERE, keep)

# ------------------------------------------------------------------ A's jitter takes

## The take's marks in this control's px: `dots` and `here` the dots' centres, `segs` each
## line kept as [a, b] centre to centre (before its gaps), `true` where the sky has each system.
## The takes keep a line by its true length and the systems it joins, so none pops.
func layout() -> Dictionary[String, Variant]:
	var m := smooth()
	var tru := PackedVector2Array()
	var dots := PackedVector2Array()
	# The sky sits on whole pixels: at a half-pixel `chart.position` it shows half a pixel up and left.
	var cf := chart.position.floor()
	for g in path:
		var t := cf + chart.sky_px(g)
		tru.append(t)
		dots.append(_centre(g, t, m))
	var th := cf + chart.sky_px(here)
	var segs: Array[PackedVector2Array] = []
	var done := {}
	for i in range(1, path.size()):
		var a := dots[i - 1]
		var b := dots[i]
		var key: Array = [a, b] if a < b else [b, a]
		var d := a.distance_to(b)
		if m >= 1:
			key = [path[i - 1], path[i]] if path[i - 1] < path[i] else [path[i], path[i - 1]]
			d = tru[i - 1].distance_to(tru[i])
		if d <= GAP * 2.0 + 1.0 or done.has(key):
			continue
		done[key] = true
		segs.append(PackedVector2Array([a, b]))
	var shown := PackedVector2Array()
	var hc := _centre(here, th, m)
	for i in path.size():
		if (path[i] != here) if m >= 1 else (dots[i] != hc):
			shown.append(dots[i])
	return {"true": tru, "dots": shown, "here": hc, "here_true": th, "segs": segs}

## A system's dot centre where it shows: A on its 2 px block, take 1 on its own pixel,
## takes 2 and 3 where it is.
func _centre(g: Vector2, t: Vector2, m: int) -> Vector2:
	match m:
		1:
			return t.round()
		2, 3:
			return t
	return _px(g) + Vector2.ONE - (chart.position - chart.position.floor())

func _draw_take() -> void:
	if smooth() == 3:
		if _vp != null:
			draw_texture_rect(_vp.get_texture(), Rect2(_vo, Vector2(_vp.size) * 2.0), false)
		return
	var keep := _keep_out()
	var l := layout()
	var soft := smooth() == 2
	if _take != "B" and parts != "dots":
		for s: PackedVector2Array in l.segs:
			var a := s[0]
			var b := s[1]
			var u := (b - a).normalized()
			for sp in _cut(a + u * GAP, b - u * GAP, keep):
				if soft:
					draw_line(sp[0], sp[1], SOFT_LINE, 1.0, true)
				else:
					draw_line(sp[0], sp[1], LINE, -1.0)
	if parts == "lines":
		return
	for p: Vector2 in l.dots:
		if soft:
			_round(p, 3.0, STAR, keep, self)
		else:
			_dot(p, 3.0, STAR, keep)
	if soft:
		_round(l.here, 4.0, HERE, keep, self)
	else:
		_dot(l.here, 4.0, HERE, keep)

## An antialiased disc on `on` (this control, or take 3's half-size canvas); none under the menu.
func _round(c: Vector2, r: float, col: Color, keep: Array[Rect2], on: CanvasItem, k := 1.0) -> void:
	if _under(c, r, keep):
		return
	on.draw_circle(c * k + _ko(on), r * k, col, true, -1.0, true)

## Take 3: the marks drawn antialiased at the sky's own 2 px blocks, half size in a canvas of
## their own, shown block for block over the sky's blocks.
var _vp: SubViewport = null
var _paint: Node2D = null
## Where the canvas's first block sits, in this control's px (on the sky's block grid).
var _vo := Vector2.ZERO

func _blocks() -> void:
	var cf := chart.position.floor()
	_vo = Vector2(fposmod(cf.x, 2.0), fposmod(cf.y, 2.0)) - Vector2(2.0, 2.0)
	var want := Vector2i(((size - _vo) / 2.0).ceil())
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
		# the canvas holds colour times alpha already
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		material = mat
	if _vp.size != want:
		_vp.size = want
	_paint.queue_redraw()

## The offset from this control's px to the canvas `on` draws on, at half size.
func _ko(on: CanvasItem) -> Vector2:
	return -_vo * 0.5 if on == _paint else Vector2.ZERO

func _paint_blocks() -> void:
	var keep := _keep_out()
	var l := layout()
	if parts != "dots":
		for s: PackedVector2Array in l.segs:
			var a := s[0]
			var b := s[1]
			var u := (b - a).normalized()
			for sp in _cut(a + u * GAP, b - u * GAP, keep):
				_paint.draw_line(sp[0] * 0.5 + _ko(_paint), sp[1] * 0.5 + _ko(_paint), BLOCK_LINE,
					BLOCK_LINE_W, true)
	if parts == "lines":
		return
	for p: Vector2 in l.dots:
		_round(p, BLOCK_DOT, STAR, keep, _paint, 0.5)
	_round(l.here, BLOCK_DOT + 1.0, HERE, keep, _paint, 0.5)

# ------------------------------------------------------------------ shared

## A line, less what of it would pass under the wordmark or the menu (C turns close in).
func _line_clear(a: Vector2, b: Vector2, keep: Array[Rect2]) -> void:
	for sp in _cut(a, b, keep):
		draw_line(sp[0], sp[1], LINE, -1.0)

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
		var p := [-d.x, d.x, -d.y, d.y][k] as float
		var q := [a.x - r.position.x, r.end.x - a.x, a.y - r.position.y, r.end.y - a.y][k] as float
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

## A round dot of radius `r` (a square with its corners cut) about `c`; none under the menu.
func _dot(c: Vector2, r: float, col: Color, keep: Array[Rect2]) -> void:
	if _under(c, r, keep):
		return
	draw_rect(Rect2(c - Vector2(r - 1.0, r), Vector2(r * 2.0 - 2.0, r * 2.0)), col)
	draw_rect(Rect2(c - Vector2(r, r - 1.0), Vector2(r * 2.0, r * 2.0 - 2.0)), col)

## Whether a dot of radius `r` about `c` would touch the wordmark or the menu.
static func _under(c: Vector2, r: float, keep: Array[Rect2]) -> bool:
	for k in keep:
		if k.intersects(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)):
			return true
	return false
