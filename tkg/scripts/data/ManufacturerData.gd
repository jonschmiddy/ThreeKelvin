class_name ManufacturerData
extends Resource

@export var id: StringName = &""
@export var name: String = ""
## The design philosophy (Jon, Dec 12: "Reliability above all."): the guide for its cards, never on a screen.
@export var tagline: String = ""
## The mark colour, which `manufacturer_colour()` returns as it is the half that reads on dark UI.
@export var colour: Color = Color.WHITE
## Two colours, since a banner is a mark on a field. Elitaris and Vitrene run light fields on purpose.
@export var field: Color = Color("#16202e")
## Company, not mechanics: `identity` says what flying them does, and the choice is an allegiance.
@export_multiline var backstory: String = ""
@export_multiline var identity: String = ""
## Two short lines on who they are and how they fight, for the yard's band with no ship picked (Jon, Dec 7).
## Empty for a manufacturer whose ships are not made yet. Why: docs/why/YardBand.md#rest-band
@export var lore: PackedStringArray = PackedStringArray()


## Who they are, for a banner's hover: the lore, or the one-liner where there is none yet (Jon, Dec 7).
func about() -> PackedStringArray:
	if not lore.is_empty():
		return lore
	return PackedStringArray([identity]) if identity != "" else PackedStringArray()
