extends RefCounted

## A station window's sky in the render style (Jon, Dec 12: "it should match the renderer as well").
## SIMPLIFIED is the window as it was; PAINTED and RADIANT run their own sky pass over the window's
## sky layer, at the room's pixels, and the sun and world go over it. Drawn once, like the window.
## Why: docs/why/ExchangeScene.md#style

const SectorPaintedS := preload("res://scripts/ui/sysmap/SectorPainted.gd")


## What `dress` made in a window: the style, the front it went under, the nodes and the pass's own
## viewports (drawn in the same frame as the window's).
class Pass:
	var style: StringName = &"simplified"
	var front: SpaceBackdrop = null
	var nodes: Array[Node] = []
	var vps: Array[SubViewport] = []


## The style's pass under `front` in `vp`, the window's own viewport, `front` set to its layer.
## In SIMPLIFIED nothing is made and `front` draws the whole sky, as it always did.
static func dress(vp: SubViewport, front: SpaceBackdrop, n: MapGen.MapNode, style: StringName,
		seen: Rect2) -> Pass:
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
		_radiant(vp, back, n, seen, front.sun_at(), out)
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
		sun: Vector2, out: Pass) -> void:
	vp.add_child(back)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	vp.add_child(copy)
	var rp := _rect(Vector2(vp.size))
	var m := ShaderMaterial.new()
	m.shader = FieldZoom.REPAINT
	var vc := RenderingServer.get_default_clear_color()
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
	out.nodes = [back, copy, rp]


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
