class_name OneStyle
extends RefCounted

## ONE, a take for Jon to judge (Dec 13): PAINTED's palette, look and detail, SIMPLIFIED's stars and
## suns, RADIANT's depth and light. A harness's `style=one` only (`DisplaySettings.ONE`): never in
## Settings, never saved. Each style's own builder calls in here. Why: docs/why/OneStyle.md

const SunViewS := preload("res://scripts/ui/sysmap/SunView.gd")
const STARS_SH := preload("res://shaders/one_stars.gdshader")
## RADIANT's glow, with no star and no sun in its bright pass (`radiant_bright`'s cut) and no
## vibrance (it pushed B's blues electric)
const GLOW := {"clean_stars": true, "vib": 0.0}
## how far past a sun's disc its cut reaches (its own glow, `SunView`'s)
const SUN_CUT := 1.8


static func on() -> bool:
	return DisplaySettings.one()


## A shader setting on every material under `n` (a sun's box and corona, a world and its rings).
static func deep(n: Node, key: String, value: Variant) -> void:
	if n is CanvasItem and (n as CanvasItem).material is ShaderMaterial:
		((n as CanvasItem).material as ShaderMaterial).set_shader_parameter(key, value)
	for c in n.get_children():
		deep(c, key, value)


## A painted scene `v` (`SectorPainted.build`) made ONE: plain stars and no halo rings in its band
## memory, its cloud RADIANT's as lit (no puffs: the band memory bands it), and, after `after`, the far
## picture's own stars over the paint (none given: none drawn). Why: docs/why/OneStyle.md#order
static func take(v, after: CanvasItem = null) -> void:
	if not on():
		return
	var pt: Dictionary = v._pt
	(pt.state as ShaderMaterial).set_shader_parameter("clean_stars", true)
	if v._neb_mat != null:
		(v._neb_mat as ShaderMaterial).set_shader_parameter("radiant", true)
		(v._neb_mat as ShaderMaterial).set_shader_parameter("p_puffs", false)
	if after != null:
		pt["stars"] = stars_over(after, (pt.svp as SubViewport).get_texture(), Vector2(480, 270), Vector2(960, 540))
		after.get_parent().move_child(pt.stars, after.get_index() + 1)


## The far picture `src`'s stars (`one_stars`, `blocks` of it) in a rect of `size`, added after `after`.
static func stars_over(after: Node, src: Texture2D, blocks: Vector2, size: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.name = "OneStars"
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = STARS_SH
	m.set_shader_parameter("src", src)
	m.set_shader_parameter("blocks", blocks)
	r.material = m
	after.get_parent().add_child(r)
	return r


## The sector map (`SystemView.show_system`, built PAINTED): SIMPLIFIED's suns and its small glow round
## them on the sky, RADIANT's cloud (its key, its shafts for shadows), lit worlds and glow.
static func dress_map(v) -> void:
	if not on():
		return
	v._sky_mat.set_shader_parameter("painted", false)
	if v._neb_mat != null:
		var m: ShaderMaterial = v._neb_mat
		m.set_shader_parameter("exposure", float(m.get_shader_parameter("exposure")) * 0.86)
		m.set_shader_parameter("r_key", v.SECTOR_KEY_PX)
		v._shadows.visible = false
	# (no stars of its own over the paint: the map's are the field's, `NavField`)
	take(v)
	for sn: Variant in [v.star, v.star2]:
		if sn != null:
			deep(sn, "painted", false)
	for w: Node in v._views.values():
		deep(w, "radiant", true)
	var look: Dictionary = v.GLOW_LOOK.merged(v.GLOW_GIANT, true) if v.layout.star == SystemLayout.StarKind.RED else v.GLOW_LOOK
	v._glow = RadiantGlow.wrap(v._scene, Vector2(960, 540), look.merged(GLOW, true))
	RadiantGlow.glow_mat(v._glow).set_shader_parameter("light", Vector2(v.CX, v.CY) / Vector2(960, 540))
	if v.layout.star == SystemLayout.StarKind.CORE:
		RadiantGlow.glow_mat(v._glow).set_shader_parameter("rays", v.GLOW_CORE_RAYS)


## The map's glow cut round its suns each frame (the sun at `o`, canvas px).
static func cut_map(v, o: Vector2) -> void:
	if not on() or v._glow == null or not (v.star is SunViewS):
		return
	var k: float = v.star_k() * SUN_CUT
	var b := Vector3.ZERO
	if v.star2 != null:
		b = Vector3(v.star2.position.x, v.star2.position.y, float(v.layout.star2_r) * k)
	RadiantGlow.cut_suns(v._glow, Vector3(o.x, o.y, float(v.layout.star_r) * k), b)

