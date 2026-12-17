class_name LocalLifeOrbit
extends RefCounted

## The life round the world you orbit, Jon's Dec 14 picks: a busy orbit (satellites, a small station, its
## shuttles and a tug) and launches and landings round a settled world, a geyser now and then on an ice
## world, and the moon over the sun (`LocalEclipse`). Why: docs/why/LocalLifeOrbit.md

const ECLIPSE_SH := preload("res://shaders/local_eclipse.gdshader")
const DARK_SH := preload("res://shaders/local_eclipse_dark.gdshader")
const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")
const PlumesS := preload("res://scripts/ui/LocalLifePlumes.gd")
const LaunchS := preload("res://scripts/ui/LocalLifeLaunch.gd")
const CraftS := preload("res://scripts/ui/LocalLifeCraft.gd")
## worlds people live on: dry ground for towns and the kinds that are towns or farms already
const SETTLED_GROUND: Array[StringName] = [&"rock", &"desert", &"iron", &"ice", &"toxic", &"eyeball", &"cracked",
	&"crystal", &"haze", &"volcanic", &"swamp", &"moon", &"verdant", &"ocean", &"city", &"megacity", &"hurricane",
	&"aurora", &"biolum"]
const ICY: Array[StringName] = [&"ice", &"europa"]
## where a thing may stand on the sky's 480 x 270 (under the HUD's bar)
const SCREEN := Rect2(2, 22, 476, 246)

## a harness: none of it built, the crossing moon included (LOCAL as before), to film before and after
static var off := false

## the LocalLife that owns this, held weakly: a strong one each way never freed either (devtest's leak at exit)
var life: LocalLife:
	get:
		return _life.get_ref() as LocalLife
var _life: WeakRef = null
var sky: LocalSky
var _layer: _Layer = null
var _copy: BackBufferCopy = null
var _ecl: ColorRect = null
var _ecl_mat: ShaderMaterial = null
## the light going in the eclipse (`local_eclipse_dark`), over the whole sky, and the copy after it
var _dark: ColorRect = null
var _dark_mat: ShaderMaterial = null
var _copy2: BackBufferCopy = null
## the crossing moon's disc near the sun (the sky's 960 x 540), which the dust keeps off, or empty
var moon_keep := Rect2()
## how dark the view's own things were last made (`LocalEclipse.dim_view`), so they are set back once
var _dimmed := 0.0

# THIS FRAME, in the sky's own 480 x 270 px: the world you orbit, its light, the clock, how much shows
var c := Vector2.ZERO
var R := 0.0
var L := Vector3(-1.0, 0.0, 0.0)
var tt := 0.0
var alpha := 0.0
var world: StringName = &""
var dev := 0
var tint := Color.WHITE
## each moon in front of the sky: [centre, radius, depth]
var moons_g: Array = []
## where the limb is in view (angles), and the part of it in sunlight, for the place they were worked out at
var limb := PackedFloat32Array()
var limb_lit := PackedFloat32Array()
var _sites_at := Vector3.INF
var _keep: Array[Rect2] = []
## the satellites, built once a system: [a (radii), incl, roll, phase, period, dir, kind, glint, dawn-dusk]
var sats: Array = []
var _sats_for := -1


func _init(l: LocalLife) -> void:
	_life = weakref(l)
	sky = l.sky


func step() -> void:
	var host := _host()
	if host == null:
		return
	_measure()
	# (nothing built where none of it stands)
	if not (settled() or icy() or life.crossing()) and _layer == null:
		return
	_ensure(host)
	var shown := not sky.field_only and sky._hand.is_empty() and R > 0.0 and not LocalLife.hide.has(&"orbit")
	# (kept on while an event's subject is up, Jon's pick: it pulls back only toward the map's scale)
	alpha = smoothstep(0.6, 1.0, minf(sky.zoom, 1.0)) if shown else 0.0
	_layer.visible = alpha > 0.0 and (settled() or icy())
	_layer.modulate.a = alpha
	if _layer.visible:
		_layer.queue_redraw()
	_step_eclipse()


## The picture this is drawn over: RADIANT's and ONE's glow (so nothing of it glows soft), else the sky's.
func _host() -> Node:
	if sky._scene == null or not is_instance_valid(sky._scene):
		return null
	if sky._glow != null and is_instance_valid(sky._glow):
		return sky._glow
	return sky._scene


func _ensure(host: Node) -> void:
	if _layer == null or not is_instance_valid(_layer) or _layer.get_parent() != host:
		for n: Node in [_layer, _copy, _dark, _copy2, _ecl]:
			if n != null and is_instance_valid(n):
				n.queue_free()
		_layer = _Layer.new()
		_layer.ctl = self
		host.add_child(_layer)
		_copy = _back_copy(host)
		_dark = _pass(host, DARK_SH)
		_dark_mat = _dark.material
		_dark.position = Vector2.ZERO
		_dark.size = Vector2(960, 540)
		_copy2 = _back_copy(host)
		_ecl = _pass(host, ECLIPSE_SH)
		_ecl_mat = _ecl.material
	# (last, over everything the sky has: its air and city lights are added as it goes)
	if _ecl.get_index() != host.get_child_count() - 1:
		for n: Node in [_layer, _copy, _dark, _copy2, _ecl]:
			host.move_child(n, -1)


func _back_copy(host: Node) -> BackBufferCopy:
	var b := BackBufferCopy.new()
	b.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	b.visible = false
	host.add_child(b)
	return b


func _pass(host: Node, sh: Shader) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	r.visible = false
	host.add_child(r)
	return r


func _measure() -> void:
	R = 0.0
	moons_g.clear()
	var pv := sky._near_world as PlanetView
	if pv == null or not is_instance_valid(pv) or sky.node == null:
		return
	var m := pv.get("_mat") as ShaderMaterial
	c = pv.position / 2.0
	R = float(m.get_shader_parameter("r")) / 2.0
	L = (m.get_shader_parameter("light") as Vector3).normalized()
	world = StringName(pv.spec.get("world", &""))
	dev = int(sky.node.development)
	if sky.node.type == MapGen.NodeType.STATION:
		dev = maxi(dev, MapGen.Development.CITY)
	tt = sky.pose(sky.t, 8.0) if life.style == 1 else sky.t
	var sl := sky.star_light()
	tint = Color(sl.x, sl.y, sl.z)
	var places := life.moon_places()
	var k := 0
	for i in range(1, sky._near.size()):
		var e: Array = sky._near[i]
		if StringName(e[4]) != &"moon" or k >= places.size():
			continue
		var mv := e[0] as PlanetView
		var mm := mv.get("_mat") as ShaderMaterial
		moons_g.append([mv.position / 2.0, float(mm.get_shader_parameter("r")) / 2.0, float((places[k] as Array)[1]) / 2.0])
		k += 1
	var key := Vector3(roundf(c.x), roundf(c.y), roundf(R))
	if key != _sites_at:
		_sites_at = key
		_find_sites()


func settled() -> bool:
	return dev >= MapGen.Development.SETTLEMENT and world in SETTLED_GROUND


func icy() -> bool:
	return world in ICY


## The limb's angles in view and clear of your ship, and of those the ones in sunlight.
func _find_sites() -> void:
	_keep.clear()
	for r in life.keep_out(true):
		_keep.append(Rect2(r.position / 2.0, r.size / 2.0).grow(4.0))
	limb = PackedFloat32Array()
	limb_lit = PackedFloat32Array()
	for i in 240:
		var a := TAU * float(i) / 240.0
		var d := Vector2(cos(a), sin(a))
		if _clear(c + d * R) and _clear(c + d * R * 1.18):
			limb.append(a)
			if Vector3(d.x * 0.99, d.y * 0.99, 0.14).dot(L) > 0.08:
				limb_lit.append(a)


func _clear(q: Vector2) -> bool:
	if not SCREEN.grow(-6.0).has_point(q):
		return false
	for r in _keep:
		if r.has_point(q):
			return false
	return true


# ------------------------------------------------------------------ helpers

func h(j: int, k: int) -> float:
	return SkyBakeS.hash2(int(sky.node.index) * 7919 + j, 5003 + k)


## A point on an orbit round the world (radius `a` in its radii), as `LocalLife.orbit_at` lays the moons.
func orbit(a: float, incl: float, roll: float, ph: float) -> Vector3:
	var ox := -cos(ph) * a * R
	var oz := sin(ph) * a * R
	var p := Vector2(ox, oz * sin(incl)).rotated(roll)
	return Vector3(p.x, p.y, oz * cos(incl))


## Behind the world, or behind a moon nearer you.
func hidden(P: Vector3) -> bool:
	var q := Vector2(P.x, P.y)
	if P.z < 0.0 and q.length() < R:
		return true
	for mg: Array in moons_g:
		if float(mg[2]) > P.z and (c + q).distance_to(mg[0]) < float(mg[1]):
			return true
	return false


## In the sunlight, not in the world's shadow.
func lit(P: Vector3) -> bool:
	var along := P.dot(L)
	return along >= 0.0 or (P - L * along).length() >= R


func at(P: Vector3) -> Vector2:
	return c + Vector2(P.x, P.y)


## Events on a clock: slot `j` of `every` s starts one (if its roll says so) lasting `dur`; each [j, age].
func events(t: float, every: float, dur: float, p_on: float, salt: int) -> Array[Array]:
	var out: Array[Array] = []
	var j1 := floori(t / every)
	for j in range(j1 - ceili(dur / every) - 1, j1 + 1):
		if h(j * 13 + salt, 1) > p_on:
			continue
		var t0 := (float(j) + 0.45 * h(j * 13 + salt, 2)) * every
		if t >= t0 and t - t0 < dur:
			out.append([j * 13 + salt, t - t0])
	return out


# ------------------------------------------------------------------ the moon over the sun

## sky px past the two radii at which the crossing moon starts to show as the eclipse's
const REACH := 3.0


static func overlap(d: float, r1: float, r2: float) -> float:
	if d >= r1 + r2:
		return 0.0
	if d <= absf(r1 - r2):
		return PI * minf(r1, r2) * minf(r1, r2)
	var a := r1 * r1 * acos(clampf((d * d + r1 * r1 - r2 * r2) / (2.0 * d * r1), -1.0, 1.0))
	var b := r2 * r2 * acos(clampf((d * d + r2 * r2 - r1 * r1) / (2.0 * d * r2), -1.0, 1.0))
	var k := 0.5 * sqrt(maxf(0.0, (-d + r1 + r2) * (d + r1 - r2) * (d - r1 + r2) * (d + r1 + r2)))
	return a + b - k


## The eclipse as it stands now, from the crossing moon's true place (sky px): {S, sr, M, mr, dist, gap,
## cover, tot}, or {} with the moon clear of the sun (with `near_sun`, while the moon is within
## `LocalEclipse.LOOK` of the two radii, so its look on its way in and out is drawn).
func eclipse_now(near_sun := false) -> Dictionary[String, Variant]:
	var e := life.eclipse_moon()
	if e.is_empty() or alpha <= 0.0:
		return {}
	var S := sky.origin() / 2.0
	var sr := maxf(sky.star_px() / 2.0, 1.0)
	var M := Vector2(e.at) / 2.0
	var mr := float(e.r) / 2.0
	var dist := M.distance_to(S)
	if dist >= (sr + mr) * (LocalEclipse.LOOK if near_sun else 1.0) + REACH:
		return {}
	var gap := (mr - sr) - dist
	return {"S": S, "sr": sr, "M": M, "mr": mr, "dist": dist, "gap": gap,
		"cover": overlap(dist, sr, mr) / (PI * sr * sr), "tot": smoothstep(-1.0, 0.6, gap)}


func _step_eclipse() -> void:
	var e := eclipse_now(true)
	var on := not e.is_empty()
	_ecl.visible = on
	_copy.visible = on
	_step_dark(e)
	moon_keep = Rect2()
	if not on:
		return
	var S: Vector2 = e.S
	var sr := float(e.sr)
	var M: Vector2 = e.M
	var mr := float(e.mr)
	var seed := int(sky.node.index)
	var glare := clampf(sr * 9.0, 24.0, 72.0)
	# (drawn only round the sun, the glare's reach and its far sky, and over the moon on its way)
	var half := Vector2.ONE * (glare + 6.0)
	var box := Rect2(S - half, half * 2.0).merge(Rect2(M - Vector2.ONE * (mr + 2.0), Vector2.ONE * (mr + 2.0) * 2.0))
	_ecl.position = (box.position * 2.0).floor()
	_ecl.size = (box.size * 2.0).ceil() + Vector2(2, 2)
	var mat := _ecl_mat
	# (near the sun the moon is its night side with a thin crescent toward the sun, nothing over it)
	# Why: docs/why/LocalEclipse.md#near-the-sun
	var look := (1.0 - smoothstep((sr + mr) * 3.0, (sr + mr) * LocalEclipse.LOOK, float(e.dist))) * alpha
	mat.set_shader_parameter("look_k", look)
	mat.set_shader_parameter("moon_light", LocalEclipse.crescent_light(S - M, sr + mr))
	if look > 0.0:
		moon_keep = Rect2((M - Vector2.ONE * (mr + 1.0)) * 2.0, Vector2.ONE * (mr + 1.0) * 4.0)
	mat.set_shader_parameter("sun", S)
	mat.set_shader_parameter("sun_r", sr)
	mat.set_shader_parameter("moon", M)
	mat.set_shader_parameter("moon_r", mr)
	mat.set_shader_parameter("cover", float(e.cover))
	mat.set_shader_parameter("tot", float(e.tot) * alpha)
	mat.set_shader_parameter("near_k", (1.0 - smoothstep(sr + mr, sr + mr + REACH, float(e.dist))) * alpha)
	mat.set_shader_parameter("world_c", c)
	mat.set_shader_parameter("glare_r", glare)
	var away := (S - M).normalized() if float(e.dist) > 0.01 else Vector2.RIGHT
	mat.set_shader_parameter("ring_at", S + away * (sr - 0.5))
	mat.set_shader_parameter("ring_k", clampf(1.0 - absf(float(e.gap) + 0.5) / 1.4, 0.0, 1.0) * alpha)
	mat.set_shader_parameter("eq", SkyBakeS.hash2(seed, 982) * PI)
	mat.set_shader_parameter("seed", SkyBakeS.hash2(seed, 983) * 100.0)
	mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	# (PAINTED's halo rings are painted later, round the sun's size: they shrink as the moon covers it)
	# Why: docs/why/LocalEclipse.md#the-corona
	var st: ShaderMaterial = sky._pt.get("state") if not sky._pt.is_empty() else null
	if st != null:
		var k := sqrt(maxf(0.0, 1.0 - float(e.cover))) * (1.0 - float(e.tot))
		st.set_shader_parameter("sun_r", float(sky.layout.star_r) * sky.star_k() * lerpf(1.0, k, alpha))


## The light going as the moon covers the sun, a smooth ramp (`LocalEclipse.dark_of`): the sky's picture
## (`local_eclipse_dark`) and the view's own sunlit things (`LocalEclipse.dim_view`).
## Why: docs/why/LocalEclipse.md#the-light-goes
func _step_dark(e: Dictionary) -> void:
	var k := LocalEclipse.dark_of(float(e.cover)) * alpha if not e.is_empty() else 0.0
	_dark.visible = k > 0.0
	_copy2.visible = k > 0.0
	if k > 0.0:
		var m := _dark_mat
		m.set_shader_parameter("dark", k)
		m.set_shader_parameter("knee", LocalEclipse.KNEE)
		m.set_shader_parameter("low_k", LocalEclipse.LOW_K)
		m.set_shader_parameter("lit_k", LocalEclipse.LIT_K)
		m.set_shader_parameter("sun", e.S)
		m.set_shader_parameter("sun_r", float(e.sr))
		var bodies := bodies_near_first()
		m.set_shader_parameter("bodies", bodies)
		m.set_shader_parameter("n_bodies", bodies.size())
	if k > 0.0 or _dimmed > 0.0:
		LocalEclipse.dim_view(life.view(), k)
		_dimmed = k


## The world and its moons as discs (centre, radius, sky px), the nearest you first, at most eight.
func bodies_near_first() -> PackedVector3Array:
	var all: Array = [[c, R, 0.0]]
	all.append_array(moons_g)
	all.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) > float(b[2]))
	var out := PackedVector3Array()
	for b: Array in all.slice(0, 8):
		out.append(Vector3((b[0] as Vector2).x, (b[0] as Vector2).y, float(b[1])))
	return out


# ------------------------------------------------------------------ drawing

## Where the life is drawn, a block a pixel of the sky's 480 x 270, from the sky's clock alone.
class _Layer extends Node2D:
	var ctl: LocalLifeOrbit = null

	func _draw() -> void:
		if ctl != null:
			ctl.paint(self)


func paint(n: Node2D) -> void:
	if R <= 0.0:
		return
	if settled():
		_paint_sats(n)
	if icy():
		PlumesS.paint(self, n)
	if settled():
		LaunchS.paint(self, n)


## A sky pixel (480 x 270) at `q`.
static func dot(n: Node2D, q: Vector2, col: Color) -> void:
	n.draw_rect(Rect2((q + Vector2(0.5, 0.5)).floor() * 2.0, Vector2(2, 2)), col)


# ------------------------------------------------------------------ satellites

const BODY := Color(0.88, 0.9, 0.94)
const PANEL := Color(0.26, 0.36, 0.62)
const BEACON := Color(1.0, 0.28, 0.22)
const FLASH := Color(1.0, 1.0, 0.94)
const SAT_N := {MapGen.Development.SETTLEMENT: 16, MapGen.Development.CITY: 24, MapGen.Development.CAPITAL: 33}


## Satellites on low and high orbits, steep and flat, a few going the other way; over half ride the
## terminator (a dawn-dusk orbit, always in the sun).
func _build_sats() -> void:
	sats.clear()
	for i in int(SAT_N.get(dev, 16)):
		var high := h(i, 11) < 0.18
		var a := (1.65 + 0.35 * h(i, 12)) if high else (1.06 + 0.5 * pow(h(i, 12), 1.3))
		var incl := 0.05 + 0.85 * h(i, 13) * h(i, 13)
		var roll := (h(i, 14) - 0.5) * 0.7
		var period := 150.0 * pow(a / 1.1, 1.5) * (0.9 + 0.2 * h(i, 15))
		var dir := -1.0 if h(i, 16) < 0.2 else 1.0
		var kr := h(i, 17)
		var kind := 0 if kr < 0.4 else (1 if kr < 0.65 else (2 if kr < 0.75 else 3))
		sats.append([a, incl, roll, h(i, 18) * TAU, period, dir, kind, h(i, 19) * TAU, h(i, 20) < 0.55])


func _paint_sats(n: Node2D) -> void:
	if _sats_for != int(sky.node.index):
		_sats_for = int(sky.node.index)
		_build_sats()
	for s: Array in sats:
		_paint_sat(n, s)
	CraftS.paint(self, n)


## A satellite's place at phase `ph`: its own orbit, or (a dawn-dusk orbit) one square to the sunlight.
func sat_at(s: Array, ph: float) -> Vector3:
	if s.size() < 9 or not bool(s[8]):
		return orbit(float(s[0]), float(s[1]), float(s[2]), ph)
	var u := L.cross(Vector3(0.0, 0.0, 1.0))
	if u.length() < 0.01:
		u = Vector3(1.0, 0.0, 0.0)
	u = u.normalized().rotated(L, float(s[2]))
	var w := L.cross(u).normalized()
	return (u * cos(ph) + w * sin(ph)) * float(s[0]) * R


## Seconds since a body on orbit `s` at phase `ph` came out of the world's shadow (in three steps), or 0.
func sunrise(s: Array, ph: float) -> int:
	var dph := float(s[5]) * TAU / float(s[4])
	for k in 3:
		if not lit(sat_at(s, ph - dph * 0.15 * float(k + 1))):
			return 3 - k
	return 0


func _paint_sat(n: Node2D, s: Array) -> void:
	var ph := float(s[3]) + float(s[5]) * TAU * tt / float(s[4])
	var P := sat_at(s, ph)
	if hidden(P):
		return
	var q := at(P)
	if not SCREEN.has_point(q):
		return
	var kind := int(s[6])
	if not lit(P):
		if kind >= 2 and fmod(tt + float(s[7]), 1.6) < 0.3:
			dot(n, q + Vector2(0, -1), BEACON)
		return
	var fl := sunrise(s, ph)
	# (a panel's glint as it turns to the sun, once an orbit)
	if fl == 0 and kind != 0 and absf(wrapf(ph - float(s[7]), -PI, PI)) < 0.025:
		fl = 1
	var k := 0.72 if P.z < 0.0 else 1.0
	var body := Color(BODY * tint.lerp(Color.WHITE, 0.55) * k, 1.0)
	var panel := Color(PANEL * k, 1.0)
	match kind:
		1:
			dot(n, q + Vector2(-1, 0), panel)
			dot(n, q + Vector2(1, 0), panel)
		2:
			dot(n, q + Vector2(1, 0), body)
			for x: int in [-2, -1, 2, 3]:
				dot(n, q + Vector2(x, 0), panel)
		3:
			if fmod(tt + float(s[7]), 2.4) < 0.25:
				dot(n, q + Vector2(0, -1), BEACON)
	dot(n, q, body)
	flash(n, q, fl)


## The sky pixels from cell `a` to cell `b`, `b` drawn and `a` left out (a line with no gaps).
static func line(n: Node2D, a: Vector2, b: Vector2, col: Color) -> void:
	var steps := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
	if steps <= 0 or steps > 40:
		dot(n, b, col)
		return
	for i in range(1, steps + 1):
		dot(n, a.lerp(b, float(i) / float(steps)).round(), col)


## A body catching the sun: three steps, the brightest first.
static func flash(n: Node2D, q: Vector2, fl: int) -> void:
	if fl <= 0:
		return
	dot(n, q, FLASH)
	if fl >= 2:
		var a := 0.75 if fl == 3 else 0.35
		for o: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			dot(n, q + o, Color(FLASH, a))
	if fl == 3:
		for o: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
			dot(n, q + o, Color(FLASH, 0.3))
