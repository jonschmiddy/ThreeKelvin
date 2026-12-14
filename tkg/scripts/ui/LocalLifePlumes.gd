extends RefCounted

## Ice plumes' takes (`LocalLifeTakes`): geysers off an ice world's limb, lit only where they rise out of
## its shadow into the sun. From the sky's clock alone. Why: docs/why/LocalLifeTakes.md#plumes

const ICE_HI := Color(0.93, 0.98, 1.0)
const ICE_MID := Color(0.68, 0.82, 0.93)
const ICE_DARK := Color(0.2, 0.27, 0.37)


static func paint(ctl: LocalLifeTakes, n: Node2D, tk: int) -> void:
	var limb: PackedFloat32Array = ctl.limb
	if limb.is_empty():
		return
	var t: float = ctl.tt
	var R: float = ctl.R
	match tk:
		1:
			# one geyser at a time, now and then
			for ev: Array in ctl.events_of(&"plumes", 1, t):
				var j := int(ev[0])
				var sp := _site(ctl, limb, j, 0.0)
				_spray(ctl, n, sp, float(ev[1]), j, [70, 4.5, clampf(0.2 * R, 10.0, 42.0), 2.4, 0.18, 0.0])
		2:
			# a row of vents along a crack, waking in turn
			for ev: Array in ctl.events_of(&"plumes", 2, t):
				var j := int(ev[0])
				for k in 5:
					var sp := _site(ctl, limb, j, float(k) * 5.0 / maxf(R, 1.0))
					var hh := clampf((0.1 + 0.09 * ctl.h(j * 7 + k, 60)) * R, 6.0, 26.0)
					_spray(ctl, n, sp, float(ev[1]) - 1.1 * float(k), j * 7 + k, [26, 3.2, hh, 2.0, 0.06, 0.0])
		3:
			# a burst, its finest spray left drifting as a haze
			for ev: Array in ctl.events_of(&"plumes", 3, t):
				var j := int(ev[0])
				var sp := _site(ctl, limb, j, 0.0)
				_spray(ctl, n, sp, float(ev[1]), j, [150, 0.9, clampf(0.28 * R, 14.0, 56.0), 2.6, 0.35, 0.4])


## A vent on the limb in view (event `j`, `da` radians along from it): [base, up, side], world px.
static func _site(ctl: LocalLifeTakes, limb: PackedFloat32Array, j: int, da: float) -> Array[Vector3]:
	var a := limb[int(ctl.h(j, 61) * float(limb.size())) % limb.size()] + da
	var sz := 0.05 + 0.25 * ctl.h(j, 62)
	var cz := sqrt(1.0 - sz * sz)
	var up := Vector3(cos(a) * cz, sin(a) * cz, sz)
	var out: Array[Vector3] = [up * float(ctl.R), up, Vector3(-up.y, up.x, 0.0).normalized()]
	return out


## A spray from `sp`, `age` s after it began: `o` = [count, emitting s, height px, rise s, spread, haze share].
static func _spray(ctl: LocalLifeTakes, n: Node2D, sp: Array[Vector3], age: float, j: int, o: Array) -> void:
	if age < 0.0:
		return
	var B := sp[0]
	var up := sp[1]
	var side := sp[2]
	var H := float(o[2])
	var T := float(o[3])
	var spread := float(o[4])
	var haze := float(o[5])
	var v0 := 2.0 * H / T
	var g := v0 / T
	var away := -Vector2(ctl.L.x, ctl.L.y).normalized()
	for i in int(o[0]):
		var hi := j * 977 + i
		var age_i := age - ctl.h(hi, 70) * float(o[1])
		if age_i < 0.0:
			continue
		var drifts := ctl.h(hi, 71) < haze
		var fall := 2.0 * T * (0.85 + 0.3 * ctl.h(hi, 72))
		var life := (T * 0.9 + 18.0 * (0.6 + 0.4 * ctl.h(hi, 73))) if drifts else fall
		if age_i > life:
			continue
		var d := (up + side * (ctl.h(hi, 74) - 0.5) * 2.0 * spread + Vector3(0.0, 0.0, (ctl.h(hi, 75) - 0.5) * spread)).normalized()
		var v := v0 * (0.7 + 0.3 * ctl.h(hi, 76))
		var P: Vector3
		var a := 1.0
		if drifts and age_i > T * 0.9:
			var ta := T * 0.9
			var x := age_i - ta
			var w := Vector3(away.x, away.y, 0.0) * (1.0 + 0.8 * ctl.h(hi, 77)) + side * (ctl.h(hi, 78) - 0.5) * 1.6
			P = B + d * v * ta - up * 0.5 * g * ta * ta + w * x + up * 0.3 * x
			a = 0.55 * (1.0 - x / (life - ta))
			# (the haze thin and broken: a checker of it, held on the screen)
			var q0: Vector2 = (ctl.at(P) as Vector2).floor()
			if int(q0.x + q0.y) % 2 != 0:
				continue
		else:
			P = B + d * v * age_i - up * 0.5 * g * age_i * age_i
			a = 1.0 - smoothstep(0.75, 1.0, age_i / fall)
		_drop(ctl, n, P, B, up, H, a)


static func _drop(ctl: LocalLifeTakes, n: Node2D, P: Vector3, B: Vector3, up: Vector3, H: float, a: float) -> void:
	if a <= 0.0 or ctl.hidden(P):
		return
	var q: Vector2 = ctl.at(P)
	if not LocalLifeTakes.SCREEN.has_point(q):
		return
	if not ctl.lit(P):
		LocalLifeTakes.dot(n, q, Color(ICE_DARK, 0.55 * a))
		return
	var hgt := (P - B).dot(up) / maxf(H, 1.0)
	LocalLifeTakes.dot(n, q, Color(ICE_HI if hgt > 0.45 else ICE_MID, a))
