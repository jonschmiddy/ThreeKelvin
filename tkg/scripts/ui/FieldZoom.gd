class_name FieldZoom
extends Node

## The field behind LOCAL, the map and the chart zoomed out a step a distance, as one picture,
## about your ship on the camera's own clock (`field_zoom.gdshaderinc` draws it).
## Why: docs/why/NavField.md#field-zoom

## How much farther out each distance shows the field: LOCAL 1, the map this, the chart its square.
const STEP := 2.0
## `-- fieldzoom=K` tunes the step without a rebuild; `fieldzoom=off` is the field as it was.
static var step := _step_arg()
## LOCAL's galaxy band, ours seen from inside: `-- fieldband=off` takes it away (Jon to pick)
static var band := not ("fieldband=off" in OS.get_cmdline_user_args())
## the sky's own seed in place of the run's (films and contact sheets of many runs), or -1
static var seed_override := -1
## DEPTH (Dec 10: "the objects in the back seem flat... is the depth? Is there parallax?"):
## bits A 1, B 2, C 4, all three on with no switch (Jon kept them: "Yeah land this is fire af").
## Films: `-- fielddepth=A|B|C|all|off`, any mix (`AB`), off round 4's
static var depth := _depth_arg()
## A: how far the hop's near layers lead it now (steps, 0 at rest) and the hop's centre
static var lead := 0.0
## THE WHEEL: how far the screen's camera has moved in since it took the field over (`NavField.sky_in`),
## 0 at rest on arrival; a hop eases it back to 0. Why: docs/why/NavField.md#wheel-parallax
static var wheel := 0.0
## the depth ideas on with no switch: all three
const DEPTH_KEPT := 7
## RADIANT'S SKY IN ONE LIGHT (Jon, Dec 12: "R3. oh my god"), lit from the galaxy's core; off only
## for the harness's films of today's beside it. Why: docs/why/NavField.md#one-light
static var one_light := true
## the repaints up now (weakrefs to their rects), for the harness to switch them
static var _repaints: Array = []
static var centre := Vector2.ZERO

## the field it zooms (`NavField`, its parent)
var field: NavField = null
## steps out from LOCAL as drawn: LOCAL 0, the map 1, the chart 2
var z := 0.0
## where the field stands: a world point x = sp * scale() + b, sp in px from the frame's centre
var b := Vector2.ZERO
## the hop followed, its step and progress when it was taken up, and the world point under your ship then
var _hop := ""
var _z0 := 0.0
var _e0 := 0.0
var _w := Vector2.ZERO
var _landed := false
## the wheel's zoom when the hop was taken up, and the screen last at rest (a cut sets the wheel's at once)
var _wheel0 := 0.0
var _rank := -1
## the values as last pushed, to tell a change
var _last := Vector4(-1.0, 0.0, 0.0, 0.0)
var _last_wheel := 0.0

const CENTRE := Vector2(480.0, 270.0)
## the map's clouds and the chart's galaxies, drawn over a sky's palette cut
const DEEP := preload("res://shaders/field_deep.gdshader")
const REPAINT := preload("res://shaders/sky_repaint.gdshader")
## what the deep layer takes from its far sky
## PAINTED's band memory (`SectorPainted.HOLD`)
const SectorPaintedS := preload("res://scripts/ui/sysmap/SectorPainted.gd")
const DEEP_KEYS: Array[String] = ["fz_on", "fz_s", "fz_b", "fz_deep", "fz_run", "fz_depth", "fz_lead", "fz_p", "fz_in", "u_skyPan", "u_skySeed", "u_bgOn"]


static func _step_arg() -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("fieldzoom="):
			var v := a.get_slice("=", 1)
			if v == "off":
				return 0.0
			if v.is_valid_float():
				return maxf(float(v), 1.0)
	return STEP


static func _depth_arg() -> int:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("fielddepth="):
			var v := a.get_slice("=", 1).to_upper()
			if v == "ALL":
				return 7
			return (1 if "A" in v else 0) | (2 if "B" in v else 0) | (4 if "C" in v else 0)
	return DEPTH_KEPT


## Whether the field zooms now: in every style, unless switched off.
static func zooming() -> bool:
	return step > 0.0


## World px a screen px at this step.
func scale() -> float:
	return pow(step, z)


func _ready() -> void:
	# (after the ladder has moved its camera this frame, and every LOCAL sky has stepped)
	process_priority = 1000


func _process(_delta: float) -> void:
	if field == null or not field.on or not field.visible or not zooming():
		_hop = ""
		return
	_follow()
	var now := Vector4(z, b.x, b.y, sky_seed())
	field.zoom_drawn(scale(), b, now != _last or wheel != _last_wheel)
	_last = now
	_last_wheel = wheel
	_push()


## The step this frame: on a calm hop the camera's own, about your ship; at rest the screen's own.
func _follow() -> void:
	var lad := ZoomLadder.active
	var cz := Vector3(0.0, 0.0, -1.0)
	if ZoomLadder.busy() and lad != null and lad.r_old >= ZoomLadder.CHART and lad.r_old <= ZoomLadder.LOCAL \
			and lad.r_new >= ZoomLadder.CHART and lad.r_new <= ZoomLadder.LOCAL:
		cz = lad.calm_zoom()
	lead = 0.0
	if cz.z < 0.0:
		_hop = ""
		var r := ZoomLadder.rank_of(Router.current)
		if r != _rank and _rank >= 0:
			# (a screen changed with no camera: the wheel's zoom goes under the cut)
			wheel = 0.0
		_rank = r
		if r >= ZoomLadder.CHART and r <= ZoomLadder.LOCAL:
			# (no camera to ride, reduced motion among them: the screen's own step, about the frame's centre)
			z = float(ZoomLadder.LOCAL - r)
			if r == ZoomLadder.LOCAL:
				b = Vector2.ZERO
		return
	var p := Vector2(cz.x, cz.y) - CENTRE
	var key := "%d:%d:%d" % [lad.get_instance_id(), lad.r_old, lad.r_new]
	if key != _hop:
		_hop = key
		_z0 = z
		_e0 = clampf(cz.z, 0.0, 0.999)
		_w = p * scale() + b
		_landed = false
		_wheel0 = wheel
	if _landed:
		return
	var k := clampf((cz.z - _e0) / (1.0 - _e0), 0.0, 1.0)
	z = lerpf(_z0, float(ZoomLadder.LOCAL - lad.r_new), k)
	# (A: the near layers ahead of the hop and the far behind, most mid-hop, none at either end)
	lead = (float(ZoomLadder.LOCAL - lad.r_new) - _z0) * sin(PI * k)
	# (the wheel's zoom on the screen left eased out over the hop: none on the screen arriving)
	wheel = _wheel0 * (1.0 - k)
	_rank = lad.r_new
	centre = p
	# (the world point under your ship stays under it: the camera's zoom; into LOCAL
	# it eases to where LOCAL's sky always stands, b 0, so LOCAL's sky is always its own)
	var w := _w
	if lad.r_new == ZoomLadder.LOCAL:
		var p1 := lad.calm_zoom_end() - CENTRE
		w = _w.lerp(p1, k)
	b = w - p * scale()
	# (landed, it stands: your ship settling on the screen arrived does not drag the sky)
	_landed = k >= 1.0


## The same step on every LOCAL sky up or coming, so LOCAL's stars stay the field's.
func _push() -> void:
	var screens: Array = [Router.current, ZoomLadder.prebuilt_screen()]
	var lad := ZoomLadder.active
	if ZoomLadder.busy() and lad != null:
		screens.append(lad.old)
		screens.append(lad.new)
	for s: Variant in screens:
		if not is_instance_valid(s) or not s is SectorScreen:
			continue
		var v: EncounterView = (s as SectorScreen).get("_view")
		if v == null or not is_instance_valid(v) or v.backdrop == null or not is_instance_valid(v.backdrop):
			continue
		sky_on(v.backdrop, scale(), b)


## A still field at scale `s` about the frame's centre (the title's): no hop's lead, no wheel.
static func set_rest(m: ShaderMaterial, s: float) -> void:
	set_on(m, s, Vector2.ZERO)
	m.set_shader_parameter("fz_lead", 0.0)
	m.set_shader_parameter("fz_p", Vector2.ZERO)
	m.set_shader_parameter("fz_in", 0.0)


## The field's zoom on a LOCAL sky (`LocalSky`): its far sky, its clouds and
## galaxies, and in PAINTED the band B's band memory draws (`sector_b_state`).
static func sky_on(sky: Node, s: float, at: Vector2) -> void:
	var m: Variant = sky.get("_far_mat")
	if not m is ShaderMaterial:
		return
	set_on(m as ShaderMaterial, s, at)
	deep_from(m as ShaderMaterial, sky.get("deep_mat"))
	var pt: Variant = sky.get("_pt")
	if pt is Dictionary and (pt as Dictionary).has("state"):
		var ms: ShaderMaterial = (pt as Dictionary).state
		# (A: the band at its own depth, as `local_far`'s, about the hop's centre)
		var sl := s * pow(step, -0.1 * lead) if depth & 1 else s
		var steps := log(s) / log(step) if step > 1.0 else 0.0
		# (B: the map's field slides its band as `local_far`'s, by B's share of the
		# pan; the field's own painted sky holds its camera, so it never slid)
		var bp := Vector2.ZERO
		if depth & 2 and bool(sky.get("field_only")):
			var pan: Variant = (m as ShaderMaterial).get_shader_parameter("u_skyPan")
			if pan is Vector2:
				bp = (pan as Vector2) * lerpf(0.08, 0.3, smoothstep(1.0, 2.0, steps)) * sl
		var fb := at + centre * (s - sl) - bp
		# (its band memory holds a block's step up to 40 frames, so a band that
		# zooms or slides trails its old place: no hold while it moves)
		# (and the wheel's share, as `fzM`'s for the band's own slide)
		var bf := lerpf(0.08, 0.3, smoothstep(1.0, 2.0, steps)) if depth & 2 else 0.10
		var fs := sl * (1.0 - bf * wheel)
		var moved: bool = ms.get_shader_parameter("fz_s") != fs or ms.get_shader_parameter("fz_b") != fb
		ms.set_shader_parameter("hold", 0.0 if moved else SectorPaintedS.HOLD)
		ms.set_shader_parameter("fz_s", fs)
		ms.set_shader_parameter("fz_b", fb)
		# (as `fzNear`: whole to the map, gone by the chart)
		ms.set_shader_parameter("band_k", 1.0 - smoothstep(1.0, 2.0, steps) if band else 0.0)


## The field's zoom set on a far sky's material (`local_far.gdshader`).
static func set_on(m: ShaderMaterial, s: float, at: Vector2) -> void:
	m.set_shader_parameter("fz_on", true)
	m.set_shader_parameter("fz_s", s)
	m.set_shader_parameter("fz_b", at)
	m.set_shader_parameter("fz_deep", step * step)
	m.set_shader_parameter("fz_band", 1.0 if band else 0.0)
	m.set_shader_parameter("fz_run", sky_seed())
	m.set_shader_parameter("fz_depth", depth)
	m.set_shader_parameter("fz_lead", lead)
	m.set_shader_parameter("fz_p", centre)
	m.set_shader_parameter("fz_in", wheel)


## THE RUN'S OWN SKY (Jon, Dec 10: "I want it to be different every time"): the
## run's galaxy seed, the same all run and for every co-op peer.
static func sky_seed() -> float:
	return float(posmod(seed_override if seed_override >= 0 else Run.galaxy_seed, 8191))


## The map's clouds and the chart's galaxies (`field_deep.gdshader`) in a sky's
## picture, just after `after` (its palette cut): their material.
static func deep_layer(after: CanvasItem) -> ShaderMaterial:
	var r := ColorRect.new()
	r.size = Vector2(960, 540)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = DEEP
	r.material = m
	after.get_parent().add_child(r)
	after.get_parent().move_child(r, after.get_index() + 1)
	m.set_meta(&"repaint", _repaint_after(r))
	OneStyle.dress_deep(m, repaint_of(m))
	return m


## RADIANT's one light (`one_light`): the sky drawn so far read back and lit again, just after the
## deep layer `r`, so before the sun, the worlds and the marks; hidden in any other style.
static func _repaint_after(r: ColorRect) -> ColorRect:
	var parent := r.get_parent()
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	parent.add_child(copy)
	parent.move_child(copy, r.get_index() + 1)
	var rp := ColorRect.new()
	rp.size = Vector2(960, 540)
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = REPAINT
	rp.material = m
	rp.set_meta(&"copy", copy)
	parent.add_child(rp)
	parent.move_child(rp, copy.get_index() + 1)
	_repaints = _repaints.filter(func(w: WeakRef) -> bool: return is_instance_valid(w.get_ref()))
	_repaints.append(weakref(rp))
	retake(rp)
	return rp


## A repaint (`_repaint_after`) shown in RADIANT and ONE only; in any other style it and its copy draw nothing.
static func retake(rp: ColorRect) -> void:
	var on := one_light and LocalSky.style_now() in [&"radiant", DisplaySettings.ONE]
	rp.visible = on
	(rp.get_meta(&"copy") as CanvasItem).visible = on
	OneStyle.gal_on(rp)


## ONE: the void its repaint leaves be, the painted sky's own (`sky_repaint`'s `void_c`).
static func one_void(deep: ShaderMaterial, c: Color) -> void:
	var rp := repaint_of(deep)
	if rp != null:
		(rp.material as ShaderMaterial).set_shader_parameter("void_c", Vector3(c.r, c.g, c.b))


## A sky's repaint (its deep layer's `deep`), or null.
static func repaint_of(deep: Variant) -> ColorRect:
	if not deep is ShaderMaterial or not (deep as ShaderMaterial).has_meta(&"repaint"):
		return null
	var rp: Variant = (deep as ShaderMaterial).get_meta(&"repaint")
	return rp as ColorRect if is_instance_valid(rp) else null


## Where a repaint's light (the galaxy's core), the play and the system's star's patch stand (game px).
static func repaint_lights(rp: ColorRect, core: Vector2, play: Vector2, calm: Vector3) -> void:
	var m := rp.material as ShaderMaterial
	m.set_shader_parameter("core_at", core)
	m.set_shader_parameter("play", play)
	m.set_shader_parameter("calm", calm)
	OneStyle.field_lights(rp, calm)


## The harness's: RADIANT's one light on or off (today's sky) on every repaint up now.
static func set_one_light(on: bool) -> void:
	one_light = on
	var live: Array = []
	for w: WeakRef in _repaints:
		var rp: Variant = w.get_ref()
		if rp is ColorRect and is_instance_valid(rp):
			retake(rp as ColorRect)
			live.append(w)
	_repaints = live


## The deep layer on its far sky's zoom and slide.
static func deep_from(far: ShaderMaterial, deep: Variant) -> void:
	if not deep is ShaderMaterial:
		return
	# (ONE's galaxies' own pass too, `OneStyle.dress_deep`)
	var twin: Variant = (deep as ShaderMaterial).get_meta(&"one_gal", null)
	for k: String in DEEP_KEYS:
		var v: Variant = far.get_shader_parameter(k)
		if v != null:
			(deep as ShaderMaterial).set_shader_parameter(k, v)
			if twin is ShaderMaterial:
				(twin as ShaderMaterial).set_shader_parameter(k, v)
	# (its repaint told how far the chart's galaxies are in, as `field_deep`'s: past the map)
	var rp := repaint_of(deep)
	if rp != null:
		var s: Variant = far.get_shader_parameter("fz_s")
		var on: Variant = far.get_shader_parameter("fz_on")
		var steps := 2.0 * log(float(s)) / log(step * step) if s != null and step > 1.0 else 0.0
		(rp.material as ShaderMaterial).set_shader_parameter("deep_k", smoothstep(1.0, 2.0, steps) if on == true else 0.0)
