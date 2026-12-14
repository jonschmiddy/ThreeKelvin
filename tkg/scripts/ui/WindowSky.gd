extends RefCounted

## A station window's sky in the render style (Jon, Dec 12: "it should match the renderer as well").
## SIMPLIFIED is the window as it was; PAINTED and RADIANT run their own sky pass over the window's
## sky layer, at the room's pixels, and the sun and world go over it. Drawn once, like the window.
## Why: docs/why/ExchangeScene.md#style

const SectorPaintedS := preload("res://scripts/ui/sysmap/SectorPainted.gd")
const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")


## What `dress` made in a window: the style, the front it went under, the nodes and the pass's own
## viewports (drawn in the same frame as the window's).
class Pass:
	var style: StringName = &"simplified"
	var front: SpaceBackdrop = null
	var nodes: Array[Node] = []
	var vps: Array[SubViewport] = []


## RADIANT's world, baked lit as RADIANT lights LOCAL's (`SpaceBackdrop.radiant_light`), in front of the
## system's cloud (`_cloud`; Jon, Dec 13). Why: docs/why/ExchangeScene.md#radiant
static func lit_world() -> bool:
	return LocalSky.style_now() in [&"radiant", DisplaySettings.ONE]


## The style's pass under `front` in `vp`, the window's own viewport, `front` set to its layer.
## In SIMPLIFIED nothing is made and `front` draws the whole sky, as it always did. `drawn` is
## called when a late part (RADIANT's cloud) is in, to draw the window again.
static func dress(vp: SubViewport, front: SpaceBackdrop, n: MapGen.MapNode, style: StringName,
		seen: Rect2, drawn := Callable()) -> Pass:
	var out := Pass.new()
	out.front = front
	front.layer = SpaceBackdrop.Layer.ALL
	if n == null or not style in [&"painted", &"radiant", DisplaySettings.ONE]:
		return out
	out.style = style
	front.layer = SpaceBackdrop.Layer.FRONT
	var back := SpaceBackdrop.new()
	back.layer = SpaceBackdrop.Layer.SKY
	back.size = Vector2(vp.size)
	if style == &"painted" or style == DisplaySettings.ONE:
		_painted(vp, back, n, seen, front.sun_at(), out, drawn, style == DisplaySettings.ONE)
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
## middle on the window's, or in a cloud its gas. Its memory is reset every draw, as nothing moves.
## ONE (`one`): the cloud RADIANT's, and over the paint the one light and the far picture's stars.
static func _painted(vp: SubViewport, back: SpaceBackdrop, n: MapGen.MapNode, seen: Rect2,
		sun: Vector2, out: Pass, drawn: Callable, one := false) -> void:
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
	# (the cloud over the stars in the far picture, as LOCAL's: the band memory bands it)
	var cloud := _cloud(vp, n, sun, drawn, v, one)
	if cloud != null:
		svp.add_child(cloud)
	var low := DisplaySettings.graphics_low
	var ms := SectorPaintedS.state_mat(v, T, svp.get_texture())
	ms.set_shader_parameter("clean_stars", one)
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
	if one:
		# (the one light over the paint, as RADIANT's is over its palette cut; its void B's)
		for c: Node in _one_light(blocks, n, seen, sun, Color(SectorPaintedS.SKY[0])):
			vp.add_child(c)
			out.nodes.append(c)
		out.nodes.append(OneStyle.stars_over(pr, svp.get_texture(), blocks, blocks))


## RADIANT: the one light (`sky_repaint`), the core where LOCAL puts it from the star, the key
## centred on the window, the void the window's own.
static func _radiant(vp: SubViewport, back: SpaceBackdrop, n: MapGen.MapNode, seen: Rect2,
		sun: Vector2, out: Pass, drawn: Callable) -> void:
	vp.add_child(back)
	out.nodes.append(back)
	var cloud := _cloud(vp, n, sun, drawn)
	if cloud != null:
		vp.add_child(cloud)
		out.nodes.append(cloud)
	for c: Node in _one_light(Vector2(vp.size), n, seen, sun):
		vp.add_child(c)
		out.nodes.append(c)


## The one light over what is drawn so far: its copy and its repaint, for the caller to add.
static func _one_light(size: Vector2, n: MapGen.MapNode, seen: Rect2, sun: Vector2,
		void_at: Variant = null) -> Array[Node]:
	var vc: Color = void_at if void_at is Color else RenderingServer.get_default_clear_color()
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	var rp := _rect(size)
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
	return [copy, rp]


## The cloud the station sits in, as LOCAL draws it in RADIANT, or on B's ramps given PAINTED's sky `v`
## (`SectorPainted.sky_of`), for the caller to place. Why: docs/why/ExchangeScene.md#painted-cloud
static func _cloud(vp: SubViewport, n: MapGen.MapNode, sun: Vector2, drawn: Callable,
		v: Variant = null, one := false) -> ColorRect:
	var lay := SystemLayout.of(n)
	var kind: String = LocalSky.KIND_NAMES[lay.star]
	var look := SkyBakeS.look_for(n, kind)
	if not look.has("neb"):
		return null
	var painted := v != null
	var m: ShaderMaterial = v._neb_mat if painted else ShaderMaterial.new()
	m.shader = LocalSky.NEB_SKY
	var sd := float(n.index % 97) * 0.731 + 3.0
	var ex: float = {NebulaField.Kind.REFLECTION: 0.8, NebulaField.Kind.EMISSION: 0.88}.get(int(look.neb), 1.0)
	var edge := lay.edge + 20.0
	var lit := one or not painted
	var at := {"kind": int(look.neb), "shape": int(look.shape), "hue": look.hue, "sd": sd, "radiant": lit,
		"exposure": ex * (0.86 if lit else 1.0), "cc_em": LocalSky.CC, "star_light": LocalSky.far_defaults(n).star_light,
		"bubble_r": 0.8 * edge * LocalSky.SPAN / maxf(edge, 120.0), "off": sun - LocalSky.CC,
		"time": 0.0, "low": LocalSky.gfx_low(), "star_at": sun, "zoom": 1.0, "lzoom": 1.0, "home_zoom": 1.0,
		"lscale": 1.35, "breath": 1.0, "hole_r": 116.0 * float(LocalSky.SUN_K.get(kind, 0.6))}
	for k: String in at:
		m.set_shader_parameter(k, at[k])
	if painted:
		m.set_shader_parameter("blk_flow", true)
		SectorPaintedS.paint_cloud(v)
		if one:
			m.set_shader_parameter("p_puffs", false)
	var r := _rect(Vector2(960, 540))
	r.material = m
	r.visible = false
	_bake_cloud(r, vp, int(look.neb), int(look.shape), sd, drawn, null if one else v)
	return r


## A frame later, so a style change's click holds only the world's bake: the cloud's field
## (`SkyBake.field`, a few frames) and in PAINTED its sheets (`bake_puffs`), then the window drawn.
static func _bake_cloud(r: ColorRect, vp: SubViewport, neb: int, shape: int, sd: float, drawn: Callable,
		v: Variant) -> void:
	await RenderingServer.frame_post_draw
	if not is_instance_valid(r) or r.get_parent() == null or not is_instance_valid(vp):
		return
	var bake := SkyBakeS.new()
	var host: Node = vp.get_parent() if vp.get_parent() != null else vp
	await bake.field(host, neb, shape, sd, LocalSky.CC)
	if not is_instance_valid(r) or bake.field0 == null:
		return
	var m := r.material as ShaderMaterial
	m.set_shader_parameter("t0", bake.field0)
	m.set_shader_parameter("t1", bake.field1)
	m.set_shader_parameter("t2", bake.field2)
	m.set_shader_parameter("ftex", Vector2(SkyBakeS.FIELD_W, SkyBakeS.FIELD_H))
	m.set_shader_parameter("fmb", float(SkyBakeS.FIELD_MB))
	if v != null:
		await SectorPaintedS.bake_puffs(v, bake.field0, host)
		if not is_instance_valid(r):
			return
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
