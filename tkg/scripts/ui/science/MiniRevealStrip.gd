class_name MiniRevealStrip
extends MiniReveal

## STRIP (round 1, Jon's random set, Nov 28): a long row of finds slides past a marker, slowing until
## one stops under it, the case opening. Why: docs/why/MiniGame.md#the-reveal

const CW := 24
const GAP := 3
const Y := 36
const H := 34
const COUNT := 44
const WON := 36
const SLIDE := 2.8
const LAND := 2.95

## The row's grades (a cosmetic roll, mostly low; the won one at `WON`) and where it stops in it.
var row: Array[int] = []
var _land := 0.0
var _passed := 0


func _setup() -> void:
	row.clear()
	for i in COUNT:
		var x := randf()
		var k := 0
		for w: float in [0.5, 0.3, 0.15]:
			if x > w and k < ceiling:
				x -= w
				k += 1
			else:
				break
		row.append(k)
	row[WON] = tier
	_land = (randf() - 0.5) * 16.0


func length() -> float:
	return LAND


func _off(u: float) -> float:
	return (float(WON * (CW + GAP)) + float(CW) * 0.5 + _land) * ease4(u / SLIDE)


func sounds(u: float) -> void:
	var k := int(_off(u) / float(CW + GAP))
	if k > _passed:
		_passed = k
		Audio.play(TICK, 0.04, 0, -8.0)
	if u >= SLIDE:
		_reward()


func _show(px: MiniPix, u: float) -> void:
	var x0 := 75 - int(roundf(_off(u)))
	var lo := SHOW.position.x
	var hi := SHOW.end.x
	for i in row.size():
		var x := x0 + i * (CW + GAP)
		if x + CW <= lo or x >= hi:
			continue
		var col := MiniKit.tier_ink(row[i])
		var a := maxi(x, lo)
		var b := mini(x + CW, hi)
		px.rect(a, Y, b - a, H, MiniPix.VOID)
		if x >= lo and x + CW <= hi:
			frame(px, x, Y, CW, H, MiniPix.VOID.lerp(col, 0.6))
			px.blit(MaterialArt.icon(source(), MaterialArt.tier_at(row[i])), x + 4, Y + 7)
		px.rect(a + 1, Y + H - 5, maxi(0, b - a - 2), 4, col)
	wash(px, lo, Y - 2, 12, H + 4, Color(MiniPix.PANEL, 0.8))
	wash(px, hi - 12, Y - 2, 12, H + 4, Color(MiniPix.PANEL, 0.8))
	var landed := u >= SLIDE
	px.rect(74, Y - 6, 2, H + 12, MiniKit.tier_ink(tier) if landed else MiniPix.MARK)
	px.text("V", 75, Y - 13, MiniPix.MARK, "center")
