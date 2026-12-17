class_name RadiantGlow
extends RefCounted

## RADIANT'S GLOW AND COLOUR (direction C, Nov 7): one pass over a palette-cut picture,
## bright things glow in stepped dithered halos, the key light's rays, deep coloured darks.
## A glow viewport wraps the picture's own (`wrap`); built in no other style.
## Why: docs/why/RadiantGlow.md#radiant-glow

const BRIGHT_SH := preload("res://shaders/radiant_bright.gdshader")
const GLOW_SH := preload("res://shaders/radiant_glow.gdshader")
const CoreLegacyS := preload("res://scripts/ui/sysmap/CoreLegacy.gd")
## The `look` keys that are the bright pass's (`radiant_bright`); ONE adds its star cut.
const BRIGHT_KEYS := ["thr", "knee", "hue_k", "clean_stars", "canvas"]


## `inner` moved into a new glow viewport of its size, which takes its place
## among its parent's children. `canvas`: the size the picture is drawn at in
## its own canvas (the scene's 960x540 over 480x270 blocks; the chart's blocks
## as they are). `look`: `radiant_glow` uniforms for this view.
static func wrap(inner: SubViewport, canvas: Vector2, look: Dictionary = {}) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = "RadiantGlow"
	vp.size = inner.size
	if inner.size_2d_override != Vector2i.ZERO:
		vp.size_2d_override = inner.size_2d_override
		vp.size_2d_override_stretch = true
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var parent := inner.get_parent()
	if parent != null:
		var at := inner.get_index()
		parent.remove_child(inner)
		parent.add_child(vp)
		parent.move_child(vp, at)
	vp.add_child(inner)
	var mb := ShaderMaterial.new()
	mb.shader = BRIGHT_SH
	mb.set_shader_parameter("src", inner.get_texture())
	var b := ColorRect.new()
	b.name = "Bright"
	b.size = canvas
	b.material = mb
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.add_child(b)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	vp.add_child(copy)
	var mg := ShaderMaterial.new()
	mg.shader = GLOW_SH
	mg.set_shader_parameter("src", inner.get_texture())
	mg.set_shader_parameter("size", Vector2(inner.size))
	for k in look:
		if k in BRIGHT_KEYS:
			mb.set_shader_parameter(k, look[k])
		else:
			mg.set_shader_parameter(k, look[k])
	var g := ColorRect.new()
	g.name = "Glow"
	g.size = canvas
	g.material = mg
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.add_child(g)
	return vp


## The glow pass's material, to set its light, anchor or look each frame.
static func glow_mat(vp: SubViewport) -> ShaderMaterial:
	if vp == null or not vp.has_node("Glow"):
		return null
	return (vp.get_node("Glow") as ColorRect).material as ShaderMaterial


## The glow's light on the sun each frame: its place `light` (uv), its pulse, its hole.
static func follow(vp: SubViewport, star: Node, light: Vector2) -> void:
	var gm := glow_mat(vp)
	gm.set_shader_parameter("light", light)
	gm.set_shader_parameter("pulse", sun_pulse(star))
	gm.set_shader_parameter("hole", hole_of(star))


## ONE: the bright pass's cut round the suns (`radiant_bright`'s `sun_cut`, canvas px).
static func cut_suns(vp: SubViewport, a: Vector3, b: Vector3 = Vector3.ZERO) -> void:
	if vp == null or not vp.has_node("Bright"):
		return
	var m := (vp.get_node("Bright") as ColorRect).material as ShaderMaterial
	m.set_shader_parameter("sun_cut", a)
	m.set_shader_parameter("sun2_cut", b)


## A new size (blocks; `canvas` as in `wrap`): the chart's viewport follows the screen.
static func resize(vp: SubViewport, blocks: Vector2i, canvas: Vector2) -> void:
	vp.size = blocks
	(vp.get_node("Bright") as ColorRect).size = canvas
	(vp.get_node("Glow") as ColorRect).size = canvas
	glow_mat(vp).set_shader_parameter("size", Vector2(blocks))


## A SUN'S BREATH NOW, for the glow's `pulse`: its corona's strength against its
## steady one -- the flicker (`SunView.step`'s `flick`, over its steady warmth) and
## the breath (`c_breath`, which the corona's glow takes 1.33 times). 1 for anything
## not a sun. (A+B+C, Nov 7: the steps hold still while the light breathes.)
static func sun_pulse(sun: Node) -> float:
	if sun == null or not is_instance_valid(sun):
		return 1.0
	var m: Variant = sun.get("_mat")
	if not (m is ShaderMaterial):
		return 1.0
	var sm := m as ShaderMaterial
	var p: Variant = sun.get("P")
	var warm := float((p as Dictionary).get("warm", 1.0)) if p is Dictionary else 1.0
	var fl: Variant = sm.get_shader_parameter("flick")
	var br: Variant = sm.get_shader_parameter("c_breath")
	var f := (float(fl) / maxf(warm, 1e-3)) if fl != null else 1.0
	var b := float(br) if br != null else 1.0
	return clampf(f * (1.0 + (b - 1.0) * 1.33), 0.5, 2.0)


## A BLACK HOLE'S SHADOW FOR THE GLOW'S `hole` (blocks; 0 for anything else): the
## shared hole (`CoreLegacy`) at its drawn size, times `HOLE_K` so the glow stays out
## of the shadow's lensed rim too. Without it the glow of the disc filled the shadow
## orange on the sector map and LOCAL (A+B+C review, Nov 7: (67,32,8) where A has
## (9,7,4)); only the chart set it.
const HOLE_K := 1.35
static func hole_of(star: Node) -> float:
	if star == null or not is_instance_valid(star) or not (star is CoreLegacyS):
		return 0.0
	return CoreLegacyS.SHADOW * float(star.get("zoom")) * float(star.get("hole_k")) * 0.5 * HOLE_K
