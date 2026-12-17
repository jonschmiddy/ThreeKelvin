class_name OneMotion
extends RefCounted

## ONE's motion (Jon's round 2 picks, Dec 14): the map's gas drifts, the core's disc turns, the pink
## knots breathe, a supernova lights the gas. ONE only; every other style never sets any of it.
## Why: docs/why/OneMotion.md

const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")

## the map gas's swirls (`one_map`'s): the sun's radius and the thick places', px, and the seconds a
## swirl takes to wind and unwind
const SWIRL_SUN := 160.0
const SWIRL_KNOT := 110.0
const SWIRL_PERIOD := 150.0
## the most the swirls and a layer's slide carry the gas, px (`one_map`'s `ONE_SWIRL_MOST` and
## `ONE_SLIDE_MOST`): together inside the bake's margin, less the 2 px a block it rounds to
const SWIRL_MOST := 44.0
const SLIDE_MOST := 40.0

## the map's clouds in a clear sky: how long after the map opens their swirls are found (the zoom in
## from LOCAL has settled by then, so the picture read is the map's own), s
const FIELD_FIND_AT := 2.0

## how much of round 4's drift the map's gas moves (`one_drift_k`): Jon, Dec 17, "like half to a 1/3 as
## much"; the harnesses' `driftk=half|third` until he picks, round 4's otherwise.
## Why: docs/why/OneMotion.md#less-drift
static func drift_k() -> float:
	if _drift_k < 0.0:
		_drift_k = 1.0
		for a: String in OS.get_cmdline_user_args():
			if a == "driftk=half":
				_drift_k = 0.5
			elif a == "driftk=third":
				_drift_k = 1.0 / 3.0
	return _drift_k
static var _drift_k := -1.0


## the map's last supernova, its light kept after its star goes
static var _nova_last: Dictionary = {}


static func on() -> bool:
	return OneStyle.on()


## The painted chart's place pass (`chart_b_place`, its `one_motion` part) each frame: on, and the
## supernova's age and place for its light (`ChartSky.supernova_at`, the chart's own).
static func chart(m: ShaderMaterial, g: Dictionary, t: float, calm: bool) -> void:
	if not on():
		return
	m.set_shader_parameter("u_one", true)
	var sn: Dictionary = {} if calm else ChartSky.supernova_at(g.b_sn, t, false)
	m.set_shader_parameter("u_one_sn", Vector4(-9.0, -9.0, -1.0, 0.0) if sn.is_empty() else Vector4(sn.xy.x, sn.xy.y, sn.age, 0.0))


## The map's cloud (`OneStyle.cut_map` each frame, `one_map.gdshaderinc`), `x` seconds after it opened: the drift's
## clock (the frame's own) and its swirls, and the supernova's place on the gas's sky and its age. Its
## light outlasts the star (`_Nova` lets its event go at 6.8 s). Why: docs/why/OneMotion.md#map-drift
static func map(m: ShaderMaterial, nova: Node2D, gas_off: Vector2, x: float) -> void:
	if not on():
		return
	if not DisplaySettings.reduced_motion:
		m.set_shader_parameter("one_drift", Vector2(x, 1.0))
		m.set_shader_parameter("one_drift_k", drift_k())
		_swirls(m, nova, gas_off, x)
	if nova == null:
		return
	var ev: Dictionary = nova.get("_ev")
	if not ev.is_empty():
		_nova_last = {"q": ev.q, "t0": ev.t0}
	var age: float = float(nova.get("view").wclock()) - float(_nova_last.get("t0", 0.0))
	if _nova_last.is_empty() or age > 20.0 or age < 0.0:
		m.set_shader_parameter("one_nova", Vector4(-9999.0, -9999.0, -1.0, 1.0))
		return
	var at: Vector2 = (_nova_last.q as Vector2) + (nova.get("off") as Vector2) - gas_off
	m.set_shader_parameter("one_nova", Vector4(at.x, at.y, age, 1.0))


## The swirls (`one_swirl`), set once a map round the sun's place on the gas's sky and the two thickest
## places in view. They are found in the bake a few frames after the map opens, so each starts unwound
## at the clock `x` it was found at (its phase), the sun's and the third one way and the second the other.
static func _swirls(m: ShaderMaterial, nova: Node2D, gas_off: Vector2, x: float) -> void:
	if m.has_meta(&"one_swirl"):
		return
	var v = nova.get("view") if nova != null else null
	# (the thick places are found in the baked cloud, so not before its bake is read back)
	if v == null or v._bake == null or v._bake.field_img0 == null:
		return
	var ph := -TAU * x / SWIRL_PERIOD
	var sun: Vector2 = v.star_exact(-1) - gas_off
	var sw := PackedVector4Array([Vector4(sun.x, sun.y, SWIRL_SUN, ph)])
	var img: Image = v._bake.field_img0
	# (a texel of the bake is a block of the gas's sky, `sky_nebula`'s `fuv`)
	var w: Rect2 = (v.window as Rect2).grow(-60.0)
	for q: Vector2 in _dense_knots(img, -Vector2(2.0, 2.0) * SkyBakeS.FIELD_MB, w.position - gas_off, w.size, sun, false):
		sw.append(Vector4(q.x, q.y, SWIRL_KNOT, ph + (PI if sw.size() == 1 else 0.0)))
	m.set_meta(&"one_swirl", sw)
	m.set_meta(&"one_swirl_x", x)
	m.set_shader_parameter("one_swirl_n", sw.size())
	sw.resize(3)
	m.set_shader_parameter("one_swirl", sw)


## The two places in view (`w_at`, `w_size`, on the gas's sky) where the cloud in `img` (a texel a block,
## its corner at `o`) is thickest over 32 px cells, clear of the sun's swirl and of each other: the bake's
## every channel summed, or (`hue`) a picture's colour, as the field's clouds are the sky's coloured gas.
static func _dense_knots(img: Image, o: Vector2, w_at: Vector2, w_size: Vector2, sun: Vector2, hue: bool) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var w := Rect2(w_at, w_size)
	var cells: Array = []
	for cy in range(0, img.get_height() - 16, 16):
		for cx in range(0, img.get_width() - 16, 16):
			var sp := Vector2(cx + 8, cy + 8) * 2.0 + o
			if not w.has_point(sp) or sp.distance_to(sun) < 200.0:
				continue
			var s := 0.0
			for yy in range(cy, cy + 16, 4):
				for xx in range(cx, cx + 16, 4):
					var c := img.get_pixel(xx, yy)
					s += (maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))) if hue else c.r + c.b + c.a
			cells.append([s, sp])
	cells.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for c: Array in cells:
		if out.size() >= 2:
			break
		if out.is_empty() or (c[1] as Vector2).distance_to(out[0]) > 220.0:
			out.append(c[1])
	return out


## The map's clouds in a clear sky (the field's far clouds, `deep`, drawn in `sky`), `x` seconds after the
## map `v` opened: the drift of the cloud a system sits in (`map`), the same clock, layers and swirls,
## its swirls round the sun's place and the field's two most coloured places once the map has settled.
## Still with reduced motion. Why: docs/why/OneMotion.md#map-clouds
static func field_clouds(deep: ShaderMaterial, sky: Node, v, x: float) -> void:
	if deep == null or not on():
		return
	if DisplaySettings.reduced_motion:
		deep.set_shader_parameter("one_drift", Vector2.ZERO)
		return
	deep.set_shader_parameter("one_drift", Vector2(x, 1.0))
	deep.set_shader_parameter("one_drift_k", drift_k())
	if deep.has_meta(&"one_swirl") or x < FIELD_FIND_AT or v == null:
		return
	# (the field's picture, a texel a block of the screen, read back once: none headless)
	var vp: Variant = sky.get("_scene")
	if DisplayServer.get_name() == "headless" or not vp is SubViewport:
		return
	var img: Image = (vp as SubViewport).get_texture().get_image()
	if img == null or img.is_empty():
		return
	var to_screen: Transform2D = (v as CanvasItem).get_global_transform_with_canvas()
	var sun: Vector2 = to_screen * (v.star_exact(-1) as Vector2)
	var win: Rect2 = to_screen * (v.window as Rect2).grow(-60.0)
	var ph := -TAU * x / SWIRL_PERIOD
	var sw := PackedVector4Array([Vector4(sun.x, sun.y, SWIRL_SUN, ph)])
	for q: Vector2 in _dense_knots(img, Vector2.ZERO, win.position, win.size, sun, true):
		sw.append(Vector4(q.x, q.y, SWIRL_KNOT, ph + (PI if sw.size() == 1 else 0.0)))
	deep.set_meta(&"one_swirl", sw)
	deep.set_meta(&"one_swirl_x", x)
	deep.set_shader_parameter("one_swirl_n", sw.size())
	sw.resize(3)
	deep.set_shader_parameter("one_swirl", sw)


## The map put away: the field's clouds still again, as LOCAL, the chart and every zoom between draw
## them, and their swirls found again on the next map.
static func field_clouds_off() -> void:
	var fs: Variant = Router.field.get("_painted") if Router.field != null and is_instance_valid(Router.field) else null
	if fs is LocalSky and is_instance_valid(fs) and (fs as LocalSky).deep_mat != null:
		var dm := (fs as LocalSky).deep_mat
		dm.set_shader_parameter("one_drift", Vector2.ZERO)
		dm.set_shader_parameter("one_swirl_n", 0)
		dm.remove_meta(&"one_swirl")
		dm.remove_meta(&"one_swirl_x")
