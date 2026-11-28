class_name MiniRevealPlinko
extends MiniReveal

## PLINKO (round 1, Jon's random set, Nov 28): a sample drops through pins into the grade slots; the
## slots past this place's ceiling are shut. Why: docs/why/MiniGame.md#the-reveal

const ROWS := 6
const Y0 := 22
const DY := 8
const STEP := 13
const SLOT_W := 26
const SLOT_X := 10
const SLOT_Y := 74
const SLOT_H := 16
const ROW_T := 0.28
const LAND := ROW_T * ROWS + 0.25

## Each row's move, right (1) or left (-1): as many rights as land it in the won slot, in a
## cosmetic order.
var moves: Array[int] = []
var _row := 0


func _setup() -> void:
	moves.clear()
	var rights := tier + 1
	for i in ROWS:
		moves.append(1 if i < rights else -1)
	for i in range(ROWS - 1, 0, -1):
		var j := randi() % (i + 1)
		var t := moves[i]
		moves[i] = moves[j]
		moves[j] = t


func length() -> float:
	return LAND


## The ball at `u`: (x, y).
func ball(u: float) -> Vector2:
	var k := int(u / ROW_T)
	var x := 75.0
	if k < ROWS:
		for j in k:
			x += STEP * moves[j]
		var f := (u - k * ROW_T) / ROW_T
		return Vector2(x + STEP * moves[k] * f, Y0 + k * DY + f * DY - sin(f * PI) * 4.0)
	for j in ROWS:
		x += STEP * moves[j]
	return Vector2(x, Y0 + ROWS * DY + clampf((u - ROWS * ROW_T) / 0.25, 0.0, 1.0) * 10.0)


func sounds(u: float) -> void:
	var k := mini(int(u / ROW_T), ROWS)
	if k > _row:
		_row = k
		Audio.play(TICK, 0.05, 0, -6.0)
	if u >= LAND:
		_reward()


func _show(px: MiniPix, u: float) -> void:
	var start := 75
	for j in ROWS:
		var py := Y0 + 6 + j * DY
		for k in range(-6, 7):
			var x := start + STEP * ((j + 1) % 2) + 2 * STEP * k
			if x > SLOT_X and x < SLOT_X + 5 * SLOT_W:
				px.rect(x, py, 2, 2, FAINT)
	for i in 5:
		var x := SLOT_X + i * SLOT_W
		var col := MiniKit.tier_ink(i)
		if i > ceiling:
			px.rect(x + 1, SLOT_Y, SLOT_W - 1, SLOT_H, MiniPix.VOID)
			px.rect(x + 2, SLOT_Y, SLOT_W - 3, 2, DIM)
			px.text(grade_word(i), x + SLOT_W / 2, SLOT_Y + 6, DIM.lightened(0.3), "center")
		else:
			frame(px, x + 1, SLOT_Y, SLOT_W - 1, SLOT_H, MiniPix.VOID.lerp(col, 0.7))
			px.text(MiniKit.TIERS[i].left(4), x + SLOT_W / 2 + 1, SLOT_Y + 6, col, "center")
		px.rect(x, SLOT_Y - 4, 1, SLOT_H + 4, FAINT)
	px.rect(SLOT_X + 5 * SLOT_W, SLOT_Y - 4, 1, SLOT_H + 4, FAINT)
	var landed := u >= LAND
	if landed:
		wash(px, SLOT_X + tier * SLOT_W + 2, SLOT_Y + 1, SLOT_W - 3, SLOT_H - 2, Color(MiniKit.tier_ink(tier), 0.35))
	var b := ball(u)
	var c := MiniKit.tier_ink(tier) if landed else MiniPix.ICE
	px.rect(int(b.x) - 2, int(b.y) - 2, 5, 5, c)
	px.rect(int(b.x) - 1, int(b.y) - 1, 3, 3, MiniPix.VOID.lerp(c, 0.4))
