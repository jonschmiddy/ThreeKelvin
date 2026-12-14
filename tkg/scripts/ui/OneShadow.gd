class_name OneShadow
extends RefCounted

## ONE's shadows (Jon's round 2 picks, Dec 14), in `style=one` only: the worlds' long shadows on the
## map, fading in four steps, and the eclipses, hard, a world's shadow on its rings and moons a dim
## copper. In any other style nothing here runs. Why: docs/why/OneShadow.md

const SCENE_SH := preload("res://shaders/one_shadow.gdshader")
const LINES_SH := preload("res://shaders/one_shadow_lines.gdshader")
## the most casters the gas pass takes (`SystemView.SHADOW_CASTERS`), and worlds the plane takes
const CASTERS := 24
const PLANE := 16
## a shadow's length in the caster's true radii, and at least in its drawn ones
const LEN_TRUE := 20.0
const LEN_DRAWN := 10.0
## and never more than this many drawn radii (a thin one longer read as a rod, `sky_nebula`'s cap)
const LEN_MOST := 24.0
## round 4's take 1: its length in drawn radii (three of the world's widths)
const SHORT := 6.0


static func on() -> bool:
	return DisplaySettings.one()


# ---------------------------------------------------------------- the map's world shadows

## The map built ONE (`SystemView.show_system`, after its instruments): one shadow pass over the paint
## and under the worlds, the plane's strip on the grid and the orbits, and the old shadows (the far
## picture's, the cloud's shafts) off, so this is the only one.
## Why: docs/why/OneShadow.md#world-shadows
static func dress_map(v) -> void:
	# (the eclipses on the map's worlds too: at LOCAL the giant's rings and their shadows sit off the view)
	for w: Node in v._views.values():
		dress_world(w)
	if not on() or v._pt.is_empty() or v.layout.star == SystemLayout.StarKind.PULSAR:
		return
	v._shadows.visible = false
	if v._neb_mat != null:
		(v._neb_mat as ShaderMaterial).set_shader_parameter("r_shaft_k", 0.0)
	# (round 4's takes, `onemove=shadow:N`: 0 none at all, 2 the plane's alone, 3 the gas's in the cloud's
	# own pass, `oneShade`. Why: docs/why/OneShadow.md#round-4)
	var k := OneMotion.move(&"shadow")
	if k == 0:
		return
	if k >= 2:
		_dress_plane(v, k, null)
		return
	var r := ColorRect.new()
	r.name = "OneShadow"
	r.size = Vector2(960, 540)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = SCENE_SH
	sm.set_shader_parameter("sh_on", true)
	r.material = sm
	var paint: CanvasItem = v._pt.rect
	paint.get_parent().add_child(r)
	paint.get_parent().move_child(r, paint.get_index() + 1)
	_dress_plane(v, k, sm)


## The plane's shadows (the grid and the orbits), and the map's note of what each frame sets: `sm` the gas
## pass (null with round 4's takes 2 and 3), `k` round 4's take (-1 none).
static func _dress_plane(v, k: int, sm: ShaderMaterial) -> void:
	var lm := ShaderMaterial.new()
	lm.shader = LINES_SH
	lm.set_shader_parameter("sh_on", true)
	v._lines.material = lm
	(v._fabric._mat as ShaderMaterial).set_shader_parameter("sh_on", true)
	if k > 0:
		lm.set_shader_parameter("sh_take", k)
		(v._fabric._mat as ShaderMaterial).set_shader_parameter("sh_take", k)
	v.set_meta(&"one_shadow", {"scene": sm, "lines": lm, "take": k})


## Each frame, from the casters the map's own shadows use (`bp`: place, drawn radius, true radius;
## `rg` their rings; `from` each one's light with two suns): the gas pass's shapes, and the plane's.
static func step_map(v, bp: PackedVector4Array, rg: PackedFloat32Array, from: PackedVector2Array, n: int, o: Vector2) -> void:
	if not v.has_meta(&"one_shadow"):
		return
	var m: Dictionary = v.get_meta(&"one_shadow")
	var lt := LEN_TRUE
	var ld := LEN_DRAWN
	# (round 4's take 1: short, gone within three of the world's widths as drawn)
	var short: bool = int(m.get("take", -1)) == 1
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
		if short:
			len3 = c.z * SHORT
		sb.append(Vector4(c.x, c.y, c.z, len3 * fore))
		if pl.size() < PLANE:
			pl.append(Vector4(v.pos[i].x, v.pos[i].y, c.z / z, len3 / z))
			pd.append(u)
	# the moons after the worlds, as the map lists them: short, the length their size gives
	for j in range(wi, n):
		var c := bp[j]
		sb.append(Vector4(c.x, c.y, c.z, c.z * SHORT if short else minf(maxf(c.w * lt, c.z * ld), c.z * LEN_MOST)))
	sb.resize(CASTERS)
	var sm: ShaderMaterial = m.scene
	if sm != null:
		sm.set_shader_parameter("bodies", sb)
		sm.set_shader_parameter("rings", rg)
		sm.set_shader_parameter("n_bodies", n)
		sm.set_shader_parameter("star_at", o)
		if L.twin:
			sm.set_shader_parameter("cast_from", from)
			sm.set_shader_parameter("per_body", true)
	elif int(m.get("take", -1)) == 3 and v._neb_mat != null:
		# (round 4's take 3: the gas a step down its own ramp, before the band memory, `oneShade`)
		var fr := PackedVector2Array()
		for i in CASTERS:
			fr.append(from[i] if L.twin and i < from.size() else o)
		var nm := v._neb_mat as ShaderMaterial
		nm.set_shader_parameter("one_sh", sb)
		nm.set_shader_parameter("one_sh_from", fr)
		nm.set_shader_parameter("one_sh_n", n)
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
