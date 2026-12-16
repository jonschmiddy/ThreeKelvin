extends Node

## The moon over the sun is the system's own moon on a real orbit, seen coming and going, its shadow on
## the world where the sunlight past it lands (`LocalEclipse`, Jon's Dec 14 notes). Headless.
## Why: docs/why/LocalEclipse.md

var h := Harness.new()
var _tree: SceneTree


func _ready() -> void:
	_run.call_deferred()


func _sky() -> LocalSky:
	var sc := Router.current as SectorScreen
	if sc == null or sc._view == null:
		return null
	return sc._view.backdrop


func _park(idx: int, bi: int) -> LocalSky:
	var node: MapGen.MapNode = Run.map[idx]
	node.visited = true
	Run.at = idx
	SectorScreen._approached_at = idx
	ParkedShips.spots[idx] = {"at": bi, "p": Vector2(900.0, -210.0), "v": Vector2.ZERO, "head": 0.0, "mode": &"rail"}
	Router.show_local()
	await Harness.frames(_tree, 6)
	return _sky()


## Every world with moons round a sun (not a pulsar or the core): [system, body].
func _mooned() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for n: MapGen.MapNode in Run.map:
		if n.type != MapGen.NodeType.SYSTEM:
			continue
		var Lo := SystemLayout.of(n)
		if int(Lo.star) >= int(SystemLayout.StarKind.PULSAR):
			continue
		for bi in Lo.bodies.size():
			var b := Lo.bodies[bi]
			if b.world != &"" and (b.kind == &"planet" or b.kind == &"giant") and int(Worlds.spec(b.world, b.seed, 100.0).get("moons", 0)) > 0:
				out.append(Vector2i(n.index, bi))
	return out


## One crossing moon's checks; each failure a line in `bad`. True where the moon is on screen both
## ways (else it comes in past the screen's edge).
func _check(sky: LocalSky, tag: String, bad: Array[String]) -> bool:
	var w := sky.life._world()
	var m: Dictionary = sky.life.moons[0]
	var c: Vector2 = w.c
	var R := float(w.R)
	var S: Vector2 = w.eclipse.S
	var sr := float(w.eclipse.sr)
	var mr := float(m.r)
	var L := sky.light_toward(S - c)
	var om := TAU / LocalEclipse.EVERY
	# its middle over the sun's, 1 to 4 minutes after LOCAL opens, then every 8 minutes
	var mid := -float(m.phase) / om
	if mr < sr + 1.0 or absf(float(m.period) - LocalEclipse.EVERY) > 0.01 or mid < 60.0 or mid > 250.0:
		bad.append("%s: moon r %.0f against sun %.1f, period %.0f, first crossing %.0f s in" % [tag, mr, sr, float(m.period), mid])
	var P0 := LocalEclipse.at(m, 0.0)
	if (c + Vector2(P0.x, P0.y)).distance_to(S) > 1.0:
		bad.append("%s: at its crossing the moon is %.1f px off the sun" % [tag, (c + Vector2(P0.x, P0.y)).distance_to(S)])
	# on its way in and out: clear of the sun, never out from behind the world; on screen if it can be
	var seen := true
	for t: float in [-1.0, 1.0]:
		var P := LocalEclipse.at(m, t * om * (LocalEclipse.CROSS * 0.5 + LocalEclipse.SEEN))
		var q := c + Vector2(P.x, P.y)
		seen = seen and LocalEclipse.SCREEN.grow(-mr).has_point(q)
		if q.distance_to(S) < sr + mr or LocalLife.behind(Vector2(P.x, P.y), P.z, R, mr):
			bad.append("%s: %s the crossing the moon is on the sun or behind the world (%s)" % [tag, "before" if t < 0.0 else "after", q])
	# the shadow: through the crossing, on the world's lit face, on the light's line through the moon
	var shift := 0.0
	var first := Vector2.INF
	for k in 21:
		var t := (float(k) / 20.0 - 0.5) * LocalEclipse.CROSS
		var P := LocalEclipse.at(m, t * om)
		var s := LocalEclipse.shadow_on(P, L, R)
		if s == Vector3.INF or s.z <= 0.0 or s.normalized().dot(L) <= 0.0:
			bad.append("%s: %.0f s from the middle the shadow is off the world's lit face" % [tag, t])
			break
		var lxy := Vector2(L.x, L.y).normalized()
		var dq := Vector2(s.x, s.y) - Vector2(P.x, P.y)
		if absf(dq.cross(lxy)) > 0.5 or dq.dot(lxy) > 0.0:
			bad.append("%s: %.0f s from the middle the shadow is %.1f px off the line from the sun through the moon" % [tag, t, absf(dq.cross(lxy))])
			break
		if k == 10 and Vector2(s.x, s.y).dot(S - c) <= 0.0:
			bad.append("%s: at the middle the shadow is not on the sun's side of the world" % tag)
		if first == Vector2.INF:
			first = Vector2(s.x, s.y)
		shift = maxf(shift, Vector2(s.x, s.y).distance_to(first))
	if shift < 2.0:
		bad.append("%s: the shadow does not move with the moon" % tag)
	return seen


## The light goes on one smooth ramp (Jon, Dec 16: "smoother.. not so stepped"): none uncovered, all in
## totality, never back up as the moon comes on, never held, never a jump; darker at totality, the day side
## still brighter than the night side ("darker"); and the view's sunlit things go dark with it and come back.
func _check_dark(one: Vector2i) -> void:
	var prev := 0.0
	var held := 0
	var most := 0.0
	var up := false
	var n := 2000
	for k in range(1, n + 1):
		var d := LocalEclipse.dark_of(float(k) / float(n))
		up = up or d < prev - 1e-6
		most = maxf(most, d - prev)
		held += 1 if absf(d - prev) < 1e-7 else 0
		prev = d
	h._ok("the light goes on one smooth ramp: 0 uncovered, 1 in totality, never back up as the moon comes on, held %d of %d, the most it moves at a 2000th of the cover %.4f" % [held, n, most],
		LocalEclipse.dark_of(0.0) == 0.0 and LocalEclipse.dark_of(1.0) == 1.0 and not up and held == 0 and most < 0.002)
	# (a body's light at every dark: rising in its light, so day > night all the way down)
	var rising := true
	for dk in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var last := -1.0
		for i in 101:
			var v := LocalEclipse.body_light(float(i) / 100.0, dk)
			rising = rising and v > last
			last = v
	# ONE's day side and night side at system 183 (lum 0.31, 0.09), RADIANT's (0.39, 0.22)
	var one_day := LocalEclipse.body_light(0.31, 1.0)
	var rad_day := LocalEclipse.body_light(0.39, 1.0)
	h._ok("in totality the day side keeps a third of its light or less (ONE %.2f, RADIANT %.2f), still over the night side (%.3f > %.3f, %.3f > %.3f), at every darkness" % [one_day / 0.31, rad_day / 0.39,
		one_day, LocalEclipse.body_light(0.09, 1.0), rad_day, LocalEclipse.body_light(0.22, 1.0)],
		rising and one_day / 0.31 <= 0.36 and one_day > LocalEclipse.body_light(0.09, 1.0) and rad_day > LocalEclipse.body_light(0.22, 1.0))
	# the moon near the sun (Jon, Dec 16: "the black outline around the moon before and after it crosses"):
	# a crescent on the sun's side, its width (1 - sin of the light's angle behind it, in radii) narrowing
	# as it nears the sun, a sliver at first contact, gone over the sun
	var near := 13.0
	var wide := 2.0
	var narrows := true
	var faces := true
	for i in range(int(near * LocalEclipse.LOOK), 0, -1):
		var q := Vector2(float(i), float(i) * 0.4).normalized() * float(i)
		var L := LocalEclipse.crescent_light(q, near)
		var w := 1.0 - (-L.z)
		narrows = narrows and w <= wide + 1e-6
		faces = faces and (w <= 1e-6 or Vector2(L.x, L.y).dot(q) > 0.0)
		wide = w
	var at_contact := 1.0 - (-LocalEclipse.crescent_light(Vector2(near, 0.0), near).z)
	var over := 1.0 - (-LocalEclipse.crescent_light(Vector2(near * 0.5, 0.0), near).z)
	h._ok("near the sun the moon is a crescent on the sun's side, narrowing as it comes in (%.2f of its radius at first contact) and gone over the sun (%.3f)" % [at_contact, over],
		narrows and faces and at_contact <= 0.2 and at_contact > 0.0 and over < 1e-4)
	if one.x < 0:
		return
	Rng.forced = 4242
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var sky := await _park(one.x, one.y)
	var v := sky.life.view() if sky != null and sky.life != null else null
	var ship := v.ship_view() if v != null else null
	if not h._ok("LOCAL's view and your ship", ship != null):
		return
	ship.self_modulate.a = 0.75
	LocalEclipse.dim_view(v, 1.0)
	var dark := ship.self_modulate
	LocalEclipse.dim_view(v, 0.0)
	var back := ship.self_modulate
	h._ok("in totality your hull goes dark (%s), its own alpha kept, and comes back after (%s)" % [dark, back],
		dark.r < 0.35 and dark.b > dark.r and is_equal_approx(dark.a, 0.75) and back == Color(1, 1, 1, 0.75))
	ship.self_modulate = Color(2.4, 2.4, 2.4, 1.0)
	LocalEclipse.dim_view(v, 1.0)
	h._ok("a hit's white flash is left alone", ship.self_modulate.r > 2.0)
	ship.self_modulate = Color.WHITE


func _run() -> void:
	_tree = get_tree()
	await _tree.process_frame
	Router.animate_in_harness = true
	ZoomLadder.force = 1
	ZoomLadder.fixed_dt = 1.0 / 30.0
	var worlds := 0
	var lined := 0
	var crossing := 0
	var seen := 0
	var bad: Array[String] = []
	var one: Vector2i = Vector2i(-1, -1)
	for seed in [4242, 77, 1, 9]:
		Rng.forced = seed
		Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
		var list := _mooned()
		for e in list.slice(0, 40):
			var sky := await _park(e.x, e.y)
			if sky == null or sky.life == null:
				continue
			worlds += 1
			sky.life.audit(1.0)
			if not sky.life._world().has("eclipse"):
				continue
			lined += 1
			if not sky.life.crossing():
				continue
			crossing += 1
			if seed == 4242 and one.x < 0:
				one = e
			if _check(sky, "seed %d system %d body %d" % [seed, e.x, e.y], bad):
				seen += 1
	h._ok("%d worlds with moons, %d line up (%.0f%%), %d of them with a crossing orbit (%d on screen %.0f s before and after, the rest in past the screen's edge); each crosses the sun every 8 min, the first 1-4 min in, never out from behind the world, its shadow on the lit face on the light's line through it (%s)" % [worlds,
		lined, 100.0 * float(lined) / float(maxi(worlds, 1)), crossing, seen, LocalEclipse.CROSS * 0.5 + LocalEclipse.SEEN, "; ".join(bad.slice(0, 5)) if not bad.is_empty() else "all"],
		bad.is_empty() and crossing >= 6 and lined > 0 and float(lined) / float(maxi(worlds, 1)) < 0.5)
	# none of it with reduced motion, or with the life off: the moon as it always was
	if h._ok("a world with a crossing moon", one.x >= 0):
		Rng.forced = 4242
		Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
		var sky1 := await _park(one.x, one.y)
		var on := sky1.near_plan()
		DisplaySettings.reduced_motion = true
		var p_rm := sky1.near_plan()
		DisplaySettings.reduced_motion = false
		LocalLifeOrbit.off = true
		var p_off := sky1.near_plan()
		LocalLifeOrbit.off = false
		var r0 := float(((on.moons as Array)[0] as Dictionary).r)
		var r1 := float(((p_rm.moons as Array)[0] as Dictionary).r)
		var r2 := float(((p_off.moons as Array)[0] as Dictionary).r)
		h._ok("with reduced motion, and with the life off, no moon crosses the sun and the moon is its own size (%.0f px, %.0f, against %.0f crossing)" % [r1, r2, r0],
			on.has("eclipse") and not p_rm.has("eclipse") and not p_off.has("eclipse") and r1 == r2)
	await _check_dark(one)
	h.verdict("localeclipsetest")
	_tree.quit(h.code())
