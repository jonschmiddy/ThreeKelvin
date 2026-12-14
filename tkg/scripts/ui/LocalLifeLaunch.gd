extends RefCounted

## Launches' and landings' takes (`LocalLifeTakes`) on a settled world, slow (Jon: "AND LANDINGS. These
## should be slower"). From the sky's clock alone. Why: docs/why/LocalLifeTakes.md#launches

const FLAME := Color(1.0, 0.76, 0.4)
const DRIVE := Color(1.0, 0.94, 0.76)
const SMOKE_LIT := Color(0.78, 0.8, 0.84)
const SMOKE_DARK := Color(0.3, 0.33, 0.38)
const PLUME := Color(0.66, 0.8, 1.0)
const HOT := Color(1.0, 0.9, 0.7)
const PLASMA := Color(1.0, 0.52, 0.24)
const PLASMA_RED := Color(0.85, 0.26, 0.16)
const RETRO := Color(0.72, 0.86, 1.0)
const DOCK := Color(0.45, 1.0, 0.55)
## a climb's seconds, and how long its exhaust line hangs after the craft passed
const CLIMB := 13.0
const HANG := 7.0
## take 2's depot: its orbit (radii) and period (s)
const DEPOT_A := 1.32
const DEPOT_PERIOD := 280.0


static func paint(ctl: LocalLifeTakes, n: Node2D, tk: int) -> void:
	var t := ctl.tt
	match tk:
		1:
			for ev: Array in ctl.events_of(&"launch", 1, t):
				var j := int(ev[0])
				var s := _limb_site(ctl, j)
				if s.is_empty():
					continue
				if ctl.h(j, 80) < 0.55:
					_launch(ctl, n, s, float(ev[1]), Callable())
				else:
					_landing(ctl, n, s, float(ev[1]), Callable())
		2:
			var docked := false
			for ev: Array in ctl.events_of(&"launch", 2, t):
				docked = _to_depot(ctl, n, int(ev[0]), float(ev[1])) or docked
			_depot(ctl, n, docked)
		3:
			if ctl.night_face.is_empty():
				return
			for ev: Array in ctl.events_of(&"launch", 3, t):
				var j := int(ev[0])
				var n0 := ctl.night_face[int(ctl.h(j, 81) * float(ctl.night_face.size())) % ctl.night_face.size()]
				var e := Vector3(-n0.y, n0.x, 0.0).normalized() * (1.0 if ctl.h(j, 82) < 0.5 else -1.0)
				if ctl.h(j, 83) < 0.6:
					# (toward the day side, so it climbs out of the world's shadow into the sun)
					var sunward := ctl.L - n0 * ctl.L.dot(n0)
					e = (sunward.normalized() + e * 0.4).normalized()
					_night_launch(ctl, n, n0, e, float(ev[1]))
				else:
					_landing(ctl, n, [n0, e], float(ev[1]), Callable())


## A pad on the limb in view for event `j`: [up, downrange], or [] with no limb in view.
static func _limb_site(ctl: LocalLifeTakes, j: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if ctl.limb.is_empty():
		return out
	var a := ctl.limb[int(ctl.h(j, 84) * float(ctl.limb.size())) % ctl.limb.size()]
	var sz := 0.3 * ctl.h(j, 85)
	var cz := sqrt(1.0 - sz * sz)
	var up := Vector3(cos(a) * cz, sin(a) * cz, sz)
	out.append(up)
	out.append(Vector3(-up.y, up.x, 0.0).normalized() * (1.0 if ctl.h(j, 86) < 0.5 else -1.0))
	return out


## Where a climb from pad `n0` toward `e` is, `u` of the way: straight up, then leaning over downrange.
static func climb(ctl: LocalLifeTakes, n0: Vector3, e: Vector3, u: float, tall: float = 0.5) -> Vector3:
	u = clampf(u, 0.0, 1.0)
	return (n0 * (1.0 + tall * pow(u, 1.6)) + e * pow(u, 2.3)) * ctl.R


## A lift-off and its line of exhaust; `to` (a Callable of the clock) bends the climb onto a target.
static func _launch(ctl: LocalLifeTakes, n: Node2D, s: Array, age: float, to: Callable) -> void:
	var n0: Vector3 = s[0]
	var e: Vector3 = s[1]
	var last := Vector2.INF
	var x := 0.0
	while x <= HANG:
		var ag := age - x
		if ag >= 0.0 and ag <= CLIMB:
			var P := _climb_to(ctl, n0, e, ag / CLIMB, ctl.tt - x, to)
			var q := (ctl.at(P) + Vector2(0.5, 0.5)).floor()
			if q != last and not ctl.hidden(P):
				var f := 1.0 - x / HANG
				var col := Color(FLAME, 0.9)
				if x >= 0.45:
					col = Color(SMOKE_LIT, 0.55 * f) if ctl.lit(P) else Color(SMOKE_DARK, 0.4 * f)
				if last == Vector2.INF:
					LocalLifeTakes.dot(n, q, col)
				else:
					LocalLifeTakes.line(n, last, q, col)
				last = q
			elif ctl.hidden(P):
				last = Vector2.INF
		x += 0.1
	if age <= CLIMB:
		var P := _climb_to(ctl, n0, e, age / CLIMB, ctl.tt, to)
		if not ctl.hidden(P):
			LocalLifeTakes.dot(n, ctl.at(P), DRIVE)


static func _climb_to(ctl: LocalLifeTakes, n0: Vector3, e: Vector3, u: float, t: float, to: Callable) -> Vector3:
	var P := climb(ctl, n0, e, u)
	if to.is_valid():
		P = P.lerp(to.call(t) as Vector3, smoothstep(0.3, 1.0, u))
	return P


## A landing: down from high downrange, glowing through the air, a retro burn at the ground.
static func _landing(ctl: LocalLifeTakes, n: Node2D, s: Array, age: float, frm: Callable) -> void:
	var n0: Vector3 = s[0]
	var e: Vector3 = s[1]
	var DOWN := 15.0
	var u := age / DOWN
	if u > 1.0:
		return
	var pts: Array[Vector3] = []
	for k in 8:
		pts.append(_down_at(ctl, n0, e, u - 0.006 * float(k), ctl.tt - DOWN * 0.006 * float(k), frm))
	var P := pts[0]
	if ctl.hidden(P):
		return
	var q := ctl.at(P)
	var alt := (P.length() / ctl.R) - 1.0
	if alt > 0.05 and alt < 0.3:
		# re-entry: a hot bead and its glowing wake, hottest in the middle of the air
		var last := (q + Vector2(0.5, 0.5)).floor()
		var shown := 0
		for k in range(1, pts.size()):
			var qk := (ctl.at(pts[k]) + Vector2(0.5, 0.5)).floor()
			if qk == last or ctl.hidden(pts[k]):
				continue
			last = qk
			var f := 1.0 - float(shown) / 7.0
			LocalLifeTakes.dot(n, qk, Color(PLASMA if shown < 3 else PLASMA_RED, 0.85 * f))
			shown += 1
		LocalLifeTakes.dot(n, q, HOT)
		return
	LocalLifeTakes.dot(n, q, Color(LocalLifeTakes.BODY * ctl.tint, 1.0) if ctl.lit(P) else Color(0.2, 0.22, 0.26))
	if alt <= 0.05 and fmod(ctl.tt, 0.4) < 0.2:
		LocalLifeTakes.dot(n, ctl.at(P - n0 * 1.5), RETRO)


static func _down_at(ctl: LocalLifeTakes, n0: Vector3, e: Vector3, u: float, t: float, frm: Callable) -> Vector3:
	var P := climb(ctl, n0, -e, 1.0 - clampf(u, 0.0, 1.0), 0.6)
	if frm.is_valid():
		P = (frm.call(t) as Vector3).lerp(P, smoothstep(0.0, 0.6, u))
	return P


# ------------------------------------------------------------------ take 2: to the depot

static func depot_at(ctl: LocalLifeTakes, t: float) -> Vector3:
	return ctl.orbit(DEPOT_A, 0.12 + 0.2 * ctl.h(0, 90), (ctl.h(0, 91) - 0.5) * 0.5, ctl.h(0, 92) * TAU + TAU * t / DEPOT_PERIOD)


static func _depot(ctl: LocalLifeTakes, n: Node2D, docked: bool) -> void:
	var P := depot_at(ctl, ctl.tt)
	if ctl.hidden(P):
		return
	var q := ctl.at(P).floor()
	var lit := ctl.lit(P)
	var body := Color(LocalLifeTakes.BODY * ctl.tint, 1.0) if lit else Color(0.17, 0.19, 0.23)
	for x in 3:
		LocalLifeTakes.dot(n, q + Vector2(x - 1, 0), body)
	for x: int in [-2, 2]:
		LocalLifeTakes.dot(n, q + Vector2(x, 0), Color(LocalLifeTakes.PANEL, 1.0 if lit else 0.6))
	if docked and fmod(ctl.tt, 0.8) < 0.4:
		LocalLifeTakes.dot(n, q + Vector2(0, -1), DOCK)


## Up to the depot and docked (true then), or off it with a burn and down to a pad.
static func _to_depot(ctl: LocalLifeTakes, n: Node2D, j: int, age: float) -> bool:
	var s := _limb_site(ctl, j)
	if s.is_empty():
		return false
	var to := func(t: float) -> Vector3: return depot_at(ctl, t)
	if ctl.h(j, 87) < 0.5:
		_launch(ctl, n, s, age, to)
		return age > CLIMB and age < CLIMB + 3.0
	if age < 1.5:
		var P := depot_at(ctl, ctl.tt)
		if not ctl.hidden(P) and fmod(age, 0.5) < 0.3:
			LocalLifeTakes.dot(n, ctl.at(P) + Vector2(2, 1), Color(1, 1, 1, 0.9))
		return true
	_landing(ctl, n, s, age - 1.5, to)
	return false


# ------------------------------------------------------------------ take 3: at night

## A launch off the night side: an orange point rising, its exhaust opening into a pale lit plume
## once it climbs into the sunlight.
static func _night_launch(ctl: LocalLifeTakes, n: Node2D, n0: Vector3, e: Vector3, age: float) -> void:
	var CL := 16.0
	var x := 0.0
	var last := Vector2.INF
	while x <= HANG:
		var ag := age - x
		if ag >= 0.0 and ag <= CL:
			var P := (n0 * (1.0 + 0.7 * pow(ag / CL, 1.5)) + e * 1.0 * pow(ag / CL, 2.0)) * ctl.R
			var q := (ctl.at(P) + Vector2(0.5, 0.5)).floor()
			if q != last and not ctl.hidden(P):
				last = q
				var f := 1.0 - x / HANG
				if ctl.lit(P) and x > 0.3:
					_bloom(n, q, 0.5 + 2.4 * x / HANG, 0.6 * f)
				elif x < 0.6:
					LocalLifeTakes.dot(n, q, Color(FLAME, 0.9))
		x += 0.12
	if age <= CL:
		var P := (n0 * (1.0 + 0.7 * pow(age / CL, 1.5)) + e * 1.0 * pow(age / CL, 2.0)) * ctl.R
		if not ctl.hidden(P):
			var q := ctl.at(P)
			if not ctl.lit(P):
				for o: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					LocalLifeTakes.dot(n, q + o, Color(FLAME, 0.45))
			LocalLifeTakes.dot(n, q, DRIVE)


## A lit plume's puff, `r` blocks across, its rim broken in a checker.
static func _bloom(n: Node2D, q: Vector2, r: float, a: float) -> void:
	var ri := int(ceil(r))
	for dy in range(-ri, ri + 1):
		for dx in range(-ri, ri + 1):
			var d := absi(dx) + absi(dy)
			if float(d) > r:
				continue
			if float(d) > r - 1.0 and (int(q.x) + dx + int(q.y) + dy) % 2 != 0:
				continue
			LocalLifeTakes.dot(n, q + Vector2(dx, dy), Color(PLUME, a))
