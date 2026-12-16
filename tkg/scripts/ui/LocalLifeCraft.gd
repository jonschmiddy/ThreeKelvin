extends RefCounted

## The busy orbit round a settled world (`LocalLifeOrbit`, Jon's pick): a small station with blinking
## lights, shuttles up to it, docked a while and down again, and a tug. From the sky's clock alone.
## Why: docs/why/LocalLifeOrbit.md#the-busy-orbit

const DRIVE_UP := Color(1.0, 0.74, 0.38)
const DRIVE_ORB := Color(0.62, 0.82, 1.0)
const HOT := Color(1.0, 0.9, 0.7)
const PLASMA := Color(1.0, 0.5, 0.22)
const DARK := Color(0.17, 0.19, 0.23)
const GREY := Color(0.44, 0.46, 0.5)
const LIGHT_W := Color(0.95, 0.97, 1.0)
const LIGHT_R := Color(1.0, 0.3, 0.24)
const LIGHT_G := Color(0.45, 1.0, 0.55)
## the station's orbit (radii) and period (s)
const ST_A := 1.24
const ST_PERIOD := 300.0


static func paint(ctl: LocalLifeOrbit, n: Node2D) -> void:
	var t: float = ctl.tt
	var docked := false
	for ev: Array in ctl.events(t, 9.0, 26.0, 0.85, 201):
		docked = _shuttle(ctl, n, int(ev[0]), float(ev[1])) or docked
	docked = _tug(ctl, n) or docked
	_station(ctl, n, docked)


## A small craft at `pts[0]`, its wake behind along `pts`; `hot` glowing as it comes down through the air.
static func _mover(ctl: LocalLifeOrbit, n: Node2D, pts: Array[Vector3], drive: Color, hot: bool) -> void:
	var P := pts[0]
	if ctl.hidden(P):
		return
	var q: Vector2 = ctl.at(P)
	if not LocalLifeOrbit.SCREEN.has_point(q):
		return
	var lit: bool = ctl.lit(P)
	var last := (q + Vector2(0.5, 0.5)).floor()
	var shown := 0
	for k in range(1, pts.size()):
		if ctl.hidden(pts[k]):
			continue
		var qk: Vector2 = ctl.at(pts[k])
		var cell := (qk + Vector2(0.5, 0.5)).floor()
		if cell == last:
			continue
		last = cell
		var f := 1.0 - float(shown) / float(pts.size())
		LocalLifeOrbit.dot(n, qk, Color(PLASMA if hot else drive, (0.9 if shown == 0 else 0.55) * f))
		shown += 1
	if hot:
		LocalLifeOrbit.dot(n, q, HOT)
		return
	LocalLifeOrbit.dot(n, q, Color(LocalLifeOrbit.BODY * ctl.tint, 1.0) if lit else DARK)


## The station on its orbit now.
static func station_at(ctl: LocalLifeOrbit, t: float) -> Vector3:
	return ctl.orbit(ST_A, 0.18 + 0.2 * ctl.h(0, 50), (ctl.h(0, 51) - 0.5) * 0.4, ctl.h(0, 52) * TAU + TAU * t / ST_PERIOD)


static func _station(ctl: LocalLifeOrbit, n: Node2D, docked: bool) -> void:
	var t: float = ctl.tt
	var P := station_at(ctl, t)
	if ctl.hidden(P):
		return
	var q: Vector2 = (ctl.at(P) as Vector2).floor()
	if not LocalLifeOrbit.SCREEN.has_point(q):
		return
	var lit: bool = ctl.lit(P)
	var k := 0.75 if P.z < 0.0 else 1.0
	var body := Color(LocalLifeOrbit.BODY * ctl.tint * k, 1.0) if lit else DARK
	var top := Color(LocalLifeOrbit.BODY * ctl.tint * k * 1.2, 1.0) if lit else DARK
	var panel := Color(LocalLifeOrbit.PANEL * k, 1.0) if lit else Color(DARK, 0.8)
	for x in 2:
		LocalLifeOrbit.dot(n, q + Vector2(x, -1), top)
		LocalLifeOrbit.dot(n, q + Vector2(x, 0), body)
		LocalLifeOrbit.dot(n, q + Vector2(x, 1), Color(body * 0.7, 1.0))
	for x: int in [-1, 2]:
		LocalLifeOrbit.dot(n, q + Vector2(x, 0), GREY if lit else DARK)
	for x: int in [-3, -2, 3, 4]:
		for y: int in [-1, 0]:
			LocalLifeOrbit.dot(n, q + Vector2(x, y), panel)
	if fmod(t, 1.6) < 0.2:
		LocalLifeOrbit.dot(n, q + Vector2(-3, 1), LIGHT_W)
	if fmod(t + 0.8, 1.6) < 0.2:
		LocalLifeOrbit.dot(n, q + Vector2(4, 1), LIGHT_R)
	if docked and fmod(t, 0.8) < 0.4:
		LocalLifeOrbit.dot(n, q + Vector2(0, -2), LIGHT_G)
	if lit:
		var o := [ST_A, 0.18 + 0.2 * ctl.h(0, 50), (ctl.h(0, 51) - 0.5) * 0.4, 0.0, ST_PERIOD, 1.0]
		var fl: int = ctl.sunrise(o, ctl.h(0, 52) * TAU + TAU * t / ST_PERIOD)
		if fl > 0:
			LocalLifeOrbit.flash(n, q, fl)


## A shuttle up to the station, docked a while, then down again; true while it is docked.
static func _shuttle(ctl: LocalLifeOrbit, n: Node2D, j: int, age: float) -> bool:
	if age > 11.0 and age < 15.0:
		return true
	var pts: Array[Vector3] = []
	var t: float = ctl.tt
	var incl := 0.18 + 0.2 * ctl.h(0, 50)
	var roll := (ctl.h(0, 51) - 0.5) * 0.4
	for k in 6:
		var tk := t - 0.08 * float(k)
		var ag := age - 0.08 * float(k)
		var ph := ctl.h(0, 52) * TAU + TAU * tk / ST_PERIOD
		var P: Vector3
		if age <= 11.0:
			var v := clampf(ag / 11.0, 0.0, 1.0)
			P = ctl.orbit(1.0 + (ST_A - 1.0) * smoothstep(0.0, 1.0, v), incl, roll, ph - 0.9 * (1.0 - v))
		else:
			var v := clampf((ag - 15.0) / 11.0, 0.0, 1.0)
			P = ctl.orbit(ST_A - (ST_A - 1.0) * smoothstep(0.0, 1.0, v), incl, roll, ph + 0.9 * v)
		pts.append(P)
	var hot := age > 15.0 and pts[0].length() / float(ctl.R) < 1.08 and age < 25.5
	_mover(ctl, n, pts, DRIVE_UP if age <= 11.0 else DRIVE_ORB, hot)
	return false


## A tug out from the station to a satellite and back, every 40 s; true while it is home.
static func _tug(ctl: LocalLifeOrbit, n: Node2D) -> bool:
	var sats: Array = ctl.sats
	if sats.is_empty():
		return true
	var s: Array = sats[0]
	for x: Array in sats:
		if float(x[0]) < 1.35:
			s = x
			break
	var t: float = ctl.tt
	var u := fmod(t, 40.0) / 40.0
	if u > 0.85:
		return true
	var pts: Array[Vector3] = []
	for k in 5:
		var tk := t - 0.1 * float(k)
		var uk := fmod(tk, 40.0) / 40.0
		var w := smoothstep(0.0, 0.35, uk) - smoothstep(0.5, 0.85, uk)
		var sp := ctl.sat_at(s, float(s[3]) + float(s[5]) * TAU * tk / float(s[4]))
		pts.append(station_at(ctl, tk).lerp(sp, w))
	_mover(ctl, n, pts, DRIVE_ORB, false)
	return false
