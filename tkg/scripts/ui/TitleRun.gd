class_name TitleRun
extends Control
## The title's saved run (Jon, Dec 14): its own galaxy turning, and the systems it flew joined
## by dotted lines in flight order, on the sky's own blocks. With no live run, a new spiral instead.
## Why: docs/why/TitleRun.md#what-ships

## The marks keep this far off the wordmark and the menu, px.
const CLEAR := 12.0
## A gap at each end of a line, so a star sits clear of its lines.
const GAP := 4.0
## A system's dot in screen px, set to weigh on screen what a hard 3 px dot would.
const DOT := 2.6
const STAR := Color(0.66, 0.77, 0.9, 1.0)
const HERE := Color(1.0, 1.0, 1.0, 1.0)

## The line is dotted (Jon, Dec 16): a 2 px block, then two empty, along it, counted from its
## start. Why: docs/why/TitleRun.md#dotted-line
const LINE := Color(0.76, 0.82, 0.89, 0.6)
const DOT_EVERY := 3
## A dot's blocks share its light, not its colour value, so it is as bright between blocks as on one.
const LIGHT := 0.6
## How long a dot takes to cross to its next block, s; it holds its block whole the rest of the
## time (Jon, Dec 16, picked "Too soft, make it sharper"). Why: docs/why/TitleRun.md#sharp-dots
const CROSS := 2.0 / 30.0
## (the proof harness films other crossings: `TitleRunShot cross=<frames at 30 fps>`)
static var cross := CROSS
## The least a crossing spans, in blocks, so a dot that barely moves still never jumps.
const CROSS_MIN := 0.02
## A crossing too narrow to see: the dot hops whole from block to block.
const HARD := Vector2(0.0001, 0.0001)

## `-- titlehop=1|2` (Jon, Dec 16, on the sharp dots: "still tooo jittery"): 1 each dot fixed in
## the galaxy and drawn as its stars are, 2 every mark held and all stepping at once `beat` times
## a second (`titlebeat=4`, else 8). None: the crossing. Why: docs/why/TitleRun.md#hop-takes
static var hop_take := -1
static var beat := 8.0
## `-- titlefix=1|3` (Jon, Dec 16, on round 5: "they all 4 jitter"): 1 the marks drawn at the
## screen's own pixels (`TitleGlide`), 3 the galaxy turning `SLOW` times slower and every mark held
## until one would show a change, `STEP_GAP` s at least. None: today's. Why: docs/why/TitleRun.md#round-six
static var fix_take := -1
const SLOW := 400.0
const STEP_GAP := 2.0

## The saved run's systems in flight order, and where its ship is (galaxy units); empty with no run.
static var path := PackedVector2Array()
static var here := Vector2.ZERO

static func hop() -> int:
	_switches()
	return hop_take

static func fix() -> int:
	_switches()
	return fix_take

static func _switches() -> void:
	if hop_take >= 0:
		return
	hop_take = 0
	fix_take = 0
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if s.begins_with("titlehop=") and int(s.substr(9)) in [1, 2]:
			hop_take = int(s.substr(9))
		elif s == "titlebeat=4":
			beat = 4.0
		elif s.begins_with("titlefix=") and int(s.substr(9)) in [1, 3]:
			fix_take = int(s.substr(9))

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
## Each dot's place and speed last drawn (x, y, px/s), by its id, and the clock then: its speed
## sets how wide its crossing is, so every crossing takes `cross` seconds.
var _was: Dictionary[int, Vector4] = {}
var _was_t := -1.0
## Take 2's marks as drawn on its last beat, and that beat.
var _held: Dictionary[String, Variant] = {}
var _held_beat := -1
## Take 1's parts of each line, by its place in the path.
var _parts: Dictionary[int, int] = {}
## Round 6's take 3: what its held marks show (`_key`), and the clock when they stepped.
var _held_key := PackedInt32Array()
var _held_at := 0.0
## Round 6's take 1, and whether anything is over the title now (the screen sets it): the glide's
## canvas is over the whole picture, so it gives way to the game's own marks then.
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
	_blocks()
	if fix() == 1 and _glide == null:
		_glide = TitleGlide.new()
		_glide.marks = self
		add_child(_glide)
	self_modulate.a = 0.0 if _glide != null and _glide.on else 1.0

## Round 6's take 1's picture when the shell shows it, else null (the proof harness films it).
func glide_texture() -> Texture2D:
	return _glide.texture() if _glide != null else null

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
	settle_turn()
	return true

## Round 6's slow galaxy (`-- titlefix=3`), from where the sky stands now.
func settle_turn() -> void:
	if fix() == 3:
		var turn := chart.turn_speed / SLOW
		chart.sky_angle = chart.turn() - ChartSky.OMEGA * turn * MapChart.clock()
		chart.turn_speed = turn

func _hits(ring: PackedVector2Array, keep: Array[Rect2], dx: float) -> bool:
	for q in chart.sky_pxs(ring):
		var p := chart.position + q + Vector2(dx, 0.0)
		for r in keep:
			if r.has_point(p):
				return true
	return false

## What is drawn this frame, in this control's px: `lines` the pieces of each line clear of
## `keep` (gaps taken off), each with its whole line's start (`starts`) and its place in the path
## (`ids`), `stars` the systems flown, `here` the ship's (empty if under `keep`). A line is kept
## by its true length and the two systems it joins, so none pops as the sky turns.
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
	var starts := PackedVector2Array()
	var ids := PackedInt32Array()
	var done := {}
	for i in range(1, path.size()):
		var a := at[i - 1]
		var b := at[i]
		var p0 := path[i - 1]
		var p1 := path[i]
		var key := Vector4(p0.x, p0.y, p1.x, p1.y) if p0 < p1 else Vector4(p1.x, p1.y, p0.x, p0.y)
		# (no floor past the gaps: a short line's dot fades out with it, not at once)
		if a.distance_to(b) <= GAP * 2.0 or done.has(key):
			continue
		done[key] = true
		var u := (b - a).normalized()
		for sp in _cut(a + u * GAP, b - u * GAP, keep):
			lines.append(sp)
			starts.append(a + u * GAP)
			ids.append(i)
	var stars := PackedVector2Array()
	for i in path.size():
		if path[i] != here and not _under(at[i], DOT, keep):
			stars.append(at[i])
	var hp := at[path.size()]
	var shown := PackedVector2Array()
	if not _under(hp, DOT + 1.0, keep):
		shown.append(hp)
	return {"lines": lines, "starts": starts, "ids": ids, "stars": stars, "here": shown, "at": at}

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

## The canvas shown block for block; it is drawn again only when it moves or resizes.
func _draw() -> void:
	if _vp != null:
		draw_texture_rect(_vp.get_texture(), Rect2(_vo, Vector2(_vp.size) * 2.0), false)

## What is drawn this frame: `marks`, and the line's dots as the take draws them (`dots`, an
## Array[Vector4] as `dots` returns); take 2 keeps all of it from one beat to the next.
func drawn() -> Dictionary[String, Variant]:
	var look := hop()
	if look == 2:
		var b := floori(MapChart.clock() * beat)
		if b == _held_beat and not _held.is_empty():
			return _held
		_held_beat = b
	var m := marks(keep_out())
	m.dots = sky_dots(m) if look == 1 else dots(m)
	if fix() == 3:
		var key := _key(m)
		if not _held.is_empty() and (key == _held_key or absf(MapChart.clock() - _held_at) < STEP_GAP):
			return _held
		_held_key = key
		_held = m
		_held_at = MapChart.clock()
	elif look == 2:
		_held = m
	return m

## What a frame of the marks shows, by block: each dot's and its light in sixteenths, each system's
## and the ship's. Round 6's take 3 steps only when this changes.
func _key(m: Dictionary[String, Variant]) -> PackedInt32Array:
	var k := PackedInt32Array()
	for d: Vector4 in m.dots:
		k.append_array([int(d.w), floori((d.x - _vo.x) * 0.5), floori((d.y - _vo.y) * 0.5), roundi(d.z * 16.0)])
	for p: Vector2 in (m.stars as PackedVector2Array) + (m.here as PackedVector2Array):
		k.append_array([floori((p.x - _vo.x) * 0.5), floori((p.y - _vo.y) * 0.5)])
	return k

func _paint_blocks() -> void:
	var m := drawn()
	var ko := -_vo * 0.5
	# (every dot in one call, each block a width-1 quad with its own share of the dot)
	var seg := PackedVector2Array()
	var cols := PackedColorArray()
	var now := MapChart.clock()
	var dt := now - _was_t
	var next: Dictionary[int, Vector4] = {}
	var hard := hop() != 0 or fix() == 3
	for d: Vector4 in m.dots:
		var p := Vector2(d.x, d.y)
		var x := HARD
		if not hard:
			var v := speed(_was.get(int(d.w), Vector4.INF), p, dt)
			next[int(d.w)] = Vector4(p.x, p.y, v.x, v.y)
			x = crossing(v)
		cells(p * 0.5 + ko, d.z, x, seg, cols)
	_was = next
	_was_t = now
	if not seg.is_empty():
		_paint.draw_multiline_colors(seg, cols, 1.0, false)
	for p: Vector2 in m.stars:
		_paint.draw_circle(p * 0.5 + ko, DOT * 0.5, STAR, true, -1.0, true)
	for p: Vector2 in m.here:
		_paint.draw_circle(p * 0.5 + ko, (DOT + 1.0) * 0.5, HERE, true, -1.0, true)

## The line's dots in `m` (from `marks`) as (x, y in this control's px, weight, the line's place in
## the path * 1000 + the dot's along it). Each is a fixed distance from its line's start, so it
## rides with the sky; an end or a cut fades a dot by how much of it is left. Why: docs/why/TitleRun.md#dotted-line
static func dots(m: Dictionary[String, Variant]) -> Array[Vector4]:
	var out: Array[Vector4] = []
	var lines: Array[PackedVector2Array] = m.lines
	var starts: PackedVector2Array = m.starts
	var ids: PackedInt32Array = m.ids
	var every := DOT_EVERY * 2.0
	for n in lines.size():
		var sp := lines[n]
		var s := starts[n]
		var u := (sp[1] - sp[0]).normalized()
		var d0 := s.distance_to(sp[0])
		var d1 := s.distance_to(sp[1])
		var k := maxi(0, floori((d0 - 2.0) / every))
		var c := 1.0 + every * k
		while c - 1.0 < d1:
			var w := clampf((minf(d1, c + 1.0) - maxf(d0, c - 1.0)) * 0.5, 0.0, 1.0)
			if w > 0.0:
				out.append(Vector4(s.x + u.x * c, s.y + u.y * c, w, ids[n] * 1000 + k))
			k += 1
			c += every
	return out

## Take 1's dots (as `dots`): each at a fixed place on its line in the galaxy, a k-th of the way, so
## it turns with the sky as a star there does (`parts`). An end or a cut fades a dot as in `dots`.
func sky_dots(m: Dictionary[String, Variant]) -> Array[Vector4]:
	var lines: Array[PackedVector2Array] = m.lines
	var starts: PackedVector2Array = m.starts
	var ids: PackedInt32Array = m.ids
	# (every line's dots in one projection)
	var gs := PackedVector2Array()
	var first: Dictionary[int, int] = {}
	var count: Dictionary[int, int] = {}
	for i in ids:
		if first.has(i):
			continue
		var g0 := path[i - 1]
		var g1 := path[i]
		var nd := parts(i, (m.at as PackedVector2Array)[i - 1].distance_to((m.at as PackedVector2Array)[i]))
		first[i] = gs.size()
		count[i] = nd
		for k in range(1, nd):
			gs.append(g0.lerp(g1, float(k) / nd))
	var at := chart.sky_pxs(gs)
	var cf := chart.position.floor()
	var out: Array[Vector4] = []
	for n in lines.size():
		var sp := lines[n]
		var s := starts[n]
		var u := (sp[1] - sp[0]).normalized()
		var d0 := s.distance_to(sp[0])
		var d1 := s.distance_to(sp[1])
		var i := ids[n]
		for k in range(1, count[i]):
			var p := cf + at[first[i] + k - 1]
			var c := (p - s).dot(u)
			var w := clampf((minf(d1, c + 1.0) - maxf(d0, c - 1.0)) * 0.5, 0.0, 1.0)
			if w > 0.0:
				out.append(Vector4(p.x, p.y, w, i * 1000 + k))
	return out

## How many parts take 1 cuts the path's line `i` into: as many as are a dot's spacing apart at its
## length on the screen (`px`) the first time it is drawn, kept so no dot pops as it turns.
func parts(i: int, px: float) -> int:
	if not _parts.has(i):
		_parts[i] = maxi(1, roundi(px / (DOT_EVERY * 2.0)))
	return _parts[i]

## A dot's speed in px/s from where it was (`was`: x, y, and its speed then) `dt` s ago; its
## speed then if no time passed or a long time did, and INF if it was not drawn.
static func speed(was: Vector4, p: Vector2, dt: float) -> Vector2:
	if not is_finite(was.x):
		return Vector2.INF
	if dt > 0.0 and dt < 0.25:
		return (p - Vector2(was.x, was.y)) / dt
	return Vector2(was.z, was.w)

## How wide a dot's crossing is on each axis, in blocks, at `v` px/s: what it covers in `cross`
## seconds, so the crossing takes that long; a whole block (soft) at an unknown speed.
static func crossing(v: Vector2) -> Vector2:
	if not (is_finite(v.x) and is_finite(v.y)):
		return Vector2.ONE
	return Vector2(clampf(absf(v.x) * 0.5 * cross, CROSS_MIN, 1.0), clampf(absf(v.y) * 0.5 * cross, CROSS_MIN, 1.0))

## A dot of weight `w` centred on `p` (the canvas's px, one block) on the blocks: whole on the
## block its centre is in, and across the middle `x` (x and y) of the way to the next, shared
## over the two (or four) by how far over it is. Why: docs/why/TitleRun.md#sharp-dots
static func cells(p: Vector2, w: float, x: Vector2, seg: PackedVector2Array, cols: PackedColorArray) -> void:
	var o := p - Vector2(0.5, 0.5)
	var f := o.floor()
	var t := o - f
	t = Vector2(clampf((t.x - 0.5) / x.x + 0.5, 0.0, 1.0), clampf((t.y - 0.5) / x.y + 0.5, 0.0, 1.0))
	for j in 2:
		for i in 2:
			var share := (t.x if i == 1 else 1.0 - t.x) * (t.y if j == 1 else 1.0 - t.y) * w
			if share <= 0.0:
				continue
			seg.append(Vector2(f.x + i, f.y + j + 0.5))
			seg.append(Vector2(f.x + i + 1.0, f.y + j + 0.5))
			cols.append(Color(LINE.r, LINE.g, LINE.b, LINE.a * pow(share, LIGHT)))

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
