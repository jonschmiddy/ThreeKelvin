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
## how far the sun's light reaches into its gas (`one_sun`'s `os_reach`), in its drawn radii
const REACH_R := 14.0
## the glow's threshold in an emission cloud round LOCAL (LocalSky's is 0.5). Why: docs/why/OneStyle.md#bright-cloud
const BRIGHT_THR := 0.85
const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")

## the test run's spike take (`onespikes=`), read once; -1 unread
static var _spikes := -1
## the test run's core map candidate (`onecoremap=`), read once; -1 unread
static var _coremap := -1
## the core map candidate: the hole's disc's light (linear, brightest 1), its reach in drawn radii, and the
## cloud's haze and floor (RADIANT's soft wash of before Nov 7). Why: docs/why/OneStyle.md#core-map
const CORE_LIGHT := Vector3(1.0, 0.42, 0.12)
const CORE_REACH := 22.0
const CORE_HAZE := 2.2
const CORE_FLOOR := 0.16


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
	# (the map's own cloud, over its paint, lit by its sun and as billows: `cut_map` keeps its sun)
	if v._neb_mat != null:
		v._pt["one"] = light_after(v._pt.rect, v.star_light(), true, false, true, (v._pt.svp as SubViewport).get_texture())
	if v._neb_mat != null and v.layout.star == SystemLayout.StarKind.CORE and core_map_take() == 1:
		v._neb_mat.set_shader_parameter("r_core_haze", CORE_HAZE)
		v._neb_mat.set_shader_parameter("r_floor", CORE_FLOOR)
		_sun_of(v._pt.one, CORE_LIGHT)
		(v._pt.one as ShaderMaterial).set_shader_parameter("os_reach", CORE_REACH)
	for sn: Variant in [v.star, v.star2]:
		if sn != null:
			deep(sn, "painted", false)
			spikes_of(sn)
	for w: Node in v._views.values():
		deep(w, "radiant", true)
	var look: Dictionary = v.GLOW_LOOK.merged(v.GLOW_GIANT, true) if v.layout.star == SystemLayout.StarKind.RED else v.GLOW_LOOK
	v._glow = RadiantGlow.wrap(v._scene, Vector2(960, 540), look.merged(GLOW, true))
	RadiantGlow.glow_mat(v._glow).set_shader_parameter("light", Vector2(v.CX, v.CY) / Vector2(960, 540))
	if v.layout.star == SystemLayout.StarKind.CORE:
		RadiantGlow.glow_mat(v._glow).set_shader_parameter("rays", v.GLOW_CORE_RAYS)
	elif v.layout.star == SystemLayout.StarKind.PULSAR:
		# (no rays at a pulsar: its beam fed them a flat grey wedge. Why: docs/why/OneStyle.md#a-pulsar-on-the-map)
		RadiantGlow.glow_mat(v._glow).set_shader_parameter("rays", 0.0)


## Jon's spike takes (Dec 14: "Maybe we keep the diffraction spikes less? And maybe intermittent?"), a
## test run's `onespikes=1|2|3` in ONE only; 0, the default, keeps the suns as SIMPLIFIED rolls them.
## Why: docs/why/OneStyle.md#spike-takes
static func spike_take() -> int:
	if _spikes < 0:
		_spikes = 0
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("onespikes="):
				_spikes = clampi(int(a.substr(10)), 0, 3)
	return _spikes if on() else 0


## The core map candidate (`onecoremap=1`, ONE only; Jon on the sweep's F4, Dec 14: "IDK what is even
## going on here?"): the core's map lit from the hole and its gas in the disc's light. 0 draws it as before.
## Why: docs/why/OneStyle.md#core-map
static func core_map_take() -> int:
	if _coremap < 0:
		_coremap = 0
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("onecoremap="):
				_coremap = clampi(int(a.substr(11)), 0, 1)
	return _coremap if on() else 0


## A sun in the sky (LOCAL's, the map's) takes the spike take; the panel's portraits never do.
static func spikes_of(sn: Variant) -> void:
	if sn is SunViewS:
		sn.spike_take = spike_take()


## A spiked sun's spikes and rays this moment under take `k` (`SunView.step`, after its own `arms`).
static func spikes_now(m: ShaderMaterial, p: Dictionary, arms: PackedVector4Array, t: float, k: int) -> void:
	var reach := 1.0
	var lit := 1.0
	var rays := float(p.rays)
	match k:
		1:
			# softer: the four long arms only, half as long and half as bright, and no rays
			for j in range(4, 8):
				arms[j] = Vector4(1e4, 0.0, 1.0, 0.0)  # (an arm pointed off the box draws nothing)
			m.set_shader_parameter("arms", arms)
			reach = 0.5
			lit = 0.5
			rays = 0.0
		2:
			# glint: today's, gone most of the time, flaring up now and then
			lit = glint(int(p.seed), t)
			reach = 0.35 + 0.65 * lit
			rays *= lit
		3:
			# rays: no hard spikes, the soft rays wheeling round it, brighter
			lit = 0.0
			rays = maxf(rays, 0.15) * 2.5
	m.set_shader_parameter("spikes", float(p.spikes) * reach if lit > 0.01 else 0.0)
	m.set_shader_parameter("spike_c", (p.spike_c as Vector3) * lit)
	m.set_shader_parameter("rays", rays)


## The glint take's flare at `t` s, 0 to 1: once in each 7 s at the sun's own moment in it, up in 0.3 s,
## held 0.2 s and gone over 1.4 s.
static func glint(seed: int, t: float) -> float:
	var n := floorf(t / 7.0)
	var x := t - (n * 7.0 + 0.5 + 4.5 * SkyBakeS.hash2(seed, int(n)))
	if x < 0.0 or x > 1.9:
		return 0.0
	if x < 0.3:
		return smoothstep(0.0, 0.3, x)
	return 1.0 - smoothstep(0.5, 1.9, x)


## The map's glow cut round its suns each frame (the sun at `o`, canvas px), its sun's light on its
## cloud and the field's, and its gas's motion (`OneMotion.map`).
static func cut_map(v, o: Vector2) -> void:
	if not on():
		return
	var r := float(v.layout.star_r) * float(v.star_k()) / 2.0
	if v._pt.has("one"):
		(v._pt.one as ShaderMaterial).set_shader_parameter("os_at", o / 2.0)
		(v._pt.one as ShaderMaterial).set_shader_parameter("os_r", r)
		# (the core off past the sun the way the system lies from it, as LOCAL's one light)
		var away := Vector2(-3000.0, -1500.0)
		if v.node != null and v.node.gal != Vector2.ZERO:
			away = -v.node.gal.normalized() * 3000.0
		# (the core map candidate: at the core the light is the hole's own, as LOCAL's one light has it)
		if v.layout.star == SystemLayout.StarKind.CORE and core_map_take() == 1:
			away = Vector2.ZERO
		(v._pt.one as ShaderMaterial).set_shader_parameter("core_at", o / 2.0 + away)
	if v._neb_mat != null:
		OneMotion.map(v._neb_mat, v._nova, v.neb_off(), v.wclock() - v._neb_t0)
	# (the field's clouds under the map lit by the same sun, its size the map's)
	var fs: Variant = Router.field.get("_painted") if Router.field != null and is_instance_valid(Router.field) else null
	if fs is LocalSky and is_instance_valid(fs):
		_sun_mats(FieldZoom.repaint_of((fs as LocalSky).deep_mat), "os_r", r)
		# (a red giant's light kept off the far clouds. Why: docs/why/OneStyle.md#a-giant-on-the-map)
		if v.layout.star == SystemLayout.StarKind.RED and (fs as LocalSky).deep_mat != null:
			(fs as LocalSky).deep_mat.set_shader_parameter("os_on", false)
	if v._glow == null or not (v.star is SunViewS):
		return
	var k: float = v.star_k() * SUN_CUT
	var b := Vector3.ZERO
	if v.star2 != null:
		b = Vector3(v.star2.position.x, v.star2.position.y, float(v.layout.star2_r) * k)
	RadiantGlow.cut_suns(v._glow, Vector3(o.x, o.y, float(v.layout.star_r) * k), b)


## A sky's one light (`rp`, `FieldZoom._repaint_after`) in ONE: the band's edge smoothed, the sun's light
## on its gas, and on LOCAL its glow (`sky` its LocalSky). The gas is the sky's own cloud where it sits
## in one (no band there), else the field's far clouds, lit as `field_deep` draws them, so the band is
## never lit. Why: docs/why/OneStyle.md#sunlit
static func dress_local(sky, rp: ColorRect) -> void:
	if not on() or rp == null:
		return
	(rp.material as ShaderMaterial).set_shader_parameter("one_band", true)
	var own_cloud: bool = sky._neb_mat != null and not sky.field_only
	var m := light_after(rp, sky._tint, own_cloud, not sky.field_only, false)
	if m != null:
		rp.set_meta(&"one", m)
	if own_cloud and int(sky._neb_mat.get_shader_parameter("kind")) == NebulaField.Kind.EMISSION:
		_bright_cloud(rp, m, sky._glow)
	var dm: ShaderMaterial = sky.deep_mat
	if not own_cloud and dm != null:
		_sun_of(dm, sky._tint)
		rp.set_meta(&"one_deep", dm)
	rp.set_meta(&"one_field", bool(sky.field_only))


## An emission cloud round LOCAL keeps its colours by its sun (the sweep's F9): the one light's lit side
## and its sun's added light rolled off short of white, and only the cloud's brightest gas in the glow.
## Why: docs/why/OneStyle.md#bright-cloud
static func _bright_cloud(rp: ColorRect, m: ShaderMaterial, glow: Variant) -> void:
	(rp.material as ShaderMaterial).set_shader_parameter("keep_col", true)
	if m != null:
		m.set_shader_parameter("keep_col", true)
	if glow is SubViewport:
		((glow as SubViewport).get_node("Bright") as ColorRect).material.set_shader_parameter("thr", BRIGHT_THR)


## The light pass (`one_light`) just after `after`, reading the picture drawn so far: null when it
## would light nothing.
static func light_after(after: CanvasItem, sun_col: Vector3, sunlit: bool, sunglow: bool, nebdepth: bool, rad: Texture2D = null) -> ShaderMaterial:
	if not sunlit and not sunglow and not (nebdepth and rad != null):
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
	if sunlit:
		_sun_of(m, sun_col)
	m.set_shader_parameter("os_col", sun_col)
	m.set_shader_parameter("sunglow", sunglow)
	m.set_shader_parameter("nebdepth", nebdepth and rad != null)
	if rad != null:
		m.set_shader_parameter("rad", rad)
	var vc := Color(SectorPaintedS.SKY[0])
	m.set_shader_parameter("void_c", Vector3(vc.r, vc.g, vc.b))
	r.material = m
	parent.add_child(r)
	parent.move_child(r, copy.get_index() + 1)
	return m


## `m`'s sun's light on its gas on (`one_sun`), in `sun_col`.
static func _sun_of(m: ShaderMaterial, sun_col: Vector3) -> void:
	m.set_shader_parameter("os_on", true)
	m.set_shader_parameter("os_col", sun_col)
	m.set_shader_parameter("os_reach", REACH_R)


## `key` set on the sun of a sky's light pass and of its far clouds (`rp`'s).
static func _sun_mats(rp: ColorRect, key: String, value: Variant) -> void:
	if rp == null:
		return
	for k: StringName in [&"one", &"one_deep"]:
		if rp.has_meta(k):
			(rp.get_meta(k) as ShaderMaterial).set_shader_parameter(key, value)


## Where the sun stands for a sky's light (`rp`'s): `at` game px, `r` its drawn radius (game px; 0
## keeps the last).
static func sun_to(rp: ColorRect, at: Vector2, r: float) -> void:
	_sun_mats(rp, "os_at", at)
	if r > 0.0:
		_sun_mats(rp, "os_r", r)


## The map's field (`NavField`) points its light (`FieldZoom.repaint_lights`): its sun where the map's
## stands (its size `cut_map`'s).
static func field_lights(rp: ColorRect, calm: Vector3) -> void:
	if rp != null and bool(rp.get_meta(&"one_field", false)) and calm.z > 0.0:
		sun_to(rp, Vector2(calm.x, calm.y), 0.0)


## A painted world (`SectorPainted.paint_world`) in ONE: on LOCAL the light falls across it as SIMPLIFIED
## and RADIANT show it, with no hard highlight oval (the map's small worlds keep theirs).
## Why: docs/why/OneStyle.md#the-oval
static func dress_world(v, node: Node) -> void:
	if on() and v is LocalSky:
		deep(node, "one_lit", true)
