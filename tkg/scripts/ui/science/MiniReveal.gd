class_name MiniReveal
extends RefCounted

## THE REVEAL on the desk's glass once a game ends: the grade won and the material, played as show
## (the take has paid before it starts). One small interface so a style is one file. Jon's pick
## (Nov 28): RANDOM, each reveal one of REELS, STRIP, PLINKO or NEEDLE, picked by a cosmetic roll
## that never touches the result; their looks are still being iterated, so these are round 1. The
## ladder (`MiniLadder`) stays as a style. Why: docs/why/MiniGame.md#the-reveal

## The style a new reveal plays (`make`): &"random", or one style's name.
static var style: StringName = &"random"
## The styles &"random" picks among.
const RANDOM: Array[StringName] = [&"reels", &"strip", &"plinko", &"needle"]

## The card's box on the 150 x 140 glass, the show's room inside it, and the landed footer's rows.
const CARD_BOX := Rect2i(8, 5, 134, 128)
const SHOW := Rect2i(10, 19, 130, 72)
const FOOT_NAME_Y := 94
const FOOT_WORD_Y := 109
const FOOT_TAKE_Y := 118
const FOOT_TAKE_W := 33
const DIM := Color("#2a3644")
const FAINT := Color("#46825f")
## A tick as something passes the mark, a lock as a part stops.
const TICK := &"chart_tick"
const LOCK := &"mg_pulsar_lock"

## The grade won (0 common .. 4 legendary), the place's ceiling, and the material:
## {name, source, held, names (its grade's names from its source, for a style that spins them)}.
var tier := 0
var ceiling := 4
var material: Dictionary = {}
## Round it: {status, kind (the game's end word and its colour), depth (the sector)}.
var info: Dictionary = {}
var _rewarded := false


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


## A style's own set-up once `begin` has the facts (its cosmetic rolls).
func _setup() -> void:
	pass


## Seconds from its start until it has landed: the name, the grade and TAKE are in.
func length() -> float:
	return 0.0


## Plays what is due by `u` seconds in, each sound once.
func sounds(_u: float) -> void:
	pass


## A skip to the end: the grade's sound if it has not played, none of the ticks between.
func skip_sounds() -> void:
	_reward()


## Draws it on the glass at `u` seconds in. Returns TAKE's box once it is in, else an empty one.
func paint(px: MiniPix, u: float) -> Rect2i:
	card(px)
	_show(px, u)
	return footer(px) if u >= length() else Rect2i()


## A style's show at `u`, inside `SHOW`.
func _show(_px: MiniPix, _u: float) -> void:
	pass


# ------------------------------------------------------------------ shared pieces

## The grade's reward, once (Jon, Nov 18: a tier sound on every REVEAL).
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


## The landed footer: the container and the name in the grade's colour, the grade, TAKE.
func footer(px: MiniPix) -> Rect2i:
	var ink := MiniKit.tier_ink(tier)
	var nm := String(material.get("name", ""))
	var w := MaterialArt.SMALL + 3 + MiniKit.tw(nm)
	var x0 := 75 - (w >> 1)
	px.blit(MaterialArt.icon(source(), MaterialArt.tier_at(tier)), x0, FOOT_NAME_Y - 5)
	px.text(nm, x0 + MaterialArt.SMALL + 3, FOOT_NAME_Y, ink)
	var word: String = MiniKit.TIERS[clampi(tier, 0, 4)]
	if not bool(material.get("held", true)):
		word += "  HOLD FULL"
	px.text(word, 75 - (MiniKit.tw(word) >> 1), FOOT_WORD_Y, ink)
	var tr := foot_take_rect()
	MiniKit.button(px, tr.position.x, tr.position.y, tr.size.x, tr.size.y, "TAKE", "active")
	return tr


static func foot_take_rect() -> Rect2i:
	return Rect2i(75 - (FOOT_TAKE_W >> 1), FOOT_TAKE_Y, FOOT_TAKE_W, MiniKit.BTN_H)


func source() -> StringName:
	return StringName(material.get("source", &"mining"))


## The grade's name, or where it unlocks when it is past this place's ceiling.
func grade_word(i: int) -> String:
	if i <= ceiling:
		return MiniKit.TIERS[i]
	var at := ScienceHaul.unlocks_at(i)
	return "%d+" % at if at > int(info.get("depth", 1)) else "--"


## A rectangle of `c` laid over what is there, by its alpha.
static func wash(px: MiniPix, x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in h:
		for i in w:
			var xx := x + i
			var yy := y + j
			if xx >= 0 and yy >= 0 and xx < px.w and yy < px.h:
				px.img.set_pixel(xx, yy, px.img.get_pixel(xx, yy).lerp(Color(c, 1.0), c.a))


## A one-pixel outline.
static func frame(px: MiniPix, x: int, y: int, w: int, h: int, c: Color) -> void:
	px.rect(x, y, w, 1, c)
	px.rect(x, y + h - 1, w, 1, c)
	px.rect(x, y, 1, h, c)
	px.rect(x + w - 1, y, 1, h, c)


static func ease3(u: float) -> float:
	return 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 3.0)


static func ease4(u: float) -> float:
	return 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 4.0)
