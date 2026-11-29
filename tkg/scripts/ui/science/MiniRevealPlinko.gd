class_name MiniRevealPlinko
extends MiniReveal

## PLINKO, Round 2 (Jon, Nov 28): a sample drops through eight rows of pins into the grade slots,
## each pin flashing white as it is hit, each hit a little higher in pitch, a short trail behind it.
## Short of the ceiling it teeters on the last pin over the line to the next grade, then drops the
## honest way; it rattles in its slot, the slot lights and the light climbs the board, with sparks.
## Why: docs/why/MiniGame.md#the-reveal

const ROWS := 8
## The pins' rows (top and step), the half-slot step a move takes, and the slots.
const PEG_Y := 24
const DY := 6
const STEP := 13
const SLOT_X := 10
const SLOT_W := 26
const SLOT_Y := 74
const SLOT_H := 12
const REST_Y := SLOT_Y + 5
const X0 := 75.0
## The page's clock: the drop in, a row, the teeter (long when it teases), the fall to the slot.
const DROP := 0.25
const ROW_T := 0.23
const FALL := 0.24

## The moves, right (1) or left (-1), and the ball's x on each row: as many rights as land it in the
## won slot, in a cosmetic order; a tease ends on a left.
var moves: Array[int] = []
var xs: Array[float] = []
var _tease := 0.08


func _setup() -> void:
	moves.clear()
	var tease := tier < ceiling
	var pre := 7 if tease else 8
	var rights := tier + 2
	for i in pre:
		moves.append(1 if i < rights else -1)
	for i in range(pre - 1, 0, -1):
		var j := randi() % (i + 1)
		var t := moves[i]
		moves[i] = moves[j]
		moves[j] = t
	if tease:
		moves.append(-1)
	_tease = 0.42 if tease else 0.08
	xs.assign([X0])
	for j in ROWS:
		xs.append(xs[j] + STEP * moves[j])
	spawn(xs[ROWS], SLOT_Y, tier * 10 + 3, MiniKit.tier_ink(tier), land_at(), 0.8 + tier * 0.25)


func land_at() -> float:
	return DROP + 7.0 * ROW_T + _tease + FALL


func length() -> float:
	return land_at() + 0.4


func _peg_y(j: int) -> float:
	return PEG_Y + j * DY


## The sample at `u`: (x, y).
func ball(u: float) -> Vector2:
	if u < DROP:
		var f := u / DROP
		return Vector2(X0, 17.0 + (_peg_y(0) - 2.0 - 17.0) * f * f)
	var s := u - DROP
	var j := floori(s / ROW_T)
	if j < 7:
		var f2 := (s - j * ROW_T) / ROW_T
		return Vector2(lerpf(xs[j], xs[j + 1], f2), _peg_y(j) - 2.0 + DY * f2 - sin(f2 * PI) * 3.0)
	var a := s - 7.0 * ROW_T
	if a < _tease:
		return Vector2(xs[7] + sin(a * 34.0) * (1.0 - a / _tease), _peg_y(7) - 2.0)
	var b := a - _tease
	if b < FALL:
		var f3 := b / FALL
		return Vector2(lerpf(xs[7], xs[8], f3), _peg_y(7) - 2.0 + (REST_Y - _peg_y(7) + 2.0) * f3 * f3)
	var d := b - FALL
	return Vector2(xs[8], REST_Y - absf(sin(d * 22.0)) * 2.4 * exp(-d * 7.0))


func step_at(u: float) -> int:
	var s := u - DROP
	return -1 if s < 0.0 else mini(floori(s / ROW_T), 7)


## Each pin a little higher than the last (the page's 520 Hz climbing 85 a pin).
func _tick_hz(s: int) -> float:
	return 520.0 + s * 85.0


func shake_at(u: float) -> int:
	var a := u - land_at()
	return tier - 1 if a >= 0.0 and a < 0.18 and tier >= 2 else 0


## The slot the sample is in at `u` (from its x).
func slot_at(u: float) -> int:
	return clampi(floori((ball(u).x - SLOT_X) / SLOT_W), 0, 4)


func _show(px: MiniPix, u: float) -> void:
	var landed := u >= land_at()
	var col := MiniKit.tier_ink(tier)
	if landed:
		var rise := minf((u - land_at()) / 0.4, 1.0)
		dglow(px, xs[ROWS], SLOT_Y + 4 - rise * 18.0, 26 + tier * 8, col, 0.45 + tier * 0.12)
	_pins(px, u)
	_slots(px, landed)
	for k in range(3, 0, -1):
		var p := ball(maxf(0.0, u - k * 0.025))
		disc(px, p.x, p.y, 1, Color(MiniPix.ICE, 0.16 * (4 - k)), Color(MiniPix.ICE, 0.16 * (4 - k)))
	var b := ball(u)
	disc(px, b.x, b.y, 2, Color("#141a22"), col if landed else MiniPix.ICE)


func _pins(px: MiniPix, u: float) -> void:
	var s := u - DROP
	for j in ROWS:
		var py := _peg_y(j)
		var x := SLOT_X + (STEP if j % 2 == 0 else 0)
		while x <= SLOT_X + 5 * SLOT_W:
			var hit := absf(x - xs[j]) < 1.0 and s >= j * ROW_T and s - j * ROW_T < 0.16
			if hit:
				dglow(px, x, py, 5, MiniPix.ICE, 0.9)
				px.dot(x, py, MiniPix.ICE)
			else:
				px.dot(x, py, MiniPix.MARK)
				blend(px, x + 1, py, Color(FAINT, 0.8))
			x += SLOT_W


func _slots(px: MiniPix, landed: bool) -> void:
	for i in 5:
		var x := SLOT_X + i * SLOT_W
		var cc := MiniKit.tier_ink(i)
		if i > ceiling:
			px.rect(x + 1, SLOT_Y, SLOT_W - 1, SLOT_H, SHUT)
			px.rect(x + 2, SLOT_Y, SLOT_W - 3, 2, SHUT_EDGE)
			px.text(grade_word(i), x + SLOT_W / 2 + 1, SLOT_Y + 4, SHUT_EDGE.lightened(0.3), "center")
			continue
		var me := landed and i == tier
		if me:
			wash(px, x + 2, SLOT_Y + 1, SLOT_W - 3, SLOT_H - 2, Color(cc, 0.4))
		frame(px, x + 1, SLOT_Y, SLOT_W - 1, SLOT_H, cc if me else MiniKit.BORDER.lerp(cc, 0.55))
		px.rect(x + 8, SLOT_Y - 3, 10, 2, cc if me else DK)
		px.text(grade_word(i, true), x + SLOT_W / 2 + 1, SLOT_Y + 4, MiniPix.ICE if me else cc, "center")
	for i in 6:
		px.rect(SLOT_X + i * SLOT_W, SLOT_Y - 5, 1, SLOT_H + 5, FAINT)
