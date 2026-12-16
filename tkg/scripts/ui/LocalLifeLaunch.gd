extends RefCounted

## Launches and landings on a settled world (`LocalLifeOrbit`, Jon's pick), slow (Jon: "AND LANDINGS. These
## should be slower"): lift-offs on lines of exhaust that linger, landings that come down glowing with a
## burn at the ground. From the sky's clock alone. Why: docs/why/LocalLifeOrbit.md#launches-and-landings

const FLAME := Color(1.0, 0.76, 0.4)
const DRIVE := Color(1.0, 0.94, 0.76)
const SMOKE_LIT := Color(0.78, 0.8, 0.84)
const SMOKE_DARK := Color(0.3, 0.33, 0.38)
const HOT := Color(1.0, 0.9, 0.7)
const PLASMA := Color(1.0, 0.52, 0.24)
const PLASMA_RED := Color(0.85, 0.26, 0.16)
const RETRO := Color(0.72, 0.86, 1.0)
## a climb's seconds, and how long its exhaust line hangs after the craft passed
const CLIMB := 13.0
const HANG := 7.0
## a slot every EVERY s, eight in ten used, each launch or landing LASTS s
const EVERY := 11.0
const LASTS := 22.0
const USED := 0.8


static func paint(ctl: LocalLifeOrbit, n: Node2D) -> void:
	for ev: Array in ctl.events(ctl.tt, EVERY, LASTS, USED, 401):
		var j := int(ev[0])
		var s := _limb_site(ctl, j)
		if s.is_empty():
			continue
		if ctl.h(j, 80) < 0.55:
			_launch(ctl, n, s, float(ev[1]))
		else:
			_landing(ctl, n, s, float(ev[1]))


## A pad on the limb in view for event `j`: [up, downrange], or [] with no limb in view.
static func _limb_site(ctl: LocalLifeOrbit, j: int) -> Array[Vector3]:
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
static func climb(ctl: LocalLifeOrbit, n0: Vector3, e: Vector3, u: float, tall: float = 0.5) -> Vector3:
	u = clampf(u, 0.0, 1.0)
	return (n0 * (1.0 + tall * pow(u, 1.6)) + e * pow(u, 2.3)) * ctl.R


## A lift-off and its line of exhaust.
static func _launch(ctl: LocalLifeOrbit, n: Node2D, s: Array, age: float) -> void:
	var n0: Vector3 = s[0]
	var e: Vector3 = s[1]
	var last := Vector2.INF
	var x := 0.0
	while x <= HANG:
		var ag := age - x
		if ag >= 0.0 and ag <= CLIMB:
			var P := climb(ctl, n0, e, ag / CLIMB)
			var q := (ctl.at(P) + Vector2(0.5, 0.5)).floor()
			if q != last and not ctl.hidden(P):
				var f := 1.0 - x / HANG
				var col := Color(FLAME, 0.9)
				if x >= 0.45:
					col = Color(SMOKE_LIT, 0.55 * f) if ctl.lit(P) else Color(SMOKE_DARK, 0.4 * f)
				if last == Vector2.INF:
					LocalLifeOrbit.dot(n, q, col)
				else:
					LocalLifeOrbit.line(n, last, q, col)
				last = q
			elif ctl.hidden(P):
				last = Vector2.INF
		x += 0.1
	if age <= CLIMB:
		var P := climb(ctl, n0, e, age / CLIMB)
		if not ctl.hidden(P):
			LocalLifeOrbit.dot(n, ctl.at(P), DRIVE)


## A landing: down from high downrange, glowing through the air, a retro burn at the ground.
static func _landing(ctl: LocalLifeOrbit, n: Node2D, s: Array, age: float) -> void:
	var n0: Vector3 = s[0]
	var e: Vector3 = s[1]
	var DOWN := 15.0
	var u := age / DOWN
	if u > 1.0:
		return
	var pts: Array[Vector3] = []
	for k in 8:
		pts.append(climb(ctl, n0, -e, 1.0 - clampf(u - 0.006 * float(k), 0.0, 1.0), 0.6))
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
			LocalLifeOrbit.dot(n, qk, Color(PLASMA if shown < 3 else PLASMA_RED, 0.85 * f))
			shown += 1
		LocalLifeOrbit.dot(n, q, HOT)
		return
	LocalLifeOrbit.dot(n, q, Color(LocalLifeOrbit.BODY * ctl.tint, 1.0) if ctl.lit(P) else Color(0.2, 0.22, 0.26))
	if alt <= 0.05 and fmod(ctl.tt, 0.4) < 0.2:
		LocalLifeOrbit.dot(n, ctl.at(P - n0 * 1.5), RETRO)
