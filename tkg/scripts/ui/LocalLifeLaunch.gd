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


## A landing, made to be seen at game size (Jon, Dec 16: "make it easier to see"): a lit craft with a
## blinking running light, down from high downrange; a long glowing streak through the air; a retro burn
## at the ground; a flash as it sets down, then its pad light on a few seconds.
## Why: docs/why/LocalLifeOrbit.md#launches-and-landings
const DOWN := 15.0
## the streak through the air, between these heights (world radii)
const AIR := Vector2(0.04, 0.42)
## the flash on setting down, then the pad light, s
const FLASH_S := 0.7
const PAD_S := 6.0
const CRAFT := Color(1.0, 0.97, 0.9)
const CRAFT_DARK := Color(0.5, 0.53, 0.6)
const NAV := Color(1.0, 0.3, 0.26)
const PAD := Color(1.0, 0.96, 0.82)


static func _landing(ctl: LocalLifeOrbit, n: Node2D, s: Array, age: float) -> void:
	var n0: Vector3 = s[0]
	var e: Vector3 = s[1]
	var u := age / DOWN
	if u > 1.0:
		_set_down(ctl, n, n0, age - DOWN)
		return
	var pts: Array[Vector3] = []
	for k in 16:
		pts.append(climb(ctl, n0, -e, 1.0 - clampf(u - 0.008 * float(k), 0.0, 1.0), 0.6))
	var P := pts[0]
	if ctl.hidden(P):
		return
	var q := (ctl.at(P) + Vector2(0.5, 0.5)).floor()
	var alt := (P.length() / ctl.R) - 1.0
	if alt > AIR.x and alt < AIR.y:
		_streak(ctl, n, pts)
		return
	# a lit craft (a dim one in the world's shadow) and its running light a block behind it, blinking
	LocalLifeOrbit.dot(n, q, Color(CRAFT * ctl.tint, 1.0) if ctl.lit(P) else CRAFT_DARK)
	var back := (ctl.at(pts[3]) - ctl.at(P))
	if fmod(ctl.tt, 1.0) < 0.35 and back.length() > 0.5:
		LocalLifeOrbit.dot(n, q + (back.normalized() * 1.4).round(), NAV)
	if alt <= AIR.x:
		# the retro burn under it, two blocks long, flickering
		LocalLifeOrbit.dot(n, ctl.at(P - n0 * 1.2), RETRO)
		if fmod(ctl.tt, 0.25) < 0.17:
			LocalLifeOrbit.dot(n, ctl.at(P - n0 * 2.2), Color(RETRO, 0.6))


## Through the air: a hot bead and a long glowing wake behind it, white-hot to orange to red.
static func _streak(ctl: LocalLifeOrbit, n: Node2D, pts: Array[Vector3]) -> void:
	var last := (ctl.at(pts[0]) + Vector2(0.5, 0.5)).floor()
	for k in range(1, pts.size()):
		if ctl.hidden(pts[k]):
			break
		var qk := (ctl.at(pts[k]) + Vector2(0.5, 0.5)).floor()
		if qk == last:
			continue
		var f := 1.0 - float(k) / float(pts.size())
		var col := HOT if k < 3 else (PLASMA if k < 8 else PLASMA_RED)
		LocalLifeOrbit.line(n, last, qk, Color(col, 0.4 + 0.6 * f))
		last = qk
	LocalLifeOrbit.dot(n, ctl.at(pts[0]), HOT)
	LocalLifeOrbit.dot(n, ctl.at(pts[0]), Color(1, 1, 1, 0.6))


## Set down: a flash at the pad, then the pad's light on a few seconds, slow-blinking, and out.
static func _set_down(ctl: LocalLifeOrbit, n: Node2D, n0: Vector3, since: float) -> void:
	var P := n0 * ctl.R
	if ctl.hidden(P) or since > PAD_S:
		return
	var q := (ctl.at(P) + Vector2(0.5, 0.5)).floor()
	if since < FLASH_S:
		var k := 1.0 - since / FLASH_S
		LocalLifeOrbit.dot(n, q, Color(1, 1, 1, 1.0))
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			LocalLifeOrbit.dot(n, q + d, Color(RETRO, k))
		return
	var fade := clampf(PAD_S - since, 0.0, 1.0)
	LocalLifeOrbit.dot(n, q, Color(PAD, (1.0 if fmod(since, 1.2) < 0.8 else 0.45) * fade))
