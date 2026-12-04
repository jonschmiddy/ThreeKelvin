class_name PartyGive
extends RefCounted

## One ship's end of a give between partners (`NetSession.give`, PROTOCOL 21): what leaves it,
## what comes back on a refusal, and what it does with a give that lands. The session never
## touches the ship; `-- nettest` swaps this for a purse per peer, as its sessions share one Run.
## Why: docs/why/PartyGive.md#ship-side

## A part, crate or scrap tote from the hold, or credits. Scrap is no purse since Dec 2: a tote
## is given like a part (PROTOCOL 24). Why: docs/why/PartyGive.md#scrap-totes
enum Kind { PART, CREDITS }

## Refusals, said on the partner's row: short, as the row is.
const NOT_HERE := "NOT HERE"
const IN_FIGHT := "IN A FIGHT"
const LOST := "DISABLED"
const FULL := "HOLD FULL"
const NOT_ENOUGH := "NOT ENOUGH"
const GONE := "GONE"
const CANT := "CAN'T"
const REFUSALS: PackedStringArray = [NOT_HERE, IN_FIGHT, LOST, FULL, NOT_ENOUGH, GONE, CANT]

## Sent and not yet answered, by the giver's serial: {kind, item, amount, was}. Already off the ship.
var _out: Dictionary = {}
## Said yes to and not yet final, by the host's give id: {kind, item, amount, from, merge}.
## A part here keeps its cells, and a tote poured into the piles keeps their room, so two
## gives in flight cannot both take the last gap. Why: docs/why/PartyGive.md#held-cells
var _held: Dictionary = {}


# --- the giver ------------------------------------------------------------

## Why this ship cannot hand this over now, or "" when it can.
func can_give(kind: int, item: HoldItem, amount: int) -> String:
	if Run.dead:
		return LOST
	if Router.in_combat() or Router.fight_up():
		return IN_FIGHT
	match kind:
		Kind.PART:
			if item == null or item is CreditChit or not Run.cargo.has(item):
				return CANT
		Kind.CREDITS:
			if amount <= 0 or Run.credits < amount:
				return NOT_ENOUGH
		_:
			return CANT
	return ""


## Off the ship now, and saved without it: a give in flight is gone unless it is refused.
## Returns the row the wire carries. Why: docs/why/PartyGive.md#escrow
func take_out(serial: int, kind: int, item: HoldItem, amount: int) -> Dictionary[String, Variant]:
	var row: Dictionary[String, Variant] = {}
	var was := -Vector2i.ONE
	match kind:
		Kind.PART:
			was = item.hold_at
			Run.take_from_hold(item)
			row = SaveGame.item_wire(item)
		Kind.CREDITS:
			Run.add_credits(-amount)
			row["amount"] = amount
	_out[serial] = {kind = kind, item = item, amount = amount, was = was}
	Sig.ship_changed.emit()
	Sig.resources_changed.emit()
	save()
	return row


## The give landed: nothing left to do but forget it.
func gave(serial: int) -> void:
	_out.erase(serial)


## Refused: back where it was, or the first gap, or the pad. Saved again.
func put_back(serial: int) -> void:
	if not _out.has(serial):
		return
	var g: Dictionary = _out[serial]
	_out.erase(serial)
	match int(g.kind):
		Kind.PART:
			var m: HoldItem = g.item
			if not Run.place_in_hold(m, g.was) and not Run.place_in_hold(m):
				Run.pad.append(m)
		Kind.CREDITS:
			Run.add_credits(int(g.amount))
	Sig.ship_changed.emit()
	Sig.resources_changed.emit()
	save()


## The link went with gives unanswered: they count as given, never as kept.
## Why: docs/why/PartyGive.md#link-loss
func forget_out() -> void:
	_out.clear()


func sending() -> int:
	return _out.size()


# --- the receiver ---------------------------------------------------------

## Whether this ship takes it at `at`; on yes a part's cells, or the piles' room for a tote,
## are held for it (`take_in` or `let_go`).
func accept(gid: int, from: int, kind: int, row: Dictionary, at: int) -> String:
	if Run.dead:
		return LOST
	if Run.map.is_empty() or Run.at != at:
		return NOT_HERE
	if Router.in_combat() or Router.fight_up():
		return IN_FIGHT
	var g := {kind = kind, item = null, amount = 0, from = from, merge = false}
	if kind == Kind.PART:
		var m := SaveGame.item_of(row)
		if m == null or m is CreditChit:
			return CANT
		var mod := m as ModuleData
		if mod != null:
			mod.mount = -1
		m.turned = false
		g.item = m
		# A tote pours into the piles aboard when they can take all of it, as scrap is stored.
		var tote := m as ScrapPile
		if tote != null and Run.scrap_room() - _held_merges() >= tote.amount:
			g.merge = true
			g.amount = tote.amount
			m.hold_at = -Vector2i.ONE
		else:
			m.hold_at = HoldPacking.find_slot(Run.hold_grid(), _cargo_and_held(), m)
			if m.hold_at == -Vector2i.ONE:
				return FULL
	else:
		g.amount = int(row.get("amount", 0))
	_held[gid] = g
	return ""


## The host said it is final: into the hold where its cells were held, else any gap, else the pad;
## a tote said to pour, into the piles. Returns what arrived, for the line the screen prints.
func take_in(gid: int) -> String:
	if not _held.has(gid):
		return ""
	var g: Dictionary = _held[gid]
	_held.erase(gid)
	var what := ""
	match int(g.kind):
		Kind.PART:
			var m: HoldItem = g.item
			if bool(g.merge):
				# (as any scrap gained: the piles first, new ones, then this system's floor)
				Run.store_scrap(int(g.amount))
			elif not Run.place_in_hold(m, m.hold_at) and not Run.place_in_hold(m):
				Run.pad.append(m)
			what = m.name
		Kind.CREDITS:
			Run.add_credits(int(g.amount))
			what = "%d credits" % int(g.amount)
	Sig.ship_changed.emit()
	Sig.resources_changed.emit()
	save()
	return what


## Never made final (the host left, or the link went): nothing arrives.
func let_go(gid: int) -> void:
	_held.erase(gid)


func let_go_all() -> void:
	_held.clear()


func _cargo_and_held() -> Array[HoldItem]:
	var all: Array[HoldItem] = []
	all.append_array(Run.cargo)
	for g: Dictionary in _held.values():
		if g.item != null and not bool(g.merge):
			all.append(g.item)
	return all


## Scrap already promised to the piles by gives said yes to and not yet final.
func _held_merges() -> int:
	var n := 0
	for g: Dictionary in _held.values():
		if bool(g.merge):
			n += int(g.amount)
	return n


## Both ends save at once: a give is final. A virtual so a test can count saves.
func save() -> void:
	Router.autosave()
