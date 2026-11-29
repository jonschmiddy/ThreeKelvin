class_name MiniLadder
extends MiniReveal

## THE PULL (Jon, Nov 28: B's ladder on the glass, "like a slot machine or a loot box"): a ladder
## of grades climbs from COMMON and stops on the one the score earned, then a reel of that grade's
## materials lands on the one won. Decided first; this is show, a pure function of its state and `u`.
## Why: docs/why/MiniGame.md#the-ladder

## The card's box on the 150 x 140 glass.
const BOX := Rect2i(8, 5, 134, 128)
## The rungs, top (LEGENDARY) to bottom (COMMON): their box's x, width and height, the first's y
## and the step between them.
const RUNG_X := 34
const RUNG_W := 66
const RUNG_H := 10
const RUNG_Y := 21
const RUNG_STEP := 12
## The reel's row, the tier word's and TAKE's.
const REEL_Y := 85
const WORD_Y := 101
const TAKE_Y := 112
const TAKE_W := 33
## COMMON lit, before the first tick.
const HOLD := 0.25
## A step's wait: FIRST at the bottom, growing by SLOW times the square of how far up it is, so the
## last rungs come slow, the way a reel stops.
const FIRST := 0.08
const SLOW := 0.26
## The beat after the stop before the reel spins, the reel's ticks and their waits, and the beat
## after it lands before TAKE.
const SETTLE := 0.18
const REEL_AFTER := 0.25
const REEL_TICKS := 8
const REEL_FIRST := 0.045
const REEL_SLOW := 0.12
const LAND := 0.12
const DIM_RUNG := Color("#2a3644")
## A rung's tick (pitched up a step each rung) and the reel's.
const RUNG_TICK := &"mg_pulsar_tick"
const REEL_TICK := &"chart_tick"

## How far its sounds have got: rungs ticked, the stop's reward, the reel's ticks.
var _rungs := 0
var _reels := 0


func length() -> float:
	return float(times(tier).landed)


## Each rung ticks, the stop plays the grade's reward (Jon, Nov 18: a tier sound on every REVEAL),
## the reel ticks.
func sounds(u: float) -> void:
	var k := rung_at(u, tier)
	while _rungs < k:
		_rungs += 1
		Audio.play(RUNG_TICK, 0.0, 0, -4.0, 1.0 + 0.12 * _rungs)
	if not _rewarded and u >= float(times(tier).stop):
		_rewarded = true
		Audio.play(StringName("mg_reward_%d" % tier), 0.0)
	var r := reel_at(u, tier)
	while _reels < r:
		_reels += 1
		Audio.play(REEL_TICK, 0.04, 0, -6.0)


func skip_sounds() -> void:
	_rungs = tier
	_reels = REEL_TICKS
	if not _rewarded:
		_rewarded = true
		Audio.play(StringName("mg_reward_%d" % tier), 0.0)


func paint(px: MiniPix, u: float) -> Rect2i:
	return draw(px, state(), u)


func take_box() -> Rect2i:
	return take_rect()


## What `draw` reads, from what `begin` was given.
func state() -> Dictionary[String, Variant]:
	var out: Dictionary[String, Variant] = {}
	out.assign({status = String(info.get("status", "")), kind = String(info.get("kind", "")), top = ceiling,
		depth = int(info.get("depth", 1)), tier = tier, source = material.get("source", &"mining"),
		haul = String(material.get("name", "")), held = bool(material.get("held", true)),
		names = material.get("names", []), take_look = take_look})
	return out


## The times the ladder reaches each rung above COMMON (seconds after it begins), then `stop`, the
## reel's ticks, and `landed`, when the name, the grade and TAKE are all in.
static func times(tier: int) -> Dictionary[String, Variant]:
	var steps: Array[float] = []
	var at := HOLD
	for k in range(1, tier + 1):
		at += FIRST + SLOW * pow(float(k) / float(tier), 2.0)
		steps.append(at)
	var stop := at + SETTLE if tier > 0 else HOLD + 0.25
	var reel: Array[float] = []
	at = stop + REEL_AFTER
	for j in range(1, REEL_TICKS + 1):
		at += REEL_FIRST + REEL_SLOW * pow(float(j) / float(REEL_TICKS), 2.0)
		reel.append(at)
	var out: Dictionary[String, Variant] = {}
	out.assign({steps = steps, stop = stop, reel = reel, landed = at + LAND})
	return out


## The rung lit at `u`: 0 (COMMON) up to `tier`.
static func rung_at(u: float, tier: int) -> int:
	var k := 0
	for s: float in times(tier).steps:
		if u >= s:
			k += 1
	return k


## The reel's tick at `u`: -1 before it spins, then 1 to REEL_TICKS (the last the won name).
static func reel_at(u: float, tier: int) -> int:
	var r: Array = times(tier).reel
	if u < float(times(tier).stop) + REEL_AFTER:
		return -1
	var k := 0
	for s: float in r:
		if u >= s:
			k += 1
	return maxi(k, 0)


## The name the reel shows at tick `k` of `names` (the won one at the last tick).
static func reel_name(names: Array[String], won: String, k: int) -> String:
	if names.is_empty():
		return won
	var at := maxi(0, names.find(won))
	return names[posmod(at + k - REEL_TICKS, names.size())]


## A rung's box, `i` 0 (COMMON) to 4 (LEGENDARY).
static func rung_rect(i: int) -> Rect2i:
	return Rect2i(RUNG_X, RUNG_Y + (4 - i) * RUNG_STEP, RUNG_W, RUNG_H)


## TAKE's box.
static func take_rect() -> Rect2i:
	return Rect2i(MiniReveal.FOOT_X, TAKE_Y, TAKE_W, MiniKit.BTN_H)


## What a dark rung says: where its grade unlocks, or NOT HERE when this sector has it but this
## place does not (a far comet spot).
static func dark_word(i: int, depth: int) -> String:
	var at := ScienceHaul.unlocks_at(i)
	return "SECTOR %d+" % at if at > depth else "NOT HERE"


## THE CARD at `u` seconds into the pull. `s`: status, kind, top (the ceiling), depth, tier (the
## grade won), source, haul (its name), held, names (the reel's). Returns TAKE's box once it is in.
static func draw(px: MiniPix, s: Dictionary, u: float) -> Rect2i:
	var b := BOX
	MiniKit.box(px, b.position.x, b.position.y, b.size.x, b.size.y)
	var status := String(s.get("status", ""))
	px.text(status, 75 - (MiniKit.tw(status) >> 1), b.position.y + 4, MiniKit.ink(String(s.get("kind", ""))))
	px.rect(b.position.x + 6, b.position.y + 12, b.size.x - 12, 1, MiniPix.LINE)
	var tier := int(s.get("tier", 0))
	var top := int(s.get("top", 4))
	var t := times(tier)
	var lit := rung_at(u, tier)
	for i in 5:
		_rung(px, i, top, lit, int(s.get("depth", 1)))
	# the arrow rides the lit rung, and stays where it stopped
	var ar := rung_rect(lit)
	var ac := MiniPix.HOT if u < float(t.stop) else MiniKit.tier_ink(tier)
	for k in 3:
		px.rect(ar.end.x + 3 + k, ar.position.y + 4 - k, 1, 1 + 2 * k, ac)
	var k := reel_at(u, tier)
	if k < 0:
		return Rect2i()
	var landed := u >= float(t.landed)
	var won := String(s.get("haul", ""))
	var names: Array[String] = []
	names.assign(s.get("names", []))
	var nm := won if landed or k >= REEL_TICKS else reel_name(names, won, k)
	# (the container's cell at the hold's size on the left, as every reveal's footer has it)
	px.blit(MaterialArt.line_icon(StringName(s.get("source", &"mining")), MaterialArt.tier_at(tier)), MiniReveal.FOOT_CELL.x + 7, REEL_Y + 4)
	px.text(nm, MiniReveal.FOOT_X, REEL_Y + 5, MiniKit.tier_ink(tier) if landed else MiniPix.CHILL)
	if not landed:
		return Rect2i()
	var word: String = MiniKit.TIERS[clampi(tier, 0, 4)]
	if not bool(s.get("held", true)):
		word += "  HOLD FULL"
	px.text(word, MiniReveal.FOOT_X, WORD_Y, MiniKit.tier_ink(tier))
	var tr := take_rect()
	MiniKit.button(px, tr.position.x, tr.position.y, tr.size.x, tr.size.y, "TAKE", String(s.get("take_look", "active")))
	return tr


## One rung: lit in its grade's colour (the top lit one filled), unlit in a quiet outline of it,
## past the ceiling dark with where it unlocks.
static func _rung(px: MiniPix, i: int, top: int, lit: int, depth: int) -> void:
	var r := rung_rect(i)
	var ink := MiniKit.tier_ink(i)
	var label: String = MiniKit.TIERS[i]
	var edge := ink
	var face := MiniKit.BORDER
	var tx := ink.lerp(MiniKit.BORDER, 0.45)
	if i > top:
		edge = DIM_RUNG
		tx = MiniPix.BEVEL_HI
		label = dark_word(i, depth)
	elif i == lit:
		face = ink
		tx = MiniPix.VOID
	elif i < lit:
		face = ink.lerp(MiniKit.BORDER, 0.7)
		tx = ink
	px.rect(r.position.x, r.position.y, r.size.x, r.size.y, edge)
	px.rect(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, face)
	px.text(label, r.position.x + (r.size.x >> 1), r.position.y + 3, tx, "center")
