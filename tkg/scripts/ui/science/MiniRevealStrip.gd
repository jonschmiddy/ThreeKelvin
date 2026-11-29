class_name MiniRevealStrip
extends MiniReveal

## STRIP, Round 2 (Jon, Nov 28): a row of finds, each the container at full size, slides past a
## marker that flicks as each goes by; rarer ones glow as they pass. A better find always sits next
## in line and the strip stops a hair short, then creeps; at the end the others dim and yours lifts,
## with light and sparks by grade. Why: docs/why/MiniGame.md#the-reveal

## A cell (one container cell) and the step from one to the next; the row's top; the marker.
const CW := 40
const PITCH := 44
const Y := 30
const H := 48
const MX := 75
const COUNT := 40
const WON := 30
## The slide, and the creep after it, until it lands.
const SLIDE := 2.8
const LAND := SLIDE + 0.45
## Blurs past this speed (px/s): the page's 260 at its 48 px step, at ours.
const BLUR := 238.0

## The row's grades (a cosmetic roll, mostly low, held under the ceiling) and where it stops.
var row: Array[int] = []
var _land_o := 0.0


func _setup() -> void:
	row.clear()
	for i in COUNT:
		var x := randf()
		var k := 0
		for w: float in [0.48, 0.3, 0.16]:
			if x > w and k < ceiling:
				x -= w
				k += 1
			else:
				break
		row.append(k)
	row[WON] = tier
	if tier < ceiling:
		row[WON + 1] = tier + 1
	row[WON - 1] = maxi(0, tier - 1)
	# (short of the middle when a better one is next: the near miss; else anywhere in the cell)
	_land_o = 13.0 if tier < ceiling else (randf() - 0.5) * 15.0
	spawn(MX, Y + H / 2, tier * 10 + 2, MiniKit.tier_ink(tier), LAND, 0.8 + tier * 0.25)


func land_at() -> float:
	return LAND


func length() -> float:
	return LAND + 0.35


## How far the row has slid at `u` (px): eased to a stop, then the creep.
func off(u: float) -> float:
	var target := float(WON * PITCH) + CW * 0.5 + _land_o
	if u >= SLIDE:
		return target + minf((u - SLIDE) / 0.45, 1.0) * 2.5
	return target * ease_pow(u / SLIDE, 4.0)


func _speed(u: float) -> float:
	var target := float(WON * PITCH) + CW * 0.5 + _land_o
	return 4.0 * target * pow(1.0 - clampf(u / SLIDE, 0.0, 1.0), 3.0) / SLIDE


## The cell under the marker.
func cell_at(u: float) -> int:
	return floori(off(u) / PITCH)


func step_at(u: float) -> int:
	return cell_at(u)


func shake_at(u: float) -> int:
	var a := u - LAND
	return tier - 1 if a >= 0.0 and a < 0.2 and tier >= 2 else 0


func _show(px: MiniPix, u: float) -> void:
	var landed := u >= LAND
	var o := off(u)
	var x0 := MX - int(roundf(o))
	var lift := int(roundf(minf((u - LAND) / 0.12, 1.0) * 3.0)) if landed else 0
	var clip := Rect2i(CARD_BOX.position.x + 2, Y - 6, CARD_BOX.size.x - 4, H + 10)
	if landed:
		dglow(px, MX, Y + H / 2, 29 + tier * 9, MiniKit.tier_ink(tier), 0.5 + tier * 0.12)
	var fast := not landed and _speed(u) > BLUR
	for i in row.size():
		var x := x0 + i * PITCH
		if x + CW < clip.position.x or x > clip.end.x:
			continue
		var g := row[i]
		var col := MiniKit.tier_ink(g)
		var me := i == WON and landed
		var yy := Y - (lift if me else 0)
		if fast:
			wash(px, maxi(clip.position.x, x + 8), yy, mini(CW, clip.end.x - x - 8), CW, Color(col, 0.1))
		if g >= 2 and not landed:
			dglow(px, x + CW / 2, yy + CW / 2, 18 + g * 4, col, 0.35)
		# (Round 2's cell: a frame in the grade's colour, the icon at 2x in its middle, the bar under)
		var cell := Rect2i(x, yy, CW, CW).intersection(clip)
		if cell.size.x > 0:
			px.rect(cell.position.x, cell.position.y, cell.size.x, cell.size.y, MiniPix.VOID)
			if x >= clip.position.x and x + CW <= clip.end.x:
				frame(px, x, yy, CW, CW, MiniKit.BORDER.lerp(col, 0.7))
		blit_clip(px, MaterialArt.line_icon(source(), MaterialArt.tier_at(g)), x + (CW - MaterialArt.LINE_W) / 2, yy + (CW - MaterialArt.LINE_H) / 2, clip)
		var bar := Rect2i(x + 1, yy + CW + 2, CW - 2, 3).intersection(clip)
		px.rect(bar.position.x, bar.position.y, bar.size.x, bar.size.y, col)
		if me:
			frame(px, x, yy, CW, CW, MiniPix.ICE)
		elif landed:
			wash(px, maxi(clip.position.x, x), yy, mini(CW, clip.end.x - maxi(clip.position.x, x)), CW + 5, Color(MiniKit.BORDER, 0.62))
	wash(px, clip.position.x, Y - 4, 10, H + 8, Color(MiniKit.BORDER, 0.85))
	wash(px, clip.end.x - 10, Y - 4, 10, H + 8, Color(MiniKit.BORDER, 0.85))
	_marker(px, u, o, landed)


## The marker, and its clapper flicking as each find goes under it.
func _marker(px: MiniPix, _u: float, o: float, landed: bool) -> void:
	var mc := MiniKit.tier_ink(tier) if landed else MiniPix.MARK
	var fr := fmod(o + CW * 0.5 + 2.0, PITCH) / PITCH
	var flick := 2 if not landed and fr < 0.14 else 0
	wash(px, MX, Y - 3, 1, H + 6, Color(mc, 0.75))
	for i in 4:
		px.rect(MX - i + flick, Y - 9 + i, i * 2 + 1, 1, mc)
		px.rect(MX - i - flick, Y + H + 8 - i, i * 2 + 1, 1, mc)
