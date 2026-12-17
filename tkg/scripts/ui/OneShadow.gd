class_name OneShadow
extends RefCounted

## ONE's shadows (Jon's round 2 picks, Dec 14), in `style=one` only: the worlds' long shadows on the
## map, fading in four steps, and the eclipses, hard, a world's shadow on its rings and moons a dim
## copper. In any other style nothing here runs. Why: docs/why/OneShadow.md

const SCENE_SH := preload("res://shaders/one_shadow.gdshader")
const LINES_SH := preload("res://shaders/one_shadow_lines.gdshader")
const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")
## the most casters the gas pass takes (`SystemView.SHADOW_CASTERS`), and worlds the plane takes
const CASTERS := 24
const PLANE := 16
## a shadow's length in the caster's true radii, and at least in its drawn ones (20 and 10 till Jon, Dec 17:
## "Longer, too"). Why: docs/why/OneShadow.md#more-dramatic
const LEN_TRUE := 30.0
const LEN_DRAWN := 15.0
## and never more than this many drawn radii (a thin one longer read as a rod, `sky_nebula`'s cap; was 24)
const LEN_MOST := 36.0
## how much of the light each of the shadow's four steps takes (`sh_step`; 0.18, then 0.235): Jon, Dec 14,
## "maybe even more bold?", and Dec 17, "a bit more dramatic". Why: docs/why/OneShadow.md#more-dramatic
const STEP := 0.24
## a moon's shadow on the map at today's width from this zoom in (the closest) and at the moon's own size
## from this one out (the opening zoom of most systems); a smoothstep on the zoom's log between.
## Why: docs/why/OneShadow.md#moon-shadow-by-zoom
const MOON_NEAR := 4.0
const MOON_FAR := 0.345
## a clear sky's lit dust at its brightest (`one_dust`'s `dust_k`, sRGB added), by take: Jon, Dec 17,
## "Give every system a faint glow of lit dust around its sun", two strengths for him to pick between
## (the harnesses' `dust=a|b`; none until he picks). Why: docs/why/OneShadow.md#lit-dust
const DUST := {"a": 0.06, "b": 0.12}
static var _dust := "?"


static func on() -> bool:
	return DisplaySettings.one()


## The dust take asked for (`dust=a|b`), or "" (none).
static func dust_take() -> String:
	if _dust == "?":
		_dust = ""
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("dust=") and DUST.has(a.substr(5)):
				_dust = a.substr(5)
	return _dust


## How much of today's width a moon's shadow keeps at map zoom `z`: 1 at `MOON_NEAR`, 0 at `MOON_FAR`.
static func moon_k(z: float) -> float:
	var u := clampf(log(maxf(z, 1e-4) / MOON_FAR) / log(MOON_NEAR / MOON_FAR), 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


# ---------------------------------------------------------------- the map's world shadows

## The map built ONE (`SystemView.show_system`, after its instruments): one shadow pass over the paint
## and under the worlds, the plane's strip on the grid and the orbits, and the old shadows (the far
## picture's, the cloud's shafts) off, so this is the only one.
## Why: docs/why/OneShadow.md#world-shadows
static func dress_map(v) -> void:
	# (the eclipses on the map's worlds too: at LOCAL the giant's rings and their shadows sit off the view)
	for w: Node in v._views.values():
		dress_world(w)
		# (a moon's shadow on its world as wide as PAINTED's, `ecl_moon_r`: LOCAL's stay as they were)
		if on():
			OneStyle.deep(w, "ecl_map", true)
	if not on() or v._pt.is_empty() or v.layout.star == SystemLayout.StarKind.PULSAR:
		return
	v._shadows.visible = false
	if v._neb_mat != null:
		(v._neb_mat as ShaderMaterial).set_shader_parameter("r_shaft_k", 0.0)
	var r := ColorRect.new()
	r.name = "OneShadow"
	r.size = Vector2(960, 540)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = SCENE_SH
	sm.set_shader_parameter("sh_on", true)
	sm.set_shader_parameter("sh_step", STEP)
	r.material = sm
	var paint: CanvasItem = v._pt.rect
	paint.get_parent().add_child(r)
	paint.get_parent().move_child(r, paint.get_index() + 1)
	var lm := ShaderMaterial.new()
	lm.shader = LINES_SH
	lm.set_shader_parameter("sh_on", true)
	lm.set_shader_parameter("sh_step", STEP)
	v._lines.material = lm
	(v._fabric._mat as ShaderMaterial).set_shader_parameter("sh_on", true)
	(v._fabric._mat as ShaderMaterial).set_shader_parameter("sh_step", STEP)
	v.set_meta(&"one_shadow", {"scene": sm, "lines": lm})
	# A CLEAR SKY'S LIT DUST, under the shadows (`one_dust`): never in a cloud, round a hole or a pulsar
	if dust_take() != "" and v._neb_mat == null and v.layout.star != SystemLayout.StarKind.CORE:
		sm.set_shader_parameter("dust_on", true)
		sm.set_shader_parameter("dust_k", float(DUST[dust_take()]))
		sm.set_shader_parameter("dust_col", SkyBakeS.STARCOL.get(v.kind, SkyBakeS.STARCOL.ORDINARY))
		sm.set_shader_parameter("dust_col2", v.STAR_B_COL)
		sm.set_shader_parameter("dust_two", v.layout.twin)
		sm.set_shader_parameter("dust_tilt", v.TILT)


## Each frame, from the casters the map's own shadows use (`bp`: place, drawn radius, true radius;
## `rg` their rings; `from` each one's light with two suns): the gas pass's shapes, and the plane's.
static func step_map(v, bp: PackedVector4Array, rg: PackedFloat32Array, from: PackedVector2Array, n: int, o: Vector2) -> void:
	if on():
		var k := moon_k(v.zoom)
		for w: Node in v._views.values():
			var vm: ShaderMaterial = w.world_mat() if w.has_method("world_mat") else null
			if vm != null:
				vm.set_shader_parameter("ecl_zoom_k", k)
	if not v.has_meta(&"one_shadow"):
		return
	var m: Dictionary = v.get_meta(&"one_shadow")
	var lt := LEN_TRUE
	var ld := LEN_DRAWN
	var L: SystemLayout = v.layout
	var z: float = maxf(v.zoom, 1e-4)
	var sb := PackedVector4Array()
	var pl := PackedVector4Array()
	var pd := PackedVector2Array()
	var wi := 0
	for i in L.bodies.size():
		var b := L.bodies[i]
		if b.world == &"" or wi >= n:
			continue
		var c := bp[wi]
		wi += 1
		# the way its shadow runs on the plane, away from its light, and that way on the screen
		var u: Vector2 = -v.toward_light(v.pos[i])
		var fore := Vector2(u.x, u.y * v.TILT).length()
		var len3 := minf(maxf(c.w * lt, c.z * ld), c.z * LEN_MOST)
		sb.append(Vector4(c.x, c.y, c.z, len3 * fore))
		if pl.size() < PLANE:
			pl.append(Vector4(v.pos[i].x, v.pos[i].y, c.z / z, len3 / z))
			pd.append(u)
	# the moons after the worlds, as the map lists them: short, the length their size gives
	for j in range(wi, n):
		var c := bp[j]
		sb.append(Vector4(c.x, c.y, c.z, minf(maxf(c.w * lt, c.z * ld), c.z * LEN_MOST)))
	sb.resize(CASTERS)
	var sm: ShaderMaterial = m.scene
	sm.set_shader_parameter("bodies", sb)
	sm.set_shader_parameter("rings", rg)
	sm.set_shader_parameter("n_bodies", n)
	sm.set_shader_parameter("star_at", o)
	if sm.get_shader_parameter("dust_on") == true:
		_dust_step(v, sm)
	if L.twin:
		sm.set_shader_parameter("cast_from", from)
		sm.set_shader_parameter("per_body", true)
	var np := pl.size()
	pl.resize(PLANE)
	pd.resize(PLANE)
	for mat: ShaderMaterial in [m.lines, v._fabric._mat]:
		mat.set_shader_parameter("sh_pl", pl)
		mat.set_shader_parameter("sh_dir", pd)
		mat.set_shader_parameter("sh_n", np)
	var lm: ShaderMaterial = m.lines
	lm.set_shader_parameter("origin", Vector2(v.CX, v.CY) + v.pan)
	lm.set_shader_parameter("zoom", z)
	lm.set_shader_parameter("tilt", v.TILT)



## The dust each frame: its suns' places, the last orbit's reach on the screen, and the gas's drift clock.
static func _dust_step(v, sm: ShaderMaterial) -> void:
	sm.set_shader_parameter("dust_at", v.star_screen(-1))
	if v.layout.twin:
		sm.set_shader_parameter("dust_at2", v.star_screen(SystemLayout.STAR_B))
	sm.set_shader_parameter("dust_r", absf((v.screen(v.layout.edge, 0.0) as Vector2).x - (v.screen(0.0, 0.0) as Vector2).x))
	if not DisplaySettings.reduced_motion:
		if not v.has_meta(&"one_dust_t0"):
			v.set_meta(&"one_dust_t0", v.wclock())
		sm.set_shader_parameter("one_drift", Vector2(v.wclock() - float(v.get_meta(&"one_dust_t0")), 1.0))
		sm.set_shader_parameter("one_drift_k", OneMotion.drift_k())


# ---------------------------------------------------------------- LOCAL's eclipses

## A world or moon (`LocalSky._dress`, the map's): its eclipses on every material it has.
static func dress_world(w: Node) -> void:
	if on():
		OneStyle.deep(w, "ecl", true)


## In ONE a moon is shaded where its world's shadow falls on it, pixel by pixel, in place of being
## dimmed whole: its world's centre from it (`rel`, px with depth, toward you +z) and radius `R`, its
## own radius `mr`, the world's light `Lw`. False off ONE.
## Why: docs/why/OneShadow.md#eclipses
static func moon_host(mv: Node, rel: Vector3, R: float, mr: float, Lw: Vector3) -> bool:
	if not on():
		return false
	var mm := mv.get("_mat") as ShaderMaterial
	if mm == null:
		return false
	var q := maxf(mr, 0.5)
	# (its shade is worked out in its memory's pass, which copies the rest only once)
	for m: ShaderMaterial in [mm, mv.get("_mem_mat") as ShaderMaterial]:
		if m != null:
			m.set_shader_parameter("ecl_host", Vector4(rel.x / q, rel.y / q, rel.z / q, R / q))
			m.set_shader_parameter("ecl_has_host", true)
			m.set_shader_parameter("ecl_light", Lw)
	return true
