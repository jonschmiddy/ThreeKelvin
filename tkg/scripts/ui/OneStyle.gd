class_name OneStyle
extends RefCounted

## ONE, a take for Jon to judge (Dec 13): PAINTED's palette, look and detail, SIMPLIFIED's stars and
## suns, RADIANT's depth and light. A harness's `style=one` only (`DisplaySettings.ONE`): never in
## Settings, never saved. Each style's own builder calls in here. Why: docs/why/OneStyle.md

const SunViewS := preload("res://scripts/ui/sysmap/SunView.gd")
const STARS_SH := preload("res://shaders/one_stars.gdshader")
const SectorPaintedS := preload("res://scripts/ui/sysmap/SectorPainted.gd")
## RADIANT's glow, with no star and no sun in its bright pass (`radiant_bright`'s cut) and no
## vibrance (it pushed B's blues electric)
const GLOW := {"clean_stars": true, "vib": 0.0}
## how far past a sun's disc its cut reaches (its own glow, `SunView`'s)
const SUN_CUT := 1.8
const LIGHT_SH := preload("res://shaders/one_light.gdshader")
## ROUND 2'S LIGHT TAKES for Jon to pick from (Dec 14), each 1-3, 0 or left out off:
## `-- onetake=sunlit:N,nebdepth:N,sunset:N,sunglow:N`. Why: docs/why/OneStyle.md#round-2-light-takes
static var takes: Dictionary[String, int] = _parse_takes()
## how far the sun's light reaches into its gas (`one_light`'s `reach_r`), in its drawn radii
const REACH_R := 14.0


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
	# (round 2's takes on the map's own cloud, over its paint: `cut_map` keeps its sun)
	if v._neb_mat != null:
		var lm := light_after(v._pt.rect, v.star_light(), take_of("sunlit"), 0, take_of("nebdepth"), (v._pt.svp as SubViewport).get_texture())
		if lm != null:
			v._pt["one"] = lm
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
	if not on():
		return
	var r := float(v.layout.star_r) * float(v.star_k()) / 2.0
	if v._pt.has("one"):
		(v._pt.one as ShaderMaterial).set_shader_parameter("sun_at", o / 2.0)
		(v._pt.one as ShaderMaterial).set_shader_parameter("sun_r", r)
		# (the core off past the sun the way the system lies from it, as LOCAL's one light)
		var away := Vector2(-3000.0, -1500.0)
		if v.node != null and v.node.gal != Vector2.ZERO:
			away = -v.node.gal.normalized() * 3000.0
		(v._pt.one as ShaderMaterial).set_shader_parameter("core_at", o / 2.0 + away)
	# (the field's clouds under the map lit by the same sun, its size the map's)
	var fs: Variant = Router.field.get("_painted") if Router.field != null and is_instance_valid(Router.field) else null
	if fs is LocalSky and is_instance_valid(fs):
		var frp := FieldZoom.repaint_of((fs as LocalSky).deep_mat)
		if frp != null and frp.has_meta(&"one"):
			(frp.get_meta(&"one") as ShaderMaterial).set_shader_parameter("sun_r", r)
	if v._glow == null or not (v.star is SunViewS):
		return
	var k: float = v.star_k() * SUN_CUT
	var b := Vector3.ZERO
	if v.star2 != null:
		b = Vector3(v.star2.position.x, v.star2.position.y, float(v.layout.star2_r) * k)
	RadiantGlow.cut_suns(v._glow, Vector3(o.x, o.y, float(v.layout.star_r) * k), b)



static func _parse_takes() -> Dictionary[String, int]:
	# (`band:0`: the band-edge fix off, for the 0 px check against round 1)
	var out: Dictionary[String, int] = {"sunlit": 0, "nebdepth": 0, "sunset": 0, "sunglow": 0, "band": 1}
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("onetake="):
			for part: String in a.substr(8).split(",", false):
				var kv := part.split(":")
				if kv.size() == 2 and out.has(kv[0]):
					out[kv[0]] = clampi(int(kv[1]), 0, 3)
	return out


## Take `name`'s variant in ONE (0 off).
static func take_of(name: String) -> int:
	return takes.get(name, 0) if on() else 0


## A sky's one light (`rp`, `FieldZoom._repaint_after`) in ONE: the band's edge smoothed (a fix, always),
## and the sun's light over it as the takes ask (`sky` its LocalSky). Why: docs/why/OneStyle.md#band-edge
static func dress_local(sky, rp: ColorRect) -> void:
	if not on() or rp == null:
		return
	(rp.material as ShaderMaterial).set_shader_parameter("one_band", take_of("band") > 0)
	var m := light_after(rp, sky._tint, take_of("sunlit"), 0 if sky.field_only else take_of("sunglow"), 0)
	if m != null:
		rp.set_meta(&"one", m)
		rp.set_meta(&"one_field", bool(sky.field_only))


## The light pass (`one_light`) just after `after`, reading the picture drawn so far: null when no take
## wants one, so ONE with no takes draws as it did.
static func light_after(after: CanvasItem, sun_col: Vector3, sunlit: int, sunglow: int, nebdepth: int, rad: Texture2D = null) -> ShaderMaterial:
	if sunlit == 0 and sunglow == 0 and nebdepth == 0:
		return null
	var parent := after.get_parent()
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	parent.add_child(copy)
	parent.move_child(copy, after.get_index() + 1)
	var r := ColorRect.new()
	r.name = "OneLight"
	r.size = Vector2(960, 540)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = LIGHT_SH
	m.set_shader_parameter("sun_col", sun_col)
	m.set_shader_parameter("reach_r", REACH_R)
	m.set_shader_parameter("sunlit", sunlit)
	m.set_shader_parameter("sunglow", sunglow)
	m.set_shader_parameter("nebdepth", nebdepth if rad != null else 0)
	if rad != null:
		m.set_shader_parameter("rad", rad)
	var vc := Color(SectorPaintedS.SKY[0])
	m.set_shader_parameter("void_c", Vector3(vc.r, vc.g, vc.b))
	r.material = m
	parent.add_child(r)
	parent.move_child(r, copy.get_index() + 1)
	return m


## Where the sun stands for a sky's light pass (`rp`'s): `at` game px, `r` its drawn radius (game px; 0
## keeps the last).
static func sun_to(rp: ColorRect, at: Vector2, r: float) -> void:
	if rp == null or not rp.has_meta(&"one"):
		return
	var m: ShaderMaterial = rp.get_meta(&"one")
	m.set_shader_parameter("sun_at", at)
	if r > 0.0:
		m.set_shader_parameter("sun_r", r)


## The map's field (`NavField`) points its one light (`FieldZoom.repaint_lights`): its sun where the map's
## stands (its size `cut_map`'s).
static func field_lights(rp: ColorRect, calm: Vector3) -> void:
	if rp != null and bool(rp.get_meta(&"one_field", false)) and calm.z > 0.0:
		sun_to(rp, Vector2(calm.x, calm.y), 0.0)


## A painted world (`SectorPainted.paint_world`) in ONE: LOCAL's take on its sunset line.
static func dress_world(v, node: Node) -> void:
	if on() and v is LocalSky and take_of("sunset") > 0:
		deep(node, "one_sunset", take_of("sunset"))
