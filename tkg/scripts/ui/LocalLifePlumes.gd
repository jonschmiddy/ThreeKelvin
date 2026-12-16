extends RefCounted

## A geyser now and then on an ice world (`LocalLifeOrbit`), as a real cryovolcanic jet: spray from a
## fissure on the surface, fast and narrow, every grain on its own ballistic arc in the world's low
## gravity, most falling back; lit only where the sun reaches it. From the sky's clock alone.
## Why: docs/why/LocalLifeOrbit.md#the-geyser

const ICE_HI := Color(0.93, 0.98, 1.0)
const ICE_MID := Color(0.68, 0.82, 0.93)
const CRACK := Color(0.3, 0.42, 0.58)
## a slot every EVERY s, seven in ten used; each geyser LASTS s from its first spray to its last grain down
const EVERY := 20.0
const LASTS := 13.0
const USED := 0.7
## spraying for EMIT s; the fastest grain tops out RISE s after it left
const EMIT := 5.0
const RISE := 3.2
const GRAINS := 150
## the fissure's half length along the ground, sky px
const CRACK_HALF := 2.5


static func paint(ctl: LocalLifeOrbit, n: Node2D) -> void:
	var sites: PackedFloat32Array = ctl.limb_lit if not ctl.limb_lit.is_empty() else ctl.limb
	if sites.is_empty():
		return
	for ev: Array in ctl.events(ctl.tt, EVERY, LASTS, USED, 301):
		var j := int(ev[0])
		_geyser(ctl, n, _site(ctl, sites, j), float(ev[1]), j)


## A fissure on the face just inside the limb in view (event `j`): [middle, up, along it], world px.
static func _site(ctl: LocalLifeOrbit, sites: PackedFloat32Array, j: int) -> Array[Vector3]:
	var a := sites[int(ctl.h(j, 61) * float(sites.size())) % sites.size()]
	var sz := 0.1 + 0.2 * ctl.h(j, 62)
	var cz := sqrt(1.0 - sz * sz)
	var up := Vector3(cos(a) * cz, sin(a) * cz, sz)
	var out: Array[Vector3] = [up * ctl.R, up, Vector3(-up.y, up.x, 0.0).normalized()]
	return out


## One geyser `age` s after its first spray. The height its fastest grain reaches is a fifth of the world's
## radius (as before on screen); gravity and speed follow from that and RISE.
static func _geyser(ctl: LocalLifeOrbit, n: Node2D, sp: Array[Vector3], age: float, j: int) -> void:
	var B := sp[0]
	var up := sp[1]
	var along := sp[2]
	var out := up.cross(along).normalized()
	var H := clampf(0.2 * ctl.R, 10.0, 42.0)
	var vmax := 2.0 * H / RISE
	var g := vmax / RISE
	# (the jet leans a little, as each of a fissure's jets does)
	var lean := (ctl.h(j, 63) - 0.5) * 0.24
	# (backlit ice shines: small grains throw the light forward)
	var fwd := 0.8 + 0.2 * clampf(-ctl.L.z * 2.0, 0.0, 1.0)
	_fissure(ctl, n, B, along, age)
	for i in GRAINS:
		var hi := j * 977 + i
		# (most of it at the start, tailing off)
		var tau := age - EMIT * pow(ctl.h(hi, 70), 0.85)
		if tau < 0.0:
			continue
		# (more slow grains than fast ones: it thins as it climbs)
		var v := vmax * (0.4 + 0.6 * pow(ctl.h(hi, 76), 1.2))
		var th := lean + (ctl.h(hi, 74) + ctl.h(hi, 75) - 1.0) * 0.16
		var d := (up * cos(th) + along * sin(th) + out * (ctl.h(hi, 77) - 0.5) * 0.18).normalized()
		var vup := v * d.dot(up)
		if tau > 2.0 * vup / g:
			# (back on the ground)
			continue
		var base := B + along * (ctl.h(hi, 78) - 0.5) * 2.0 * CRACK_HALF
		var P := base + d * v * tau - up * 0.5 * g * tau * tau
		if ctl.hidden(P) or not ctl.lit(P):
			continue
		var q := ctl.at(P)
		if not LocalLifeOrbit.SCREEN.has_point(q):
			continue
		# (a grain alone is faint; where many pass, near the crack, they add up bright)
		var hgt := (P - B).dot(up) / H
		LocalLifeOrbit.dot(n, q, Color(ICE_HI if hgt > 0.5 else ICE_MID, (0.75 if hgt > 0.5 else 0.45) * fwd))


## The fissure the spray comes from, a short dark crack on the lit ground while it sprays.
static func _fissure(ctl: LocalLifeOrbit, n: Node2D, B: Vector3, along: Vector3, age: float) -> void:
	var k := smoothstep(0.0, 0.6, age) * (1.0 - smoothstep(EMIT, EMIT + 1.5, age))
	if k <= 0.0:
		return
	for s in range(-int(CRACK_HALF), int(CRACK_HALF) + 1):
		var P := B + along * float(s)
		if ctl.hidden(P) or not ctl.lit(P):
			continue
		LocalLifeOrbit.dot(n, ctl.at(P), Color(CRACK, 0.7 * k))
