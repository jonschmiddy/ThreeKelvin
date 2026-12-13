class_name NavField
extends Control

## One star field sits behind LOCAL, map and chart so a hop changes what is in front, never it.
## It is LOCAL's own far sky, drawn the same way, so LOCAL's stars match it pixel for pixel.
## Why: docs/why/NavField.md#navigation-field

const FAR := preload("res://shaders/local_far.gdshader")
const GRADE := preload("res://shaders/local_grade.gdshader")
const PALETTE := preload("res://shaders/map_palette.gdshader")
const KEY := preload("res://shaders/nav_key.gdshader")
const EXT := preload("res://shaders/nav_ext.gdshader")
## the map's own sky's slide (`PARALLAX_AT`)
const SystemViewS := preload("res://scripts/ui/sysmap/SystemView.gd")
## how far in from a picture's edge what it holds fades out (px), never cut
const EDGE_FADE := 24.0
## RADIANT in a cloud: the map's gas fades this little at the screens' area edges (px).
## Why: docs/why/NavField.md#radiant-cloud-edge
const RADIANT_AREA_FADE := 4.0


## THE SWITCH: `-- field=off` puts the map's and the chart's own skies back, in
## their opaque frames (a harness's before).
static func used() -> bool:
	return not ("field=off" in OS.get_cmdline_user_args() or harness_off)


## A harness's own `field=off`, for a screen built after it is set: `BallHaloTest`
## judges a ball's light on the chart's own sky, not on the field let through it.
static var harness_off := false


## The map's or the chart's picture keyed onto the field (its empty sky let
## through).
static func key_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = KEY
	m.set_shader_parameter("fade", EDGE_FADE)
	return m


## Plates let the field through at LOCAL's drawer alpha (Jon, Oct 18), above `UITheme.PANEL_A`.
## Why: docs/why/NavField.md#glass-plates
const PLATE_A := 0.80


## The plates' one look: the panel's colour at `PLATE_A`, its line, its margins
## (`Widgets.panel_with`'s, so nothing on them moves).
static func plate_style() -> StyleBoxFlat:
	return UITheme.flat(Color(UITheme.PANEL, PLATE_A), UITheme.LINE, 0, 12, 12)


## The toolbar row sits on a plate padded 12 px to the sides, less above and below (Jon, Oct 18).
## Why: docs/why/NavField.md#toolbar-plate
const ROW_PAD_V := 5
static func row_plate(row: Control) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := plate_style()
	# (hugging the row top and bottom: Jon, "a bit excessive on the height")
	sb.content_margin_top = ROW_PAD_V
	sb.content_margin_bottom = ROW_PAD_V
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(row)
	return pc


## A picture's frame on the field: its margin alone, no line, nothing filled,
## so the stars inside it and round it are the same stars.
static func window_style() -> StyleBox:
	# (no line either: Jon, Oct 18, "why is there a box around the galaxy
	# panel?" -- the picture's edge is its soft fade, `nav_key.gdshader`)
	var sb := StyleBoxEmpty.new()
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	return sb

## the system it is the sky of (`setup`), and whose LOCAL sky last fed it
var node_index := -1
## counts every time what it draws changed (a new system, LOCAL's sky copied
## with a difference): the harness holds a hop to it not moving
var version := 0
## whether it is drawn: under LOCAL, the map and the chart (`Router`)
var on := false
## The field's layers slide by each screen's own pan, and hold still through a move (Jon).
## Why: docs/why/NavField.md#field-drift
var pan := Vector2.ZERO
const MAP_K := 0.9
## the screen moving it now and the field's slide when it took over
var _pan_src: Object = null
var _pan_base := Vector2.ZERO
var _drift_off := "drift=off" in OS.get_cmdline_user_args()
## THE WHEEL (Jon, Dec 12: "All the stars move in one direction"): the screen's own zoom
## since it took over, each layer moving in on the focus by its depth. Why: docs/why/NavField.md#wheel-parallax
var sky_in: float:
	get:
		return FieldZoom.wheel
## that screen's view when it took over (its zoom, where its zoom's origin stood from the
## field's centre), and the share of its camera the field takes
var _view0 := Vector3.ZERO
var _share := 1.0

var _box: SubViewportContainer = null
var _scene: SubViewport = null
var _far: ColorRect = null
var _far_mat: ShaderMaterial = null
var _grade_mat: ShaderMaterial = null
var _pal: ColorRect = null
var _pal_mat: ShaderMaterial = null
var _copy2: BackBufferCopy = null
## the deep field, over the palette's cut in its own steps (`FieldZoom`)
var _deep_mat: ShaderMaterial = null
## the uniforms as last drawn, to tell a change
var _sig := ""
var _enabled := true
## PAINTED (styles:now): the field through the style's own whole pass, a LOCAL
## sky of its own with nothing in front of its far sky (`LocalSky.field_only`)
var _painted: LocalSky = null
var _style: StringName = &""
## zoomed out a step a distance (`FieldZoom`), on the camera's clock
var zoom: FieldZoom = null
## RADIANT (`-- stylefield=on`): the picture glowed as LOCAL's sky is, drawn when the picture is, and
## frames left to draw it in. Why: docs/why/NavField.md#style-field
var _glow: SubViewport = null
var _glow_n := 0
## the title's PAINTED twinkles: its clock, and the pose last drawn
var _t := 0.0
var _pose := -1
## THE TITLE'S (`LauncherScreen`; Jon, Dec 12: "the title menu should match the starchart, right?"):
## the chart's field, still, under no system. Why: docs/why/NavField.md#title-field
var title := false
## the title's galaxy (`LauncherScreen`), whose core lights a take's repaint there
var core_of: MapChart = null
## a take's light and core (`-- stylefield=P1..R3`; window px), eased across a hop, and as last drawn
var _lights := Vector4(INF, 0.0, 0.0, 0.0)
var _lights_drawn := Vector4(INF, 0.0, 0.0, 0.0)
## the title's void (linear): the chart's as each style's palette or paint leaves it, (4, 4, 12),
## (9, 12, 20) and (4, 4, 4) in sRGB, with no system's palette here to cut it to that
const TITLE_VOID := {&"simplified": Vector3(0.00121, 0.00121, 0.00367), &"painted": Vector3(0.00274, 0.00368, 0.0070),
	&"radiant": Vector3(0.00121, 0.00121, 0.00121)}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	if DisplayServer.get_name() == "headless" or "sim" in OS.get_cmdline_user_args():
		_enabled = false


func _ready() -> void:
	set_process(true)
	if _enabled and zoom == null and not title:
		zoom = FieldZoom.new()
		zoom.field = self
		add_child(zoom)


## The field at the zoom's step (`FieldZoom`): its scale and where it stands; drawn again if it `moved`.
func zoom_drawn(s: float, at: Vector2, moved: bool) -> void:
	if _painted != null and is_instance_valid(_painted):
		# (PAINTED: the field's own painted sky, drawn every frame)
		FieldZoom.sky_on(_painted, s, at)
		return
	if _far_mat == null:
		return
	FieldZoom.set_on(_far_mat, s, at)
	if moved:
		_redraw()


func _build() -> void:
	if not _enabled or _box != null:
		return
	_box = SubViewportContainer.new()
	_box.stretch = false
	_box.size = Vector2(480, 270)
	_box.scale = Vector2(2, 2)
	_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_scene = SubViewport.new()
	_scene.size = Vector2i(480, 270)
	_scene.size_2d_override = Vector2i(960, 540)
	_scene.size_2d_override_stretch = true
	_scene.transparent_bg = false
	_scene.disable_3d = true
	_scene.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_scene.render_target_update_mode = SubViewport.UPDATE_ONCE
	_box.add_child(_scene)
	_far = _rect()
	_far_mat = ShaderMaterial.new()
	_far_mat.shader = FAR
	_far.material = _far_mat
	_scene.add_child(_far)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_scene.add_child(copy)
	var grade := _rect()
	_grade_mat = ShaderMaterial.new()
	_grade_mat.shader = GRADE
	_grade_mat.set_shader_parameter("ramp", LocalSky.PLAY)
	grade.material = _grade_mat
	_scene.add_child(grade)
	_copy2 = BackBufferCopy.new()
	_copy2.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_scene.add_child(_copy2)
	_pal = _rect()
	_pal_mat = ShaderMaterial.new()
	_pal_mat.shader = PALETTE
	_pal_mat.set_shader_parameter("pal_n", 0)
	_pal_mat.set_shader_parameter("cell", 1)
	_pal_mat.set_shader_parameter("x0", 0.0)
	_pal.material = _pal_mat
	_pal.visible = false
	_scene.add_child(_pal)
	_deep_mat = FieldZoom.deep_layer(_pal)


func _rect() -> ColorRect:
	var r := ColorRect.new()
	r.size = Vector2(960, 540)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The sky of system `n`: LOCAL's far sky as its own setup makes it, until a
## LOCAL sky up over the system is copied.
func setup(n: MapGen.MapNode) -> void:
	if n == null or (n.index == node_index and LocalSky.style_now() == _style):
		return
	node_index = n.index
	_style = LocalSky.style_now()
	version += 1
	if not _enabled:
		return
	if _style == &"painted":
		_paint_field(n)
		return
	if _painted != null and is_instance_valid(_painted):
		_painted.queue_free()
		_painted = null
	_build()
	_box.visible = true
	_restyle()
	var far := LocalSky.far_defaults(n)
	for k: String in far.keys():
		_far_mat.set_shader_parameter(k, far[k])
	_far_mat.set_shader_parameter("glow_k", 0.0)
	# (where it had slid to: a new system's sky does not snap back)
	_far_mat.set_shader_parameter("u_skyPan", pan)
	var cached: Array = LocalSky.palette_for(n)
	_set_palette(cached)
	_redraw()


func _set_palette(cached: Array) -> void:
	if cached.is_empty():
		_pal.visible = false
		_pal_mat.set_shader_parameter("pal_n", 0)
	else:
		_pal_mat.set_shader_parameter("pal", cached[0])
		_pal_mat.set_shader_parameter("pal_n", cached[1])
		_pal.visible = true


## PAINTED: a field-owned LOCAL sky, far sky only, so painted stars match where its cloud is not.
func _paint_field(n: MapGen.MapNode) -> void:
	if _box != null:
		_box.visible = false
	if _painted == null or not is_instance_valid(_painted):
		_painted = LocalSky.new()
		_painted.field_only = true
		_painted.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_painted.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_painted)
	_painted.sky_pan_hold = pan
	_painted.setup(n)


func _redraw() -> void:
	if _scene != null:
		_scene.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _glow != null:
		# (after its picture, whichever of the two the server draws first: this frame and the next)
		_glow.render_target_update_mode = SubViewport.UPDATE_ONCE
		_glow_n = 2
	if _far_mat != null:
		FieldZoom.deep_from(_far_mat, _deep_mat)


## LOCAL's sky over this system, as it stands: its far sky's settings, its tone,
## its palette. Copied whenever they differ from what is drawn.
func feed(sky: LocalSky) -> void:
	if not _enabled or sky == null or not is_instance_valid(sky) or sky.node == null:
		return
	if sky.node.index != node_index:
		return
	if _painted != null and is_instance_valid(_painted):
		# (PAINTED: LOCAL's camera and its cloud's closing in, held by the field's
		# own painted sky)
		var moved: bool = _painted.cam_hold != sky.cam or not is_equal_approx(_painted.closed, sky.closed)
		_painted.cam_hold = sky.cam
		var lfm: ShaderMaterial = sky.get("_far_mat")
		var lpp: Variant = lfm.get_shader_parameter("u_skyPan") if lfm != null and bool(sky.get("sky_took")) else null
		if lpp is Vector2 and lpp != pan:
			pan = lpp
			_painted.sky_pan_hold = pan
			moved = true
		if not is_equal_approx(_painted.closed, sky.closed):
			_painted.set_closed(sky.closed)
		if moved:
			version += 1
		return
	var fm: ShaderMaterial = sky.get("_far_mat")
	if fm == null or not bool(sky.get("_ready_sky")):
		return
	# (LOCAL's own slide is the field's while it is up -- once it has taken the
	# field over where it stood: `LocalSky.sky_took`)
	var took := bool(sky.get("sky_took"))
	var lp: Variant = fm.get_shader_parameter("u_skyPan")
	if took and lp is Vector2:
		pan = lp
	_build()
	var parts: Array = []
	for u: Dictionary in FAR.get_shader_uniform_list():
		var nm := String(u.name)
		# (the zoom's values are the field's own: `FieldZoom`)
		if nm.begins_with("fz_"):
			continue
		var v: Variant = fm.get_shader_parameter(nm)
		if nm == "glow_k":
			v = 0.0
		if nm == "u_skyPan":
			v = pan
		if v != null:
			parts.append("%s=%s" % [nm, v])
			_far_mat.set_shader_parameter(nm, v)
	var gm: ShaderMaterial = sky.get("_grade_mat")
	if gm != null:
		for u: Dictionary in GRADE.get_shader_uniform_list():
			var nm := String(u.name)
			if nm == "screen":
				continue
			var v: Variant = gm.get_shader_parameter(nm)
			if v != null:
				parts.append("g%s=%s" % [nm, v])
				_grade_mat.set_shader_parameter(nm, v)
	var pm: ShaderMaterial = sky.get("_palette_mat")
	if pm != null and bool(sky.get("_palette_built")):
		for u: Dictionary in PALETTE.get_shader_uniform_list():
			var nm := String(u.name)
			if nm == "screen" or nm == "prev":
				continue
			var v: Variant = pm.get_shader_parameter(nm)
			if v != null:
				parts.append("p%s=%s" % [nm, hash(str(v))])
				_pal_mat.set_shader_parameter(nm, v)
		_pal.visible = int(pm.get_shader_parameter("pal_n")) > 0
	var sig := "|".join(PackedStringArray(parts))
	if sig != _sig:
		_sig = sig
		version += 1
		_redraw()


## The LOCAL sky up now over the system, if any (LOCAL at rest: never one
## arriving on a move, so the field holds still through every move).
static func live_local_sky() -> LocalSky:
	if ZoomLadder.busy():
		return null
	for s: Variant in [Router.current]:
		if s is SectorScreen and is_instance_valid(s):
			var v: EncounterView = (s as SectorScreen).get("_view")
			if v != null and is_instance_valid(v) and v.backdrop != null and is_instance_valid(v.backdrop):
				return v.backdrop
	return null


func _process(delta: float) -> void:
	if _glow_n > 0:
		_glow_n -= 1
		_glow.render_target_update_mode = SubViewport.UPDATE_ONCE
	if title:
		_place()
		_title_pose(delta)
		_take_lights(delta)
		return
	if not on:
		return
	# (the keys' frames headless too: the harness reads them)
	_frames_keyed()
	# (and its drift: the harness holds a move to it)
	_drift()
	if not _enabled:
		return
	_place()
	var sky := live_local_sky()
	if sky != null:
		feed(sky)
	_take_lights(delta)


## A take's repaint (`-- stylefield=P1..R3`) lit: on the map by its star, the core off past it the way
## the system lies from the core; on the chart and the title by the galaxy's core. Eased across a hop.
func _take_lights(delta: float) -> void:
	var dm: Variant = _painted.deep_mat if _painted != null and is_instance_valid(_painted) else _deep_mat
	var rp := FieldZoom.repaint_of(dm)
	if rp == null or not rp.visible:
		return
	var want := _light_want()
	if want.x == INF:
		return
	_lights = want if _lights.x == INF else _lights.lerp(want, 1.0 - exp(-delta * 6.0))
	if _lights.distance_to(_lights_drawn) < 1.0:
		return
	_lights_drawn = _lights
	var at := picture_at()
	var light := (Vector2(_lights.x, _lights.y) - at) / 2.0
	var core := (Vector2(_lights.z, _lights.w) - at) / 2.0
	# (on the map the system's star's own patch kept calm; the chart's core is the galaxy's own)
	var calm := Vector3(light.x, light.y, 55.0) if Router.current is SystemMapScreen and not title else Vector3.ZERO
	FieldZoom.repaint_lights(rp, light, core, Vector2(9000.0, 9001.0), calm)
	if dm == _deep_mat:
		_redraw()


## Where a take's light and core stand now (window px), or x INF to keep them.
func _light_want() -> Vector4:
	var ch: MapChart = null
	if title:
		ch = core_of if core_of != null and is_instance_valid(core_of) else null
	elif Router.current is StarchartScreen:
		ch = (Router.current as StarchartScreen)._chart
	if ch != null:
		var c := ch.get_global_transform() * ch.centre_px()
		return Vector4(c.x, c.y, c.x, c.y)
	var m := Router.current as SystemMapScreen
	if title or m == null or m.view == null or m.flight == null:
		return Vector4(INF, 0.0, 0.0, 0.0)
	var st: Vector2 = m.call(&"_ladder_star")
	var away := Vector2(-6000.0, -3000.0)
	if node_index >= 0 and node_index < Run.map.size():
		var g: Vector2 = (Run.map[node_index] as MapGen.MapNode).gal
		if g != Vector2.ZERO:
			away = -g.normalized() * 6000.0
	return Vector4(st.x, st.y, st.x + away.x, st.y + away.y)


## A screen's own pan as the field slides by it (game px of `u_skyPan`), or
## null: LOCAL's is copied whole (`feed`), and a screen without one holds it.
static func screen_pan(s: Variant) -> Variant:
	if s is StarchartScreen and is_instance_valid(s) and (s as StarchartScreen)._chart != null:
		return (s as StarchartScreen)._chart.sky_pan
	if s is SystemMapScreen and is_instance_valid(s) and (s as SystemMapScreen).view != null:
		return (s as SystemMapScreen).view.call(&"_cam_pan") * MAP_K
	return null


## A screen's view as the field reads it: its zoom, and where its zoom's origin (a point of
## its world at 0) stands in the window; zoom 0 for none (LOCAL's slide is copied whole, `feed`).
static func screen_view(s: Variant) -> Vector3:
	if s is StarchartScreen and is_instance_valid(s) and (s as StarchartScreen)._chart != null:
		var c: MapChart = (s as StarchartScreen)._chart
		return Vector3(c.zoom, c.global_position.x + c.size.x * 0.5 + c.pan.x, c.global_position.y + c.size.y * 0.5 + c.pan.y)
	if s is SystemMapScreen and is_instance_valid(s) and (s as SystemMapScreen).view != null:
		var m := s as SystemMapScreen
		# (none until its opening framing is set: cut to, it stood at zoom 1 a frame and took the field over there)
		if m.flight == null:
			return Vector3.ZERO
		var o: Vector2 = m.call(&"_ladder_origin")
		return Vector3(m.view.zoom, o.x, o.y)
	return Vector3.ZERO


## The share of a screen's camera the field takes: the chart's whole; the map's as its own
## sky's slide (`SystemView._cam_pan`), at its zoom when it took the field over.
static func view_share(s: Variant, zoom: float) -> float:
	if s is SystemMapScreen:
		return MAP_K * SystemViewS.PARALLAX_AT / maxf(zoom, 0.01)
	return 1.0


## Where the field's picture has its centre in the window (`sp` 0 in `field_zoom`).
func field_centre() -> Vector2:
	return (_box.global_position if _box != null else Vector2.ZERO) + Vector2(480.0, 270.0)


func _drift() -> void:
	# (a harness's `drift=off`: the field still, as before)
	if ZoomLadder.busy() or _drift_off:
		_pan_src = null
		return
	var s: Variant = Router.current
	var v := screen_view(s)
	if v.x <= 0.0:
		_pan_src = null
		return
	var o := Vector2(v.y, v.z) - field_centre()
	if _pan_src != s:
		# (taken over where it stood: a hop has eased the wheel's zoom back to none)
		_pan_src = s
		_pan_base = pan
		_view0 = Vector3(v.x, o.x, o.y)
		_share = view_share(s, v.x)
		set_view(pan, 0.0)
		return
	# (the camera moved in on its zoom's focus `r` and slid `u` since, from where it is now:
	# a pure pan slides each layer its share, a zoom keeps the point under its focus in every layer)
	var r := v.x / _view0.x
	var u := o / r - Vector2(_view0.y, _view0.z)
	set_view((_pan_base + _share * u).round(), _share * (1.0 - 1.0 / r))


## The field as a layer sliding `f` of the pan sees the screen point `sp` (px from
## `field_centre`), at rest, before its zoom step: `field_zoom`'s `fzAtL`, for a harness.
static func layer_at(sp: Vector2, f: float, p: Vector2, w: float) -> Vector2:
	return sp * (1.0 - f * w) - p * f


## The field slid to `p` (whole game px) and moved in `w` on the wheel, drawn again if either moved.
func set_view(p: Vector2, w: float) -> void:
	if p == pan and w == FieldZoom.wheel:
		return
	pan = p
	FieldZoom.wheel = w
	version += 1
	if _far_mat != null:
		_far_mat.set_shader_parameter("u_skyPan", pan)
		_far_mat.set_shader_parameter("fz_in", w)
		_redraw()
	if _painted != null and is_instance_valid(_painted):
		_painted.sky_pan_hold = pan


## In a cloud, the map's own sky runs across the screens' area under the picture's soft edge.
func _gas_past(map: SystemMapScreen, frame: Rect2) -> void:
	var ext: TextureRect = map.get("_gas_ext")
	if ext == null or not is_instance_valid(ext):
		return
	var v = map.view
	# In a clear sky too (Jon): worlds, orbits and starlight run past the frame under the glass.
	var drawn: bool = v != null and v.get("_scene") != null and bool(v.get("_ready_sky"))
	var cloud: bool = drawn and v.get("_neb_mat") != null
	ext.visible = drawn
	if not drawn:
		return
	var sc: SubViewport = v.get("_scene")
	# (RADIANT's glow, `RadiantGlow`, wraps the scene: the picture shown is the glow's,
	# so the cloud drawn on past it is too)
	var gv: Variant = v.get("_glow")
	if gv is SubViewport and is_instance_valid(gv):
		sc = gv
	if ext.texture != sc.get_texture():
		ext.texture = sc.get_texture()
	var at: Vector2 = map._frame.global_position + map._box.position
	var c := Router.content.get_global_rect() if Router.content != null else Rect2(at, Vector2(960, 540))
	# (on to the screens' own edges, the cloud drawn on past its end: `nav_ext`)
	var sz := Vector2(maxf(960.0, c.end.x - at.x), maxf(540.0, c.end.y - at.y))
	var r := Rect2(at, sz)
	ext.position = at - map.global_position
	ext.size = sz
	var o := r.intersection(c)
	var m := ext.material as ShaderMaterial
	m.set_shader_parameter("inner", Vector4(frame.position.x, frame.position.y, frame.size.x, frame.size.y))
	m.set_shader_parameter("outer", Vector4(o.position.x, o.position.y, o.size.x, o.size.y))
	m.set_shader_parameter("span", sz / Vector2(960, 540))
	m.set_shader_parameter("area_fade", RADIANT_AREA_FADE if cloud and bool(v.get("radiant")) else EDGE_FADE)
	# (past the sky's end, the same cloud drawn on: `SystemView` `_past`)
	var pv: Variant = v.get("_past")
	var pon: bool = pv is SubViewport and is_instance_valid(pv)
	m.set_shader_parameter("past_on", pon)
	# (a clear sky has nothing past its end but the field: no copy of its left)
	m.set_shader_parameter("past_cut", not cloud)
	if pon and m.get_shader_parameter("past_tex") != (pv as SubViewport).get_texture():
		m.set_shader_parameter("past_tex", (pv as SubViewport).get_texture())


## Each map's and chart's key is told where its picture's frame stands now, for the soft edge.
func _frames_keyed() -> void:
	var screens: Array = []
	if Router.content != null:
		for c: Node in Router.content.get_children():
			screens.append(c)
	var pb := ZoomLadder.prebuilt_screen()
	if pb != null:
		screens.append(pb)
	for s: Variant in screens:
		if not is_instance_valid(s):
			continue
		var m: Variant = null
		var r := Rect2()
		if s is SystemMapScreen and (s as SystemMapScreen)._box != null:
			m = (s as SystemMapScreen)._box.material
			r = (s as SystemMapScreen)._frame.get_global_rect()
			_gas_past(s as SystemMapScreen, r)
		elif s is StarchartScreen and (s as StarchartScreen)._chart != null and (s as StarchartScreen)._chart._sky != null:
			m = (s as StarchartScreen)._chart._sky.material
			r = (s as StarchartScreen)._chart.get_global_rect()
			# (its sky drawn on past the picture, to the field's own edges: it fades
			# out there, never at the picture's frame -- `MapChart.sky_out`)
			var so: Rect2 = (s as StarchartScreen)._chart.sky_out
			if so.has_area():
				r = Rect2((s as StarchartScreen)._chart.global_position + so.position, so.size)
		if m is ShaderMaterial and (m as ShaderMaterial).shader == KEY:
			(m as ShaderMaterial).set_shader_parameter("frame", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))


## The field's picture lies on the window as LOCAL's does (`LocalSky._place_box`).
func _place() -> void:
	if _box == null:
		return
	var p := -(get_global_rect().position / 2.0).round() * 2.0
	# (the title's at the window's corner: its inset is odd, and rounded it left the bottom row bare)
	if title:
		p = -get_global_rect().position
	if _box.position != p:
		_box.position = p


## The field as drawn (the harness, and the ladder keying it out of a held
## picture): its 480x270 picture, its frame on the window.
func picture() -> Texture2D:
	if _painted != null and is_instance_valid(_painted) and _painted.get("_scene") != null:
		return (_painted.get("_scene") as SubViewport).get_texture()
	if _glow != null:
		return _glow.get_texture()
	return _scene.get_texture() if _scene != null else null


## Where the field's picture lies on the window: its top-left, a texel 2 px.
func picture_at() -> Vector2:
	if _painted != null and is_instance_valid(_painted) and _painted.get("_box") is Control:
		return (_painted.get("_box") as Control).global_position
	return _box.global_position if _box != null else global_position


## The title's field (`title`): the chart's step about the frame's centre; no system's own
## sky (its seed, band and sun) and no system's palette, so the style's own void.
func setup_title() -> void:
	title = true
	_style = LocalSky.style_now()
	visible = _enabled
	# (to the window's edges, as the title's galaxy runs on past the screen's margin)
	clip_contents = false
	if not _enabled:
		return
	_build()
	for k: String in ["u_skySeed", "glow_k", "band_w"]:
		_far_mat.set_shader_parameter(k, 0.0)
	_far_mat.set_shader_parameter("u_skyPan", Vector2.ZERO)
	# (no play pressed in under the top band: the title has no play)
	_grade_mat.set_shader_parameter("ramp", Vector2(9000.0, 9001.0))
	if FieldZoom.zooming():
		FieldZoom.set_rest(_far_mat, pow(FieldZoom.step, 2.0))
	_title_style()
	# (a style picked in the title's Settings: its galaxy is drawn again in it, `ChartSky._on_style`)
	Sig.render_style_changed.connect(_title_style)
	_place()


## The title's field in the style now: the chart's palette leaves its void one flat colour,
## the style's own (`TITLE_VOID`).
func _title_style() -> void:
	_style = LocalSky.style_now()
	_far_mat.set_shader_parameter("void_lin", TITLE_VOID.get(_style, TITLE_VOID[&"simplified"]))
	_deep_mat.set_shader_parameter("painted", _style == &"painted")
	_restyle()
	_redraw()


## The field's own picture in the style (`-- stylefield=on`): its deep layer's hand, and in RADIANT
## the glow LOCAL's sky wears (`LocalSky.GLOW_LOOK`), taken off in any other style.
func _restyle() -> void:
	if _deep_mat != null:
		_deep_mat.set_shader_parameter("fs_style", FieldZoom.style_code())
	var rp := FieldZoom.repaint_of(_deep_mat)
	if rp != null:
		FieldZoom.retake(rp)
		_lights_drawn = Vector4(INF, 0.0, 0.0, 0.0)
	var want := FieldZoom.style_code() == 2 and _scene != null
	if want == (_glow != null):
		return
	if want:
		_glow = RadiantGlow.wrap(_scene, Vector2(960, 540), LocalSky.GLOW_LOOK)
		_glow.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	var at := _glow.get_index()
	_glow.remove_child(_scene)
	_box.add_child(_scene)
	_box.move_child(_scene, at)
	_glow.queue_free()
	_glow = null


## The title's PAINTED field drawn again as its twinkles step a pose (6 a second), never between.
func _title_pose(delta: float) -> void:
	if FieldZoom.style_code() != 1 or _deep_mat == null:
		return
	_t += delta
	var p := floori(_t * 6.0)
	if p != _pose:
		_pose = p
		_redraw()


## Shown or not (Router: under LOCAL, the map and the chart, and through a move
## between them).
func set_on(v: bool) -> void:
	on = v
	visible = v and _enabled
	if v:
		_build()
		_place()
		_redraw()
