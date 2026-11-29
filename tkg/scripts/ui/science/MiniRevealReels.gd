class_name MiniRevealReels
extends MiniReveal

## REELS, Round 2 (Jon, Nov 28: "New. These are sick."): three of a kind, every reel the container,
## lining up in the grade's colour. The third reel spins longer for RARE or better with its lamp
## blinking; a higher grade rolls through just before it stops; each stop locks and nudges the
## glass; the payline flashes and sparks fly. Why: docs/why/MiniGame.md#the-reveal

## Each reel's left edge, its width (one container cell), the window's top and height, the step
## between cells, and the middle the payline runs through.
const XS: Array[int] = [14, 55, 96]
const W := 40
const Y := 27
const H := 58
const IH := 30
const CY := Y + H / 2
## A reel blurs past this speed (px/s): the page's 220 at its 18 px step, at ours.
const BLUR := 367.0
## The repeating grades a reel is cut from (the page's, held under the ceiling).
const BASE: Array[int] = [0, 1, 0, 2, 0, 1, 3, 0, 1, 2, 0, 1]

var strips: Array = []
var stops: Array[float] = []
var targets: Array[int] = []
var _stopped: Array[bool] = [false, false, false]


func _setup() -> void:
	strips.clear()
	targets.clear()
	for k in 3:
		var s: Array[int] = []
		for i in 44:
			s.append(mini(BASE[(i * 5 + k * 7) % BASE.size()], ceiling))
		var i0 := 32 + k * 3
		s[i0] = tier
		s[i0 - 1] = tier + 1 if k == 2 and tier < ceiling else maxi(0, tier - 1)
		s[i0 + 1] = (tier + 2) % (ceiling + 1)
		strips.append(s)
		targets.append(i0)
	stops.assign([1.0, 1.45, 2.7 if tier >= 2 else 2.15])
	spawn(75, CY, tier * 10 + 2, MiniKit.tier_ink(tier), land_at(), 0.8 + tier * 0.25)


func land_at() -> float:
	return stops[2] + 0.05


func length() -> float:
	return land_at() + 0.45


## How far reel `k` has turned at `u` (px), with the nudge as it stops.
func off(k: int, u: float) -> float:
	var tot := float(targets[k] * IH)
	var t := stops[k]
	if u >= t:
		var b := u - t
		return tot - (sin(b / 0.14 * PI) * 5.0 if b < 0.14 else 0.0)
	return tot * ease_pow(u / t, 5.0 if k == 2 else 3.0)


func _speed(k: int, u: float) -> float:
	var pw := 5.0 if k == 2 else 3.0
	var t := stops[k]
	return pw * float(targets[k] * IH) * pow(1.0 - clampf(u / t, 0.0, 1.0), pw - 1.0) / t


func step_at(u: float) -> int:
	var s := 0
	for k in 3:
		s += floori(off(k, u) / IH)
	return s


## The ticks, then a lock as each reel stops.
func sounds(u: float) -> void:
	super.sounds(u)
	for k in 3:
		if not _stopped[k] and u >= stops[k]:
			_stopped[k] = true
			if u < land_at() + 0.1:
				Audio.play(LOCK, 0.02, 0, -4.0)


func skip_sounds() -> void:
	_stopped.assign([true, true, true])
	super.skip_sounds()


func shake_at(u: float) -> int:
	for t in stops:
		if u - t >= 0.0 and u - t < 0.1:
			return 1
	var a := u - land_at()
	return tier - 1 if a >= 0.0 and a < 0.25 and tier >= 2 else 0


func _show(px: MiniPix, u: float) -> void:
	var landed := u >= land_at()
	var col := MiniKit.tier_ink(tier)
	if landed:
		dglow(px, 75, CY, 35 + tier * 9, col, 0.5 + tier * 0.12)
	for k in 3:
		_reel(px, k, u, col)
	if landed:
		var b := u - land_at()
		if b > 0.7 or floori(b * 9.0) % 2 == 0:
			px.rect(12, CY, 126, 1, col)
	else:
		px.rect(10, CY, 3, 1, MiniPix.MARK)
		px.rect(137, CY, 3, 1, MiniPix.MARK)


func _reel(px: MiniPix, k: int, u: float, col: Color) -> void:
	var x := XS[k]
	var done := u >= stops[k]
	var o := off(k, u)
	px.rect(x, Y, W, H, MiniPix.VOID)
	var clip := Rect2i(x, Y, W, H)
	var blur := not done and _speed(k, u) > BLUR
	var i0 := floori(o / IH)
	var s: Array = strips[k]
	for i in range(i0 - 2, i0 + 3):
		if i < 0:
			continue
		var g := int(s[i % s.size()])
		var yy := CY - MaterialArt.LINE_H / 2 + int(roundf(i * IH - o))
		if blur:
			var top := maxi(Y, yy - 8)
			wash(px, x, top, W, maxi(0, mini(MaterialArt.LINE_H + 16, Y + H - top)), Color(MiniKit.tier_ink(g), 0.12))
		blit_clip(px, MaterialArt.line_icon(source(), MaterialArt.tier_at(g)), x + (W - MaterialArt.LINE_W) / 2, yy, clip)
	# the window's top and foot in shadow, so cells come and go behind the glass
	wash(px, x, Y, W, 12, Color(MiniPix.VOID, 0.72))
	wash(px, x, Y + H - 12, W, 12, Color(MiniPix.VOID, 0.72))
	frame(px, x - 1, Y - 1, W + 2, H + 2, col if done else FAINT)
	var blink := k == 2 and not done and u > stops[1] and tier >= 2 and floori(u * 12.0) % 2 == 0
	var lamp := col if done else (BRIGHT if blink else DK)
	if done or blink:
		dglow(px, x + W / 2, Y - 5, 7, col if done else MiniPix.MARK, 0.9)
	disc(px, x + W / 2, Y - 5, 2, lamp, lamp)
