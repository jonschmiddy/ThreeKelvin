extends RefCounted

## A station window's sky in the render style (Jon, Dec 12: "it should match the renderer as well").
## SIMPLIFIED is the window as it was; PAINTED and RADIANT run their own sky pass over the window's
## sky layer, at the room's pixels, and the sun and world go over it. Drawn once, like the window.
## Why: docs/why/ExchangeScene.md#style

const SectorPaintedS := preload("res://scripts/ui/sysmap/SectorPainted.gd")
const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")
const TAKES: Array[String] = ["A", "B", "C"]


## What `dress` made in a window: the style, the front it went under, the nodes and the pass's own
## viewports (drawn in the same frame as the window's).
class Pass:
	var style: StringName = &"simplified"
	var front: SpaceBackdrop = null
	var nodes: Array[Node] = []
	var vps: Array[SubViewport] = []


## RADIANT's window take, for Jon's pick (`-- windowradiant=A|B|C`): "off", today's pass, if not
## given. A, the world lit as RADIANT lights LOCAL's; B, LOCAL's stars; C, the system's cloud as LOCAL
## draws it. Why: docs/why/ExchangeScene.md#radiant-takes
static func radiant_take() -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("windowradiant="):
			var t := a.trim_prefix("windowradiant=").to_upper()
			return t if t in TAKES else "off"
	return "off"


## Take A in force: the window's world baked lit as RADIANT lights LOCAL's (`SpaceBackdrop.radiant_light`).
static func lit_world() -> bool:
	return LocalSky.style_now() == &"radiant" and radiant_take() == "A"


## The style's pass under `front` in `vp`, the window's own viewport, `front` set to its layer.
## In SIMPLIFIED nothing is made and `front` draws the whole sky, as it always did. `drawn` is
## called when a take's late part (C's cloud) is in, to draw the window again.
static func dress(vp: SubViewport, front: SpaceBackdrop, n: MapGen.MapNode, style: StringName,
		seen: Rect2, drawn := Callable()) -> Pass:
	var out := Pass.new()
	out.front = front
	front.layer = SpaceBackdrop.Layer.ALL
	if n == null or (style != &"painted" and style != &"radiant"):
		return out
	out.style = style
	front.layer = SpaceBackdrop.Layer.FRONT
	var back := SpaceBackdrop.new()
	back.layer = SpaceBackdrop.Layer.SKY
	back.size = Vector2(vp.size)
	if style == &"painted":
		_painted(vp, back, n, seen, front.sun_at(), out)
	else:
		_radiant(vp, back, n, seen, front.sun_at(), out, drawn)
	back.setup(n)
	vp.move_child(front, -1)
	return out


## Everything `dress` made, gone, and `front` drawing the whole sky again.
static func undress(made: Pass) -> void:
	if made == null:
		return
	for c in made.nodes:
		if is_instance_valid(c):
			c.get_parent().remove_child(c)
			c.queue_free()
	made.nodes.clear()
	made.vps.clear()
	if is_instance_valid(made.front):
		made.front.layer = SpaceBackdrop.Layer.ALL


## PAINTED: B's band memory and paint (`SectorPainted`), one block a room pixel, the band and its
## middle on the window's. Its memory is reset every draw, as nothing in the window moves.
static func _painted(vp: SubViewport, back: SpaceBackdrop, n: MapGen.MapNode, seen: Rect2,
		sun: Vector2, out: Pass) -> void:
	var size := Vector2i(vp.size)
	var blocks := Vector2(size)
	var v := SectorPaintedS.sky_of(n)
	var T := SectorPaintedS.tables(v)
	var tvp := _vp(size)
	tvp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	vp.add_child(tvp)
	var svp := _vp(size)
	tvp.add_child(svp)
	svp.add_child(back)
	var low := DisplaySettings.graphics_low
	var ms := SectorPaintedS.state_mat(v, T, svp.get_texture())
	ms.set_shader_parameter("blocks", blocks)
	ms.set_shader_parameter("reset", true)
	ms.set_shader_parameter("low", low)
	# (the band at the size it is on LOCAL's screen, its middle the window's)
	ms.set_shader_parameter("fz_s", 0.5)
	ms.set_shader_parameter("fz_b", blocks * 0.5 - seen.get_center().floor() - Vector2(0.5, 0.5))
	ms.set_shader_parameter("star_px", sun * 2.0 + Vector2.ONE)
	ms.set_shader_parameter("sun_r", 4.0)
	var sr := _rect(blocks)
	sr.material = ms
	tvp.add_child(sr)
	var mp := SectorPaintedS.paint_mat(T, tvp.get_texture())
	mp.set_shader_parameter("blocks", blocks)
	mp.set_shader_parameter("star_at", sun * 2.0 + Vector2.ONE)
	mp.set_shader_parameter("low", low)
	var pr := _rect(blocks)
	pr.material = mp
	vp.add_child(pr)
	out.nodes = [tvp, pr]
	out.vps = [svp, tvp]


## RADIANT: the one light (`sky_repaint`), the core where LOCAL puts it from the star, the key
## centred on the window, the void the window's own.
static func _radiant(vp: SubViewport, back: SpaceBackdrop, n: MapGen.MapNode, seen: Rect2,
		sun: Vector2, out: Pass, drawn: Callable) -> void:
	var take := radiant_take()
	var vc := RenderingServer.get_default_clear_color()
	if take == "B":
		out.nodes.append(_local_stars(vp, n, seen, vc))
		back.layer = SpaceBackdrop.Layer.SKY_UNSTARRED
	vp.add_child(back)
	out.nodes.append(back)
	if take == "C":
		var cloud := _cloud(vp, n, sun, drawn)
		if cloud != null:
			out.nodes.append(cloud)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	vp.add_child(copy)
	var rp := _rect(Vector2(vp.size))
	var m := ShaderMaterial.new()
	m.shader = FieldZoom.REPAINT
	m.set_shader_parameter("void_c", Vector3(vc.r, vc.g, vc.b))
	var away := Vector2(-3000.0, -1500.0)
	if n.gal != Vector2.ZERO:
		away = -n.gal.normalized() * 3000.0
	var core := sun if SystemLayout.of(n).star == SystemLayout.StarKind.CORE else sun + away
	m.set_shader_parameter("core_at", core)
	m.set_shader_parameter("mid", seen.get_center())
	m.set_shader_parameter("calm", Vector3(sun.x, sun.y, 90.0))
	rp.material = m
	vp.add_child(rp)
	out.nodes.append_array([copy, rp])


## Take B: LOCAL's far sky behind the glass (`local_far`, as `NavField` draws it before a LOCAL sky is
## up), the run's field at LOCAL's rest, a game pixel a room pixel, on the window's own void.
static func _local_stars(vp: SubViewport, n: MapGen.MapNode, seen: Rect2, vc: Color) -> ColorRect:
	var r := _rect(Vector2(vp.size))
	var m := ShaderMaterial.new()
	m.shader = LocalSky.FAR
	var far := LocalSky.far_defaults(n)
	for k: String in far.keys():
		m.set_shader_parameter(k, far[k])
	m.set_shader_parameter("glow_k", 0.0)
	FieldZoom.set_rest(m, 1.0)
	m.set_shader_parameter("blocks", Vector2(vp.size))
	m.set_shader_parameter("block_px", 1.0)
	m.set_shader_parameter("centre", seen.get_center())
	var vl := vc.srgb_to_linear()
	m.set_shader_parameter("void_lin", Vector3(vl.r, vl.g, vl.b))
	r.material = m
	vp.add_child(r)
	return r


## Take C: the cloud the system sits in, as LOCAL draws it in RADIANT (`sky_nebula`, its field baked
## as LOCAL bakes it), lit from the window's star at LOCAL's rest; shown once its field is in. None in
## a clear sky.
static func _cloud(vp: SubViewport, n: MapGen.MapNode, sun: Vector2, drawn: Callable) -> ColorRect:
	var lay := SystemLayout.of(n)
	var kind: String = LocalSky.KIND_NAMES[lay.star]
	var look := SkyBakeS.look_for(n, kind)
	# (LOCAL's own two: the core's warm gas, a pulsar's remnant)
	if lay.star == SystemLayout.StarKind.CORE:
		look.merge({"neb": 5, "shape": 0, "hue": Vector3(0.62, 0.32, 0.2)}, true)
	elif lay.star == SystemLayout.StarKind.PULSAR:
		look.merge({"neb": NebulaField.Kind.REMNANT, "shape": 0, "hue": Vector3(0.3, 0.45, 0.95)}, true)
	if not look.has("neb"):
		return null
	var r := _rect(Vector2(960, 540))
	var m := ShaderMaterial.new()
	m.shader = LocalSky.NEB_SKY
	var sd := float(n.index % 97) * 0.731 + 3.0
	var ex: float = {NebulaField.Kind.REFLECTION: 0.8, NebulaField.Kind.EMISSION: 0.88}.get(int(look.neb), 1.0)
	var edge := lay.edge + 20.0
	var at := {"kind": int(look.neb), "shape": int(look.shape), "hue": look.hue, "sd": sd, "radiant": true,
		"exposure": ex * 0.86, "cc_em": LocalSky.CC, "star_light": LocalSky.far_defaults(n).star_light,
		"bubble_r": 0.8 * edge * LocalSky.SPAN / maxf(edge, 120.0), "off": sun - LocalSky.CC,
		"time": 0.0, "low": LocalSky.gfx_low(), "star_at": sun, "zoom": 1.0, "lzoom": 1.0, "home_zoom": 1.0,
		"lscale": 1.35, "breath": 1.0, "hole_r": 116.0 * float(LocalSky.SUN_K.get(kind, 0.6))}
	for k: String in at:
		m.set_shader_parameter(k, at[k])
	r.material = m
	r.visible = false
	vp.add_child(r)
	_bake_cloud(r, look, sd, drawn)
	return r


## The cloud's field baked (`SkyBake.field`, a few frames), then the cloud shown and the window drawn.
static func _bake_cloud(r: ColorRect, look: Dictionary, sd: float, drawn: Callable) -> void:
	var bake := SkyBakeS.new()
	var host: Node = r.get_parent().get_parent() if r.get_parent().get_parent() != null else r.get_parent()
	await bake.field(host, int(look.neb), int(look.shape), sd, LocalSky.CC)
	if not is_instance_valid(r) or bake.field0 == null:
		return
	var m := r.material as ShaderMaterial
	m.set_shader_parameter("t0", bake.field0)
	m.set_shader_parameter("t1", bake.field1)
	m.set_shader_parameter("t2", bake.field2)
	m.set_shader_parameter("ftex", Vector2(SkyBakeS.FIELD_W, SkyBakeS.FIELD_H))
	m.set_shader_parameter("fmb", float(SkyBakeS.FIELD_MB))
	r.visible = true
	if drawn.is_valid():
		drawn.call()


static func _vp(size: Vector2i) -> SubViewport:
	var s := SubViewport.new()
	s.size = size
	s.transparent_bg = false
	s.disable_3d = true
	s.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	s.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return s


static func _rect(size: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
