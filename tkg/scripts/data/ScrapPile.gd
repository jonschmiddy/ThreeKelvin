class_name ScrapPile
extends HoldItem

## Scrap is a thing in the hold, not a purse (Jon, Dec 2): a small pile is one cell, a big one 2x2.
## Why: docs/why/ScrapPile.md#scrap-piles

## The caps, here and nowhere else: the sim tunes them.
const SMALL_CAP := 10
const BIG_CAP := 50
const SMALL := Vector2i(1, 1)
const BIG := Vector2i(2, 2)

## How much scrap is in it. The name follows, so a log line says the amount.
@export var amount: int = 0:
	set(v):
		amount = maxi(0, v)
		name = "%d scrap" % amount


static func of(n: int, big: bool = false) -> ScrapPile:
	var p := ScrapPile.new()
	p.size = BIG if big else SMALL
	p.amount = mini(n, BIG_CAP if big else SMALL_CAP)
	return p


func is_big() -> bool:
	return size == BIG


func cap() -> int:
	return BIG_CAP if is_big() else SMALL_CAP


## How much more it takes before it is full.
func room() -> int:
	return maxi(0, cap() - amount)


func hold_line() -> String:
	return "%s · %d of %d" % ["BIG SCRAP PILE" if is_big() else "SCRAP PILE", amount, cap()]
