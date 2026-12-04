class_name PatchSpot
extends RefCounted

## One damage spot on a Probate hull (Jon, Dec 1): where it sits on the full sprite sheet, its look,
## and whether a plate is welded over it. A spot is 5 hull. Why: docs/why/RunState.md#patching

enum Kind { HOLE, SCORCH, DENT }

## The mock's order, so neighbouring spots differ.
const KINDS: Array[Kind] = [Kind.HOLE, Kind.SCORCH, Kind.DENT, Kind.HOLE, Kind.DENT, Kind.SCORCH]

## Full-sheet sprite pixels, the coordinates the hull's anchors use.
var at := Vector2i.ZERO
var kind: Kind = Kind.HOLE
## 3 to 5: how big the damage is drawn.
var r: int = 3
## Seeds the damage's ragged edge and the plate's speckle.
var look: int = 0
var plated := false
## Order of arrival: repair closes the newest open spot first.
var serial: int = 0


func to_row() -> Array[int]:
	return [at.x, at.y, int(kind), r, look, 1 if plated else 0, serial]


## Null for a row that is not seven numbers (a damaged save keeps the rest).
static func from_row(row: Variant) -> PatchSpot:
	if typeof(row) != TYPE_ARRAY or (row as Array).size() != 7:
		return null
	var a: Array = row
	var s := PatchSpot.new()
	s.at = Vector2i(int(a[0]), int(a[1]))
	s.kind = clampi(int(a[2]), 0, 2) as Kind
	s.r = clampi(int(a[3]), 2, 6)
	s.look = int(a[4])
	s.plated = int(a[5]) != 0
	s.serial = int(a[6])
	return s
