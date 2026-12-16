class_name MiniReveal
extends RefCounted

## THE REVEAL on the desk's glass once a game ends, played as show (the take paid before it starts).
## Jon's RANDOM (Nov 28): REELS, STRIP, PLINKO or NEEDLE by a cosmetic roll, in their Round 2 forms;
## the ladder (`MiniLadder`) is kept as a style. Why: docs/why/MiniGame.md#the-reveal

## The style a new reveal plays (`make`): &"random", or one style's name.
static var style: StringName = &"random"
## The styles &"random" picks among.
const RANDOM: Array[StringName] = [&"reels", &"strip", &"plinko", &"needle"]

## The card's box on the 150 x 140 glass; the footer's container cell, words and TAKE once landed.
const CARD_BOX := Rect2i(8, 5, 134, 128)
const FOOT_CELL := Vector2i(14, 90)
const FOOT_X := 60
const FOOT_NAME_Y := 93
const FOOT_TAKE_Y := 116
const FOOT_TAKE_W := 33
## The Round 2 page's phosphor colours, on the game's glass.
const DK := Color("#1a2a22")
const FAINT := Color("#46825f")
const BRIGHT := Color("#beffd6")
const SHUT := Color("#0d1a14")
const SHUT_EDGE := Color("#22362b")
## The one sound while things pass: the page's tick (`reveal_tick.wav`), at most one per 38 ms.
const TICK := &"reveal_tick"
const TICK_HZ := 1500.0
const TICK_MS := 38
## A reel's stop.
const LOCK := &"mg_pulsar_lock"
## Light as light: four dithered steps of the colour (`dglow`), each 0.14 more.
const GLOW_STEP := 0.14

## The grade won (0 common .. 4 legendary), the place's ceiling, and the material:
## {name, source, held}.
var tier := 0
var ceiling := 4
var material: Dictionary = {}
## Round it: {status, kind (the game's end word and its colour), depth (the sector)}.
var info: Dictionary = {}
var _rewarded := false
var _step := -1
## TAKE's look: "active", "active-hover" or `MiniKit.TAKE_DOWN` (Jon, Nov 29: a real button).
var take_look := "active"
## TAKE let go: the haul's name lights this much toward white, once (`MiniShell.took`).
const FLASH_MIX := 0.65
var flash := false
## The landing's sparks, rolled once at `begin` so a frame is a function of its time:
## [x, y, vx, vy, t0, life, colour].
var _sparks: Array = []


## A reveal of the style picked; &"random" rolls one off the global generator, as cosmetic rolls do
## (`docs/why/Rng.md`): it decides nothing.
static func make(id: StringName = style) -> MiniReveal:
	if id == &"random":
		id = RANDOM[randi() % RANDOM.size()]
	match id:
		&"reels":
			return MiniRevealReels.new()
		&"strip":
			return MiniRevealStrip.new()
		&"plinko":
			return MiniRevealPlinko.new()
		&"needle":
			return MiniRevealNeedle.new()
	return MiniLadder.new()


## What it shows, set once before it plays.
func begin(won: int, mat: Dictionary, ceil: int, extra: Dictionary = {}) -> void:
	tier = won
	material = mat
	ceiling = ceil
	info = extra
	_setup()


## A style's own set-up once `begin` has the facts (its cosmetic rolls, its sparks).
func _setup() -> void:
	pass


## When it lands: the find shown, the grade's sound, the light and the sparks.
func land_at() -> float:
	return 0.0


## Seconds from its start until TAKE is in.
func length() -> float:
	return land_at()


## The tick's pitch for a step (a plinko pin, a needle band climb in pitch; the rest stay at 1500 Hz).
func _tick_hz(_step_now: int) -> float:
	return TICK_HZ


## The step count at `u` (items passed, pins hit, bands crossed): each change before landing ticks.
func step_at(_u: float) -> int:
	return 0


## Plays what is due by `u` seconds in: a tick per step, the grade's sound on landing.
func sounds(u: float) -> void:
	var s := step_at(u)
	if u < land_at() and _step >= 0 and s != _step:
		Audio.play(TICK, 0.0, TICK_MS, 0.0, _tick_hz(s) / TICK_HZ)
	_step = s
	if u >= land_at():
		_reward()


## A skip to the end: the grade's sound if it has not played, none of the ticks between.
func skip_sounds() -> void:
	_reward()


## How hard the glass shakes at `u` (px), 0 when still.
func shake_at(_u: float) -> int:
	return 0


## Draws it on the glass at `u` seconds in. Returns TAKE's box once it is in, else an empty one.
func paint(px: MiniPix, u: float) -> Rect2i:
	card(px)
	_show(px, u)
	draw_sparks(px, u)
	var s := shake_at(u)
	if s > 0:
		_shake(px, s)
	return footer(px) if u >= length() else Rect2i()


## A style's show at `u`.
func _show(_px: MiniPix, _u: float) -> void:
	pass


# ------------------------------------------------------------------ shared pieces

func _reward() -> void:
	if not _rewarded:
		_rewarded = true
		Audio.play(StringName("mg_reward_%d" % tier), 0.0)


## The card: its box, the game's end word, the rule under it.
func card(px: MiniPix) -> void:
	MiniKit.box(px, CARD_BOX.position.x, CARD_BOX.position.y, CARD_BOX.size.x, CARD_BOX.size.y)
	var status := String(info.get("status", ""))
	px.text(status, 75 - (MiniKit.tw(status) >> 1), CARD_BOX.position.y + 4, MiniKit.ink(String(info.get("kind", ""))))
	px.rect(CARD_BOX.position.x + 6, CARD_BOX.position.y + 12, CARD_BOX.size.x - 12, 1, MiniPix.LINE)


## The landed footer: the container's cell, the name (two lines if long) and grade in the grade's
## colour, TAKE.
func footer(px: MiniPix) -> Rect2i:
	var ink := MiniKit.tier_ink(tier)
	# (the source's line icon at 2x, in the middle of the footer's 40 px square)
	px.blit(MaterialArt.line_icon(source(), MaterialArt.tier_at(tier)), FOOT_CELL.x + (40 - MaterialArt.LINE_W) / 2, FOOT_CELL.y + (40 - MaterialArt.LINE_H) / 2)
	var y := FOOT_NAME_Y
	var name_ink := ink.lerp(Color.WHITE, FLASH_MIX) if flash else ink
	for ln in name_lines(String(material.get("name", "")), CARD_BOX.end.x - 4 - FOOT_X):
		px.text(ln, FOOT_X, y, name_ink)
		y += 7
	var word: String = MiniKit.TIERS[clampi(tier, 0, 4)]
	if not bool(material.get("held", true)):
		word += "  HOLD FULL"
	px.text(word, FOOT_X, y + 1, FAINT)
	var tr := foot_take_rect()
	MiniKit.button(px, tr.position.x, tr.position.y, tr.size.x, tr.size.y, "TAKE", take_look)
	return tr


## A name as at most two lines `w` px wide, broken at a space.
static func name_lines(s: String, w: int) -> Array[String]:
	var out: Array[String] = []
	if MiniKit.tw(s) <= w or s.find(" ") < 0:
		out.append(s)
		return out
	var words := s.split(" ")
	var first := ""
	var k := 0
	while k < words.size() and MiniKit.tw((first + " " + words[k]).strip_edges()) <= w:
		first = (first + " " + words[k]).strip_edges()
		k += 1
	out.append(first)
	out.append(" ".join(words.slice(k)))
	return out


static func foot_take_rect() -> Rect2i:
	return Rect2i(FOOT_X, FOOT_TAKE_Y, FOOT_TAKE_W, MiniKit.BTN_H)


## Where this reveal's TAKE stands on the glass.
func take_box() -> Rect2i:
	return foot_take_rect()


func source() -> StringName:
	return StringName(material.get("source", &"mining"))


## The grade's name (short, for a dial), or where it unlocks when past this place's ceiling.
func grade_word(i: int, short := false) -> String:
	if i <= ceiling:
		return ["COM", "UNC", "RARE", "EPIC", "LEG"][i] if short else MiniKit.TIERS[i]
	var at := ScienceHaul.unlocks_at(i)
	return "%d+" % at if at > int(info.get("depth", 1)) else "--"


## The landing's sparks: `n` from (x, y), up and outward, rolled now (cosmetic), drawn by time.
func spawn(x: float, y: float, n: int, col: Color, t0: float, sp: float) -> void:
	for i in n:
		var a := -PI * 0.5 + (randf() - 0.5) * 2.4
		var v := (18.0 + randf() * 42.0) * sp
		_sparks.append([x, y, cos(a) * v, sin(a) * v, t0 + randf() * 0.1, 0.45 + randf() * 0.55, col])


func draw_sparks(px: MiniPix, u: float) -> void:
	for p: Array in _sparks:
		var a := u - float(p[4])
		if a < 0.0 or a > float(p[5]):
			continue
		var x := float(p[0]) + float(p[2]) * a
		var y := float(p[1]) + float(p[3]) * a + 54.0 * a * a
		var k := 1.0 - a / float(p[5])
		var c: Color = MiniPix.ICE if k > 0.65 else p[6]
		blend(px, int(roundf(x)), int(roundf(y)), Color(c, minf(1.0, k * 1.4)))
		if k > 0.5:
			blend(px, int(roundf(x - float(p[2]) * 0.012)), int(roundf(y - float(p[3]) * 0.012)), Color(p[6] as Color, minf(1.0, k * 1.4)))


## Light as light (Jon's rule): a falloff in four dithered steps of `col`, never a smooth gradient.
static func dglow(px: MiniPix, cx: float, cy: float, rad: float, col: Color, a: float) -> void:
	for y in range(maxi(0, floori(cy - rad)), mini(px.h - 1, ceili(cy + rad)) + 1):
		for x in range(maxi(0, floori(cx - rad)), mini(px.w - 1, ceili(cx + rad)) + 1):
			var d := Vector2(x - cx, y - cy).length() / rad
			if d >= 1.0:
				continue
			var v := a * (1.0 - d) * (1.0 - d) * 4.0
			var q := floori(v + (MiniPix.BAY16[(y & 3) * 4 + (x & 3)] + 0.5) / 16.0)
			if q > 0:
				blend(px, x, y, Color(col, mini(q, 4) * GLOW_STEP))


## One pixel of `c` laid over what is there, by its alpha.
static func blend(px: MiniPix, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < px.w and y < px.h:
		px.img.set_pixel(x, y, px.img.get_pixel(x, y).lerp(Color(c, 1.0), c.a))


## A rectangle of `c` laid over what is there, by its alpha.
static func wash(px: MiniPix, x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in h:
		for i in w:
			blend(px, x + i, y + j, c)


## A one-pixel outline.
static func frame(px: MiniPix, x: int, y: int, w: int, h: int, c: Color) -> void:
	px.rect(x, y, w, 1, c)
	px.rect(x, y + h - 1, w, 1, c)
	px.rect(x, y, 1, h, c)
	px.rect(x + w - 1, y, 1, h, c)


## A filled disc with an edge, as the page's `disc`.
static func disc(px: MiniPix, cx: float, cy: float, r: int, fill: Color, edge: Color) -> void:
	var x0 := int(roundf(cx))
	var y0 := int(roundf(cy))
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var d := Vector2(x, y).length()
			if d <= r + 0.3:
				blend(px, x0 + x, y0 + y, edge if d > r - 1 else fill)


## A one-pixel line.
static func line(px: MiniPix, a: Vector2, b: Vector2, c: Color) -> void:
	var n := maxi(1, ceili(a.distance_to(b)))
	for k in n + 1:
		var p := a.lerp(b, float(k) / float(n))
		blend(px, int(roundf(p.x)), int(roundf(p.y)), c)


## `img` laid onto the glass at (x, y), only inside `clip`.
static func blit_clip(px: MiniPix, img: Image, x: int, y: int, clip: Rect2i) -> void:
	var r := Rect2i(x, y, img.get_width(), img.get_height()).intersection(clip)
	if r.size.x <= 0 or r.size.y <= 0:
		return
	px.img.blend_rect(img, Rect2i(r.position - Vector2i(x, y), r.size), r.position)


## The glass jolts `s` px (a cosmetic roll each frame), as the page's shake.
static func _shake(px: MiniPix, s: int) -> void:
	var d := Vector2i(randi_range(-s, s), randi_range(-s, s))
	if d == Vector2i.ZERO:
		return
	var moved := Image.create(px.w, px.h, false, Image.FORMAT_RGBA8)
	moved.fill(MiniKit.BORDER)
	moved.blit_rect(px.img, Rect2i(0, 0, px.w, px.h), d)
	px.img.copy_from(moved)


static func ease_pow(u: float, pw: float) -> float:
	return 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), pw)
