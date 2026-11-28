class_name MiniRevealNeedle
extends MiniReveal

## NEEDLE (round 1, Jon's random set, Nov 28): a gauge with a band per grade. The needle swings,
## overshoots into the next band, wobbles back and settles. Why: docs/why/MiniGame.md#the-reveal

const CX := 75
const CY := 84
const R0 := 34
const R1 := 46
const LAND := 2.5

## Where in its band the needle settles, a cosmetic roll.
var _j := 0.0
var _band := 0


func _setup() -> void:
	_j = (randf() - 0.5) * 0.4


func length() -> float:
	return LAND


## The needle's angle at `u`: from the left (PI) round over the top to the right (TAU).
func angle(u: float) -> float:
	var band := PI / 5.0
	var tgt := PI + band * (float(tier) + 0.5 + _j)
	var th := tgt - (tgt - PI) * exp(-2.1 * u) * cos(5.2 * u)
	return clampf(th, PI, TAU - 0.001)


func band_at(u: float) -> int:
	return clampi(int((angle(u) - PI) / (PI / 5.0)), 0, 4)


func sounds(u: float) -> void:
	var b := band_at(u)
	if b != _band:
		_band = b
		Audio.play(TICK, 0.04, 0, -6.0)
	if u >= LAND:
		_reward()


func _show(px: MiniPix, u: float) -> void:
	var band := PI / 5.0
	var cur := band_at(u)
	for y in range(CY - R1, CY + 1):
		for x in range(CX - R1, CX + R1 + 1):
			var d := Vector2(x - CX, y - CY).length()
			if d < R0 or d > R1:
				continue
			var a := atan2(y - CY, x - CX)
			if a < 0.0:
				a += TAU
			if a < PI:
				continue
			var i := clampi(int((a - PI) / band), 0, 4)
			var edge := d < R0 + 1 or d > R1 - 1 or fmod((a - PI) / band, 1.0) < 0.015
			var col := DIM if i > ceiling else MiniKit.tier_ink(i)
			if i > ceiling:
				px.dot(x, y, DIM if edge else MiniPix.VOID)
			else:
				px.dot(x, y, col if edge else MiniPix.VOID.lerp(col, 0.55 if i == cur else 0.18))
	var th := angle(u)
	var tip := Vector2(CX, CY) + Vector2(cos(th), sin(th)) * float(R1 + 2)
	var n := int(ceilf(Vector2(CX, CY).distance_to(tip)))
	for k in n + 1:
		var p := Vector2(CX, CY).lerp(tip, float(k) / float(n))
		px.dot(int(roundf(p.x)), int(roundf(p.y)), MiniPix.ICE)
	px.rect(CX - 2, CY - 2, 5, 5, MiniPix.MARK)
	px.rect(CX - 1, CY - 1, 3, 3, MiniPix.VOID)
	if cur <= ceiling:
		px.text(MiniKit.TIERS[cur], CX, CY - 14, MiniKit.tier_ink(cur), "center")
	if ceiling < 4:
		var w := grade_word(ceiling + 1)
		px.text(w, CX + 34, CY - 44, DIM.lightened(0.3), "center")
