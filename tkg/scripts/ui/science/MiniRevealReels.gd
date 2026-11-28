class_name MiniRevealReels
extends MiniReveal

## REELS (round 1, Jon's random set, Nov 28): three reels, GRADE, SOURCE and MATERIAL, spin and stop
## left to right, each with a lock. Why: docs/why/MiniGame.md#the-reveal

## Each reel's box: x, width; the row height of its items; when it stops (s).
const REELS := [[12, 36, 9, 1.1], [52, 20, 18, 1.8], [76, 62, 9, 2.6]]
const Y := 36
const H := 46
const LAND := 2.75

var _ticks := [0, 0, 0]
var _locked := [false, false, false]


func length() -> float:
	return LAND


## Item `i` of reel `k`: a grade's word, a source, or a material's name.
func _list(k: int) -> Array[Variant]:
	var out: Array[Variant] = []
	match k:
		0:
			for i in ceiling + 1:
				out.append(i)
		1:
			out.assign(MaterialTable.SOURCES)
		_:
			out.assign(material.get("names", []))
			if out.is_empty():
				out.append(String(material.get("name", "")))
	return out


func _target(k: int) -> int:
	match k:
		0:
			return tier
		1:
			return maxi(0, MaterialTable.SOURCES.find(source()))
	return maxi(0, _list(2).find(String(material.get("name", ""))))


## How far reel `k` has turned at `u`, in px, and whether it has stopped.
func _off(k: int, u: float) -> float:
	var r: Array = REELS[k]
	var n := _list(k).size()
	var total := float(((4 + k * 2) * n + _target(k)) * int(r[2]))
	var p := u / float(r[3])
	if p < 1.0:
		return total * ease3(p)
	var b := u - float(r[3])
	return total - (sin(b / 0.18 * PI) * 3.0 if b < 0.18 else 0.0)


func sounds(u: float) -> void:
	for k in 3:
		var step := int(_off(k, u) / float(REELS[k][2]))
		if step > int(_ticks[k]):
			_ticks[k] = step
			Audio.play(TICK, 0.04, 0, -8.0)
		if not bool(_locked[k]) and u >= float(REELS[k][3]):
			_locked[k] = true
			Audio.play(LOCK, 0.02, 0, -4.0)
	if u >= LAND:
		_reward()


func _show(px: MiniPix, u: float) -> void:
	var ink := MiniKit.tier_ink(tier)
	for k in 3:
		var r: Array = REELS[k]
		var x := int(r[0])
		var w := int(r[1])
		var ih := int(r[2])
		var stopped := u >= float(r[3])
		px.rect(x, Y, w, H, MiniPix.VOID)
		var list := _list(k)
		var n := list.size()
		var off := _off(k, u)
		var i0 := int(floorf(off / ih))
		var mid := Y + H / 2
		for i in range(i0 - 3, i0 + 4):
			var item: Variant = list[posmod(i, n)]
			var yy := mid + int(roundf(float(i * ih) - off))
			if k == 1:
				if yy - 8 >= Y + 1 and yy + 8 <= Y + H - 1:
					var g := tier if stopped else 0
					px.blit(MaterialArt.icon(StringName(item), MaterialArt.tier_at(g)), x + (w >> 1) - 8, yy - 8)
				continue
			if yy - 3 < Y + 1 or yy + 3 > Y + H - 1:
				continue
			var word := MiniKit.TIERS[int(item)] if k == 0 else String(item)
			while MiniKit.tw(word) > w - 2 and word.length() > 1:
				word = word.left(word.length() - 1)
			var col := MiniKit.tier_ink(int(item)) if k == 0 else (ink if stopped and posmod(i, n) == _target(2) else MiniPix.CHILL)
			px.text(word, x + (w >> 1), yy - 2, col, "center")
		# the reel's top and foot in shadow, so items come and go behind the glass
		wash(px, x, Y, w, 9, Color(MiniPix.VOID, 0.75))
		wash(px, x, Y + H - 9, w, 9, Color(MiniPix.VOID, 0.75))
		frame(px, x - 1, Y - 1, w + 2, H + 2, ink if stopped else FAINT)
		px.text(["GRADE", "FROM", "FIND"][k], x + (w >> 1), Y - 9, FAINT, "center")
	px.rect(SHOW.position.x - 1, Y + H / 2, 2, 1, MiniPix.MARK)
	px.rect(SHOW.end.x - 1, Y + H / 2, 2, 1, MiniPix.MARK)
