class_name LocalEclipse
extends RefCounted

## The moon over the sun (Jon's Dec 14 pick: the corona): in one system in three with a moon, the world's
## first moon is a big one whose real orbit carries it across the sun, its shadow on the world where the
## sunlight past it lands. Worked out here without drawing, in the sky's 960 x 540, so a headless test
## checks it. Why: docs/why/LocalEclipse.md

const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")
## one system in three that has a moon lines up (the same roll as the takes')
const LINE_UP := 0.34
## the moon's period, s: a crossing every 8 minutes
const EVERY := 480.0
## about how long its disc is on the sun's, s
const CROSS := 20.0
## the moon's disc this much wider than the sun's (frame px), so totality lasts a few seconds
const OVER := 3.0
## the largest sun one crosses (frame px radius)
const SUN_MOST := 20.0
## seen before and after: the moon's disc on screen this long either side of the crossing, s
const SEEN := 8.0
## where a moon may stand (under the HUD's bar)
const SCREEN := Rect2(4, 44, 952, 492)

## a harness: the first crossing's middle this many seconds in (else 1 to 4 minutes)
static var mid_in := -1.0


## The radius (frame px) the crossing moon is drawn at where one lines up, else 0: a sun (not a pulsar or
## the core) on screen and clear of the world `at`, `R`, a moon round it, and the system's roll.
static func moon_r(node_index: int, star: int, sun: Vector2, sun_r: float, at: Vector2, R: float, moons: int) -> float:
	if LocalLifeOrbit.off or DisplaySettings.reduced_motion or moons <= 0 or star >= int(SystemLayout.StarKind.PULSAR):
		return 0.0
	if SkyBakeS.hash2(node_index, 977) >= LINE_UP:
		return 0.0
	if sun_r <= 0.0 or sun_r > SUN_MOST or sun.distance_to(at) < R + sun_r * 5.0 or not SCREEN.has_point(sun):
		return 0.0
	return ceilf((sun_r + OVER) / 2.0) * 2.0


## Seconds of the moon's own clock to the first crossing's middle: 1 to 4 minutes after LOCAL opens.
static func first_mid(node_index: int) -> float:
	if mid_in >= 0.0:
		return mid_in
	return 60.0 + 180.0 * SkyBakeS.hash2(node_index, 978) + CROSS * 0.5


## The orbits that carry a moon of radius `mr` over the sun at `S` (radius `sr`), round a world at `c`
## (radius `R`, lit along `L`), best first: each {a, p0, v0}, its place a (cos ph p0 + sin ph v0) from
## the world's middle (z toward you), over the sun's middle at ph 0. At that moment the sunlight past the
## moon lands on the world's lit face (`f` of the way out from its middle toward the sun).
static func orbits(c: Vector2, R: float, S: Vector2, L: Vector3, sr: float, mr: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d := S - c
	var lxy := Vector2(L.x, L.y)
	if d.length() <= R or lxy.length() < 0.05:
		return out
	var want := 2.0 * (sr + mr) / CROSS
	# (out where the light's slant and the view's foreshortening cancel, the spot reads round)
	var a2 := lxy.length()
	var fr := clampf((1.0 - L.z) / sqrt(a2 * a2 + (1.0 - L.z) * (1.0 - L.z)), 0.4, 0.85)
	# (slower first; where the slow orbit's arc meets the ship, a quicker, flatter one: the moon on the
	# sun's disc 14 or 10 s)
	for fast: float in [1.0, 1.4, 2.0]:
		for f: float in [fr, fr - 0.12, fr + 0.08, fr - 0.24]:
			var P := _place(d, R, L, f)
			if P == Vector3.ZERO:
				continue
			var a := P.length()
			var p0 := P / a
			var u := Vector3(-d.y, d.x, 0.0).normalized()
			var w := p0.cross(u).normalized()
			for sg: float in [1.0, -1.0]:
				for tside: float in [1.0, -1.0]:
					var tau := _tilt(u * sg, w * tside, a, want * fast)
					var v0 := (u * sg * cos(tau) + w * tside * sin(tau)).normalized()
					var o := {"a": a, "p0": p0, "v0": v0, "f": f}
					if _lands(o, L, R):
						out.append(o)
	return out


## The moon's place over the sun's middle whose shadow lands `f` R out from the world's middle toward the
## sun on its lit face: P = R n + s L, with P's screen place the sun's. ZERO if none.
static func _place(d: Vector2, R: float, L: Vector3, f: float) -> Vector3:
	var lxy := Vector2(L.x, L.y)
	var A := lxy.length_squared()
	var B := -2.0 * d.dot(lxy)
	var C := d.length_squared() - f * f * R * R
	var disc := B * B - 4.0 * A * C
	if disc < 0.0:
		return Vector3.ZERO
	var s := (-B - sqrt(disc)) / (2.0 * A)
	if s <= 0.0:
		return Vector3.ZERO
	var nxy := (d - lxy * s) / R
	var n := Vector3(nxy.x, nxy.y, sqrt(maxf(0.0, 1.0 - nxy.length_squared())))
	if n.dot(L) < 0.15:
		return Vector3.ZERO
	return n * R + L * s


## The sunlight past the moon lands on the world's lit face all through the crossing.
static func _lands(o: Dictionary, L: Vector3, R: float) -> bool:
	for k in 11:
		var t := (float(k) / 10.0 - 0.5) * CROSS
		var s := shadow_on(at(o, t * TAU / EVERY), L, R)
		if s == Vector3.INF or s.z <= 0.0 or s.normalized().dot(L) <= 0.0:
			return false
	return true


## The tilt toward or away from you (radians, 0 to 1.4) that slows the moon across the screen to `want`
## px a second: its disc on the sun's for about CROSS seconds, still a crossing every EVERY.
static func _tilt(u: Vector3, w: Vector3, a: float, want: float) -> float:
	var speed := a * TAU / EVERY
	var best := 0.0
	var err := INF
	var tau := 0.0
	while tau <= 1.4:
		var v := u * cos(tau) + w * sin(tau)
		var e := absf(Vector2(v.x, v.y).length() * speed - want)
		if e < err:
			err = e
			best = tau
		tau += 0.01
	return best


## The place of orbit `o` at phase `ph`: its offset from the world's middle and its depth.
static func at(o: Dictionary, ph: float) -> Vector3:
	return float(o.a) * (cos(ph) * Vector3(o.p0) + sin(ph) * Vector3(o.v0))


## Where the sunlight past a moon at `P` (from the world's middle) lands on the world of radius `R`, lit
## along `L`: the point on its face (z toward you), or INF where the light misses it.
static func shadow_on(P: Vector3, L: Vector3, R: float) -> Vector3:
	var b := P.dot(L)
	var disc := b * b - P.length_squared() + R * R
	if b <= 0.0 or disc < 0.0:
		return Vector3.INF
	return P - L * (b - sqrt(disc))


## The crossing moon's light: as it nears the sun on screen it turns its night side to you (new, a
## crescent and then dark), from the light the moons always take (`base`) far off. `q` is the sun from
## the moon on screen, `near` the two radii.
static func moon_light(base: Vector3, q: Vector2, near: float) -> Vector3:
	var back := Vector3(q.x, q.y, -1.5 * near).normalized()
	var k := 1.0 - smoothstep(near * 1.2, near * 6.0, q.length())
	return base.slerp(back, k) if base.dot(back) > -0.99 else back


# ------------------------------------------------------------------ the light goes

## your ship, your party's, an event's subject and the dust in front in totality: a little cold, about a
## third of their light left (the world's day side about as much, `local_eclipse_dark`)
const VIEW_DARK := Color(0.3, 0.32, 0.37)


## a body in totality (`local_eclipse_dark`, which takes these): light up to KNEE kept at LOW_K (the night
## side), past it at LIT_K (the day side): one rising curve, so the day side never drops below the night
## side, however dark (Jon, Dec 16: "darker")
const KNEE := 0.1
const LOW_K := 0.6
const LIT_K := 0.2


## A body's light `x` (0..1) with the eclipse `dark` (0..1): the curve above, eased in by `dark`.
static func body_light(x: float, dark: float) -> float:
	var t := x * LOW_K if x <= KNEE else KNEE * LOW_K + (x - KNEE) * LIT_K
	return lerpf(x, t, clampf(dark, 0.0, 1.0))


## within this many times the two radii of the sun's middle, the moon's look near the sun is drawn
## (`local_eclipse.gdshader`'s `look_k`): its night side, a thin crescent toward the sun, nothing over it
const LOOK := 6.0


## The light the crossing moon's crescent is lit by, `q` the sun from the moon on screen, `near` the two
## radii: from behind it, toward the sun, so the crescent narrows as it nears the sun (about a block at
## first contact on a moon 7 blocks across) and is gone over it, a new moon.
## Why: docs/why/LocalEclipse.md#near-the-sun
static func crescent_light(q: Vector2, near: float) -> Vector3:
	var s := q.length()
	var a := deg_to_rad(lerpf(55.0, 15.0, smoothstep(near, near * LOOK, s)) if s >= near \
		else lerpf(90.0, 55.0, smoothstep(near * 0.6, near, s)))
	var u := q / s if s > 0.001 else Vector2.RIGHT
	return Vector3(u.x * cos(a), u.y * cos(a), -sin(a))


## How dark the eclipse makes what the sun lights, from the share of the sun covered: 0 uncovered, 1 in
## totality, one smooth ramp (Jon, Dec 16: "smoother.. not so stepped"). Slow at first and quicker near
## totality, as the light goes (the last sliver is the most of what is left).
## Why: docs/why/LocalEclipse.md#the-light-goes
static func dark_of(cover: float) -> float:
	return pow(clampf(cover, 0.0, 1.0), 1.6)


## The view's own sunlit things go dark with the sky by `dark`: your ship's and your party's hulls (their
## flames and lights are drawn apart and keep theirs), the event's subject and the dust in front.
## `dark` 0 sets them back. A hit's white flash is left alone.
static func dim_view(v: EncounterView, dark: float) -> void:
	if v == null or not is_instance_valid(v):
		return
	var col := Color.WHITE.lerp(VIEW_DARK, clampf(dark, 0.0, 1.0))
	var hulls: Array[ShipView] = [v.ship_view()]
	for s: ConvoySlot in v._made_convoy:
		if is_instance_valid(s):
			hulls.append(s.art)
	for h in hulls:
		if h != null and is_instance_valid(h) and h.self_modulate.r <= 1.01:
			h.self_modulate = Color(col.r, col.g, col.b, h.self_modulate.a)
	var others: Array[CanvasItem] = [LocalSubject.of(v), v.dust]
	for n in others:
		if n != null and is_instance_valid(n):
			n.modulate = Color(col.r, col.g, col.b, n.modulate.a)
