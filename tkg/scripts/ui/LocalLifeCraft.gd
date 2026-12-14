extends RefCounted

## Satellites' takes 2 and 3 (`LocalLifeTakes`): small craft among the satellites and to and from the
## world; in take 3 a small station they work from. From the sky's clock alone.
## Why: docs/why/LocalLifeTakes.md#satellites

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


static func paint(ctl: LocalLifeTakes, n: Node2D, tk: int) -> void:
	var t: float = ctl.tt
	if tk == 2:
		for ev: Array in ctl.events(t, 6.0, 30.0, 0.8, 101):
			_craft(ctl, n, int(ev[0]), float(ev[1]))
		return
	var docked := false
	for ev: Array in ctl.events(t, 9.0, 26.0, 0.85, 201):
		docked = _shuttle(ctl, n, int(ev[0]), float(ev[1])) or docked
	docked = _tug(ctl, n) or docked
	_station(ctl, n, docked)


## Take 2: a craft climbing from the ground to an orbit, coming down to it, or passing along one.
static func _craft(ctl: LocalLifeTakes, n: Node2D, j: int, age: float) -> void:
	var dur := 22.0 + 8.0 * ctl.h(j, 40)
	var u := age / dur
	if u > 1.0:
		return
	var kind := int(ctl.h(j, 41) * 3.0) % 3
	var o := [1.12 + 0.3 * ctl.h(j, 42), 0.1 + 0.6 * ctl.h(j, 43), (ctl.h(j, 44) - 0.5) * 0.6, ctl.h(j, 45) * TAU,
		-1.0 if ctl.h(j, 46) < 0.3 else 1.0, kind]
	var pts: Array[Vector3] = []
	for k in 6:
		pts.append(_craft_at(ctl, o, u - 0.007 * float(k)))
	var drive := DRIVE_UP if kind == 0 else DRIVE_ORB
	var hot := kind == 1 and (pts[0].length() / ctl.R) < 1.1 and u < 0.97
	_mover(ctl, n, pts, drive, hot)


static func _craft_at(ctl: LocalLifeTakes, o: Array, u: float) -> Vector3:
	u = clampf(u, 0.0, 1.0)
	var a := float(o[0])
	var rr := a
	var ph := float(o[3])
	match int(o[5]):
		0:
			rr = 1.0 + (a - 1.0) * smoothstep(0.0, 1.0, u)
			ph += float(o[4]) * (0.5 * u + 0.9 * u * u)
		1:
			rr = a - (a - 1.0) * smoothstep(0.0, 1.0, u)
			ph += float(o[4]) * (1.1 * u - 0.5 * u * u)
		_:
			ph += float(o[4]) * 1.8 * u
	return ctl.orbit(rr, float(o[1]), float(o[2]), ph)


## A small craft at `pts[0]`, its wake behind along `pts`; `hot` glowing as it comes down through the air.
static func _mover(ctl: LocalLifeTakes, n: Node2D, pts: Array[Vector3], drive: Color, hot: bool) -> void:
	var P := pts[0]
	if ctl.hidden(P):
		return
	var q: Vector2 = ctl.at(P)
	if not LocalLifeTakes.SCREEN.has_point(q):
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
		LocalLifeTakes.dot(n, qk, Color(PLASMA if hot else drive, (0.9 if shown == 0 else 0.55) * f))
		shown += 1
	if hot:
		LocalLifeTakes.dot(n, q, HOT)
		return
	LocalLifeTakes.dot(n, q, Color(LocalLifeTakes.BODY * ctl.tint, 1.0) if lit else DARK)


## Take 3's station on its orbit now.
static func station_at(ctl: LocalLifeTakes, t: float) -> Vector3:
	return ctl.orbit(ST_A, 0.18 + 0.2 * ctl.h(0, 50), (ctl.h(0, 51) - 0.5) * 0.4, ctl.h(0, 52) * TAU + TAU * t / ST_PERIOD)


static func _station(ctl: LocalLifeTakes, n: Node2D, docked: bool) -> void:
	var t: float = ctl.tt
	var P := station_at(ctl, t)
	if ctl.hidden(P):
		return
	var q: Vector2 = (ctl.at(P) as Vector2).floor()
	if not LocalLifeTakes.SCREEN.has_point(q):
		return
	var lit: bool = ctl.lit(P)
	var k := 0.75 if P.z < 0.0 else 1.0
	var body := Color(LocalLifeTakes.BODY * ctl.tint * k, 1.0) if lit else DARK
	var top := Color(LocalLifeTakes.BODY * ctl.tint * k * 1.2, 1.0) if lit else DARK
	var panel := Color(LocalLifeTakes.PANEL * k, 1.0) if lit else Color(DARK, 0.8)
	for x in 2:
		LocalLifeTakes.dot(n, q + Vector2(x, -1), top)
		LocalLifeTakes.dot(n, q + Vector2(x, 0), body)
		LocalLifeTakes.dot(n, q + Vector2(x, 1), Color(body * 0.7, 1.0))
	for x: int in [-1, 2]:
		LocalLifeTakes.dot(n, q + Vector2(x, 0), GREY if lit else DARK)
	for x: int in [-3, -2, 3, 4]:
		for y: int in [-1, 0]:
			LocalLifeTakes.dot(n, q + Vector2(x, y), panel)
	if fmod(t, 1.6) < 0.2:
		LocalLifeTakes.dot(n, q + Vector2(-3, 1), LIGHT_W)
	if fmod(t + 0.8, 1.6) < 0.2:
		LocalLifeTakes.dot(n, q + Vector2(4, 1), LIGHT_R)
	if docked and fmod(t, 0.8) < 0.4:
		LocalLifeTakes.dot(n, q + Vector2(0, -2), LIGHT_G)
	if lit:
		var o := [ST_A, 0.18 + 0.2 * ctl.h(0, 50), (ctl.h(0, 51) - 0.5) * 0.4, 0.0, ST_PERIOD, 1.0]
		var fl: int = ctl.sunrise(o, ctl.h(0, 52) * TAU + TAU * t / ST_PERIOD)
		if fl > 0:
			LocalLifeTakes.flash(n, q, fl)


## A shuttle up to the station, docked a while, then down again; true while it is docked.
static func _shuttle(ctl: LocalLifeTakes, n: Node2D, j: int, age: float) -> bool:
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
static func _tug(ctl: LocalLifeTakes, n: Node2D) -> bool:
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
