class_name DeckBuilder
extends RefCounted

## Your deck IS your installed modules. Swap a module, reshape the deck. Nothing is free: no
## chassis basics (Jon, Dec 8: "Only cards come from modules. None are just given for free.").
## `Run.deck_size` is its count.

static func build() -> Array[CardData]:
	var out: Array[CardData] = []

	for m in Run.installed:
		out.append_array(m.resolved_cards())

	# One card per lodged malfunction, built from the table, not a single synthesised Dross.
	for id in Run.dross:
		out.append(DB.malfunction(id))

	return out

