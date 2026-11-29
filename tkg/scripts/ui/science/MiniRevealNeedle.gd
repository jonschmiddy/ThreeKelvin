class_name MiniRevealNeedle
extends MiniReveal

## NEEDLE, Round 2 (Jon, Nov 28): a real dial, tick marks and each grade named round the rim, a
## needle with a counterweight. It hunts low while the reading comes in, then surges; short of the
## ceiling it pushes into the next band, trembles there and falls back; it settles with a heavy
## wobble, the band lights, sparks come off the tip and the glass jolts. Why: docs/why/MiniGame.md#the-reveal

const CX := 75.0
const CY := 82.0
const R0 := 34.0
const R1 := 44.0
const BAND := PI / 5.0
const LAND := 2.75

## Where it settles in its band (a cosmetic roll), and where the tease pushes it.
var fin := 0.0
var tease := 0.0


func _setup() -> void:
	var j := (randf() - 0.5) * 0.5
	fin = PI + BAND * (tier + 0.5 + j * 0.6)
	tease = PI + BAND * (tier + 1.35) if tier < ceiling else fin + 0.12
	var tip := Vector2(CX, CY) + Vector2(cos(fin), sin(fin)) * R1
	spawn(tip.x, tip.y, tier * 10 + 2, MiniKit.tier_ink(tier), LAND, 0.7 + tier * 0.25)


func land_at() -> float:
	return LAND


func length() -> float:
	return LAND + 0.3


## The needle's angle at `u`, from the left (PI) over the top to the right (TAU): the page's hunt,
## surge, tease and settle, in seconds.
func angle(u: float) -> float:
	var lo := PI + BAND * 0.35
	var th := 0.0
	if u < 0.6:
		th = PI + (lo - PI) * (u / 0.6) + sin(u * 61.0) * 0.05 * (u / 0.6)
	elif u < 1.5:
		th = lo + (tease - lo) * ease_pow((u - 0.6) / 0.9, 3.0)
	elif u < 2.0:
		th = tease + sin(u * 90.0) * 0.018
	else:
		var a := u - 2.0
		th = fin + (tease - fin) * exp(-3.6 * a) * cos(9.0 * a)
	return clampf(th, PI, TAU - 0.001)


func band_at(u: float) -> int:
	return clampi(floori((angle(u) - PI) / BAND), 0, 4)


func step_at(u: float) -> int:
	return band_at(u)


## Each band up a little higher (the page's 700 Hz climbing 120 a band).
func _tick_hz(s: int) -> float:
	return 700.0 + s * 120.0


func shake_at(u: float) -> int:
	var a := u - LAND
	return tier - 1 if a >= 0.0 and a < 0.2 and tier >= 2 else 0


func _show(px: MiniPix, u: float) -> void:
	var landed := u >= LAND
	var col := MiniKit.tier_ink(tier)
	var th := angle(u)
	var cur := band_at(u)
	if landed:
		dglow(px, CX + cos(fin) * 39.0, CY + sin(fin) * 39.0, 21 + tier * 6, col, 0.5 + tier * 0.12)
	_bands(px, cur, tier if landed else -1)
	for k in 21:
		var a := PI + k * PI / 20.0
		var big := k % 4 == 0
		px.dot(int(roundf(CX + cos(a) * (R1 + 2.0))), int(roundf(CY + sin(a) * (R1 + 2.0))), FAINT)
		if big:
			px.dot(int(roundf(CX + cos(a) * (R1 + 4.0))), int(roundf(CY + sin(a) * (R1 + 4.0))), FAINT)
	for i in 5:
		var a := PI + BAND * (i + 0.5)
		var on := i <= ceiling
		var ink := (MiniPix.ICE if i == cur else MiniKit.tier_ink(i)) if on else SHUT_EDGE.lightened(0.3)
		# (round the rim, outside it: inside the arc the names ran into each other and the needle)
		px.text(grade_word(i, true), int(roundf(CX + cos(a) * (R1 + 10.0))), int(roundf(CY + sin(a) * (R1 + 10.0))) - 2, ink, "center")
	var tip := Vector2(CX, CY) + Vector2(cos(th), sin(th)) * (R1 + 1.0)
	var back := Vector2(CX, CY) - Vector2(cos(th), sin(th)) * 7.0
	line(px, Vector2(CX + 1, CY + 1), tip + Vector2(1, 1), Color(0, 0, 0, 0.5))
	line(px, back, tip, col if landed else MiniPix.ICE)
	disc(px, back.x, back.y, 1, Color("#3d4a52"), Color("#3d4a52"))
	disc(px, CX, CY, 3, Color("#141a22"), col if landed else MiniPix.MARK)


## The arc of grade bands: each in its colour, the one the needle is in brighter, the won one
## brightest once landed; past the ceiling shut.
func _bands(px: MiniPix, lit: int, won: int) -> void:
	for y in range(int(CY - R1), int(CY) + 1):
		for x in range(int(CX - R1), int(CX + R1) + 1):
			var d := Vector2(x - CX, y - CY).length()
			if d < R0 or d > R1:
				continue
			var a := atan2(y - CY, x - CX)
			if a < 0.0:
				a += TAU
			if a < PI:
				continue
			var i := clampi(floori((a - PI) / BAND), 0, 4)
			var edge := d < R0 + 1.0 or d > R1 - 1.0 or absf(fmod((a - PI) / BAND, 1.0)) < 0.02
			if i > ceiling:
				px.dot(x, y, SHUT_EDGE if edge else SHUT)
				continue
			var k := 0.95 if edge else (0.8 if i == won else (0.5 if i == lit else 0.16))
			px.dot(x, y, MiniKit.BORDER.lerp(MiniKit.tier_ink(i), k))
