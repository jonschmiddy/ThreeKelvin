class_name TitleRun
extends Control
## The title's saved run (Jon, Dec 14): its own galaxy turning, the systems it flew joined in flight
## order by a constellation line in the sky's blocks, drawn at the screen's own pixels (`TitleGlide`).
## With no live run, a new spiral instead. Why: docs/why/TitleRun.md#what-ships

## The marks keep this far off the wordmark and the menu, px.
const CLEAR := 12.0
## A gap at each end of a line, so a star sits clear of its lines.
const GAP := 4.0
## A system's dot in screen px, set to weigh on screen what a hard 3 px dot would.
const DOT := 2.6
const STAR := Color(0.66, 0.77, 0.9, 1.0)
const HERE := Color(1.0, 1.0, 1.0, 1.0)

## The line's colour and light, as the dotted line's were (Jon, Dec 16).
const LINE := Color(0.76, 0.82, 0.89, 0.6)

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

## Under a popup or the settings the marks are drawn in the game's own frame: antialiased at the sky's
## own 2 px blocks, half size in a canvas of their own, shown block for block over the sky's, the line
## as the glide draws it. Why: docs/why/TitleRun.md#the-marks
var _vp: SubViewport = null
var _line: Node2D = null
var _paint: Node2D = null
## Where the canvas's first block sits, in this control's px (on the sky's block grid).
var _vo := Vector2.ZERO
## The marks at the screen's own pixels (`TitleGlide`), and whether anything is over the title now
## (the screen sets it): the glide's canvas is over the whole picture, so it gives way then.
var _glide: TitleGlide = null
var covered := Callable()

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
	if _glide == null:
		_glide = TitleGlide.new()
		_glide.marks = self
		add_child(_glide)
	var gone := _glide.on
	_blocks(not gone)
	self_modulate = own_tint(gone)

## The marks' own canvas's tint, the glide on (`gone`) or not. The canvas is premultiplied, so an
## alpha of 0 alone still adds its colour: all four at 0. Why: docs/why/TitleRun.md#the-glide
static func own_tint(gone: bool) -> Color:
	return Color(0, 0, 0, 0) if gone else Color.WHITE

## The glide's picture when the shell shows it, else null (the proof harness films it), and its canvas
## (the harness times it).
func glide_texture() -> Texture2D:
	return _glide.texture() if _glide != null else null

func glide_view() -> SubViewport:
	return _glide.viewport() if _glide != null else null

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
## `keep` (gaps taken off), each with its place in the path (`ids`), `stars` the systems flown,
## `here` the ship's (empty if under `keep`), `at` where the sky has each system and the ship. A line
## is kept by its true length and the two systems it joins, so none pops as the sky turns.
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
	var ids := PackedInt32Array()
	var done := {}
	for i in range(1, path.size()):
		var a := at[i - 1]
		var b := at[i]
		var p0 := path[i - 1]
		var p1 := path[i]
		var key := Vector4(p0.x, p0.y, p1.x, p1.y) if p0 < p1 else Vector4(p1.x, p1.y, p0.x, p0.y)
		if a.distance_to(b) <= GAP * 2.0 or done.has(key):
			continue
		done[key] = true
		var u := (b - a).normalized()
		for sp in _cut(a + u * GAP, b - u * GAP, keep):
			lines.append(sp)
			ids.append(i)
	var stars := PackedVector2Array()
	for i in path.size():
		if path[i] != here and not _under(at[i], DOT, keep):
			stars.append(at[i])
	var hp := at[path.size()]
	var shown := PackedVector2Array()
	if not _under(hp, DOT + 1.0, keep):
		shown.append(hp)
	return {"lines": lines, "ids": ids, "stars": stars, "here": shown, "at": at}

## The marks' own canvas sized and placed; drawn again this frame if `draw`.
func _blocks(draw: bool) -> void:
	var cf := chart.position.floor()
	var vo := Vector2(fposmod(cf.x, 2.0), fposmod(cf.y, 2.0)) - Vector2(2.0, 2.0)
	var want := Vector2i(((size - vo) / 2.0).ceil())
	if _vp == null:
		_vp = SubViewport.new()
		_vp.transparent_bg = true
		_vp.disable_3d = true
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_vp)
		_line = Node2D.new()
		_line.material = TitleGlide.line_material()
		_line.draw.connect(func() -> void: TitleGlide.put_line(_line, drawn(), -_vo, 0.5, 1.0))
		_vp.add_child(_line)
		_paint = Node2D.new()
		_paint.draw.connect(_paint_blocks)
		_vp.add_child(_paint)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# the canvas holds colour times alpha already
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		material = mat
		queue_redraw()
	if _vp.size != want or vo != _vo:
		_vp.size = want
		_vo = vo
		queue_redraw()
	if draw:
		_line.queue_redraw()
		_paint.queue_redraw()

## The canvas shown block for block; it is drawn again only when it moves or resizes.
func _draw() -> void:
	if _vp != null:
		draw_texture_rect(_vp.get_texture(), Rect2(_vo, Vector2(_vp.size) * 2.0), false)

## What is drawn this frame: `marks`, clear of the wordmark and the menu.
func drawn() -> Dictionary[String, Variant]:
	return marks(keep_out())

func _paint_blocks() -> void:
	var m := drawn()
	var ko := -_vo * 0.5
	for p: Vector2 in m.stars:
		_paint.draw_circle(p * 0.5 + ko, DOT * 0.5, STAR, true, -1.0, true)
	for p: Vector2 in m.here:
		_paint.draw_circle(p * 0.5 + ko, (DOT + 1.0) * 0.5, HERE, true, -1.0, true)

## The pieces of a to b clear of `keep`, each [from, to].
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
		if sp.y > sp.x:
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
