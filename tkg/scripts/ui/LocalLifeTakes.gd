class_name LocalLifeTakes
extends RefCounted

## Takes of four LOCAL ideas Jon kept on Dec 14 (satellites, ice plumes, launches and landings, a moon
## over the sun), three each, behind `-- life=sats:N,plumes:N,launch:N,eclipse:N`. None is a default.
## Why: docs/why/LocalLifeTakes.md

const ECLIPSE_SH := preload("res://shaders/local_eclipse.gdshader")
const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")
const PlumesS := preload("res://scripts/ui/LocalLifePlumes.gd")
const LaunchS := preload("res://scripts/ui/LocalLifeLaunch.gd")
const CraftS := preload("res://scripts/ui/LocalLifeCraft.gd")
const IDEAS: Array[StringName] = [&"sats", &"plumes", &"launch", &"eclipse"]
## worlds people live on: dry ground for towns and the kinds that are towns or farms already
const SETTLED_GROUND: Array[StringName] = [&"rock", &"desert", &"iron", &"ice", &"toxic", &"eyeball", &"cracked",
	&"crystal", &"haze", &"volcanic", &"swamp", &"moon", &"verdant", &"ocean", &"city", &"megacity", &"hurricane",
	&"aurora", &"biolum"]
const ICY: Array[StringName] = [&"ice", &"europa"]
## where a thing may stand on the sky's 480 x 270 (under the HUD's bar)
const SCREEN := Rect2(2, 22, 476, 246)

## the switch: idea -> take (0 today, 1-3); empty with no switch
static var takes := {}
## `eclipse_at=S`: the first eclipse S seconds into the visit wherever a moon can cross the sun (to film it)
static var eclipse_at := -1.0
## a harness keeps the takes built with all of them at 0, to film today on the same clock
static var harness := false
static var _parsed := false


static func parse() -> void:
	if _parsed:
		return
	_parsed = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("life="):
			for bit in a.substr(5).split(","):
				var kv := (bit as String).split(":")
				if kv.size() == 2 and StringName(kv[0]) in IDEAS and kv[1].is_valid_int():
					takes[StringName(kv[0])] = clampi(int(kv[1]), 0, 3)
		elif a.begins_with("eclipse_at=") and a.substr(11).is_valid_float():
			eclipse_at = float(a.substr(11))


## Any take asked for (with no switch LOCAL never builds this).
static func any() -> bool:
	parse()
	if harness:
		return true
	for v: int in takes.values():
		if v > 0:
			return true
	return false


static func take(idea: StringName) -> int:
	return int(takes.get(idea, 0))


var life: LocalLife
var sky: LocalSky
var _layer: _Layer = null
var _copy: BackBufferCopy = null
var _ecl: ColorRect = null
var _ecl_mat: ShaderMaterial = null
## the near world's light was lowered by the eclipse (and is put back after)
var _dimmed := false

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
## where the limb is in view (angles) and the night face's points, for the place they were worked out at
var limb := PackedFloat32Array()
var night_face := PackedVector3Array()
var _sites_at := Vector3.INF
var _keep: Array[Rect2] = []
## the satellites, built once a world and take: [a (radii), incl, roll, phase, period, dir, kind, glint]
var sats: Array = []
var _sats_for := Vector2i(-1, -1)


func _init(l: LocalLife) -> void:
	life = l
	sky = l.sky


func step() -> void:
	var host := _host()
	if host == null:
		return
	_ensure(host)
	_measure()
	var shown := not sky.field_only and sky._hand.is_empty() and R > 0.0
	alpha = life.quiet_k * smoothstep(0.6, 1.0, minf(sky.zoom, 1.0)) if shown else 0.0
	var any_layer := (take(&"sats") > 0 and settled()) or (take(&"plumes") > 0 and icy()) or (take(&"launch") > 0 and settled())
	_layer.visible = alpha > 0.0 and any_layer
	_layer.modulate.a = alpha
	if _layer.visible:
		_layer.queue_redraw()
	_step_eclipse()


## The picture the takes are drawn over: RADIANT's and ONE's glow (so nothing of theirs glows), else the sky's.
func _host() -> Node:
	if sky._scene == null or not is_instance_valid(sky._scene):
		return null
	if sky._glow != null and is_instance_valid(sky._glow):
		return sky._glow
	return sky._scene


func _ensure(host: Node) -> void:
	if _layer == null or not is_instance_valid(_layer) or _layer.get_parent() != host:
		for n: Node in [_layer, _copy, _ecl]:
			if n != null and is_instance_valid(n):
				n.queue_free()
		_layer = _Layer.new()
		_layer.ctl = self
		host.add_child(_layer)
		_copy = BackBufferCopy.new()
		_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		host.add_child(_copy)
		_ecl = ColorRect.new()
		_ecl.size = Vector2(960, 540)
		_ecl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ecl_mat = ShaderMaterial.new()
		_ecl_mat.shader = ECLIPSE_SH
		_ecl.material = _ecl_mat
		host.add_child(_ecl)
		_copy.visible = false
		_ecl.visible = false
	# (last, over everything the sky has: its air and city lights are added as it goes)
	if _ecl.get_index() != host.get_child_count() - 1:
		for n: Node in [_layer, _copy, _ecl]:
			host.move_child(n, -1)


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


## The limb's angles in view and clear of your ship, and points of the night face in view.
func _find_sites() -> void:
	_keep.clear()
	for r in life.keep_out(true):
		_keep.append(Rect2(r.position / 2.0, r.size / 2.0).grow(4.0))
	limb = PackedFloat32Array()
	for i in 240:
		var a := TAU * float(i) / 240.0
		var d := Vector2(cos(a), sin(a))
		if _clear(c + d * R) and _clear(c + d * R * 1.18):
			limb.append(a)
	night_face = PackedVector3Array()
	for i in 24:
		for j in 24:
			var x := -1.0 + 2.0 * (float(i) + 0.5) / 24.0
			var y := -1.0 + 2.0 * (float(j) + 0.5) / 24.0
			if x * x + y * y > 0.92:
				continue
			var n := Vector3(x, y, sqrt(1.0 - x * x - y * y))
			if n.z > 0.25 and n.dot(L) < -0.2 and _clear(c + Vector2(x, y) * R):
				night_face.append(n)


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


## Each take's events: [every s, lasting s, share of slots used, salt] (`events`).
const SCHED := {
	&"plumes": {1: [17.0, 9.0, 0.75, 301], 2: [28.0, 14.0, 0.85, 302], 3: [42.0, 26.0, 0.85, 303]},
	&"launch": {1: [11.0, 22.0, 0.8, 401], 2: [10.0, 24.0, 0.85, 402], 3: [9.0, 21.0, 0.85, 403]},
}


## The events of `idea`'s take `tk` on at `t` (each [j, age]).
func events_of(idea: StringName, tk: int, t: float) -> Array[Array]:
	var sc: Array = (SCHED[idea] as Dictionary)[tk]
	return events(t, float(sc[0]), float(sc[1]), float(sc[2]), int(sc[3]))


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


# ------------------------------------------------------------------ the eclipse

## Rare by default: one system in three with a moon lines up, its first eclipse 1-4 min in, then every 8.
const ECL_T := 20.0
const ECL_EVERY := 480.0
const LINE_UP := 0.34
var _has_moon := -1
var _umbra_n := Vector3.ZERO
var _umbra_at := Vector3.INF


## Seconds into the eclipse now, or -1 with none on.
func eclipse_tau() -> float:
	if take(&"eclipse") == 0 or DisplaySettings.reduced_motion or not can_eclipse():
		return -1.0
	var first := eclipse_at
	if first < 0.0:
		if SkyBakeS.hash2(int(sky.node.index), 977) >= LINE_UP:
			return -1.0
		first = 60.0 + 180.0 * SkyBakeS.hash2(int(sky.node.index), 978)
	var x := tt - first
	if x < 0.0:
		return -1.0
	x = fposmod(x, ECL_EVERY)
	return x if x < ECL_T else -1.0


## A sun (not a pulsar or the core) in view and clear of the world, and a moon round the world to cross it.
func can_eclipse() -> bool:
	if R <= 0.0 or sky.layout == null or int(sky.layout.star) >= int(SystemLayout.StarKind.PULSAR):
		return false
	if _has_moon < 0:
		_has_moon = 0 if (sky.near_plan().get("moons", []) as Array).is_empty() else 1
	var s := sky.origin() / 2.0
	return _has_moon == 1 and s.distance_to(c) > R + sky.star_px() * 2.5 and SCREEN.has_point(s)


static func overlap(d: float, r1: float, r2: float) -> float:
	if d >= r1 + r2:
		return 0.0
	if d <= absf(r1 - r2):
		return PI * minf(r1, r2) * minf(r1, r2)
	var a := r1 * r1 * acos(clampf((d * d + r1 * r1 - r2 * r2) / (2.0 * d * r1), -1.0, 1.0))
	var b := r2 * r2 * acos(clampf((d * d + r2 * r2 - r1 * r1) / (2.0 * d * r2), -1.0, 1.0))
	var k := 0.5 * sqrt(maxf(0.0, (-d + r1 + r2) * (d + r1 - r2) * (d - r1 + r2) * (d + r1 + r2)))
	return a + b - k


func _step_eclipse() -> void:
	var tau := eclipse_tau()
	var on := tau >= 0.0 and alpha > 0.0
	_ecl.visible = on
	_copy.visible = on
	if not on:
		if _dimmed:
			_set_world_light(1.0, 1.0)
			_dimmed = false
		return
	var tk := take(&"eclipse")
	var S := sky.origin() / 2.0
	var sr := maxf(sky.star_px() / 2.0, 2.0)
	var mr := sr + maxf(1.5, 0.16 * sr)
	var seed := int(sky.node.index)
	var dir_a := (SkyBakeS.hash2(seed, 979) - 0.5) * 0.8 + (PI if SkyBakeS.hash2(seed, 980) < 0.5 else 0.0)
	var md := Vector2(cos(dir_a), sin(dir_a))
	var s := 2.0 * tau / ECL_T - 1.0
	var dx := sr + mr + 3.0
	var M := S + md * dx * (0.4 * s + 0.6 * s * s * s) + md.orthogonal() * (SkyBakeS.hash2(seed, 981) - 0.5) * 0.2 * (mr - sr)
	M = M.floor() + Vector2(0.5, 0.5) if tk != 0 else M
	var dist := M.distance_to(S)
	var cover := overlap(dist, sr, mr) / (PI * sr * sr)
	var gap := (mr - sr) - dist
	var k := smoothstep(0.8, 1.0, cover) * alpha
	var tot := smoothstep(-1.2, 0.8, gap) * alpha
	var ring := clampf(1.0 - absf(gap + 0.6) / 1.6, 0.0, 1.0) * alpha
	var dims := [0.0, 0.4, 0.4, 0.66]
	var mat := _ecl_mat
	mat.set_shader_parameter("take", tk)
	mat.set_shader_parameter("sun", S)
	mat.set_shader_parameter("sun_r", sr)
	mat.set_shader_parameter("moon", M)
	mat.set_shader_parameter("moon_r", mr)
	mat.set_shader_parameter("cover", cover)
	mat.set_shader_parameter("tot", tot)
	mat.set_shader_parameter("dim", float(dims[tk]) * k)
	mat.set_shader_parameter("world_c", c)
	mat.set_shader_parameter("world_r", R)
	mat.set_shader_parameter("ring_at", (S + (S - M).normalized() * (sr - 0.5)).floor() + Vector2(0.5, 0.5))
	mat.set_shader_parameter("ring_k", ring)
	mat.set_shader_parameter("stars_k", (1.0 * k) if tk == 3 else 0.4 * tot)
	mat.set_shader_parameter("eq", SkyBakeS.hash2(seed, 982) * PI)
	mat.set_shader_parameter("seed", SkyBakeS.hash2(seed, 983) * 100.0)
	mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	_set_world_light(1.0 - (0.35 if tk == 3 else 0.72) * k, 1.0 - 0.6 * k)
	_dimmed = true
	if tk == 3:
		_umbra(tau, md)


## The world you orbit, its moons and its air in less sunlight (their own light, so the city lights keep).
func _set_world_light(kw: float, kair: float) -> void:
	var pv := sky._near_world as PlanetView
	if pv == null or not is_instance_valid(pv):
		return
	(pv.get("_mat") as ShaderMaterial).set_shader_parameter("k_light", kw)
	if kw >= 1.0:
		return
	for i in range(1, sky._near.size()):
		var e: Array = sky._near[i]
		if StringName(e[4]) == &"moon":
			var mm := (e[0] as PlanetView).get("_mat") as ShaderMaterial
			mm.set_shader_parameter("k_light", float(mm.get_shader_parameter("k_light")) * kw)
	if life._air_mat != null:
		life._air_mat.set_shader_parameter("k", float(life._air_mat.get_shader_parameter("k")) * kair)


## Take 3: the moon's shadow crosses the world's lit face, cast as the moons' are (`moon_sh`).
func _umbra(tau: float, md: Vector2) -> void:
	var pv := sky._near_world as PlanetView
	var wm := pv.get("_mat") as ShaderMaterial
	var key := Vector3(roundf(c.x), roundf(c.y), roundf(R))
	if key != _umbra_at:
		_umbra_at = key
		_umbra_n = _day_point()
	if _umbra_n == Vector3.ZERO:
		return
	var u := (tau - ECL_T * 0.5) / (ECL_T * 0.28)
	if absf(u) > 1.6:
		return
	var tang := Vector3(md.x, md.y, 0.0)
	var n := (_umbra_n + tang * u * 0.75).normalized()
	var Q := (n * R + L * R * 0.6) * 2.0
	var shv: Variant = wm.get_shader_parameter("moon_sh")
	var sh: PackedVector4Array = shv if shv is PackedVector4Array else PackedVector4Array()
	var nn := int(wm.get_shader_parameter("n_moon_sh")) if shv is PackedVector4Array else 0
	if sh.size() < 4:
		sh.resize(4)
	if nn >= 4:
		return
	sh[nn] = Vector4(Q.x, Q.y, Q.z, R * 0.34)
	wm.set_shader_parameter("moon_sh", sh)
	wm.set_shader_parameter("n_moon_sh", nn + 1)


## A point of the world's lit face in view, clear of your ship, as near the face's middle as it can be.
func _day_point() -> Vector3:
	var best := Vector3.ZERO
	var score := -9.0
	for i in 20:
		for j in 20:
			var x := -1.0 + 2.0 * (float(i) + 0.5) / 20.0
			var y := -1.0 + 2.0 * (float(j) + 0.5) / 20.0
			if x * x + y * y > 0.85:
				continue
			var n := Vector3(x, y, sqrt(1.0 - x * x - y * y))
			var q := c + Vector2(x, y) * R
			if n.dot(L) < 0.2 or not _clear(q) or not Rect2(40, 50, 400, 190).has_point(q):
				continue
			var sc := n.dot(L) + 0.4 * n.z
			if sc > score:
				score = sc
				best = n
	return best


# ------------------------------------------------------------------ drawing

## Where the takes are drawn, a block a pixel of the sky's 480 x 270, from the sky's clock alone.
class _Layer extends Node2D:
	var ctl: LocalLifeTakes = null

	func _draw() -> void:
		if ctl != null:
			ctl.paint(self)


func paint(n: Node2D) -> void:
	if R <= 0.0:
		return
	var ts := take(&"sats")
	if ts > 0 and settled():
		_paint_sats(n, ts)
	var tp := take(&"plumes")
	if tp > 0 and icy():
		PlumesS.paint(self, n, tp)
	var tl := take(&"launch")
	if tl > 0 and settled():
		LaunchS.paint(self, n, tl)


## A sky pixel (480 x 270) at `q`.
static func dot(n: Node2D, q: Vector2, col: Color) -> void:
	n.draw_rect(Rect2((q + Vector2(0.5, 0.5)).floor() * 2.0, Vector2(2, 2)), col)


# ------------------------------------------------------------------ satellites

const BODY := Color(0.88, 0.9, 0.94)
const PANEL := Color(0.26, 0.36, 0.62)
const BEACON := Color(1.0, 0.28, 0.22)
const FLASH := Color(1.0, 1.0, 0.94)
const SAT_N := {MapGen.Development.SETTLEMENT: 24, MapGen.Development.CITY: 36, MapGen.Development.CAPITAL: 50}


func _build_sats(tk: int) -> void:
	sats.clear()
	var n := int(SAT_N.get(dev, 24))
	if tk == 3:
		n = n * 2 / 3
	for i in n:
		var high := h(i, 11) < 0.18
		var a := (1.65 + 0.35 * h(i, 12)) if high else (1.06 + 0.5 * pow(h(i, 12), 1.3))
		var incl := 0.05 + 0.85 * h(i, 13) * h(i, 13)
		var roll := (h(i, 14) - 0.5) * 0.7
		var period := 150.0 * pow(a / 1.1, 1.5) * (0.9 + 0.2 * h(i, 15))
		var dir := -1.0 if h(i, 16) < 0.2 else 1.0
		var kr := h(i, 17)
		var kind := 0 if kr < 0.4 else (1 if kr < 0.65 else (2 if kr < 0.75 else 3))
		# (over half ride the terminator, a dawn-dusk orbit always in the sun)
		sats.append([a, incl, roll, h(i, 18) * TAU, period, dir, kind, h(i, 19) * TAU, h(i, 20) < 0.55])


func _paint_sats(n: Node2D, tk: int) -> void:
	var key := Vector2i(tk, int(sky.node.index))
	if key != _sats_for:
		_sats_for = key
		_build_sats(tk)
	for s: Array in sats:
		_paint_sat(n, s)
	if tk >= 2:
		CraftS.paint(self, n, tk)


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
