class_name LocalSky
extends Control

## LOCAL is the map's system seen side on, in the chosen rendering style.
## Readability first: the fight sits on a soft backdrop and nothing is drawn behind ships' words.
## Why: docs/why/LocalSky.md#sky-design

const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")
const SunViewS := preload("res://scripts/ui/sysmap/SunView.gd")
const PulsarViewS := preload("res://scripts/ui/sysmap/PulsarView.gd")
const CoreLegacyS := preload("res://scripts/ui/sysmap/CoreLegacy.gd")
const SystemViewS := preload("res://scripts/ui/sysmap/SystemView.gd")
const SkyWeatherS := preload("res://scripts/ui/sysmap/SkyWeather.gd")
const SectorPaintedS := preload("res://scripts/ui/sysmap/SectorPainted.gd")
const SkyGalaxiesS := preload("res://scripts/ui/sysmap/SkyGalaxies.gd")
const SystemPaletteS := preload("res://scripts/ui/sysmap/SystemPalette.gd")
const NEB_SKY := preload("res://shaders/sky_nebula.gdshader")
const FAR := preload("res://shaders/local_far.gdshader")
const GRADE := preload("res://shaders/local_grade.gdshader")
const PALETTE := preload("res://shaders/map_palette.gdshader")
const KIND_NAMES := ["ORDINARY", "RED", "BLUE", "PULSAR", "CORE"]

## The system's band in the 960x540 frame: plane line, star range and outermost orbit's reach.
const HORIZON := 76.0
const SUN_X := Vector2(410.0, 550.0)
const SPAN := 470.0
## the plane seen from just above it: a world's depth on its orbit times this
const TILT := 0.07
## the star drawn at this share of its map size, by kind
const SUN_K := {"ORDINARY": 0.62, "RED": 0.44, "BLUE": 0.52}
const PULSAR_K := 0.42
const HOLE_K := 0.30
## At the core the hole is the backdrop, big behind everything (Jon's pick a, Oct 13).
## Measured in the Custodian's fight: its picture stands on the black in none of the looks.
## Why: docs/why/LocalSky.md#core-hole
const CORE_AT := Vector2(480.0, 272.0)
const CORE_R := 250.0
const MIN_WORLD_R := 3.0
## At REF_K of the way to the edge the star is drawn at SUN_K; nearer bigger, further smaller.
const REF_K := 0.45
const SIZE_POW := 0.85
const SIZE_LO := 0.4
const SIZE_HI := 4.0
## A close pair's discs ran into each other and the far sun came out bigger (Jon, Nov 1),
## so the far sun is capped at FAR_MOST of the near one and star B stands SUNS_APART clear.
## Why: docs/why/LocalSky.md#two-suns
const FAR_MOST := 0.75
const SUNS_APART := 12.0
## The orbited world is drawn large in the background (Jon, Oct 21), sized by `near_size`.
## It is the world's own painter at that radius on the 2x2 grid, never a scaled picture.
## Why: docs/why/LocalSky.md#near-world
static var near_size := &"large"
const NEAR_SIZES := {
	&"before": {"planet": 125.0, "giant": 175.0, "y0": 339.0, "dy": 0.2},
	&"medium": {"planet": 200.0, "giant": 260.0, "y0": 330.0, "dy": 0.35},
	&"large": {"planet": 275.0, "giant": 350.0, "y0": 310.0, "dy": 0.55},
	&"huge": {"planet": 375.0, "giant": 475.0, "y0": 300.0, "dy": 0.65},
}
## its moons at rest no higher than this (game px: under the HUD and the goal line)
const MOON_TOP := 56.0
## and how far it slides for a pixel of the camera's travel (it is near)
const F_NEAR := 0.3
const NEAR := preload("res://shaders/local_near.gdshader")
const HAND := preload("res://shaders/ladder_world.gdshader")
## How much of the ship's travel the camera follows and how far each layer slides.
const CAM_FOLLOW := 0.6
const F_CLOUD := 0.05
const F_BAND := 0.12
## Layers slide by distance, the far sky least, as the sun moved too much in the parallax (Jon).
## Whole 2x2 blocks, and the camera eases so a step never goes back.
## Why: docs/why/LocalSky.md#camera-layers
const SKY_K := 0.06
const F_STAR := 0.015
## The fight is played below the top band, so the sky there is pressed into a soft backdrop.
const PLAY := Vector2(70.0, 140.0)
## PAINTED's paint toned again behind the play: the light above the mid-tone
## kept to this much of its distance (the sky's own tone keeps 0.55)
const PAINTED_KEEP := 0.4
## and RADIANT's lit volume, toned once; the dark below the mid-tone goes deeper (Nov 7).
## Why: docs/why/LocalSky.md#radiant-chiaroscuro
const RADIANT_KEEP := 0.55
const RADIANT_KEEP_LO := 1.35
## How far toward you a world's star light comes from; RADIANT's from a little behind, for a hard terminator.
## Why: docs/why/LocalSky.md#radiant-chiaroscuro
const LIGHT_Z := 140.0
const RADIANT_LIGHT_Z := -0.25
## RADIANT's gas wash over a close world; band worlds keep the shader's own values.
const NEAR_HAZE := Vector3(0.0, 0.1, 16.0)
## the cloud's sky pixel at the star: high in its bake, so the view below the
## star stays inside the baked field
const CC := Vector2(480.0, 150.0)
## LOCAL keeps more colours than the map: side on, lit rims and the glow shared too few steps.
const PAL_MORE := 6
## THE WEATHER: the map's medium events, this many times rarer
const WX_SLOW := 2.5

# ---- what SectorPainted and the map's helpers read, by SystemView's names
var node: MapGen.MapNode
var layout: SystemLayout
var kind: String = "ORDINARY"
## seconds on this sky's clock
var t := 0.0
var _scene: SubViewport
var _sky_look: Dictionary = {}
## (no baked sky here: PAINTED writes its look onto it, and nothing reads it)
var _sky_mat: ShaderMaterial
var _neb_mat: ShaderMaterial
var _pt := {}

## the style this sky is drawn in
var style: StringName = &"simplified"
var painted := false
var radiant := false
## ONE (`OneStyle`): drawn PAINTED, with RADIANT's light and SIMPLIFIED's stars and suns
var one: bool:
	get:
		return style == DisplaySettings.ONE
## RADIANT's glow (`RadiantGlow`): the sky's picture wrapped
var _glow: SubViewport = null
## and its look here: the star's rays, a deep violet shade, the glow behind the
## play kept to `play_k` (A+B+C: no `crush`, was 0.15 -- A's tone behind the play,
## `RADIANT_KEEP_LO`, and its toe in `sky_nebula` are the one tone step)
const GLOW_LOOK := {"wide_smooth": true, "thr": 0.5, "knee": 0.16, "gain": 2.2, "self_k": 0.9, "steps": 5.0, "band": 0.22, "rays": 1.1, "ray_len": 0.8,
	"halo_a": Vector3(1.0, 0.7, 0.45), "halo_b": Vector3(0.6, 0.45, 0.3), "wide_k": 0.7, "play_k": 0.6,
	"shade_tint": Vector3(0.28, 0.16, 0.8), "shade": 0.5, "dark_hi": 0.06, "crush": 0.0, "vib": 0.0}
## the ship the camera follows (`EncounterView`), and the camera's travel now
var cam_ship: Control = null
var cam := Vector2.ZERO
## the camera's real travel this frame (`cam` is held at rest for the frames the
## palette is found from); what the foreground dust follows
var cam_follow := Vector2.ZERO
var _cam_rest := false
var _t_saved := 0.0

var _box: SubViewportContainer
var _far: ColorRect
var _far_mat: ShaderMaterial
var _neb: ColorRect
var _grade_mat: ShaderMaterial
var _palette: ColorRect
var _palette_mat: ShaderMaterial
## the field's clouds and galaxies over the palette (`FieldZoom.deep_layer`), or
## null (PAINTED): none at rest on LOCAL, coming in as it zooms out, so its
## picture held through a hop and the field agree
var deep_mat: ShaderMaterial = null
var star: Node2D = null
var _worlds: Node2D
var _views := {}
## the comet on the band (`LocalComet`), while one is passing
var _comet: Node2D = null
const LocalCometS := preload("res://scripts/ui/LocalComet.gd")
var _key := ""
var _gen := 0
var _ready_sky := false
var _palette_built := false
var _frame := 0
var _sun := Vector2(480.0, HORIZON)
## Where the cloud is laid round: the star, but at the core where the band's star would be.
var _cloud_sun := Vector2(480.0, HORIZON)
var _s := 0.5
var _sd := 0.0
var _tint := Vector3.ONE
var _flare := 0.0
var _low_skip := false
## where the ship is: what it orbits (a body, -1 the star, -9 nothing), its
## distance from the star (plane px) and that as the star's size factor
var orbit_target := -9
var orbit_d := 0.0
var _dk := 1.0
## Star B has its own sun beside star A; the sun lighting the ship's place (`_lit`) owns every
## light lookup. Star A keeps the band layout.
## Why: docs/why/LocalSky.md#two-suns
var star2: Node2D = null
var _lit := -1
var _dk_a := 1.0
var _dk_b := 1.0
## Map time does not run off the map, so LOCAL holds the pair at the kept clock for the visit.
## The map then opens on that very angle again.
## Why: docs/why/LocalSky.md#pair-clock
var _tm := 0.0
var _a0 := Vector2.ZERO
var _turn := 0.0
## each sun's prominence's envelope this frame (`_step_star`; B's 0 with one sun)
var _flare_a := 0.0
var _flare_b := 0.0
## RADIANT: the lit sun's burst alone (`ChartRadiant.sun_flare`), the light it throws on the cloud
var _burst := 0.0
## The near things in their own picture: each [node, screen position, parallax, radius].
var _near_vp: SubViewport = null
var _near_mat: ShaderMaterial = null
var _near: Array = []
## the picture the near layer is drawn onto (for the cutaway's zoom)
var _near_rect: ColorRect = null
## The field's own sky: this far picture alone through the style's whole pass, LOCAL's camera held.
var field_only := false
var cam_hold := Vector2.INF
## Carries the field's drift so the stars shown on a move and at rest are the field's.
var sky_pan_hold := Vector2.INF
var _sky_on := Vector2.ZERO
## whether its camera has taken the field over (up at rest, laid where the
## field stood first): till then the field is not fed its slide
var sky_took := false
## the world you orbit, as drawn (`near_info`); a great storm an event holds on
## its face (`_hold_storm`); how far the gas has closed in (`set_closed`)
var _near_world: WorldView = null
var near_storm: Dictionary = {}
var closed := 0.0

## Each layer zooms by its depth; far stars and cloud sit on the screen's own grid and hold.
## 1 is no zoom, all that play outside the cutaway sees.
## Why: docs/why/LocalSky.md#cutaway-zoom
var zoom := 1.0
var _zoom_fixed := Vector2.ZERO
var _zoom_to := Vector2.ZERO
var _glow_r := 70.0
const Z_STAR := 0.04
const Z_BAND := 0.15
const Z_NEAR := 1.0


func set_zoom(z: float, fixed: Vector2, to: Vector2) -> void:
	zoom = z
	_zoom_fixed = fixed
	_zoom_to = to


## A layer at depth `f` under the zoom: its scale, and where a point `p` of it
## lands (on the sky's 2 px grid).
func _zl(f: float) -> float:
	return 1.0 + (zoom - 1.0) * f


func _zp(p: Vector2, f: float) -> Vector2:
	return SystemViewS.block_round(_zoom_fixed + (_zoom_to - _zoom_fixed) * f + (p - _zoom_fixed) * _zl(f))


## A whole layer (a Node2D or a Control at the origin) put under the zoom.
func _zlayer(n: CanvasItem, f: float) -> void:
	if n == null or not is_instance_valid(n):
		return
	var at := _zp(Vector2.ZERO, f)
	var sc := Vector2.ONE * _zl(f)
	if n is Node2D:
		(n as Node2D).position = at
		(n as Node2D).scale = sc
	elif n is Control:
		(n as Control).position = at
		(n as Control).scale = sc
var _low_dt := 0.0
## the cloud's bake, kept for the next visit: key -> [field0, field1, field2]
static var _baked := {}
## Each system's cut palette this session, by `_key` (system, style, LOW), so a
## new screen over a system already seen shows its finished sky at once.
static var _pal_cache := {}
const PAL_CACHE_MAX := 64
## The most forced draws `_prime` spends finishing a sky (the cut waits for 8,
## the bake for a handful more): a ceiling, not a cost.
const PRIME_MAX := 48
const BAKED_MAX := 3

## THE WEATHER's two slots, as the map's (`SkyWeather`): A one medium event, B
## one small one; each {name, ev, age, end, at, dir, seed, k, pre, size}
var _wx_rng := RandomNumberGenerator.new()
var _wa := {}
var _wb := {}
var _wx_clock := 0.0
var _wx_next_a := 0.0
var _wx_next_b := 0.0
var _wx_sky: StringName = &""
var _wx_force: StringName = &""
## per sky: the medium events LOCAL plays (none that flash), [name, w_ev, lasts,
## precursor], and its small one; the map's cadence (`SkyWeather.CADENCE`)
const WX_M := {
	&"emission": [[&"tide", 1, 10.0, 0.0], [&"jet", 2, 14.0, 0.0]],
	&"reflection": [[&"shaft", 0, 9.0, 2.0], [&"breathe", 2, 28.0, 0.0], [&"spoke", 1, 18.0, 0.0]],
	&"planetary": [[&"ringrun", 0, 8.0, 0.0], [&"halo", 2, 26.0, 0.0]],
	&"remnant": [[&"shock", 0, 6.0, 1.5]],
	&"dark": [[&"rays", 1, 14.0, 0.0]],
}
const WX_S := {
	&"emission": [&"glints", 1, 5.1],
	&"reflection": [&"glitter", 1, 5.0],
	&"planetary": [&"lamps", 1, 8.0],
	&"dark": [&"dawn", 1, 7.5],
}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false


func _ready() -> void:
	if not Sig.render_style_changed.is_connected(_restyle):
		Sig.render_style_changed.connect(_restyle)


## The style the sky is drawn in: the setting, or a harness's `style=`.
static func style_now() -> StringName:
	for s: StringName in [&"painted", &"radiant", &"simplified", DisplaySettings.ONE]:
		if ("style=%s" % s) in OS.get_cmdline_user_args():
			return s
	return DisplaySettings.render_style


## Point the sky at a system. Cheap to call again for the same one.
func setup(n: MapGen.MapNode) -> void:
	if n == null:
		return
	var key := "%d|%s|%s" % [n.index, style_now(), DisplaySettings.graphics_low]
	if key == _key:
		return
	# After a RADIANT fall back this sky keeps its look,
	# as a picture never changes under a still view.
	if node == n and radiant and ChartRadiant.fell_back and key == "%d|%s|%s" % [n.index, DisplaySettings.render_style, DisplaySettings.graphics_low] \
			and _key == "%d|radiant|%s" % [n.index, DisplaySettings.graphics_low]:
		return
	_key = key
	node = n
	_build()
	for sn: Node in [star, star2]:
		OneStyle.spikes_of(sn)
	deep_mat = null
	var after := _deep_after()
	if after != null:
		deep_mat = FieldZoom.deep_layer(after)
		deep_mat.set_shader_parameter("painted", painted)
		if one:
			# (ONE: the one light over the paint, as RADIANT's is over its palette cut; its void B's)
			FieldZoom.one_void(deep_mat, Color(SectorPaintedS.SKY[0]))
			OneStyle.dress_local(self, FieldZoom.repaint_of(deep_mat))


## Where the field's clouds and galaxies go in this sky: over its palette cut, or
## in PAINTED over its painted far picture's tone (`_build`'s fourth).
func _deep_after() -> CanvasItem:
	if painted and is_instance_valid(_scene) and _scene.get_child_count() > 3:
		return _scene.get_child(3) as CanvasItem
	return _palette if _palette != null and is_instance_valid(_palette) else null


func _restyle() -> void:
	if node != null:
		setup(node)


## LOCAL's far sky as `_build` sets it, for `NavField` to draw until a LOCAL sky is up to copy.
static func far_defaults(n: MapGen.MapNode) -> Dictionary:
	var lay := SystemLayout.of(n)
	var knd: String = KIND_NAMES[lay.star]
	var c: Vector3 = SkyBakeS.STARCOL.get(knd, SkyBakeS.STARCOL.ORDINARY)
	var l := Vector3(pow(c.x, 2.2), pow(c.y, 2.2), pow(c.z, 2.2))
	var tint := l / maxf(l.x, maxf(l.y, l.z))
	var look: Dictionary = SkyBakeS.look_for(n, knd)
	var clear: bool = not bool(look.get("nebula", true)) and lay.star < SystemLayout.StarKind.PULSAR
	var ba := float(n.index) * 0.731 * 2.7
	return {
		"u_skySeed": float(n.index % 97) * 0.37,
		"star_light": tint,
		"glow_k": 1.0 if clear else 0.0,
		"band_n": Vector2(-sin(ba), cos(ba)),
		"band_off": (SkyBakeS.hash2(n.index, 403) - 0.5) * 300.0,
		"band_w": 70.0 if clear else 0.0,
	}


## System `n`'s palette as LOCAL cut it this session ([colours, count]), or [].
static func palette_for(n: MapGen.MapNode) -> Array:
	var key := "%d|%s|%s" % [n.index, style_now(), DisplaySettings.graphics_low]
	return _pal_cache.get(key, [])


static func headless() -> bool:
	return DisplayServer.get_name() == "headless" or "sim" in OS.get_cmdline_user_args()


# ------------------------------------------------------------------ building

func _build() -> void:
	_gen += 1
	for c in get_children():
		c.queue_free()
	_views.clear()
	_pt = {}
	_neb_mat = null
	_neb = null
	_palette = null
	_palette_mat = null
	star = null
	star2 = null
	_lit = -1
	_ready_sky = false
	_palette_built = false
	_frame = 0
	t = 0.0
	_wa = {}
	_wb = {}
	style = style_now()
	painted = style == &"painted" or one
	radiant = style == &"radiant"
	layout = SystemLayout.of(node)
	kind = KIND_NAMES[layout.star]
	_sd = float(node.index % 97) * 0.731 + 3.0
	_sun = Vector2(roundf(lerpf(SUN_X.x, SUN_X.y, SkyBakeS.hash2(node.index, 401)) / 2.0) * 2.0, HORIZON)
	_s = SPAN / maxf(layout.edge + 20.0, 120.0)
	_hold_pair()
	_situate()
	_tint = star_light()
	# THE SKY AS THE MAP SEES IT (`SystemView.show_system`): the cloud the system
	# sits in, by its kind; SIMPLIFIED's core a cloud of warm gas round the hole
	_sky_look = SkyBakeS.look_for(node, kind)
	if layout.star == SystemLayout.StarKind.CORE:
		_sky_look.neb = 5
		_sky_look.shape = 0
		_sky_look.hue = Vector3(0.62, 0.32, 0.2)
	if layout.star == SystemLayout.StarKind.PULSAR:
		# A pulsar's shell: the remnant of its star in its own blues,
		# seen side on as the cloud round the system.
		_sky_look.neb = NebulaField.Kind.REMNANT
		_sky_look.shape = 0
		_sky_look.hue = Vector3(0.3, 0.45, 0.95)
	var neb_on := _sky_look.has("neb")
	life = LocalLife.new(self)
	if headless():
		return
	_glow = null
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
	_scene.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_box.add_child(_scene)
	_sky_mat = ShaderMaterial.new()
	var far_group: Array[Node] = []
	# THE FAR SKY
	_far = _rect()
	_far_mat = ShaderMaterial.new()
	_far_mat.shader = FAR
	_far_mat.set_shader_parameter("u_skySeed", float(node.index % 97) * 0.37)
	_far_mat.set_shader_parameter("star_light", _tint)
	var clear: bool = not bool(_sky_look.get("nebula", true)) and layout.star < SystemLayout.StarKind.PULSAR
	_far_mat.set_shader_parameter("glow_k", 1.0 if clear and not one else 0.0)  # (ONE: OneStyle.md#stars)
	_glow_r = 70.0 * (1.5 if layout.star == SystemLayout.StarKind.RED else 1.0)
	_far_mat.set_shader_parameter("glow_r", _glow_r)
	var ba := float(node.index) * 0.731 * 2.7
	_far_mat.set_shader_parameter("band_n", Vector2(-sin(ba), cos(ba)))
	_far_mat.set_shader_parameter("band_off", (SkyBakeS.hash2(node.index, 403) - 0.5) * 300.0)
	_far_mat.set_shader_parameter("band_w", 70.0 if clear else 0.0)
	_far.material = _far_mat
	_scene.add_child(_far)
	far_group.append(_far)
	# THE CLOUD THE SYSTEM SITS IN, as the map's sky draws it from inside
	if neb_on:
		_neb = _rect()
		_neb_mat = ShaderMaterial.new()
		_neb_mat.shader = NEB_SKY
		_neb_mat.set_shader_parameter("kind", int(_sky_look.neb))
		_neb_mat.set_shader_parameter("shape", int(_sky_look.shape))
		_neb_mat.set_shader_parameter("hue", _sky_look.hue)
		_neb_mat.set_shader_parameter("sd", _sd)
		_neb_mat.set_shader_parameter("exposure", {NebulaField.Kind.REFLECTION: 0.8, NebulaField.Kind.EMISSION: 0.88}.get(int(_sky_look.neb), 1.0))
		_neb_mat.set_shader_parameter("cc_em", CC)
		_neb_mat.set_shader_parameter("bubble_r", _bubble_r())
		_neb_mat.set_shader_parameter("star_light", _tint)
		if radiant or one:
			_neb_mat.set_shader_parameter("radiant", true)
			_neb_mat.set_shader_parameter("exposure", float(_neb_mat.get_shader_parameter("exposure")) * 0.86)
		_neb.material = _neb_mat
		_neb.visible = false
		_scene.add_child(_neb)
		far_group.append(_neb)
	# THE PULSAR draws with the far sky (its beams sweep the whole frame)
	if layout.star == SystemLayout.StarKind.PULSAR:
		star = PulsarViewS.new()
		star.position = _sun
		_scene.add_child(star)
		star.call("setup", node.index, Rect2(0, 0, 960, 540))
		star.call("set_zoom", star_k())
		(star.get("_web_mat") as ShaderMaterial).set_shader_parameter("web_on", false)
		far_group.append(star)
	# THE BUDGET over all of it
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_scene.add_child(copy)
	far_group.append(copy)
	var grade := _rect()
	_grade_mat = ShaderMaterial.new()
	_grade_mat.shader = GRADE
	_grade_mat.set_shader_parameter("ramp", PLAY)
	# (PAINTED's ramps pick a step by brightness, so a smooth ease through them
	# is one hard line across the sky: stepped there, dithered)
	_grade_mat.set_shader_parameter("stepped", painted)
	if radiant or one:
		# (RADIANT's lit volume fills the play evenly, near as bright as the
		# band above: its light pressed in harder)
		_grade_mat.set_shader_parameter("keep_hi", RADIANT_KEEP)
		_grade_mat.set_shader_parameter("keep_lo", RADIANT_KEEP_LO)
	grade.material = _grade_mat
	_scene.add_child(grade)
	far_group.append(grade)
	# THE SYSTEM'S OWN PALETTE (SIMPLIFIED, RADIANT), from its first picture
	if not painted:
		var copy2 := BackBufferCopy.new()
		copy2.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		_scene.add_child(copy2)
		_palette = _rect()
		_palette_mat = ShaderMaterial.new()
		_palette_mat.shader = PALETTE
		_palette_mat.set_shader_parameter("pal_n", 0)
		_palette_mat.set_shader_parameter("cell", 1)
		_palette_mat.set_shader_parameter("x0", 0.0)
		_palette.material = _palette_mat
		_scene.add_child(_palette)
	if painted:
		# PAINTED: everything far into the far picture, painted on B's ramps
		var svp := SectorPaintedS.build(self)
		for ch in far_group:
			ch.reparent(svp, false)
		_scene.move_child(_pt.tvp, 0)
		_scene.move_child(_pt.rect, 1)
		# Toned again after, as B's ramps pick a step by
		# where a block falls, so puffed masses stay vivid.
		var pcopy := BackBufferCopy.new()
		pcopy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		_scene.add_child(pcopy)
		_scene.move_child(pcopy, 2)
		var pgrade := _rect()
		var pgm := ShaderMaterial.new()
		pgm.shader = GRADE
		pgm.set_shader_parameter("ramp", PLAY)
		pgm.set_shader_parameter("keep_hi", PAINTED_KEEP)
		pgrade.material = pgm
		_scene.add_child(pgrade)
		_scene.move_child(pgrade, 3)
		OneStyle.take(self, pgrade)
	# THE STAR AND THE WORLDS along the band
	_worlds = Node2D.new()
	_scene.add_child(_worlds)
	if layout.star == SystemLayout.StarKind.CORE:
		star = CoreLegacyS.new()
		star.position = _sun
		_worlds.add_child(star)
		star.call("setup")
		star.set("hole_k", star_k())
	elif layout.star != SystemLayout.StarKind.PULSAR:
		star = SunViewS.new()
		star.position = _sun
		_worlds.add_child(star)
		star.call("setup", kind, node.index, layout.star_r)
		star.call("set_zoom", star_k_of(-1))
		if layout.twin:
			# STAR B, the map's second sun (`SystemView.sun_setup`): its own looks,
			# smaller and warmer, on the band where its place is
			star2 = SunViewS.new()
			star2.position = _sun_at(SystemLayout.STAR_B)
			_worlds.add_child(star2)
			star2.call("setup", kind, node.index, layout.star2_r, true)
			star2.call("set_zoom", star_k_of(SystemLayout.STAR_B))
		for sn: Node2D in ([star, star2] if star2 != null else [star]):
			var sm := sn.get("_mat") as ShaderMaterial
			sm.set_shader_parameter("half_pal", true)
			sm.set_shader_parameter("cell", 2)
			sm.set_shader_parameter("painted", painted and not one)
	for sn: Node2D in [star, star2]:
		if sn == null:
			continue
		_set_deep(sn, "cell", 2)
		_set_deep(sn, "px_scale", 2.0)
		if painted and not one:
			_set_deep(sn, "painted", true)
		if radiant:
			_set_deep(sn, "radiant", true)
	for i in layout.bodies.size():
		var b := layout.bodies[i]
		if b.world == &"" or i == orbit_target:
			continue
		var v: WorldView = Worlds.view_for(b.world)
		v.set_world(b.world, b.seed, _world_r(b))
		v.set_cell(2)
		_worlds.add_child(v)
		_views[i] = v
		if painted:
			SectorPaintedS.paint_world(self, v)
		if radiant or one:
			_set_deep(v, "radiant", true)
	# RADIANT'S GLOW AND COLOUR (`RadiantGlow`): the sky's picture wrapped, its
	# light glowing in steps and its shade deep, the glow kept down behind the play
	if radiant or (one and not field_only):
		_glow = RadiantGlow.wrap(_scene, Vector2(960, 540), GLOW_LOOK.merged(OneStyle.GLOW, true) if one else GLOW_LOOK)
		RadiantGlow.glow_mat(_glow).set_shader_parameter("play", PLAY / 540.0)
	_build_near()
	_apply_closed()
	_wx_setup()
	if field_only:
		_field_hide()
	_place_box()
	_step(0.0)
	# The sky is finished before it is shown, or Jon saw the dark wash and then the nebula load in.
	# The palette is cached per system and style, so a seen system is cut once.
	# Why: docs/why/LocalSky.md#first-frame
	_box.modulate.a = 0.0
	var cached: Array = _pal_cache.get(_key, [])
	if _palette_mat != null and not cached.is_empty():
		_palette_mat.set_shader_parameter("pal", cached[0])
		_palette_mat.set_shader_parameter("pal_n", cached[1])
		_palette_built = true
	_fade = -1.0
	_live_frames = 0
	_bake_on_real = false
	if neb_on:
		_bake_cloud(_gen)
	else:
		_ready_sky = true
	_prime()
	_reveal()


## Forced draws until the cloud is baked and the palette cut:
## a hitch on first arrival, none on revisit.
func _prime() -> void:
	if headless() or _scene == null:
		_box.modulate.a = 1.0
		return
	# (set up before it is in the tree: finished on the way in, still unseen)
	if not is_inside_tree():
		if not tree_entered.is_connected(_prime):
			tree_entered.connect(_prime, CONNECT_ONE_SHOT)
		return
	var gen := _gen
	var t0 := Time.get_ticks_usec()
	var draws := 0
	_set_update(SubViewport.UPDATE_ALWAYS)
	for i in PRIME_MAX:
		if _ready_sky and (_palette_mat == null or _palette_built):
			break
		# The cloud's bake waits on real frames, so forcing more draws only cost a hitch
		# (48 draws, about 200 ms) for nothing.
		# Why: docs/why/LocalSky.md#first-frame
		if _bake_on_real:
			break
		_step(0.0)
		RenderingServer.force_draw(false, 0.0)
		draws += 1
		if gen != _gen or not is_inside_tree():
			return
	# (shown once it is whole: at once if that was here, unseen, or as soon as the
	# cloud's bake lands on the next real frames -- `_reveal`)
	_reveal()
	print_verbose("LocalSky primed %s in %d draws, %.0f ms" % [_key, draws, (Time.get_ticks_usec() - t0) / 1000.0])
	ZoomLadder.probe_add("sky_prime(%d draws)" % draws, Time.get_ticks_usec() - t0)


func _rect() -> ColorRect:
	var r := ColorRect.new()
	r.size = Vector2(960, 540)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The far sky alone (`field_only`): everything in front of it hidden, every
## frame (LOCAL's life adds its own as it goes).
func _field_hide() -> void:
	if _far_mat != null:
		_far_mat.set_shader_parameter("glow_k", 0.0)
	# (PAINTED paints the sun's light itself: none here, the sun is LOCAL's)
	if not _pt.is_empty():
		var away := Vector2(-9999.0, -9999.0)
		(_pt.state as ShaderMaterial).set_shader_parameter("sun_r", 0.0)
		(_pt.state as ShaderMaterial).set_shader_parameter("star_px", away)
		# (and a twin's other sun's halo rings: left on, they stood on the field
		# under the sector map and the chart, round no sun)
		(_pt.state as ShaderMaterial).set_shader_parameter("sun2_r", 0.0)
		(_pt.state as ShaderMaterial).set_shader_parameter("star2_px", away)
		(_pt.paint as ShaderMaterial).set_shader_parameter("star_at", away)
	for n: Variant in [_worlds, _near_rect, _neb]:
		if n != null and is_instance_valid(n):
			(n as CanvasItem).visible = false
	if star != null and is_instance_valid(star):
		(star as CanvasItem).visible = false
	if life != null:
		for nm: String in ["_air", "_night", "_traffic"]:
			var n2: Variant = life.get(nm)
			if n2 != null and is_instance_valid(n2):
				(n2 as CanvasItem).visible = false


## The cloud's density, baked once a system and kept (`SkyBake.field`).
func _bake_cloud(gen: int) -> void:
	var key := "%d|%s|%s" % [node.index, "C", int(_sky_look.neb)]
	var f: Array = _baked.get(key, [])
	if f.is_empty():
		var bake := SkyBakeS.new()
		# Bake until it holds gas: built PAINTED, the bake ran in the priming draws and read its
		# pictures back empty, so LOCAL showed bare stars.
		# Why: docs/why/LocalSky.md#empty-bake
		for attempt in 4:
			await bake.field(self, int(_sky_look.neb), int(_sky_look.shape), _sd, CC)
			if gen != _gen or not is_inside_tree():
				return
			if not _blank(bake.field_img0):
				break
			print_verbose("LocalSky: the cloud baked empty, again (%d)" % attempt)
			# (nothing more the prime's forced draws can do: it stops forcing)
			_bake_on_real = true
			await get_tree().process_frame
			await get_tree().process_frame
			if gen != _gen or not is_inside_tree():
				return
		f = [bake.field0, bake.field1, bake.field2]
		if _baked.size() >= BAKED_MAX:
			_baked.erase(_baked.keys()[0])
		_baked[key] = f
	_neb_mat.set_shader_parameter("t0", f[0])
	_neb_mat.set_shader_parameter("t1", f[1])
	_neb_mat.set_shader_parameter("t2", f[2])
	_neb_mat.set_shader_parameter("ftex", Vector2(SkyBakeS.FIELD_W, SkyBakeS.FIELD_H))
	_neb_mat.set_shader_parameter("fmb", float(SkyBakeS.FIELD_MB))
	if painted and not one:
		# PAINTED's cloud built as B's, the map's own way (`SectorPainted.bake_puffs`:
		# its sheets of domed masses laid where the cloud is), kept with the field
		if f.size() > 3:
			_neb_mat.set_shader_parameter("p_sheets", f[3])
			_neb_mat.set_shader_parameter("p_sheets_on", true)
		else:
			# The sheets came out empty when baked inside
			# the priming draws; baked again on real frames.
			# Why: docs/why/LocalSky.md#empty-bake
			for attempt in 4:
				await SectorPaintedS.bake_puffs(self, f[0])
				if gen != _gen or not is_inside_tree():
					return
				var pt: Variant = _neb_mat.get_shader_parameter("p_sheets")
				if not (pt is Texture2D) or not (pt as Texture2D).get_image().is_invisible():
					break
				print_verbose("LocalSky: PAINTED's sheets baked empty, again (%d)" % attempt)
				await get_tree().process_frame
				await get_tree().process_frame
			var ps = _neb_mat.get_shader_parameter("p_sheets")
			if ps != null and not (ps as Texture2D).get_image().is_invisible():
				f.append(ps)
	_neb.visible = not field_only
	_ready_sky = true
	_reveal()


## The sky stays clear until the cloud is in and the palette cut (Jon: a pop is a failure).
## Then it fades in over FADE_IN, or shows at once if nobody has seen a frame yet.
## Why: docs/why/LocalSky.md#first-frame
const FADE_IN := 0.25
var _fade := -1.0
## real frames drawn since this sky was built
var _live_frames := 0
## the cloud's bake gave up on the forced draws and waits on real frames
var _bake_on_real := false


func _reveal() -> void:
	if _box == null or _box.modulate.a > 0.0 or _fade >= 0.0:
		return
	if not _ready_sky or (_palette_mat != null and not _palette_built):
		return
	if _live_frames == 0:
		_box.modulate.a = 1.0
	else:
		_fade = 0.0


## Nothing in a baked picture: no pixel of a grid across it has any channel lit.
static func _blank(img: Image) -> bool:
	if img == null or img.is_empty():
		return true
	var w := img.get_width()
	var h := img.get_height()
	for j in 24:
		for i in 32:
			var c := img.get_pixel(int((i + 0.5) * w / 32.0), int((j + 0.5) * h / 24.0))
			if c.r + c.g + c.b + c.a > 0.004:
				return false
	return true


## The emission bubble's radius (`SystemView._bubble_r`), in this frame's px:
## in a gap between orbits near four fifths of the way out.
func _bubble_r() -> float:
	var E := layout.edge
	var want := 0.8 * (E + 20.0)
	if layout.twin:
		# The bubble is round the lit sun: measured from star A while drawn round B, its wall
		# could run through the band's worlds.
		# Why: docs/why/LocalSky.md#two-suns
		return SystemViewS.bubble_gap(layout, want, layout.star_pos(_lit, 0.0)) * _s
	var rs: Array[float] = [0.0]
	for b in layout.bodies:
		if b.kind == &"belt":
			rs.append(b.orbit - 28.0)
			rs.append(b.orbit + 28.0)
		else:
			rs.append(b.orbit)
	rs.append(E + 400.0)
	rs.sort()
	var best := want
	var bd := INF
	for i in rs.size() - 1:
		var lo: float = rs[i] + 24.0
		var hi: float = rs[i + 1] - 24.0
		if hi <= lo:
			continue
		var at := clampf(want, lo, hi)
		if absf(at - want) < bd:
			bd = absf(at - want)
			best = at
	return best * _s


func _world_r(b: SystemLayout.Body) -> float:
	var r := maxf(b.r, SystemViewS.min_r) * _s
	if layout.star == SystemLayout.StarKind.PULSAR:
		r *= SystemViewS.PULSAR_WORLD_K
	return maxf(roundf(r), MIN_WORLD_R)


## Grown as the map grows a world under zoom: redrawn once two pixels of radius on, live between.
func _grow(v: WorldView, world: StringName, seed: int, base_r: float, r: float, over: Dictionary) -> float:
	var held := float(v.get_meta(&"held_r", base_r))
	var at_rest := absf(r - base_r) < 0.001
	if (at_rest and held != base_r) or (not at_rest and absf(r - held) > 2.0):
		held = base_r if at_rest else roundf(r)
		v.set_world(world, seed, held, over)
		v.set_meta(&"held_r", held)
	if not at_rest or v.has_meta(&"live"):
		v.set_live(r, Vector2.ZERO)
		if at_rest:
			v.remove_meta(&"live")
		else:
			v.set_meta(&"live", true)
	return held


static func _set_deep(n: Node, key: String, value: Variant) -> void:
	if n is CanvasItem and (n as CanvasItem).material is ShaderMaterial:
		((n as CanvasItem).material as ShaderMaterial).set_shader_parameter(key, value)
	for c in n.get_children():
		_set_deep(c, key, value)


# ------------------------------------------------------------------ the pair as the map left it

## A pair handed by its map keeps that map's clock; otherwise the party's clock is adopted,
## as the map takes it.
## Why: docs/why/LocalSky.md#pair-clock
func _hold_pair() -> void:
	_tm = Net.adopt_clock(node.index) if node.index == Run.at and not Router.pair_handed(node.index) else Run.map_t(node.index)
	_a0 = layout.star_pos(-1, _tm)
	_turn = layout.pair_n * _tm if layout.twin else 0.0


## The clock LOCAL holds the pair at and its angle, for the map to reopen on and a harness to check.
func held_t() -> float:
	return _tm


func held_angle() -> float:
	return layout.pair_angle(_tm) if layout != null else 0.0


## Plane point p (as the layout has it at the held clock) as the band has it:
## from star A where the pair was left (`_a0`). One sun: p itself.
func _rel(p: Vector2) -> Vector2:
	return p - _a0


## Star p from star A as the pair was left (star A itself: zero).
func _star_rel(p: int) -> Vector2:
	if p != SystemLayout.STAR_B or layout == null or not layout.twin:
		return Vector2.ZERO
	return layout.star_pos(SystemLayout.STAR_B, _tm) - _a0


## Star B's depth on the band against star A's 0, as the pair was left: below
## zero B is the farther (0 with one sun). The order the two are drawn in.
func suns_depth() -> float:
	return _star_rel(SystemLayout.STAR_B).y


## Body on the band at LOCAL's clock from the held one; one sun at clock 0 is exactly `pos(t)`.
func _band_pos(b: SystemLayout.Body) -> Vector2:
	var p3 := b.orbit_point(b.phase + (_tm + t) / b.period * TAU, _tm)
	return _rel(Vector2(p3.x, p3.z))


## Band points are turned back to the layout for the map's light helpers; the pair turns
## rigidly, so each sun's distance is the same either way.
## Why: docs/why/LocalSky.md#pair-clock
func _laid(q: Vector2) -> Vector2:
	return q if _turn == 0.0 else q.rotated(-_turn)


func _share_b(q: Vector2) -> float:
	return SystemViewS.share_b_of(layout, _laid(q), 0.0)


func _light_here(q: Vector2) -> float:
	var r := _laid(q)
	return SystemViewS.light_here_of(layout, r.x, r.y, 0.0)


func _toward(q: Vector2) -> Vector2:
	var u := SystemViewS.toward_light_of(layout, _laid(q), 0.0)
	return u if _turn == 0.0 else u.rotated(_turn)


# ------------------------------------------------------------------ what the map's helpers ask

## The tint of the light on a band world at plane point p: the lit sun's with
## one sun (`_tint`); with two, star A's and B's by their shares there.
func _tint_at(p: Vector2) -> Vector3:
	if star2 == null:
		return _tint
	var ta := SystemViewS.brightest_to_one(SkyBakeS.STARCOL.get(kind, SkyBakeS.STARCOL.ORDINARY))
	return ta.lerp(SystemViewS.brightest_to_one(SystemViewS.STAR_B_COL), _share_b(p))


## How bright the other sun is on the sky against the lit one: its brightness by
## its drawn area, and nearness as its size goes (0 with one sun).
func _star2_k() -> float:
	if star2 == null:
		return 0.0
	var u := _unlit()
	var k := SystemViewS.star_lum_of(layout, u) / SystemViewS.star_lum_of(layout, _lit) * star_k_of(u) / maxf(star_k(), 1e-3)
	return clampf(k, 0.0, 1.0)


## The sun that is not the lit one (two suns only).
func _unlit() -> int:
	return -1 if _lit == SystemLayout.STAR_B else SystemLayout.STAR_B


## The lit sun's breath on its own clock, star B's
## behind A's; the far glow and cloud light follow it.
func _breath_lit() -> float:
	return SystemViewS.breath(pose(t, 4.0) + (SystemViewS.STAR_B_PROM if star2 != null and _lit == SystemLayout.STAR_B else 0.0))


## the star's size against its map size (with two suns, the lit one's, `_lit`)
func star_k() -> float:
	return star_k_of(_lit)


## Star p's size against its map size, by the ship's distance from it (the far
## sun of a close pair at most FAR_MOST of the near one, the lit one, as drawn).
func star_k_of(p: int) -> float:
	if layout == null:
		return 1.0
	var f := _size_f(p)
	if layout.close and p != _lit:
		f = minf(f, _size_f(_lit) * layout.star_radius(_lit) / maxf(layout.star_radius(p), 0.01) * FAR_MOST)
	if layout.star == SystemLayout.StarKind.PULSAR:
		return PULSAR_K * f
	if layout.star == SystemLayout.StarKind.CORE:
		return float(_core_place().R) / 116.0
	return float(SUN_K.get(kind, 0.6)) * f


## Star p's size factor by the ship's distance from it alone.
func _size_f(p: int) -> float:
	return clampf(pow(_dk_b if p == SystemLayout.STAR_B else _dk_a, SIZE_POW), SIZE_LO, SIZE_HI)


func star_light() -> Vector3:
	if _lit == SystemLayout.STAR_B:
		return SystemViewS.brightest_to_one(SystemViewS.STAR_B_COL)
	var c: Vector3 = SkyBakeS.STARCOL.get(kind, SkyBakeS.STARCOL.ORDINARY)
	var l := Vector3(pow(c.x, 2.2), pow(c.y, 2.2), pow(c.z, 2.2))
	return l / maxf(l.x, maxf(l.y, l.z))


## Everything belonging to the star asks this one point. The disc once took the band's zoom
## on top of its own while the glow held still, so the light moved (Jon).
## Why: docs/why/LocalSky.md#star-on-screen
func origin() -> Vector2:
	return _zp(rest_origin(), Z_STAR)


## The star with no zoom: what the layout and the palette are laid out from.
## (With two suns, the lit one, `_lit`.)
func rest_origin() -> Vector2:
	return _star_rest(_lit)


## Star p with no zoom, on its own near-still layer.
func _star_rest(p: int) -> Vector2:
	return SystemViewS.block_round(_sun_at(p) - cam * F_STAR)


## Star B is pushed SUNS_APART clear only while the pair lies level, less as it turns end on
## (stacked:A, Jon, Nov 1), then one sun stands in front of the other.
## Why: docs/why/LocalSky.md#two-suns
func _sun_at(p: int) -> Vector2:
	if p != SystemLayout.STAR_B or layout == null or not layout.twin:
		return _sun
	var b0 := _star_rel(SystemLayout.STAR_B)
	var off := Vector2(b0.x, b0.y * TILT) * _s
	if not layout.close:
		return SystemViewS.block_round(_sun + off)
	var need := layout.star_r * star_k_of(-1) + layout.star2_r * star_k_of(SystemLayout.STAR_B) + SUNS_APART
	need *= apart_k(b0)
	if off.length() < need:
		off = off.normalized() * need
	return SystemViewS.block_round(_sun + off)


## How much of SUNS_APART's push star B gets: all within TWIN_TURN of level, none end on.
static func apart_k(b: Vector2) -> float:
	var lv := absf(b.x) / maxf(b.length(), 1e-6)
	var c := cos(SystemLayout.TWIN_TURN)
	# (a hair of slack, so a pair laid at TWIN_TURN itself keeps the whole push)
	if lv >= c - 1e-4:
		return 1.0
	return clampf(lv / c, 0.0, 1.0)


## the band's centre this frame: where the worlds' orbits are laid out from
func band_origin() -> Vector2:
	return SystemViewS.block_round(_sun - cam * F_BAND)


## THE CORE'S HOLE: {at (game frame px), R (its disc's outer edge, px)}.
func _core_place() -> Dictionary:
	return {at = CORE_AT, R = CORE_R}


## How big the core's black shadow is drawn, px (`CoreLegacy`: the shadow is a
## third of the disc's outer edge).
func core_shadow_r() -> float:
	return 116.0 * star_k() / 3.0


## Where the core's hole is drawn, generously, for the box checks of OneHoleTest.
func hole_box() -> Rect2:
	var R := 116.0 * star_k()
	return Rect2(origin() - Vector2(R, R * 0.75), Vector2(R * 2.0, R * 1.5))


## the cloud's slide: its sky pixel CC at the star, and its own depth
func neb_off() -> Vector2:
	return SystemViewS.block_round(_cloud_sun - CC - cam * F_CLOUD)


## PAINTED's held poses; ONE moves every frame (docs/why/OneStyle.md#smooth-motion)
func pose(x: float, fps: float = 8.0) -> float:
	return floor(x * fps) / fps if painted and not one else x


static func gfx_low() -> bool:
	return DisplaySettings.graphics_low


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if _scene == null:
		# (headless: no picture, but the moons' clock still runs, for `-- moontest`,
		# and the camera still follows, for the dust's harnesses)
		if life != null:
			life.step(delta)
		_follow()
		return
	# GRAPHICS LOW draws the sky every other frame, as nothing in it moves faster than that.
	if gfx_low():
		_low_skip = not _low_skip
		_set_update(SubViewport.UPDATE_ONCE if not _low_skip else SubViewport.UPDATE_DISABLED)
		if _low_skip:
			_low_dt += delta
			return
		delta += _low_dt
		_low_dt = 0.0
	elif _scene.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		_set_update(SubViewport.UPDATE_ALWAYS)
	_live_frames += 1
	if _glow != null:
		RadiantGlow.follow(_glow, star, (star.position / Vector2(960, 540)) if star != null else Vector2(-1, -1))
		if one:
			_cut_suns()
	_take_lights()
	if _fade >= 0.0 and _box != null:
		_fade = minf(_fade + delta / FADE_IN, 1.0)
		_box.modulate.a = _fade * _fade * (3.0 - 2.0 * _fade)
	_step(delta)


## ONE: no glow off the suns' discs (`RadiantGlow.cut_suns`), only off the gas and the worlds.
func _cut_suns() -> void:
	var cut: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		var sn: Node2D = star if i == 0 else star2
		if sn == null or not is_instance_valid(sn) or not sn.visible or not (sn is SunViewS):
			continue
		var r := float(layout.star_r if i == 0 else layout.star2_r) * star_k_of(-1 if i == 0 else SystemLayout.STAR_B) * _zl(Z_STAR)
		cut[i] = Vector3(sn.position.x, sn.position.y, r * OneStyle.SUN_CUT)
	RadiantGlow.cut_suns(_glow, cut[0], cut[1])
	OneStyle.sun_to(FieldZoom.repaint_of(deep_mat), Vector2(cut[0].x, cut[0].y) / 2.0, cut[0].z / OneStyle.SUN_CUT / 2.0)


## RADIANT's one light (`FieldZoom.one_light`) from the core, off past the star the way the system lies
## from it; calm in the play and round the star. A field's own sky is the field's.
func _take_lights() -> void:
	var rp := FieldZoom.repaint_of(deep_mat)
	if rp == null or field_only or not rp.visible:
		return
	var at := (star.position / 2.0) if star != null else Vector2(240.0, -300.0)
	var away := Vector2(-3000.0, -1500.0)
	if node != null and node.gal != Vector2.ZERO:
		away = -node.gal.normalized() * 3000.0
	var core := at if layout.star == SystemLayout.StarKind.CORE else at + away
	FieldZoom.repaint_lights(rp, core, PLAY / 2.0, Vector3(at.x, at.y, 45.0))


## The sky's pictures drawn this frame or not (PAINTED's far picture and its
## band memory with it).
func _set_update(m: SubViewport.UpdateMode) -> void:
	_scene.render_target_update_mode = m
	if _glow != null:
		_glow.render_target_update_mode = m
	if _near_vp != null:
		_near_vp.render_target_update_mode = m
	if not _pt.is_empty():
		(_pt.tvp as SubViewport).render_target_update_mode = m
		(_pt.svp as SubViewport).render_target_update_mode = m


func _place_box() -> void:
	if _box == null:
		return
	var p := -(UiRect.of(self).position / 2.0).round() * 2.0
	if _box.position != p:
		_box.position = p


## The camera holds still while a ship arrives (Jon, Oct 21): following moved the dust about
## 209 px on the first frame. Held, the sky and dust keep their own drift.
## Why: docs/why/LocalSky.md#camera
func _follow() -> void:
	var cx := 0.0
	if cam_ship != null and is_instance_valid(cam_ship) and cam_ship.is_inside_tree():
		var sv := cam_ship as ShipView
		cx = cam_follow.x if sv != null and sv.arriving() else cam_ship.position.x * CAM_FOLLOW
	cam = Vector2(roundf(cx), 0.0)
	if cam_hold != Vector2.INF:
		cam = cam_hold
	cam_follow = cam


func _step(delta: float) -> void:
	_frame += 1
	_place_box()
	# Reduced motion holds the sky still; the field's own
	# always holds still as the ground moves stand on.
	var still := DisplaySettings.reduced_motion or field_only
	if not still:
		t += delta
	# (the palette's own frames: the sky at its clock's start, see `_build_palette`)
	if _cam_rest:
		_t_saved += delta if not still else 0.0
		t = 0.0
	_follow()
	# (while the palette is being found the sky is laid out at rest, behind a
	# still of itself: see `_build_palette`)
	if _cam_rest:
		cam = Vector2.ZERO
	var o := rest_origin()
	var so := origin()
	# (`chart_bg` slides a layer with its pan: the sky's pan is the world's
	# travel on screen, against the camera's)
	var own := -cam * SKY_K
	if field_only:
		_far_mat.set_shader_parameter("u_skyPan", sky_pan_hold if sky_pan_hold != Vector2.INF else own)
	else:
		var fld: NavField = Router.field
		if fld != null and is_instance_valid(fld) and fld.on and node != null and fld.node_index == node.index:
			var live := NavField.live_local_sky() == self
			if not live or not sky_took:
				_sky_on = fld.pan - own
				sky_took = live
		_far_mat.set_shader_parameter("u_skyPan", own + _sky_on)
	_far_mat.set_shader_parameter("star_at", so)
	_far_mat.set_shader_parameter("glow_r", _glow_r * _zl(Z_STAR))
	_far_mat.set_shader_parameter("breath", _breath_lit())
	if _neb_mat != null:
		_neb_mat.set_shader_parameter("off", neb_off())
		_neb_mat.set_shader_parameter("time", 0.0 if still else pose(t, 4.0))
		_neb_mat.set_shader_parameter("low", gfx_low())
		_neb_mat.set_shader_parameter("star_at", Vector2(so))
		# (the star's light reaches as far into the gas as it is near: the map's
		# zoom, which opens the light out, stands in for nearness)
		var lz := clampf(pow(_dk, 0.8), 0.45, 2.4)
		_neb_mat.set_shader_parameter("zoom", lz)
		_neb_mat.set_shader_parameter("lzoom", lz)
		_neb_mat.set_shader_parameter("home_zoom", 1.0)
		_neb_mat.set_shader_parameter("lscale", 1.35)
		_neb_mat.set_shader_parameter("breath", _breath_lit())
		_neb_mat.set_shader_parameter("hole_r", 116.0 * star_k() * _zl(Z_STAR))
		# THE OTHER SUN'S LIGHT ON THE GAS (two suns): beside the lit one's, by its
		# brightness and nearness against it (0 with one sun: nothing added)
		_neb_mat.set_shader_parameter("star2_k", _star2_k())
		if star2 != null:
			_neb_mat.set_shader_parameter("star2_at", Vector2(_zp(_star_rest(_unlit()), Z_STAR)))
	if painted:
		SectorPaintedS.push(self)
		if star2 != null and not field_only and not _pt.is_empty():
			# (PAINTED's halo rings round both suns, the lit one's at its own size)
			var ms: ShaderMaterial = _pt.get("state")
			if ms != null:
				ms.set_shader_parameter("sun_r", star_px())
				ms.set_shader_parameter("star2_px", Vector2(_zp(_star_rest(_unlit()), Z_STAR)))
				ms.set_shader_parameter("sun2_r", float(layout.star_radius(_unlit())) * star_k_of(_unlit()) * _zl(Z_STAR))
			# Silhouettes face both suns' light on the cloud, as the cloud has it above.
			var mp: ShaderMaterial = _pt.get("paint")
			if mp != null:
				mp.set_shader_parameter("star2_at", Vector2(_zp(_star_rest(_unlit()), Z_STAR)))
				mp.set_shader_parameter("star2_k", _star2_k())
				mp.set_shader_parameter("light_lz", pow(clampf(pow(_dk, 0.8), 0.45, 2.4), 0.42) * 1.35)
	_step_star(o)
	_step_worlds(o)
	_step_comet()
	_step_near(o)
	# Under the zoom nothing is a scaled picture (Jon: artifacts): layers are redrawn at the zoom's
	# size on the 2 px grid. Scaled, they drew every seventh block twice or 4 px blocks.
	# Why: docs/why/LocalSky.md#zoom-redraw
	_zlayer(_worlds, 0.0)
	if _near_rect != null:
		_near_rect.position = Vector2.ZERO
		_near_rect.scale = Vector2.ONE
	_wx_step(delta)
	if life != null:
		life.step(delta)
	if field_only:
		_field_hide()
	if _ready_sky and not _palette_built and _frame > 8 and _palette_mat != null:
		_build_palette()


func _step_star(o: Vector2) -> void:
	if star == null:
		return
	# Drawn at the size its own depth gives it,
	# never scaled: a 1.04 scale drew a row of blocks twice.
	var k := _zl(Z_STAR)
	# (star A at its own place: with two suns `o` is the lit one's)
	star.position = _zp(_star_rest(-1) if star2 != null else o, Z_STAR)
	star.scale = Vector2.ONE
	if layout.star == SystemLayout.StarKind.CORE:
		star.set("hole_k", star_k() * k)
	else:
		star.call("set_zoom", star_k_of(-1) * k)
	if star2 != null:
		# Star B at its band place, sized by the ship's distance, on its own clock behind A's.
		star2.position = _zp(_star_rest(SystemLayout.STAR_B), Z_STAR)
		star2.call("set_zoom", star_k_of(SystemLayout.STAR_B) * k)
		star2.call("step", pose(t, 4.0))
		var sm2: ShaderMaterial = star2.get("_mat")
		sm2.set_shader_parameter("c_breath", SystemViewS.breath(pose(t, 4.0) + SystemViewS.STAR_B_PROM))
		sm2.set_shader_parameter("c_prom", SystemViewS.prominence(pose(t + SystemViewS.STAR_B_PROM, 6.0)))
		sm2.set_shader_parameter("halo_cut", 72.0)
	_flare = 0.0
	match layout.star:
		SystemLayout.StarKind.PULSAR:
			star.call("step", pose(t))
		SystemLayout.StarKind.CORE:
			star.call("step", pose(t, 8.0))
		_:
			star.call("step", pose(t, 4.0))
			_flare = SystemViewS.prominence(pose(t, 6.0)).z
			var sm: ShaderMaterial = star.get("_mat")
			sm.set_shader_parameter("c_breath", SystemViewS.breath(pose(t, 4.0)))
			sm.set_shader_parameter("c_prom", SystemViewS.prominence(pose(t, 6.0)))
			sm.set_shader_parameter("halo_cut", 72.0)
	# Each sun's flare is on its own clock; `_flare`
	# is the lit one's, a band world's its own sun's.
	_flare_a = _flare
	_flare_b = 0.0
	if star2 != null and layout.star != SystemLayout.StarKind.PULSAR and layout.star != SystemLayout.StarKind.CORE:
		_flare_b = SystemViewS.prominence(pose(t + SystemViewS.STAR_B_PROM, 6.0)).z
		if _lit == SystemLayout.STAR_B:
			_flare = _flare_b
	_radiant_flares()


## LIGHT THAT MOVES (RADIANT, Nov 7, B): the sun's own flares light the cloud round it
## (`local_grade`'s `r_sun`) and the worlds' day sides; reach (game px) and gain at full.
## Why: docs/why/LocalSky.md#radiant-flares
const LOCAL_FLARE_R := 170.0
const LOCAL_FLARE_GAIN := 3.0
func _radiant_flares() -> void:
	if not radiant:
		return
	# (the flare's light on the cloud is the burst alone, B's quick ease, hold and let
	# go: taken with the prominence's 19 s envelope by `max`, the cloud held one long
	# crimson state across the screen; A+B+C review, Nov 7)
	var burst := 0.0
	if layout.star != SystemLayout.StarKind.PULSAR and layout.star != SystemLayout.StarKind.CORE:
		var ba := ChartRadiant.sun_flare(pose(t, 6.0))
		var bb := ChartRadiant.sun_flare(pose(t + SystemViewS.STAR_B_PROM, 6.0), 7) if star2 != null else 0.0
		_flare_a = maxf(_flare_a, ba)
		if star2 != null:
			_flare_b = maxf(_flare_b, bb)
		var lit_b := star2 != null and _lit == SystemLayout.STAR_B
		_flare = _flare_b if lit_b else _flare_a
		burst = bb if lit_b else ba
		if star != null:
			var sm: ShaderMaterial = star.get("_mat")
			if sm != null:
				sm.set_shader_parameter("r_flare", _flare_a)
		if star2 != null:
			var sm2: ShaderMaterial = star2.get("_mat")
			if sm2 != null:
				sm2.set_shader_parameter("r_flare", _flare_b)
	_burst = burst
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("r_flare", burst)
	if _grade_mat != null:
		# (the flare's light on everything round the sun, falling off from it)
		var so: Variant = _far_mat.get_shader_parameter("star_at") if _far_mat != null else null
		if so is Vector2 and burst > 0.0:
			_grade_mat.set_shader_parameter("r_sun", Vector4((so as Vector2).x, (so as Vector2).y, LOCAL_FLARE_R, LOCAL_FLARE_GAIN * burst))
			var sl := star_light()
			var mx := maxf(sl.x, maxf(sl.y, sl.z))
			_grade_mat.set_shader_parameter("r_sun_c", (sl / maxf(mx, 1e-4)).lerp(Vector3.ONE, 0.35))
		else:
			_grade_mat.set_shader_parameter("r_sun", Vector4.ZERO)
	_engine_light()


## THE ENGINES' LIGHT ON THE GAS (RADIANT, Nov 7, direction B): the ship's flames
## light the cloud behind it (`local_grade`'s `r_eng`), a pool a little way down the
## flame, breathing with the burn on the game's clock -- a slow swell -- and steady
## under reduced motion
const ENGINE_R := 52.0
const ENGINE_GAIN := 0.6
func _engine_light() -> void:
	if _grade_mat == null:
		return
	var sv := cam_ship as ShipView
	var e: Dictionary = {}
	if sv != null and is_instance_valid(sv) and sv.is_inside_tree() and _box != null:
		e = sv.engine_glow()
	if e.is_empty():
		_grade_mat.set_shader_parameter("r_eng", Vector4.ZERO)
		return
	var at := (_box.get_global_transform().affine_inverse() * (e.at as Vector2)) * 2.0
	at.x += float(e.dir) * 12.0
	var fl := 1.0
	if not DisplaySettings.reduced_motion:
		# (A+B+C, Nov 7: the slow swell alone. The two quick beats, 2.1 and 3.3 a
		# second, slid the plume's palette steps back and forth behind the flame faster
		# than the eye takes as events: a shimmer by the ship)
		fl += 0.12 * sin(t * TAU * 0.23)
	_grade_mat.set_shader_parameter("r_eng", Vector4(at.x, at.y, ENGINE_R, ENGINE_GAIN * float(e.k) * fl))
	_grade_mat.set_shader_parameter("r_eng_c", Vector3(1.0, 0.62, 0.32) if bool(e.warm) else Vector3(0.55, 0.75, 1.0))


## Pure so a headless test can see it: LOCAL's suns are not built headless and a flipped
## order passed every sheet.
## Why: docs/why/LocalSky.md#band-order
static func band_order(d2: float, ys: Array, with_a := true, with_b := true) -> Array:
	var out: Array = []
	var a_placed := not with_a
	var b_placed := not with_b
	for k in ys.size():
		var y := float(ys[k])
		if not b_placed and d2 < 0.0 and y >= d2:
			out.append(SystemLayout.STAR_B)
			b_placed = true
		if not a_placed and y >= 0.0:
			out.append(-1)
			a_placed = true
		if not b_placed and y >= d2:
			out.append(SystemLayout.STAR_B)
			b_placed = true
		out.append(k)
	if not b_placed and d2 < 0.0:
		out.append(SystemLayout.STAR_B)
		b_placed = true
	if not a_placed:
		out.append(-1)
	if not b_placed:
		out.append(SystemLayout.STAR_B)
	return out


## Each world where its orbit has it, from just above the plane;
## those behind the star are hidden by its disc.
## The comet passing through (`LocalComet`), over the band's worlds where the map has it:
## made the first frame it is wanted, and again after a rebuild freed it.
func _step_comet() -> void:
	if layout == null or layout.comet == null or _scene == null:
		return
	if _comet == null or not is_instance_valid(_comet) or _comet.get_parent() != _scene:
		_comet = LocalCometS.new()
		_comet.sky = self
		_scene.add_child(_comet)
	_comet.queue_redraw()


func _step_worlds(o: Vector2) -> void:
	if _views.is_empty():
		return
	var order: Array = _views.keys()
	var pos := {}
	for i: int in order:
		pos[i] = _band_pos(layout.bodies[i])
	order.sort_custom(func(a: int, b: int) -> bool: return (pos[a] as Vector2).y < (pos[b] as Vector2).y)
	var star_placed := star == null or layout.star == SystemLayout.StarKind.PULSAR
	# Each sun at its depth as the pair was left; the nearer goes in after the farther (stacked:A).
	var d2: float = suns_depth()
	var ys: Array = []
	for i: int in order:
		ys.append((pos[i] as Vector2).y)
	var bp := PackedVector4Array()
	var from := PackedVector2Array()
	for e: int in band_order(d2, ys, not star_placed, star2 != null):
		if e == -1:
			_worlds.move_child(star, -1)
			continue
		if e == SystemLayout.STAR_B:
			_worlds.move_child(star2, -1)
			continue
		var i: int = order[e]
		var p: Vector2 = pos[i]
		var v: WorldView = _views[i]
		_worlds.move_child(v, -1)
		var b := layout.bodies[i]
		var at := _zp(SystemViewS.block_round(band_origin() + Vector2(p.x, p.y * TILT) * _s), Z_BAND)
		var held := _grow(v, b.world, b.seed, _world_r(b), _world_r(b) * _zl(Z_BAND), {})
		var hs := Worlds.half_size(b.world, held)
		v.position = at + Vector2.ONE * float(hs % 2)
		var behind := p.y < 0.0 and layout.star != SystemLayout.StarKind.CORE and star != null
		var len := maxf(p.length(), 1.0)
		# lit from the star: across, a little from above, and from behind for a
		# world in front of it
		var light := Vector3(-p.x / len, -p.y / len * TILT, -p.y / len * 0.8 + 0.3).normalized()
		if star2 != null:
			# (two suns: the one light of both, as the map lights it)
			var u := _toward(p)
			light = Vector3(u.x, u.y * TILT, u.y * 0.8 + 0.3).normalized()
		var kl := 0.95 + 0.35 * _light_here(p)
		if layout.star == SystemLayout.StarKind.PULSAR:
			kl = 0.75
		# (the star's disc as this layer sees it: where `_step_star` put it, at
		# its own depth, in the band's coordinates)
		var sr := float(layout.star_r) * star_k_of(-1) * _zl(Z_STAR)
		var so: Vector2 = star.position if star != null else o
		if star2 != null:
			# (two suns: the disc it hides behind is the one in front of it nearer it
			# on screen; the two stand far apart, so it can be behind one at most)
			var b_in_front := p.y < d2
			var near_b := v.position.distance_to(star2.position) < v.position.distance_to(so)
			if b_in_front and (near_b or not behind):
				behind = true
				so = star2.position
				sr = float(layout.star2_r) * star_k_of(SystemLayout.STAR_B) * _zl(Z_STAR)
		v.step(t, light, kl, so if behind else Vector2(-9999, -9999), sr if behind else 0.0)
		var vm: ShaderMaterial = v.world_mat()
		if vm != null:
			vm.set_shader_parameter("star_tint", _tint_at(p))
			vm.set_shader_parameter("night_fill", Vector3(0.02, 0.02, 0.03))
			# (two suns: its own sun's flare, by its share of the light here)
			vm.set_shader_parameter("flare", lerpf(_flare_a, _flare_b, _share_b(p)) if star2 != null else _flare)
			vm.set_shader_parameter("lift", 1.0)
		# (the shafts are cast on the cloud, which does not zoom: each world where
		# the band's zoom shows it, at the size it is drawn)
		if bp.size() < 24:
			var wr := _world_r(b) * _zl(Z_BAND)
			bp.append(Vector4(v.position.x, v.position.y, wr, wr))
			if star2 != null:
				# Each shaft points away from its own world's light,
				# as the map casts them, not from the lit sun.
				var lu := _toward(p)
				from.append(v.position + Vector2(lu.x, lu.y * TILT).normalized() * 400.0)
	if (radiant or one) and _neb_mat != null:
		var rg := PackedFloat32Array()
		rg.resize(24)
		var n_cast := bp.size()
		bp.resize(24)
		_neb_mat.set_shader_parameter("r_bodies", bp)
		_neb_mat.set_shader_parameter("r_rings", rg)
		_neb_mat.set_shader_parameter("r_nb", n_cast)
		_neb_mat.set_shader_parameter("r_flare", _burst)
		if star2 != null:
			from.resize(24)
			_neb_mat.set_shader_parameter("r_from", from)
			_neb_mat.set_shader_parameter("r_per", true)


## The palette is cut from the sky at rest at its clock's start, so every arrival gets the same
## palette however the ship arrives (Jon: nebulae more backlit on one arrival).
## Why: docs/why/LocalSky.md#palette
func _build_palette() -> void:
	_palette_built = true
	var freeze: TextureRect = null
	if _box != null:
		# A still covers the sky while it is laid at rest,
		# only when showing, else it would be unpaletted.
		if _box.modulate.a > 0.0:
			freeze = TextureRect.new()
			freeze.texture = ImageTexture.create_from_image((_glow if _glow != null else _scene).get_texture().get_image())
			freeze.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			freeze.mouse_filter = Control.MOUSE_FILTER_IGNORE
			freeze.position = _box.position
			freeze.scale = Vector2(2, 2)
			add_child(freeze)
		_t_saved = t
		_cam_rest = true
		_step(0.0)
		await RenderingServer.frame_post_draw
	# (RADIANT's one light off while the palette is cut, or it would cut its own colours)
	var rp := FieldZoom.repaint_of(deep_mat)
	if rp != null:
		rp.visible = false
	await RenderingServer.frame_post_draw
	if _cam_rest:
		t = _t_saved
	_cam_rest = false
	if freeze != null:
		freeze.queue_free()
	if _scene == null or not is_inside_tree():
		return
	var img := _scene.get_texture().get_image()
	if rp != null and is_instance_valid(rp):
		FieldZoom.retake(rp)
	var cloud := _neb_mat != null
	var extra := PackedVector3Array()
	if FieldZoom.depth & 4:
		# (depth C's brighter near stars pushed the cut's own near-black out, and
		# the void went to the sun's darkest brown: kept)
		extra.append(Vector3(4, 4, 12) / 255.0)
	if not cloud:
		for gt: Vector3 in SkyGalaxiesS.TONES:
			extra.append(gt)
	if cloud:
		for h: String in SystemViewS.C_RESERVED.get(int(_sky_look.neb), []):
			var cr := Color(h)
			extra.append(Vector3(cr.r, cr.g, cr.b))
		for h: String in ["#fff6e2", "#ffdc96", "#ffb054", "#ec7a26", "#c24a14", "#84280c", "#ff8a50"]:
			var cw := Color(h)
			extra.append(Vector3(cw.r, cw.g, cw.b))
	elif layout.star == SystemLayout.StarKind.PULSAR:
		for h: String in ["#3a0e14", "#6a1a20", "#a02a32", "#d0505a", "#16302e", "#24504c", "#357a72", "#56b0a2"]:
			var cr := Color(h)
			extra.append(Vector3(cr.r, cr.g, cr.b))
	elif layout.star != SystemLayout.StarKind.CORE:
		# The lit sun's hue here, the other's below:
		# with B lit, A's steps went in twice and B's never.
		var sc: Vector3 = SystemViewS.STAR_B_COL if star2 != null and _lit == SystemLayout.STAR_B \
			else SkyBakeS.STARCOL.get(kind, SkyBakeS.STARCOL.ORDINARY)
		var deep := Vector3(pow(sc.x, 3.0), pow(sc.y, 3.0), pow(sc.z, 3.0))
		deep /= maxf(deep.x, maxf(deep.y, deep.z))
		for kq: float in [0.07, 0.11, 0.17, 0.26, 0.38]:
			extra.append(deep * kq)
	var pal: PackedVector3Array
	if star2 == null:
		pal = SystemPaletteS.build(img, 0, Vector2(rest_origin()) / 2.0, float(layout.star_r) * star_k() / 2.0, kind, 0,
			SystemPaletteS.K_NEBULA + PAL_MORE if cloud else SystemPaletteS.K, extra, not cloud,
			cloud and int(_sky_look.neb) <= NebulaField.Kind.REFLECTION, SystemPaletteS.MERGE, true)
	else:
		# The lit sun's light first, then as many of the other's as fit the pass's 72.
		var u := _unlit()
		var cols := PackedVector3Array()
		if not cloud and layout.star != SystemLayout.StarKind.PULSAR:
			var sc: Vector3 = SystemViewS.STAR_B_COL if u == SystemLayout.STAR_B else SkyBakeS.STARCOL.get(kind, SkyBakeS.STARCOL.ORDINARY)
			var dp := Vector3(pow(sc.x, 3.0), pow(sc.y, 3.0), pow(sc.z, 3.0))
			dp /= maxf(dp.x, maxf(dp.y, dp.z))
			for kq: float in [0.07, 0.11, 0.17, 0.26, 0.38]:
				cols.append(dp * kq)
		pal = SystemPaletteS.build(img, 0, Vector2(rest_origin()) / 2.0, float(layout.star_radius(_lit)) * star_k() / 2.0, kind, 0,
			SystemPaletteS.K_NEBULA + PAL_MORE if cloud else SystemPaletteS.K, extra, not cloud,
			cloud and int(_sky_look.neb) <= NebulaField.Kind.REFLECTION, SystemPaletteS.MERGE, true,
			Vector2(_star_rest(u)) / 2.0, float(layout.star_radius(u)) * star_k_of(u) / 2.0, cols, SystemViewS.PAL_N)
	var arr := PackedVector3Array(pal)
	arr.resize(72)
	_palette_mat.set_shader_parameter("pal", arr)
	_palette_mat.set_shader_parameter("pal_n", mini(72, pal.size()))
	_pal_cache[_key] = [arr, mini(72, pal.size())]
	if _pal_cache.size() > PAL_CACHE_MAX:
		_pal_cache.erase(_pal_cache.keys()[0])
	# (and now it may be seen: the scene renders before the screen does, so the
	# frame that shows it is already cut)
	_reveal()
	# (a harness's `palprint`: the palette found, to compare two arrivals)
	if "palprint" in OS.get_cmdline_user_args():
		var hx: Array = []
		for c: Vector3 in pal:
			hx.append(Color(c.x, c.y, c.z).to_html(false))
		hx.sort()
		print("  localsky palette (%d, cam %s): %s" % [pal.size(), cam_follow, ",".join(hx)])


# ------------------------------------------------------------------ the weather

func _wx_setup() -> void:
	_wx_sky = &""
	if _neb_mat == null:
		return
	var k := int(_sky_look.neb)
	if k >= 0 and k < SkyWeatherS.NEB_SKIES.size():
		_wx_sky = SkyWeatherS.NEB_SKIES[k]
	_wx_rng.seed = hash([node.index, Time.get_ticks_usec(), 11])
	_wx_clock = 0.0
	var cad: Vector2 = SkyWeatherS.CADENCE.get(_wx_sky, Vector2(15, 40)) * WX_SLOW
	_wx_next_a = _wx_rng.randf_range(cad.x * 0.5, cad.y * 0.6)
	_wx_next_b = _wx_rng.randf_range(30.0, 70.0)
	# a harness's `localwx=<name>`: that event, a second in (`LocalShot`)
	for arg in OS.get_cmdline_user_args():
		if (arg as String).begins_with("localwx="):
			_wx_force = StringName((arg as String).substr(8))
			_wx_next_a = 1.0
			_wx_next_b = 1.0


func _wx_step(dt: float) -> void:
	if _neb_mat == null or _wx_sky == &"":
		return
	if DisplaySettings.reduced_motion or not _ready_sky:
		if not _wa.is_empty() or not _wb.is_empty():
			_neb_mat.set_shader_parameter("w_k", 0.0)
			_neb_mat.set_shader_parameter("s_k", 0.0)
			_wa = {}
			_wb = {}
		return
	_wx_clock += dt
	var cad: Vector2 = SkyWeatherS.CADENCE.get(_wx_sky, Vector2(15, 40)) * WX_SLOW
	if _wa.is_empty() and _wx_clock >= _wx_next_a and WX_M.has(_wx_sky):
		var opts: Array = WX_M[_wx_sky]
		var pick: Array = opts[_wx_rng.randi() % opts.size()]
		if _wx_force != &"":
			pick = []
			for o: Array in opts:
				if o[0] == _wx_force:
					pick = o
		var ev := {} if pick.is_empty() else _wx_event(pick[0], int(pick[1]), float(pick[2]), float(pick[3]))
		if not ev.is_empty() and _wx_place(ev):
			_wa = ev
			_wx_send(ev, 0)
		_wx_next_a = _wx_clock + _wx_rng.randf_range(cad.x, cad.y)
	if _wb.is_empty() and _wx_clock >= _wx_next_b and WX_S.has(_wx_sky) and (_wx_force == &"" or WX_S[_wx_sky][0] == _wx_force):
		var sp: Array = WX_S[_wx_sky]
		var ev := _wx_event(sp[0], int(sp[1]), float(sp[2]), 0.0)
		if _wx_place(ev):
			_wb = ev
			_wx_send(ev, 1)
		_wx_next_b = _wx_clock + _wx_rng.randf_range(40.0, 100.0)
	for slot in 2:
		var ev: Dictionary = _wa if slot == 0 else _wb
		if ev.is_empty():
			continue
		ev.age = float(ev.age) + dt
		if float(ev.age) > float(ev.end):
			_neb_mat.set_shader_parameter("w_k" if slot == 0 else "s_k", 0.0)
			if slot == 0:
				_wa = {}
			else:
				_wb = {}
			continue
		_neb_mat.set_shader_parameter("w_age" if slot == 0 else "s_age", pose(float(ev.age)))


func _wx_event(nm: StringName, ev_i: int, lasts: float, pre: float) -> Dictionary:
	return {"name": nm, "ev": ev_i, "age": -pre, "pre": pre, "end": lasts, "at": Vector2.INF,
		"dir": Vector2.RIGHT, "seed": _wx_rng.randf(), "k": 1.0, "size": 115.0}


## Where an event goes, in the cloud's own pixels: always above the fight, in the band from
## 50 px down to where the play's grade starts (`PLAY.x`); it was 0 px high until Nov 14.
func _wx_place(ev: Dictionary) -> bool:
	var off := neb_off()
	var top := Rect2(Vector2(60.0, 50.0), Vector2(840.0, PLAY.x - 50.0))
	match StringName(ev.name):
		&"tide", &"glints":
			ev.at = CC
			return top.grow(80.0).has_point(Vector2(ev.at) + off)
		&"jet":
			var tips := SkyBakeS.em_pillars(_sd, CC)
			tips.shuffle()
			for p: Array in tips:
				var sp: Vector2 = p[1]
				if top.has_point(sp + off):
					ev.at = (sp / 2.0).floor() * 2.0 + Vector2.ONE
					var rad := (Vector2(ev.at) - CC).normalized()
					ev.dir = Vector2(-rad.y, rad.x) * (1.0 if _wx_rng.randf() < 0.5 else -1.0)
					return true
			return false
		&"breathe", &"spoke":
			for k in [0, 1, 2]:
				var sp := _nspot(float(k) + 2.0, Vector2(60, 50), Vector2(900, 490))
				if top.grow(20.0).has_point(sp + off):
					ev.at = sp
					return true
			return false
		&"ringrun", &"halo", &"lamps":
			var th := _pn_theta0(Vector2(480.0, 70.0) - off)
			ev.dir = Vector2(cos(th), sin(th))
			return true
		&"rays":
			return true
		&"dawn":
			ev.at = Vector2(480.0, 70.0) - off
			return true
		_:
			# shaft, shock, glitter: a spot above the fight
			var p := Vector2(_wx_rng.randf_range(top.position.x, top.end.x), _wx_rng.randf_range(top.position.y, top.end.y))
			ev.at = ((p - off) / 2.0).floor() * 2.0 + Vector2.ONE
			return true


func _wx_send(ev: Dictionary, slot: int) -> void:
	var m := _neb_mat
	if slot == 0:
		m.set_shader_parameter("w_ev", int(ev.ev))
		m.set_shader_parameter("w_at", ev.at)
		m.set_shader_parameter("w_k", float(ev.k))
		m.set_shader_parameter("w_dir", ev.dir)
		m.set_shader_parameter("w_seed", float(ev.seed))
		m.set_shader_parameter("w_size", float(ev.size))
		m.set_shader_parameter("w_pre", float(ev.pre))
		m.set_shader_parameter("w_up", true)
		var pts := PackedVector4Array()
		pts.resize(6)
		m.set_shader_parameter("w_pts", pts)
		m.set_shader_parameter("w_n", 0)
		m.set_shader_parameter("w_age", float(ev.age))
	else:
		m.set_shader_parameter("s_ev", int(ev.ev))
		m.set_shader_parameter("s_at", ev.at)
		m.set_shader_parameter("s_k", float(ev.k))
		m.set_shader_parameter("s_dir", ev.dir)
		m.set_shader_parameter("s_seed", float(ev.seed))
		m.set_shader_parameter("s_age", float(ev.age))
	# the guard round the ship: nothing of the weather's lands near it anyway
	m.set_shader_parameter("g_ship", Vector4(-9999.0, -9999.0, 30.0, 90.0))


## `SkyWeather`'s spot in the cloud (its `nspot`), for this cloud's seed.
func _nspot(k: float, lo: Vector2, hi: Vector2) -> Vector2:
	return lo + Vector2(SkyBakeS.hash2(floori(k * 13.0 + _sd * 17.0), 5), SkyBakeS.hash2(floori(k * 17.0 + _sd * 13.0), 9)) * (hi - lo)


## a planetary shell's rim direction nearest sky point vc (`SkyWeather.pn_theta0`)
func _pn_theta0(vc: Vector2) -> float:
	var cc := _nspot(1.0, Vector2(-80, -60), Vector2(1040, 600))
	var aa := SkyBakeS.hash2(floori(_sd), 77) * PI
	var d := vc - cc
	var dd := Vector2(d.x * cos(aa) - d.y * sin(aa), d.x * sin(aa) + d.y * cos(aa))
	if int(_sky_look.get("shape", 0)) == 1 or int(_sky_look.get("shape", 0)) == 2:
		dd.y *= 1.5
	return atan2(dd.y, dd.x)


# ------------------------------------------------------------------ where the ship is

## What the ship orbits and how far out it is, from the sector map's record of
## it (`ParkedShips.spots`), or at the warp-in edge.
func _situate() -> void:
	var d: Dictionary = ParkedShips.spots.get(node.index, {})
	orbit_target = int(d.get("at", -9)) if not d.is_empty() else -9
	# THE EVENT'S OWN PLACE: with an event open here, LOCAL draws its body behind
	# the band, parked there or not (Jon, Nov 9, S2B)
	# Why: docs/why/LocalSky.md#event-place
	var ev := LocalEventDrawer.open_here(node)
	var ev_at := layout.place_of(ev) if ev >= 0 else -9
	if SystemLayout.is_place(ev_at):
		orbit_target = ev_at
	var p := Vector2(layout.edge, -210.0)
	if not d.is_empty() or orbit_target != -9:
		# (star B's close orbit in a system laid out with one sun is the star's,
		# as the map, the site and the wrecks read it: `Run.star_site`)
		if orbit_target == SystemLayout.STAR_B and not layout.twin:
			orbit_target = -1
		if orbit_target >= 0 and orbit_target < layout.bodies.size():
			# (the world where the map left it, at the kept clock: a world round one
			# sun of a turning pair carried with it)
			p = layout.bodies[orbit_target].pos(_tm)
			if p.distance_to(_a0) < 1.0:
				p = _a0 + Vector2(layout.bodies[orbit_target].orbit, 0.0)
		elif orbit_target == -1:
			# (a twin's star rides its close rail, `SystemLayout.star_rail_of`: one
			# star's ride at ring - 8 is inside a twin's keep-out)
			p = _a0 + Vector2(layout.star_rail_of(-1) if layout.twin else float(layout.star_r) + 71.0, 0.0)
		elif orbit_target == SystemLayout.STAR_B and layout.twin:
			# STAR B (-4): the ship at B's close orbit is AT a star, as at -1
			p = layout.star_pos(SystemLayout.STAR_B, _tm) + Vector2(layout.star_rail_of(SystemLayout.STAR_B), 0.0)
		elif StringName(d.get("mode", &"")) in [&"free", &"keep"]:
			# (a free ship's place, or one held on a comet's path, is a plane point at the
			# map's clock, the one kept with it: `SystemMapScreen._keep_ship`)
			p = d.get("p", p)
	if (orbit_target < -1 and not (layout.twin and orbit_target == SystemLayout.STAR_B)) or orbit_target >= layout.bodies.size():
		orbit_target = -9
	# (from star A where the pair was left, as the band is laid round it)
	p = _rel(p)
	orbit_d = maxf(p.length(), float(layout.star_r) + 20.0)
	_dk = REF_K * (layout.edge + 20.0) / orbit_d
	_dk_a = _dk
	_lit = -1
	if layout.twin:
		# Each sun by its own distance: a world round star B is 350 px from A, 65 to 100 from B.
		# `_lit` is chosen once per visit, so the cloud's sun never swaps.
		# Why: docs/why/LocalSky.md#two-suns
		var d_b := maxf(p.distance_to(_star_rel(SystemLayout.STAR_B)), float(layout.star2_r) + 20.0)
		_dk_b = REF_K * (layout.edge + 20.0) / d_b
		_lit = SystemLayout.STAR_B if _share_b(p) > 0.5 else -1
		if _lit == SystemLayout.STAR_B:
			orbit_d = d_b
			_dk = _dk_b
	# A BIG STAR rides up into the top of the view, cut by it, blazing
	if layout.star != SystemLayout.StarKind.PULSAR:
		# (the core's: the size it had on the band, for the cloud's anchor)
		# (star A's: the band is laid out round it)
		var sk := HOLE_K * clampf(pow(_dk, SIZE_POW), SIZE_LO, SIZE_HI) 			if layout.star == SystemLayout.StarKind.CORE else star_k_of(-1)
		var R := float(layout.star_r) * sk * (0.3 if layout.star == SystemLayout.StarKind.CORE else 1.0)
		_sun.y = HORIZON - roundf(clampf(R - 20.0, 0.0, 36.0) / 2.0) * 2.0
	# the cloud stays where look A has it: it is baked round that point, and
	# slid down with the hole its edge came into the view
	_cloud_sun = _sun
	if layout.star == SystemLayout.StarKind.CORE:
		_sun = _core_place().at


## The near things' own picture and what is in it.
func _build_near() -> void:
	_near.clear()
	_near_vp = null
	_near_world = null
	near_storm = {}
	if orbit_target < 0:
		return
	# AT THE CORE THE HOLE IS THE BACKDROP (`_core_place`): a rock of the core's
	# drawn near as well would stand in front of it, on your ship's side
	if layout.star == SystemLayout.StarKind.CORE:
		return
	var tgt: SystemLayout.Body = layout.bodies[orbit_target]
	_near_vp = SubViewport.new()
	_near_vp.size = Vector2i(480, 270)
	_near_vp.size_2d_override = Vector2i(960, 540)
	_near_vp.size_2d_override_stretch = true
	_near_vp.transparent_bg = true
	_near_vp.disable_3d = true
	_near_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_near_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_scene.add_child(_near_vp)
	# opposite the star, across the view from it (the world's own place: `near_plan`)
	var side := 1.0 if _sun.x < 480.0 else -1.0
	# An event on this world is drawn on its side, right of the ship, with what its text gives it.
	var wants := _near_wants()
	if not wants.is_empty():
		side = 1.0
	near_storm = wants.get("storm", {})
	var what := near_what()
	if what == &"world":
		var plan := near_plan()
		var R := float(plan.R)
		var at: Vector2 = plan.at
		var over: Dictionary = plan.over
		var v: WorldView = Worlds.view_for(tgt.world)
		v.set_world(tgt.world, tgt.seed, R, over)
		_near_world = v
		# (its surface's memory worked out only where this picture can show it:
		# much of it lies off the bottom or the side)
		if v is PlanetView:
			(v as PlanetView).mem_clip = true
			(v as PlanetView).mem_clip_lead = near_lead()
		v.set_cell(2)
		_near_vp.add_child(v)
		_dress(v)
		_near.append([v, at, F_NEAR, R, tgt.world, tgt.seed, over])
		# ITS MOONS, small above it (`LocalLife` sends them round)
		for m: Dictionary in plan.moons:
			var mv := PlanetView.new()
			mv.set_world(&"moon", int(m.seed), float(m.r))
			mv.set_cell(2)
			_near_vp.add_child(mv)
			_dress(mv)
			_near.append([mv, m.at, F_NEAR * 1.1, float(m.r), &"moon", int(m.seed), {}])
	elif what == &"belt":
		# A BELT'S ROCKS, close by: a drifting band of them behind the fight, the
		# nearer bigger
		for k in 16:
			var hx := SkyBakeS.hash2(node.index * 7 + k, 901)
			var hy := SkyBakeS.hash2(node.index * 7 + k, 902)
			var hz := SkyBakeS.hash2(node.index * 7 + k, 903)
			var rr := roundf((4.0 + 18.0 * hz * hz) / 2.0) * 2.0
			var rp := SystemViewS.block_round(Vector2(40.0 + 880.0 * hx, 150.0 + 0.12 * (880.0 * hx - 440.0) * side + 150.0 * (hy - 0.5)))
			var rv := PlanetView.new()
			rv.set_world(&"rock" if hz < 0.6 else &"iron", node.index * 13 + k, rr)
			rv.set_cell(2)
			# (a belt's rocks have no air in ONE, whatever their kind: `OneStyle.dress_world`)
			rv.set_meta(&"one_no_air", true)
			_near_vp.add_child(rv)
			_dress(rv)
			_near.append([rv, rp, 0.25 + 0.3 * hz, rr, &"rock" if hz < 0.6 else &"iron", node.index * 13 + k, {}])
	elif what == &"wreck":
		# A WRECK: the hulk close by, broken, its shards round it
		var w := _Wreck.new()
		w.seed = node.index * 31 + orbit_target
		w.light_from = Vector2(-side, -0.6)
		_near_vp.add_child(w)
		# (high, over the fight's band, toward the side away from the star: the
		# shots fly through the middle at the ships' height)
		_near.append([w, SystemViewS.block_round(Vector2(480.0 + side * 150.0, 118.0)), F_NEAR, 0.0, &"", 0, {}])
	if _near.is_empty():
		_near_vp.queue_free()
		_near_vp = null
		return
	var rect := _rect()
	_near_rect = rect
	_near_mat = ShaderMaterial.new()
	_near_mat.shader = NEAR
	_near_mat.set_shader_parameter("tex", _near_vp.get_texture())
	_near_mat.set_shader_parameter("ramp", PLAY)
	# (solid: its light pressed as the gas's is, in the style's own measure,
	# its dark never lifted)
	_near_mat.set_shader_parameter("keep_lo", 1.0)
	if radiant:
		_near_mat.set_shader_parameter("keep_hi", RADIANT_KEEP)
	rect.material = _near_mat
	_scene.add_child(rect)


func _light_vec(d: Vector2) -> Vector3:
	if radiant or one:
		# (by its way only: the near world's `d` is short, so any depth lit it from the front)
		var u := d.normalized() if d.length() > 0.001 else Vector2(-1.0, -0.6).normalized()
		return Vector3(u.x, u.y, RADIANT_LIGHT_Z).normalized()
	return Vector3(d.x, d.y, LIGHT_Z).normalized()


## What the near picture holds at the place LOCAL is at, said without drawing
## (headless builds none): `world` (a planet or giant), `belt`, `wreck`, `star`
## (a close orbit), `hole` (the core's), or nothing (a contact, open space).
func near_what() -> StringName:
	if layout == null:
		return &""
	if orbit_target == -1 or (layout.twin and orbit_target == SystemLayout.STAR_B):
		return &"star"
	if orbit_target < 0 or orbit_target >= layout.bodies.size():
		return &""
	if layout.star == SystemLayout.StarKind.CORE:
		return &"hole"
	var b: SystemLayout.Body = layout.bodies[orbit_target]
	if b.world != &"":
		return &"world"
	if b.kind == &"belt":
		return &"belt"
	if b.kind == &"derelict":
		return &"wreck"
	return &""


## World and moons worked out without drawing, so a headless test sees where they are.
func near_plan() -> Dictionary:
	if layout == null or orbit_target < 0 or orbit_target >= layout.bodies.size():
		return {}
	var tgt: SystemLayout.Body = layout.bodies[orbit_target]
	if tgt.world == &"":
		return {}
	var side := 1.0 if _sun.x < 480.0 else -1.0
	var wants := _near_wants()
	if not wants.is_empty():
		side = 1.0
	var place := near_place(node, tgt, side)
	var R := float(place.R)
	var at: Vector2 = place.at
	var over := {}
	if bool(wants.get("ring", false)):
		over.ring = true
	var spec := Worlds.spec(tgt.world, tgt.seed, R)
	spec.merge(over, true)
	var moons: Array = []
	var nm := mini(int(spec.get("moons", 0)), 3)
	# (where a moon crosses the sun, the first is big enough to cover it: `LocalEclipse`)
	var sun := SystemViewS.block_round(_sun_at(_lit))
	var sr := float(layout.star_radius(_lit)) * star_k()
	var er := LocalEclipse.moon_r(int(node.index), int(layout.star), sun, sr, at, R, nm)
	for k in nm:
		var hk := SkyBakeS.hash2(tgt.seed, 41 + k)
		var a := -PI * (0.2 + 0.6 * (float(k) + hk) / float(maxi(nm, 1)))
		var mr := er if k == 0 and er > 0.0 else roundf((5.0 + 6.0 * SkyBakeS.hash2(tgt.seed, 61 + k)) / 2.0) * 2.0
		var mp := at + Vector2(cos(a) * R * (1.3 + 0.3 * hk), sin(a) * R * (1.15 + 0.25 * hk))
		# (a big world close by puts them far out: kept in the view, under the HUD)
		mp = SystemViewS.block_round(Vector2(clampf(mp.x, 24.0, 936.0), maxf(mp.y, MOON_TOP)))
		moons.append({"at": mp, "r": mr, "seed": tgt.seed + 17 * (k + 1)})
	var plan := {"world": tgt.world, "seed": tgt.seed, "R": R, "at": at, "over": over, "moons": moons, "spec": spec}
	if er > 0.0:
		plan.eclipse = {"S": sun, "sr": sr}
	return plan


## The near world's light from a point `d` away from its star (the light `_step_near` gives it).
func light_toward(d: Vector2) -> Vector3:
	return _light_vec(d)


## Where and how big the orbited world is at rest,
## from system and body alone; the map's 2C aims at it.
static func near_place(n: MapGen.MapNode, b: SystemLayout.Body, side: float) -> Dictionary:
	var h := SkyBakeS.hash2(n.index, 811 + b.index)
	var R := near_r(b)
	var look: Dictionary = NEAR_SIZES.get(near_size, NEAR_SIZES[&"large"])
	return {"R": R, "at": SystemViewS.block_round(Vector2(480.0 + side * (190.0 + 60.0 * h), float(look.y0) + float(look.dy) * R))}


## The side of the view the world you orbit is drawn on before any event asks:
## across the view from the star (`_build`'s `_sun`).
static func near_side(n: MapGen.MapNode) -> float:
	return 1.0 if roundf(lerpf(SUN_X.x, SUN_X.y, SkyBakeS.hash2(n.index, 401)) / 2.0) * 2.0 < 480.0 else -1.0


## The radius world `b` is drawn at while you orbit it, in the look chosen.
static func near_r(b: SystemLayout.Body) -> float:
	var look: Dictionary = NEAR_SIZES.get(near_size, NEAR_SIZES[&"large"])
	var giant := b.kind == &"giant"
	return roundf(float(look.giant if giant else look.planet) * clampf(b.r / (22.0 if giant else 12.0), 0.8, 1.25) / 2.0) * 2.0


## The world slides `F_NEAR` of the camera's travel as the ship leaves; its surface memory is
## worked out past the right edge all along, so what comes in was never left out.
## Why: docs/why/LocalSky.md#near-world
static func near_lead() -> int:
	return ceili(F_NEAR * CAM_FOLLOW * (960.0 + ShipView.DEPART_OVER) / 2.0) + 1


## The least radius a world of `kind` is drawn at in the look chosen.
static func near_r_min(kind: StringName) -> float:
	var look: Dictionary = NEAR_SIZES.get(near_size, NEAR_SIZES[&"large"])
	return roundf(float(look.giant if kind == &"giant" else look.planet) * 0.8 / 2.0) * 2.0


## Only an event sited there by its text asks anything of the world; every other world is as before.
func _near_wants() -> Dictionary:
	if node == null or orbit_target < 0:
		return {}
	var i := LocalEventDrawer.open_here(node)
	if i < 0 or i >= node.options.size():
		return {}
	var o := OptionTable.by_id(node.options[i])
	if StringName(o.get("site", &"")) != &"giant" or layout.place_of(i) != orbit_target:
		return {}
	var w: Dictionary = (o.get("near", {}) as Dictionary).duplicate()
	w.right = true
	return w


## Where the orbited world is drawn now, for `LocalSubject` to stand things on it and in its rings.
func near_info() -> Dictionary:
	if _near_world == null or not is_instance_valid(_near_world) or _near.is_empty() or _box == null:
		return {}
	var e: Array = _near[0]
	var p: Vector2 = SystemViewS.block_round(Vector2(e[1]) - cam * float(e[2]))
	var at := _box.get_global_transform() * (_zp(p, Z_NEAR) * 0.5)
	var r := float(e[3]) * _zl(Z_NEAR) * _box.get_global_transform().get_scale().x * 0.5
	var d := {at = at, r = r, ring_in = 0.0, ring_out = 0.0, open = 0.28, view = _near_world}
	var spec: Dictionary = _near_world.spec
	if spec != null and bool(spec.get("ring", false)):
		var mat := _near_world.world_mat()
		if mat != null:
			d.ring_in = float(mat.get_shader_parameter("ring_in"))
			d.ring_out = float(mat.get_shader_parameter("ring_out"))
		if d.ring_out <= 0.0:
			d.ring_in = 1.5
			d.ring_out = 2.2
	return d


## The star's centre on screen now, global px (its disc as drawn, zoom and all).
func star_global() -> Vector2:
	if _box == null:
		return get_global_transform() * origin()
	return _box.get_global_transform() * (origin() * 0.5)


## A point of the sky's own 960x540 frame on screen now, global px.
func scene_to_global(p: Vector2) -> Vector2:
	if _box == null:
		return get_global_transform() * p
	return _box.get_global_transform() * (p * 0.5)


## The star's drawn radius on screen now, px.
func star_px() -> float:
	if layout == null:
		return 0.0
	return float(layout.star_radius(_lit)) * star_k() * _zl(Z_STAR)


## Gas closed in: far stars fade and the cloud thickens; kept so a later sky is built closed in.
func set_closed(k: float) -> void:
	closed = clampf(k, 0.0, 1.0)
	_apply_closed()


func _apply_closed() -> void:
	if _far_mat != null:
		_far_mat.set_shader_parameter("stars_seen", 1.0 - closed)
	if _neb_mat != null:
		_neb_mat.set_shader_parameter("strength", 1.0 + 0.9 * closed)


## The first great storm is put back every frame against
## the world's turn, so it stays under the event's ship.
func _hold_storm(pv: WorldView, t_now: float) -> void:
	var spec: Dictionary = pv.spec
	var mat := pv.world_mat()
	if spec == null or mat == null or not (spec.get("storms", []) as Array).size() >= 2:
		return
	var sv2: Vector2 = near_storm.get("sv", Vector2(-0.45, -0.5))
	var sz := sqrt(maxf(0.0, 1.0 - sv2.length_squared()))
	var ang := float(spec.seed) + t_now * float(spec.spin)
	var ca := cos(ang)
	var sa := sin(ang)
	var tl := float(spec.tilt)
	var tx := sv2.x * cos(tl) - sv2.y * sin(tl)
	var ty := sv2.x * sin(tl) + sv2.y * cos(tl)
	var px3 := tx * ca + sz * sa
	var pz3 := -tx * sa + sz * ca
	var amp := 0.07 if StringName(spec.world) == &"icegiant" else 0.11
	var ja := t_now * amp * sin(ty * float(spec.bands) * 0.5 + float(spec.seed))
	var qx := px3 * cos(ja) - pz3 * sin(ja)
	var qz := px3 * sin(ja) + pz3 * cos(ja)
	var lon := atan2(qz, qx)
	var st: Array = spec.storms
	var first := Vector4(lon - t_now * 0.012, ty, float(near_storm.get("z", 0.55)), float(near_storm.get("w", 0.17)))
	var sp := PackedVector4Array([first, st[1]])
	mat.set_shader_parameter("storms", sp)
	# (the world is drawn from its surface's memory, worked out by its own pass)
	var mm := pv.memory_mat()
	if mm != null:
		mm.set_shader_parameter("storms", sp)


## Near worlds get almost none of RADIANT's gas wash:
## veiled like band worlds, the close one read see-through.
func _dress(v: Node) -> void:
	if painted:
		SectorPaintedS.paint_world(self, v)
	if radiant or one:
		_set_deep(v, "radiant", true)
		_set_deep(v, "r_haze", NEAR_HAZE)
	OneShadow.dress_world(v)


# ------------------------------------------------------------ the zoom ladder
# The map's own world node is handed over and eased to LOCAL's, so the frame the map drew
# is the frame drawn here (Jon: pixel perfect).
# Why: docs/why/LocalSky.md#zoom-ladder
var _hand := {}
## The near world's clock, behind or ahead of the sky's by this much: the map's,
## kept for the world it handed over.
var near_t_off := 0.0


func adopt_near(v: Node2D, at: Vector2, g: Dictionary) -> bool:
	if _near_vp == null or _near_world == null or _near.is_empty() or orbit_target != int(g.get("body", -9)) \
			or not (v is PlanetView) or not (_near_world is PlanetView):
		return false
	if v.get_parent() != null:
		v.get_parent().remove_child(v)
	# (the map's ONE sampling off: here it is drawn in a half-size picture again)
	(v as PlanetView).set_half_px(false, 0)
	# Its own picture while it moves, so the world slides
	# by fractions of a pixel; near picture at rest.
	var hvp := SubViewport.new()
	hvp.size = Vector2i(480, 270)
	hvp.size_2d_override = Vector2i(960, 540)
	hvp.size_2d_override_stretch = true
	hvp.transparent_bg = true
	hvp.disable_3d = true
	hvp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	hvp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(hvp)
	var hrect := _rect()
	var hmat := ShaderMaterial.new()
	hmat.shader = HAND
	hmat.set_shader_parameter("tex", hvp.get_texture())
	hmat.set_shader_parameter("ramp", PLAY)
	if _near_mat != null:
		for u in ["keep_lo", "keep_hi", "mid", "cap", "soft"]:
			var val: Variant = _near_mat.get_shader_parameter(u)
			if val != null:
				hmat.set_shader_parameter(u, val)
	hrect.material = hmat
	add_child(hrect)
	# (laid where the sky's own picture is: the window this view shows of it)
	hrect.position = _box.position
	hrect.size = Vector2(960, 540)
	(v as PlanetView).keep_mem = true
	hvp.add_child(v)
	(v as PlanetView).keep_mem = false
	# its memory as the map last drew it, handed in by hand: drawn from it this
	# frame, and the memory's next step taken from it (`_step_hand` lets go)
	var mem_left := 0
	if g.has("mem_img") and (v as PlanetView).memory_mat() != null:
		var tm := ImageTexture.create_from_image(g.mem_img)
		(v as PlanetView).world_mat().set_shader_parameter("mem_now", tm)
		(v as PlanetView).memory_mat().set_shader_parameter("mem_prev", tm)
		mem_left = 2
	# (its own world, carried out: the rest of the near layer stays, zoomed as
	# a picture round it -- `hand_own`)
	var own_world := v == _near_world
	if not own_world:
		_near_world.visible = false
		for i in range(1, _near.size()):
			(_near[i][0] as CanvasItem).visible = false
	# the world's own clock as the map last set it (the map steps its worlds on a
	# clock of its own, not its view's), carried on from here
	var pm: Dictionary = g.get("params", {})
	var wt := float(pm.get(&"time", g.get("t", t)))
	near_t_off = wt - t
	_hand = {"view": v, "own": _near_world, "from": g.get("params", {}), "light": g.get("light", Vector3(-0.83, -0.31, 0.47)),
		"world": g.get("world", &"rock"), "seed": int(g.get("seed", 0)), "held": float(g.get("spec_r", 10.0)),
		"at": at, "r": float((g.get("params", {}) as Dictionary).get("r", g.get("spec_r", 10.0))), "mix": float(g.get("mix", 0.0)),
		"freeze_t": wt if bool(g.get("freeze", false)) else -1.0, "mem_left": mem_left,
		"vp": hvp, "rect": hrect, "mat": hmat, "start": at, "grid": SystemViewS.block_round(at), "self": own_world, "ov": g.get("ov", {})}
	# (a measurement holds the surface's memory too, so the frame is the map's
	# last one exactly: the memory eases a step each frame on its own)
	var mv := (v as PlanetView).memory_view()
	if bool(g.get("freeze", false)) and mv != null:
		mv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_step_hand()
	return true


## The world is carried out in its own picture (Jon: a small jitter), as shrinking it on the
## 2 px grid wobbled it a pixel back and forth.
## Why: docs/why/LocalSky.md#zoom-ladder
func hand_own(at: Vector2) -> bool:
	if _near.is_empty() or not (_near_world is PlanetView) or not _hand.is_empty() \
			or float(_near[0][3]) <= 0.0:
		return false
	var v := _near_world as PlanetView
	var d := origin() - at
	var g := {"body": orbit_target, "world": v.spec.get("world", &"rock"), "seed": int(v.get("_seed")),
		"spec_r": float(_near[0][3]), "t": t + near_t_off, "light": _light_vec(d),
		"params": {"lift": 1.0, "r": float(_near[0][3])}, "ov": {}, "mix": 1.0}
	for k in ["ring", "storm", "right"]:
		if v.spec.has(k):
			g.ov[k] = v.spec[k]
	return adopt_near(v, at, g)


## Where the handed-over world is this frame (this sky's px), how big, and how
## far it has come toward this sky's look.
func near_hand(at: Vector2, r: float, mix: float, end: Vector2 = Vector2.INF) -> void:
	if _hand.is_empty():
		return
	_hand.at = at
	if end != Vector2.INF:
		_hand.end = end
	_hand.drawn = _hand_target(at, clampf(mix, 0.0, 1.0))
	_hand.r = r
	_hand.mix = clampf(mix, 0.0, 1.0)
	if mix > 0.0 and float(_hand.freeze_t) >= 0.0:
		_hand.freeze_t = -1.0
		var mv := (_hand.view as WorldView).memory_view()
		if mv != null:
			mv.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE


## The move is over: the handed-over world becomes the near world for good.
func end_hand() -> void:
	if _hand.is_empty():
		return
	var v: PlanetView = _hand.view
	var own: Node2D = _hand.own
	var R := float(_near[0][3])
	var ov := {}
	if own is PlanetView:
		var os: Dictionary = (own as PlanetView).spec
		for k in ["ring", "storm", "right"]:
			if os.has(k):
				ov[k] = os[k]
	if v.get_parent() != null:
		v.get_parent().remove_child(v)
	v.keep_mem = true
	_near_vp.add_child(v)
	v.keep_mem = false
	for k in ["rect", "vp"]:
		var nd: Variant = _hand.get(k)
		if nd is Node and is_instance_valid(nd):
			(nd as Node).queue_free()
	_near[0][0] = v
	_near_world = v
	v.mem_clip = true
	v.mem_clip_lead = near_lead()
	if is_instance_valid(own) and own != v:
		own.queue_free()
	v.set_world(StringName(_hand.world), int(_hand.seed), R, ov)
	v.set_cell(2)
	v.set_live(R, Vector2.ZERO)
	# (where `_step_near` will stand it, now: not one frame wherever it was
	# standing in its own picture)
	var rest := _near_rest()
	var hsr := Worlds.half_size(StringName(_hand.world), R)
	if rest != Vector2.INF:
		v.position = rest - Vector2.ONE * float(Worlds.half_size(StringName(_hand.world), float(_near[0][3])) % 2) + Vector2.ONE * float(hsr % 2)
	_dress(v)
	for i in range(1, _near.size()):
		(_near[i][0] as CanvasItem).visible = true
	if _near_mat != null:
		_near_mat.set_shader_parameter("tone_k", 1.0)
	_hand = {}


func _step_hand() -> void:
	var v: PlanetView = _hand.view
	if not is_instance_valid(v):
		_hand = {}
		return
	# the memory handed in by hand, let go of once its own has stepped from it
	if int(_hand.get("mem_left", 0)) > 0 and float(_hand.freeze_t) < 0.0:
		_hand.mem_left = int(_hand.mem_left) - 1
		if int(_hand.mem_left) == 0:
			var mvp := v.memory_view()
			var mcp := v.memory_copy()
			if mvp != null and mcp != null:
				v.world_mat().set_shader_parameter("mem_now", mvp.get_texture())
				v.memory_mat().set_shader_parameter("mem_prev", mcp.get_texture())
	var m := float(_hand.mix)
	var r := float(_hand.r)
	var at: Vector2 = _hand.at
	# grown the way the map grows a world: drawn again at a new size once it has
	# moved two pixels of radius on, and live (any fraction) between
	if absf(r - float(_hand.held)) > 2.0:
		_hand.held = roundf(r)
		v.set_world(StringName(_hand.world), int(_hand.seed), float(_hand.held), _hand.get("ov", {}))
		v.set_cell(2)
	var hs := Worlds.half_size(StringName(_hand.world), float(_hand.held))
	# In its own picture it holds still and the picture moves, eased onto LOCAL's grid at the end.
	var e := clampf((m - 0.8) / 0.2, 0.0, 1.0)
	var snap := e * e * (3.0 - 2.0 * e)
	var grid: Vector2 = _hand.grid
	var c_vp: Vector2 = (_hand.start as Vector2).lerp(grid + Vector2.ONE * float(hs % 2), snap)
	v.position = grid + Vector2.ONE * float(hs % 2)
	v.set_live(r, c_vp - v.position)
	var target := _hand_target(at, m)
	_hand.drawn = target
	var hm: ShaderMaterial = _hand.get("mat")
	if hm != null:
		hm.set_shader_parameter("shift", target - c_vp)
		hm.set_shader_parameter("tone_k", m)
	# its light: the map's, eased to this sky's (from where the star is here)
	var d := origin() - at
	var L_here := _light_vec(d)
	var L := (_hand.light as Vector3).normalized().lerp(L_here, m).normalized()
	var f: Dictionary = _hand.from
	var tt := t + near_t_off
	if float(_hand.freeze_t) >= 0.0:
		tt = float(_hand.freeze_t)
	v.step(tt, L, lerpf(float(f.get("k_light", 1.0)), 1.0, m))
	var vm: ShaderMaterial = v.world_mat()
	if vm != null:
		var nf_here := Vector3(0.02, 0.02, 0.03)
		vm.set_shader_parameter("star_tint", (f.get("star_tint", _tint) as Vector3).lerp(_tint, m))
		vm.set_shader_parameter("night_fill", (f.get("night_fill", nf_here) as Vector3).lerp(nf_here, m))
		vm.set_shader_parameter("flare", lerpf(float(f.get("flare", _flare)), _flare, m))
		vm.set_shader_parameter("lift", lerpf(float(f.get("lift", 1.0)), 1.0, m))
		# the map's moons' shadows on its face, until it is this sky's
		for nm in f:
			if String(nm).begins_with("moon") and m < 0.5:
				vm.set_shader_parameter(nm, f[nm])
	if _near_mat != null:
		_near_mat.set_shader_parameter("tone_k", m)


## Where the move has it, with the leftover to LOCAL's
## rest spot taken up late, so the settle is eased.
func _hand_target(at: Vector2, m: float) -> Vector2:
	var rest := _near_rest()
	var endp: Vector2 = _hand.get("end", Vector2.INF)
	if rest == Vector2.INF or endp == Vector2.INF:
		return at
	var e := clampf((m - 0.6) / 0.4, 0.0, 1.0)
	var snap := e * e * (3.0 - 2.0 * e)
	return at + (rest - endp) * snap


## Where the near world stands at rest, as `_step_near` draws it (its middle).
func _near_rest() -> Vector2:
	if _near.is_empty():
		return Vector2.INF
	var e0: Array = _near[0]
	var at := SystemViewS.block_round(Vector2(e0[1]) - cam * float(e0[2]))
	var hs := Worlds.half_size(StringName(_hand.get("world", &"rock")), float(e0[3]))
	return at + Vector2.ONE * float(hs % 2)


func _step_near(_o: Vector2) -> void:
	if not _hand.is_empty():
		_step_hand()
	for e: Array in _near:
		if not _hand.is_empty() and (e[0] == _hand.own or not (e[0] as CanvasItem).visible):
			continue
		var n: Node2D = e[0]
		var wv := n as WorldView
		var at0: Vector2 = SystemViewS.block_round(Vector2(e[1]) - cam * float(e[2]))
		# where the zoom puts it (the near layer zooms with the ship), drawn there
		# at the size the zoom gives it
		var at := _zp(at0, Z_NEAR)
		var zl := _zl(Z_NEAR)
		# (a broken world too: left out, the shattered world you orbit stood still,
		# lit from the default side, its rubble frozen)
		if wv != null:
			var spec: Dictionary = wv.spec
			var wn := StringName(e[4]) if e.size() > 4 else StringName(spec.get("world", &"rock"))
			var held := float(e[3])
			if e.size() > 6:
				held = _grow(wv, wn, int(e[5]), float(e[3]), float(e[3]) * zl, e[6])
			var hs := Worlds.half_size(wn, held)
			n.position = at + Vector2.ONE * float(hs % 2)
			# lit from the star, across the view: from where the star is on screen
			# to where this world is, under the zoom, in this layer's own px
			var d := (origin() - at) / zl
			var L := _light_vec(d)
			wv.step(t + (near_t_off if n == _near_world else 0.0), L, 1.0)
			if n == _near_world and not near_storm.is_empty():
				_hold_storm(wv, t)
			var vm: ShaderMaterial = wv.world_mat()
			if vm != null:
				vm.set_shader_parameter("star_tint", _tint)
				vm.set_shader_parameter("night_fill", Vector3(0.02, 0.02, 0.03))
				vm.set_shader_parameter("flare", _flare)
				vm.set_shader_parameter("lift", 1.0)
		elif n.position != at or (n is _Wreck and absf((n as _Wreck).zoom - zl) > 0.001):
			n.position = at
			if n is _Wreck:
				(n as _Wreck).zoom = zl
			n.queue_redraw()


## A close wreck: a broken hull in few tones, lit on the star side, shards adrift, in 2x2 blocks.
class _Wreck extends Node2D:
	var seed := 0
	var light_from := Vector2(-1.0, -0.6)
	## drawn this many times its size (the cutaway's push-in: drawn again bigger,
	## its blocks still 2 px, never scaled as a picture)
	var zoom := 1.0
	const RAMP := [Color("#0c1219"), Color("#16202b"), Color("#22303f"), Color("#33455a"), Color("#465b73")]

	func _h(k: int) -> float:
		return SkyBakeS.hash2(seed, k)

	func _draw() -> void:
		var L := light_from.normalized()
		var z := zoom
		var len := (210.0 + 60.0 * _h(1)) * z
		var thick := (30.0 + 10.0 * _h(2)) * z
		var tilt := (_h(3) - 0.5) * 0.3
		var gap := (0.35 + 0.3 * _h(4)) * len - len * 0.5
		var x := -len * 0.5
		while x < len * 0.5:
			var y := -thick * 0.5
			while y < thick * 0.5:
				var nx := x / (len * 0.5)
				var taper := 1.0 - 0.35 * absf(nx) * absf(nx)
				var inside := absf(y) < thick * 0.5 * taper and absf(x - gap) > (6.0 + 4.0 * sin(y / z * 0.4)) * z
				# decks: a notch every so often along the top edge
				if inside and y < -thick * 0.5 * taper + 4.0 * z and fmod(absf(x) / z + 1000.0, 28.0) < 6.0:
					inside = false
				if inside:
					var edge := absf(y) > thick * 0.5 * taper - 4.0 * z
					var lit := (y < 0.0) == (L.y < 0.0)
					var shade := 2 + (1 if lit else -1) + (1 if edge and lit else 0)
					if fmod(absf(x * 0.7 + y) / z + 1000.0, 22.0) < 2.0:
						shade -= 1
					var p := Vector2(x, y + x * tilt)
					draw_rect(Rect2((p / 2.0).floor() * 2.0, Vector2(2, 2)), RAMP[clampi(shade, 0, 4)])
				y += 2.0
			x += 2.0
		# the shards
		for k in 7:
			var a := _h(20 + k) * TAU
			var dd := len * (0.35 + 0.3 * _h(30 + k))
			var c := Vector2(cos(a) * dd, sin(a) * dd * 0.45)
			var sz := (3.0 + 7.0 * _h(40 + k)) * z
			var yy := -sz
			while yy < sz:
				var xx := -sz * 1.6
				while xx < sz * 1.6:
					if absf(xx) / 1.6 + absf(yy) < sz:
						var lit2 := (yy < 0.0) == (L.y < 0.0)
						draw_rect(Rect2(((c + Vector2(xx, yy)) / 2.0).floor() * 2.0, Vector2(2, 2)), RAMP[3 if lit2 else 1])
					xx += 2.0
				yy += 2.0


# ------------------------------------------------------------------ its life

## The orbited world's air, city lights, moons and far traffic, built and stepped with the sky.
var life: LocalLife = null


# ------------------------------------------------------------------ harness

## The sky's own picture, one pixel a block (`LocalShot`).
func picture() -> Image:
	if _scene == null:
		return null
	return _scene.get_texture().get_image()


## The sky's own GPU time last frame, ms (`LocalShot`): measured once asked.
func gpu_ms() -> float:
	if _scene == null:
		return 0.0
	var rid := _scene.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	# (RADIANT's glow round it, measured with it)
	if _glow != null:
		RenderingServer.viewport_set_measure_render_time(_glow.get_viewport_rid(), true)
		ms += RenderingServer.viewport_get_measured_render_time_gpu(_glow.get_viewport_rid())
	return ms
