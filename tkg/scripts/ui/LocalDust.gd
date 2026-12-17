class_name LocalDust
extends Control

## Foreground dust that never covers a ship, shot line, number, intent or name: fine grain and
## tumbling grit, no round motes (Jon, Dec 16). Zoom only adds detail and nothing pops: holds and
## fades avoid A, B, A flicker. Why: docs/why/LocalDust.md#local-dust

const SH := preload("res://shaders/local_dust.gdshader")
## its two kinds (`local_dust_kit.gdshaderinc` draws them): a grain, a pixel or a pair; a chip, a shard
const GRAIN := 0
const CHIP := 1
## Layer table, far to near: counts (full, low), kind, depth, size, light, drift, slide, glint share.
const LAYERS := [
	[42, 15, GRAIN, 0.0, 0.25, 0.5, 0.5, 0.6, 0.85, 1.2, 2.6, 0.45, 0.6, 0.3],
	[40, 16, GRAIN, 0.25, 0.55, 0.5, 0.5, 0.75, 1.0, 3.0, 5.5, 0.65, 0.85, 0.3],
	[26, 10, CHIP, 0.4, 0.7, 1.8, 2.6, 0.85, 1.05, 4.0, 7.5, 0.7, 0.9, 0.6],
	[30, 12, GRAIN, 0.6, 0.85, 0.5, 1.0, 0.9, 1.15, 7.0, 10.5, 0.9, 1.05, 0.35],
	[14, 6, CHIP, 0.7, 1.0, 2.8, 3.8, 0.95, 1.15, 8.0, 12.0, 0.95, 1.15, 0.6],
	[14, 6, GRAIN, 0.85, 1.0, 1.0, 1.0, 1.0, 1.25, 12.0, 16.0, 1.1, 1.25, 0.4],
]
## a grain's sparkle: how long it lasts (s) and how often it comes round (s); how much more of the
## star's light a grain scatters toward you than a chip
const SPARK_S := Vector2(0.45, 0.8)
const SPARK_EVERY := Vector2(14.0, 34.0)
const GRAIN_SCATTER := 1.8
## a chip's tumble: its turn in the picture and end over end (rad/s), its flash's half width (s),
## its turn drawn in POSES steps
const SPIN := Vector2(0.1, 0.3)
const TUMBLE := Vector2(0.25, 0.55)
const FLASH_HALF_S := 0.35
const POSES := 16
## how much more than the ship's own plane the nearest dust grows under a zoom
const DEPTH_ZOOM := 0.5
## round a ship, a label or a gauge: no dust within KEEP (px), thinning in over THIN
const KEEP := 14.0
const THIN := 30.0
## the middle band, as fractions of the arena's height (297 px of the view above
## the hand): the dust fades out over FEATHER px into it
const ARENA_H := 297.0
const SHOTS := Vector2(0.28, 0.78)
const FEATHER := 18.0
## how fast a mote's visibility may change, a second
const FADE_IN := 0.8
const FADE_OUT := 2.5
## the strip the motes wrap round, past each side of the view (px): wide enough
## that the wrap stays off screen until the dust has faded on a pull back
const WRAP := 300.0
## dust scattering the star's light toward you: up to this much brighter right
## in front of the star, over this reach (px)
const SCATTER := Vector2(1.1, 260.0)
## the steps a mote's place, light and glint must move past before they are
## shown moved (hysteresis: no A, B, A)
const HOLD_PX := 0.75
const HOLD_L := 0.035
const HOLD_G := 0.06
const HOLD_V := 0.05
const HOLD_A := 0.15

var sky: LocalSky = null
var view: Control = null
var _mat: ShaderMaterial
var _mm: MultiMesh
var _mmi: MultiMeshInstance2D
var _motes: Array = []
var _t := 0.0
var _key := ""
var _style := 0
var _buf := PackedFloat32Array()
## frames drawn (a mote's last step is counted in them)
var _n := 0
## the largest change of any mote's visibility in a frame, and how many frames
## changed one by more than ABRUPT (`LocalShot dustcheck`)
const ABRUPT := 0.1
var worst_step := 0.0
var abrupt := 0
## the rects drawn over last (`LocalShot dustcheck`): every mote's box, px from
## this control's global position
var boxes: Array[Rect2] = []
static var off := false
## the keep-outs by column of the view (`_keep_out`), and the view's width, this frame
var _cols: Array = []
var _vw := 960.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SH
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = _quad()
	_mmi = MultiMeshInstance2D.new()
	_mmi.multimesh = _mm
	_mmi.material = _mat
	_mmi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_mmi)


## One unit quad, -0.5..0.5, its UVs 0..1 left to right and top to bottom.
static func _quad() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _process(delta: float) -> void:
	if off:
		visible = false
		return
	if sky == null or sky.node == null or size.x <= 0.0:
		return
	var key := "%d|%s|%s" % [sky.node.index, sky.style, DisplaySettings.graphics_low]
	if key != _key:
		_key = key
		_seed_motes()
	var dt := minf(delta, 1.0 / 30.0)
	_n += 1
	if not DisplaySettings.reduced_motion:
		_t += dt
	# (PAINTED: the dust moves in held poses, eight a second; ONE every frame)
	var tt := floorf(_t * 8.0) / 8.0 if _style == 1 and not sky.one else _t
	var X := get_global_transform()
	var s_own := X.get_scale().x
	var Xi := X.affine_inverse()
	# THE ZOOM: how far the scene is pushed in (or pulled back), and the point it
	# is pushed in on, in the game's own px
	var zs := 1.0
	var zp := X.origin
	if is_instance_valid(sky) and not is_equal_approx(sky.zoom, 1.0):
		zs = sky.zoom
		zp = sky.scene_to_global(sky._zoom_to)
	# (pulled back toward the map's scale, the dust fades out: the map has none)
	var zv := 1.0 if zs >= 1.0 else smoothstep(0.55, 0.92, zs)
	var rects := _keep_out()
	# (the star where it is drawn, in the game's px)
	var star := sky.star_global()
	var step := 0.0
	boxes.clear()
	var n := 0
	var cap := _motes.size()
	if _buf.size() != cap * 16:
		_buf.resize(cap * 16)
	var origin := X.origin
	for m: Dictionary in _motes:
		var p := _rest_at(m, tt)
		# where the zoom puts it, and how big (the nearer, the more it grows)
		var ze := pow(zs, 1.0 + DEPTH_ZOOM * float(m.z)) if zs != 1.0 else 1.0
		var g := zp + (X * p - zp) * (ze / zs) if zs != 1.0 else X * p
		var R := float(m.r) * ze
		var kind := int(m.kind)
		# (far off the view's sides it only eases its visibility: no glint, no search, not drawn)
		var near := _near_view(g, ceilf(R) + 3.0)
		if near:
			_glint_step(m, kind, tt)
		var ext := _ext(kind, R, float(m.gl_shown))
		var want := _allow(p, float(m.ry), g, ext, _near_rects(g, ext, rects) if near else _NO_RECTS)
		var v: float = m.vis
		var nv := v + clampf(want - v, -FADE_OUT * dt, FADE_IN * dt)
		step = maxf(step, absf(nv - v))
		m.vis = nv
		if not near:
			m.v_shown = 0.0
			continue
		# Place is held until it moves a whole step, and two frames, or it reads as shimmer.
		# Why: docs/why/LocalDust.md#local-dust
		var sx: float = m.sx
		var sy: float = m.sy
		var lag := maxf(absf(g.x - sx), absf(g.y - sy))
		if is_nan(sx) or is_nan(sy) or (lag >= HOLD_PX and (_n - int(m.mf) >= 2 or lag > 2.5 or zs != 1.0)):
			if is_nan(sx) or absf(g.x - sx) >= HOLD_PX:
				sx = floorf(g.x) + 0.5
			if is_nan(sy) or absf(g.y - sy) >= HOLD_PX:
				sy = floorf(g.y) + 0.5
			m.mf = _n
		m.sx = sx
		m.sy = sy
		# ITS LIGHT: the star's light scattered toward you, the nearer it hangs in
		# front of the star the more; held until it moves a step
		var sd := Vector2(sx, sy).distance_to(star)
		var li := float(m.inten) * (1.0 + SCATTER.x * float(m.sk) * exp(-sd / SCATTER.y))
		if absf(li - float(m.l_shown)) > HOLD_L:
			m.l_shown = snappedf(li, HOLD_L * 0.5)
		# Visibility and lit side are held like the place, or a dither edge flickers a pixel.
		var show := nv * zv
		if show <= 0.002:
			m.v_shown = 0.0
			continue
		if absf(show - float(m.v_shown)) >= HOLD_V or (show >= 0.999 and float(m.v_shown) < 1.0):
			m.v_shown = minf(snappedf(show, HOLD_V * 0.5), 1.0)
		show = maxf(float(m.v_shown), 0.004)
		var c := Vector2(sx, sy)
		var ang := (star - c).angle()
		if absf(angle_difference(ang, float(m.a_shown))) >= HOLD_A:
			m.a_shown = ang
		ang = float(m.a_shown)
		# the quad: centre and size in this control's own px (its scale taken out)
		var lc := Xi * c
		var qx := (2.0 * ext.x + 1.0) / s_own
		var qy := (2.0 * ext.y + 1.0) / s_own
		var o := n * 16
		# (slots 1, 2, 4 and 6, no turn and no shear, stay the 0 the resize filled them with)
		_buf[o] = qx
		_buf[o + 3] = lc.x
		_buf[o + 5] = qy
		_buf[o + 7] = lc.y
		_buf[o + 8] = float(m.l_shown)
		_buf[o + 9] = float(m.gl_shown)
		_buf[o + 10] = show
		_buf[o + 11] = ext.x if kind == GRAIN else _pose(m, tt)
		_buf[o + 12] = R
		_buf[o + 13] = float(kind)
		_buf[o + 14] = float(m.seed)
		_buf[o + 15] = ang
		n += 1
		boxes.append(Rect2(c - ext - Vector2(0.5, 0.5) - origin, ext * 2.0 + Vector2.ONE))
	worst_step = maxf(worst_step, step)
	if step > ABRUPT:
		abrupt += 1
	if _mm.instance_count != cap:
		_mm.instance_count = cap
	# (only the first `n` drawn)
	_mm.buffer = _buf
	_mm.visible_instance_count = n
	var kp := PackedVector4Array()
	for r in rects:
		if kp.size() >= 40:
			break
		kp.append(Vector4(r.position.x - 1.0, r.position.y - 1.0, r.size.x + 2.0, r.size.y + 2.0))
	var nk := kp.size()
	kp.resize(40)
	_mat.set_shader_parameter("keep", kp)
	_mat.set_shader_parameter("n_keep", nk)
	_mat.set_shader_parameter("mod_col", _modulate_seen())
	var vp := get_viewport()
	if vp != null:
		_mat.set_shader_parameter("view_px", Vector2(vp.get_visible_rect().size))


## ITS GLINT, held a step: shown moved once it has moved HOLD_G, or gone once it is under it.
func _glint_step(m: Dictionary, kind: int, tt: float) -> void:
	var gl := _glint(m, kind, tt)
	if absf(gl - float(m.gl_shown)) > HOLD_G or (gl == 0.0 and float(m.gl_shown) < HOLD_G):
		m.gl_shown = gl


## The modulate the dust is drawn with, its own and its parents' (an eclipse's `LocalEclipse.dim_view`,
## a fade): the engine multiplies it into the motes' packed data, so the shader takes it back out and
## puts it on their light instead. Why: docs/why/LocalDust.md#modulate
func _modulate_seen() -> Color:
	var k := _mmi.self_modulate
	var n: Node = _mmi
	while n is CanvasItem:
		k *= (n as CanvasItem).modulate
		n = n.get_parent()
	return k


## Its sparkle or flash, 0..1, eased: a grain catching the star now and then (a sin^2 rise and fall);
## a chip's broad face square to the star once a tumble (only the chips with a face flat enough, `gw`).
static func _glint(m: Dictionary, kind: int, tt: float) -> float:
	var every := float(m.gw)
	if every <= 0.0:
		return 0.0
	if kind == CHIP:
		return pow(maxf(0.0, cos(float(m.gph) + float(m.tb) * tt)), float(m.fp))
	var s := fposmod(tt + float(m.gph) * every / TAU, every)
	return pow(sin(PI * s / float(m.gd)), 2.0) if s < float(m.gd) else 0.0


## A chip's pose for the shader: its turn step plus the length it is seen at (a tenth at a time).
## It moves on only in the frames its place does, so each change is one step, never two in a row.
## Why: docs/why/LocalDust.md#one-step-at-a-time
func _pose(m: Dictionary, tt: float) -> float:
	if int(m.mf) == _n or float(m.pose) < 0.0:
		var a := fposmod(float(m.sph) + float(m.spin) * tt, TAU)
		var fz := snappedf(0.45 + 0.54 * absf(cos(float(m.gph) + float(m.tb) * tt)), 0.1)
		m.pose = floorf(a / TAU * float(POSES)) + clampf(fz, 0.45, 0.99)
	return float(m.pose)


## How far a mote's quad reaches from its middle, px: a grain's pixel and its sparkle's cross (seen
## closer, a streak); a chip and its flash's spikes.
static func _ext(kind: int, R: float, gl: float) -> Vector2:
	if kind == CHIP:
		var e := ceilf(R) + (3.0 if gl > 0.0 else 1.0)
		return Vector2(e, e)
	return Vector2(ceilf(R) + 2.0, ceilf(R) + 2.0) if R > 1.2 else Vector2(2.0, 2.0)


func _h(a: int, b: int) -> float:
	return LocalSky.SkyBakeS.hash2(a, b)


## The dust of this system, layer by layer, and its colours.
func _seed_motes() -> void:
	_motes.clear()
	_style = {&"painted": 1, &"radiant": 2, DisplaySettings.ONE: 1}.get(sky.style, 0)
	var idx: int = sky.node.index
	var low := DisplaySettings.graphics_low
	var wind := 1.0 if _h(idx, 9) < 0.5 else -1.0
	var k := 0
	var sk := 1.8 if _style == 2 else 1.0
	for L: Array in LAYERS:
		var cnt: int = L[1] if low else L[0]
		for j in cnt:
			k += 1
			var hs := idx * 131 + k * 7
			var z := lerpf(L[3], L[4], _h(hs, 1))
			var depth_k := _h(hs, 2)
			var r := lerpf(L[5], L[6], depth_k)
			var kind: int = L[2]
			var mo := {
				"x": _h(hs, 5) * 2000.0, "y": _h(hs, 6), "z": z, "kind": kind, "r": r,
				"ry": r + (3.0 if kind == CHIP else 2.0), "inten": lerpf(L[7], L[8], _h(hs, 7)),
				"vx": lerpf(L[9], L[10], _h(hs, 8)) * wind,
				"f": lerpf(L[11], L[12], depth_k),
				"ph": _h(hs, 10) * 100.0, "bob": 0.8 + 2.2 * z,
				"seed": _h(hs, 11), "sk": sk * (1.0 if kind == CHIP else GRAIN_SCATTER),
				"gw": 1.0 if _h(hs, 4) < float(L[13]) else 0.0, "gph": _h(hs, 13) * TAU,
				"vis": 0.0, "sx": NAN, "sy": NAN, "l_shown": 0.0, "gl_shown": 0.0, "v_shown": 0.0, "a_shown": 0.0, "mf": -9,
			}
			_kind_fields(mo, kind, [_h(hs, 14), _h(hs, 15), _h(hs, 16), _h(hs, 17)])
			_motes.append(mo)
	_colours()


## A grain's sparkle (how often, `gw`, and how long, `gd`); a chip's tumble: its turn and its way round,
## its end over end, where it starts, and how sharp its flash is (`fp`: 0.3 at FLASH_HALF_S from its height).
static func _kind_fields(m: Dictionary, kind: int, h: Array[float]) -> void:
	if kind == GRAIN:
		m.gw = lerpf(SPARK_EVERY.x, SPARK_EVERY.y, h[0]) if float(m.gw) > 0.0 else 0.0
		m.gd = lerpf(SPARK_S.x, SPARK_S.y, h[1])
		return
	m.spin = lerpf(SPIN.x, SPIN.y, h[0]) * (1.0 if h[1] < 0.5 else -1.0)
	m.tb = lerpf(TUMBLE.x, TUMBLE.y, h[2])
	m.sph = h[3] * TAU
	m.fp = log(0.3) / log(cos(FLASH_HALF_S * float(m.tb)))
	m.pose = -1.0


## The light the system's dust gathers, by style.
func _colours() -> void:
	var look: Dictionary = sky._sky_look
	_mat.set_shader_parameter("style", _style)
	# its body: the cloud's own colour lifted, a warm grey in a clear sky; its
	# core: the star's light
	var g := Color("#c8bcb0")
	if sky._neb_mat != null and look.has("hue"):
		var hh: Vector3 = look.hue
		g = Color(hh.x, hh.y, hh.z).lerp(Color("#d8d0c8"), 0.45)
	var sl: Vector3 = sky.star_light()
	var core := Color(sl.x, sl.y, sl.z).lerp(Color(1, 1, 1), 0.55)
	if _style == 2:
		g = Color(sl.x, sl.y, sl.z).lerp(g, 0.4)
		core = Color(sl.x, sl.y, sl.z).lerp(Color(1, 1, 1), 0.35)
	_mat.set_shader_parameter("glow", Vector3(g.r, g.g, g.b))
	_mat.set_shader_parameter("core_col", Vector3(core.r, core.g, core.b))


## Where a mote is at rest: drift wrapped round a strip wider than the view, plus a bob.
func _rest_at(m: Dictionary, tt: float) -> Vector2:
	var w := size.x + WRAP * 2.0
	var x := fposmod(float(m.x) + float(m.vx) * tt - sky.cam_follow.x * float(m.f), w) - WRAP
	var hy: float = m.y
	var y: float
	var top := 8.0 + float(m.ry)
	if hy < 0.5:
		y = top + hy * 2.0 * maxf(ARENA_H * SHOTS.x - 14.0 - top, 4.0)
	else:
		y = ARENA_H * SHOTS.y + (hy - 0.5) * 2.0 * (ARENA_H * (1.0 - SHOTS.y) + 60.0)
	y += sin(tt * 0.15 + float(m.ph)) * float(m.bob)
	return Vector2(x, y)


## What the dust must keep clear of: every ship's picture, name, gauge, intent
## and chip in the view, in the game's own px.
func _keep_out() -> Array[Rect2]:
	var out: Array[Rect2] = []
	_vw = get_viewport_rect().size.x
	if view != null:
		_collect(view, out)
	# (the moon that crosses the sun, near it: a glint over it read as a star on its disc, Jon's Dec 16 note)
	var orb := sky.life.orbit() if sky != null and sky.life != null else null
	if orb != null and orb.moon_keep.has_area():
		var a := sky.scene_to_global(orb.moon_keep.position)
		var b := sky.scene_to_global(orb.moon_keep.end)
		out.append(Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs()))
	_columns(out)
	return out


## The keep-outs sorted into the view's columns, COL px wide from -COL_AT: each rect in every column a
## mote up to COL_EXT across could reach it from, so a mote searches only its own column's (`_allow`).
const COL := 48.0
const COL_AT := 64.0
const COL_EXT := 8.0


func _columns(rects: Array[Rect2]) -> void:
	var nc := int(ceilf((_vw + COL_AT * 2.0) / COL))
	while _cols.size() < nc:
		var col: Array[Rect2] = []
		_cols.append(col)
	for c: Array in _cols:
		c.clear()
	var reach := KEEP + THIN + COL_EXT
	for r in rects:
		var c0 := clampi(int(floorf((r.position.x - reach + COL_AT) / COL)), 0, nc - 1)
		var c1 := clampi(int(floorf((r.end.x + reach + COL_AT) / COL)), 0, nc - 1)
		for ci in range(c0, c1 + 1):
			(_cols[ci] as Array).append(r)


## The keep-outs a mote at `g` must search: its column's, or all of them for one wider than COL_EXT.
func _near_rects(g: Vector2, ext: Vector2, rects: Array[Rect2]) -> Array[Rect2]:
	var ci := int(floorf((g.x + COL_AT) / COL))
	if ext.x > COL_EXT or ci < 0 or ci >= _cols.size():
		return rects
	var col: Array[Rect2] = _cols[ci]
	return col


static func _xrect(xf: Transform2D, r: Rect2) -> Rect2:
	var a := xf * r.position
	var b := xf * r.end
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs())


func _collect(n: Node, out: Array[Rect2]) -> void:
	for c in n.get_children():
		if c == self or c == sky or not (c is CanvasItem) or not (c as CanvasItem).visible:
			continue
		# (a ship by the pixels it is drawn in, not its canvas: the canvas of a hull
		# fills its whole column, and kept the dust out of half the sky)
		if c is ShipView:
			out.append(_xrect((c as Control).get_global_transform(), (c as ShipView).ship_rect().grow(4.0)))
			continue
		if c is EnemyArt:
			out.append(_xrect((c as Control).get_global_transform(), Rect2((c as EnemyArt).used_rect()).grow(4.0)))
			continue
		if c is Label or c is ProgressBar or c is TextureRect or c is Button:
			var r := UiRect.of(c as Control)
			if r.size.x > 0.0 and r.size.y > 0.0:
				out.append(r)
			continue
		if c is Control and not (c is Container) and c.get_child_count() == 0 and (c as Control).size.x * (c as Control).size.y < 200000.0:
			out.append(UiRect.of(c as Control))
		_collect(c, out)


## A mote far off the view's sides (`ext` at least its quad's half size), out of reach of anything it
## keeps clear of, skips its glint, the search and the drawing (its visibility still eases).
const _NO_RECTS: Array[Rect2] = []


func _near_view(g: Vector2, ext: float) -> bool:
	var reach := KEEP + THIN + ext + 2.0
	return g.x > -reach and g.x < _vw + reach


## How visible a mote may be: 0 within KEEP of anything it must not cover, easing between.
func _allow(p: Vector2, ry: float, g: Vector2, ext: Vector2, rects: Array[Rect2]) -> float:
	var y := p.y
	var w := 1.0
	var lo := ARENA_H * SHOTS.x
	var hi := ARENA_H * SHOTS.y
	if y + ry > lo and y - ry < hi:
		var into := minf(y + ry - lo, hi - (y - ry))
		w = minf(w, clampf(1.0 - into / FEATHER, 0.0, 1.0))
	w = minf(w, clampf((y - ry) / 10.0, 0.0, 1.0))
	if w <= 0.0:
		return 0.0
	var reach := KEEP + THIN
	for r: Rect2 in rects:
		var dx := maxf(maxf(r.position.x - (g.x + ext.x), (g.x - ext.x) - r.end.x), 0.0)
		if dx >= reach:
			continue
		var dy := maxf(maxf(r.position.y - (g.y + ext.y), (g.y - ext.y) - r.end.y), 0.0)
		if dy >= reach:
			continue
		var d := sqrt(dx * dx + dy * dy)
		if d < KEEP:
			return 0.0
		w = minf(w, clampf((d - KEEP) / THIN, 0.0, 1.0))
	return w * w * (3.0 - 2.0 * w)
