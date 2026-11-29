class_name Science
extends RefCounted

## THE LAB'S SERVICES (Phase 12, science; Jon's picks 1A 2B 3A, Nov 4): the board's steps,
## AUGMENT, STRIP and the grade step, every one paid in materials from the hold (Jon, Nov 19:
## "You can only do research on materials"). DATA is gone (Nov 28).
## Why: docs/why/Science.md#the-labs-services

## The word the player reads for what a material is worth to the Lab: one place, so it is a
## one-line swap (Jon, Nov 28: "call them something other than points"; SCIENCE for now).
const WORD := "SCIENCE"
## What each grade of material is worth to the Lab: rarer gives more, no match bonus (Nov 19).
## Why: docs/why/Science.md#points
const BASE_POINTS := {&"common": 1, &"uncommon": 2, &"rare": 4, &"epic": 7, &"legendary": 12,
	&"exotic": 10, &"contraband": 3, &"artifact": 20}
## Every material pays half again its base (Jon's 1B, Nov 28), rounded half up: 2, 3, 6, 11, 18,
## exotic 15, contraband 5, artifact 30. Prices and ceilings unchanged.
const PAY := 1.5
## Test seam: what `tier_points` multiplies by. Never set from game code; AugmentTest prices its
## purses in base points (1 a common) to check the paying rules apart from the rates.
static var rate := PAY
## What AUGMENT and STRIP cost, in points.
const AUGMENT_POINTS := 6
const STRIP_POINTS := 3
## A grade step's price, in points, from the grade the hull is at: C to B, B to A, A to S.
## An artifact pays a whole step by itself (Jon, Nov 18).
const GRADE_POINTS: Array[int] = [12, 20, 30]
## How many affixes the Lab offers for one part.
const OFFER_SIZE := 3

# ------------------------------------------------------------------ paying

## A material's worth to the Lab, in points.
static func points_of(m: MaterialData) -> int:
	return tier_points(m.tier) if m != null else 0


## A grade's worth to the Lab: its base, half again, rounded half up.
static func tier_points(tier: StringName) -> int:
	return int(floorf(float(BASE_POINTS.get(tier, 1)) * rate + 0.5))


## Every material in the hold, in the hold's order.
static func hold_materials() -> Array[MaterialData]:
	var out: Array[MaterialData] = []
	for raw in Run.cargo:
		if raw is MaterialData:
			out.append(raw as MaterialData)
	return out


## What the hold's materials are worth together.
static func hold_points() -> int:
	var t := 0
	for m in hold_materials():
		t += points_of(m)
	return t


## What `items` pay toward a bill of `need`. On a grade step (`whole`) an artifact pays it all.
static func paid(items: Array, need: int, whole := false) -> int:
	var t := 0
	for raw in items:
		var m := raw as MaterialData
		if m == null:
			continue
		t += need if whole and m.tier == &"artifact" else points_of(m)
	return t


## Whether the hold could pay `need` at all (a grade step: or any artifact aboard).
static func can_pay(need: int, whole := false) -> bool:
	return paid(hold_materials(), need, whole) >= need


## Takes `items` out of the hold, if every one is there and they cover `need`. False, and
## nothing moves, otherwise: a bill half paid would be worse than one refused.
static func pay(items: Array, need: int, whole := false) -> bool:
	if paid(items, need, whole) < need:
		return false
	for raw in items:
		if not Run.cargo.has(raw):
			return false
	for raw in items:
		Run.take_from_hold(raw as HoldItem)
	Sig.resources_changed.emit()
	return true


## The cheapest materials first until `need` is met, so the rare ones stay: for a pilot that
## pays without choosing (the sim, the bot, a test). Empty when the hold is short.
static func cheapest(need: int, whole := false) -> Array[MaterialData]:
	var pool := hold_materials()
	pool.sort_custom(func(a: MaterialData, b: MaterialData) -> bool: return points_of(a) < points_of(b))
	var out: Array[MaterialData] = []
	for m in pool:
		if paid(out, need, whole) >= need:
			break
		out.append(m)
	if paid(out, need, whole) < need:
		return [] as Array[MaterialData]
	# then back out what the bill no longer needs, biggest first, so little is paid over
	for i in range(out.size() - 1, -1, -1):
		var keep: Array[MaterialData] = out.duplicate()
		keep.remove_at(i)
		if paid(keep, need, whole) >= need:
			out = keep
	return out

# ------------------------------------------------------------------- the board

## THE BOARD AS THE SCREEN DRAWS IT: three branches, FRAME, CORE and DRIVE, each
## three cells in order. A cell is `{id, name, text, price, state}`, its state
## &"owned", &"next" (the one step that branch sells now) or &"locked" (behind
## the next). A finished branch has no &"next". An empty board (a run with
## none dealt) is three empty branches.
static func board_state() -> Array:
	var out: Array = []
	for b in DB.BRANCHES.size():
		var cells: Array = []
		var owned := clampi(Run.board_owned[b] if b < Run.board_owned.size() else 0, 0, 3)
		for k in 3:
			var i := b * 3 + k
			if i >= Run.board.size():
				break
			var id: StringName = Run.board[i]
			var r: Dictionary = DB.routines.get(id, {})
			var state := &"owned" if k < owned else (&"next" if k == owned else &"locked")
			cells.append({id = id, name = String(r.get("name", id)),
				text = String(r.get("text", "")), price = DB.BOARD_PRICES[k],
				state = state})
		out.append(cells)
	return out

## Whether branch `b`'s next step can be bought now: science on, a step left,
## and the materials for it in the hold.
static func can_buy(b: int) -> bool:
	if Run.science_off:
		return false
	if Run.next_step(b) == &"":
		return false
	return can_pay(Run.step_cost(b))

## Buy branch `b`'s next step with `items` from the hold (the cheapest when none are named).
## `Run.buy_step` raises the branch and logs the line; this returns the same line, or "".
static func buy(b: int, items: Array = []) -> String:
	if not can_buy(b):
		return ""
	var id := Run.next_step(b)
	var cost := Run.step_cost(b)
	if not pay(items if not items.is_empty() else cheapest(cost), cost):
		return ""
	if not Run.buy_step(b):
		return ""
	# (the line `Run.buy_step` wrote; keep the two in step)
	return "The Lab wrote %s into the flight computer." % DB.routines[id].name

# ---------------------------------------------------------------- AUGMENT/STRIP

## Whether this is a place with a Lab: a station, and only a station. The Lab
## is a room aboard one, so the start, a pulsar or an empty system has none,
## whatever node a caller happens to hold (`Router.at_station` asks the same).
static func lab_here(n: MapGen.MapNode) -> bool:
	return n != null and n.type == MapGen.NodeType.STATION

## Whether the part is yours to work on: fitted or in the hold. A part on the
## pad, on a shelf or floating as jetsam is not on the Lab's bench.
static func _yours(m: ModuleData) -> bool:
	return m != null and (Run.installed.has(m) or Run.cargo.has(m))

## The three affixes this Lab offers for this part.
## Why: docs/why/Science.md#the-three-affixes-this-lab-offers
static func augment_offer(m: ModuleData, n: MapGen.MapNode) -> Array[AffixData]:
	var out: Array[AffixData] = []
	if m == null or n == null:
		return out
	var names: Array[String] = []
	for a in m.affixes:
		names.append((a as AffixData).name)
	for a in _offer_order(m, n):
		if out.size() >= OFFER_SIZE:
			break
		if not names.has(a.name):
			out.append(a)
	return out

## This Lab's ranking of its affixes for this part, drawn the way loot rolls
## them (`LootGen._roll_affixes`): an even pick, with a scarce affix (Bus-Fed,
## weight 0.35) refused that often and dropped rather than tried again.
static func _offer_order(m: ModuleData, n: MapGen.MapNode) -> Array[AffixData]:
	var pool: Array[AffixData] = []
	for want in DB.LAB_AFFIXES:
		var a := _affix(want)
		if a != null:
			pool.append(a)
	var r := Rng.derive(&"augment", hash([n.index, String(m.id), m.scrap_value]))
	var order: Array[AffixData] = []
	while not pool.is_empty():
		var pick: AffixData = pool[r.randi() % pool.size()]
		pool.erase(pick)
		if pick.weight < 1.0 and r.randf() > pick.weight:
			continue
		order.append(pick)
	return order

## The affix the catalogue holds under this name, or null.
static func _affix(name: StringName) -> AffixData:
	return DB.affix_named(String(name))

## What AUGMENT costs, in points: the same at every Lab, and no credits (Nov 19).
static func augment_cost(_n: MapGen.MapNode = null) -> int:
	return AUGMENT_POINTS

## Whether this part can be augmented here and now. Refused for a part the Lab
## has already augmented (once per part, ever, STRIP or no STRIP), for a part
## that is not yours, with no Lab, and when the hold cannot pay.
static func can_augment(m: ModuleData, n: MapGen.MapNode) -> bool:
	if Run.science_off or not lab_here(n) or not _yours(m) or m.augmented:
		return false
	return can_pay(augment_cost(n))

## Add affix `a` to part `m`, paid with `items` (the cheapest when none).
## Why: docs/why/Science.md#add-affix-a-to-part-m
static func augment(m: ModuleData, a: AffixData, n: MapGen.MapNode, items: Array = []) -> String:
	if a == null or not can_augment(m, n):
		return ""
	var offered := false
	for o in augment_offer(m, n):
		if o.name == a.name:
			offered = true
	if not offered:
		return ""
	var cost := augment_cost(n)
	if not pay(items if not items.is_empty() else cheapest(cost), cost):
		return ""
	var list: Array[AffixData] = m.affixes.duplicate()
	list.append(_affix(StringName(a.name)))
	m.affixes = list
	m.augmented = true
	var line := "The Lab put %s on %s." % [a.name, m.name]
	Run.log_line(line, &"good")
	Sig.ship_changed.emit()
	return line

## What STRIP costs, in points.
static func strip_cost(_n: MapGen.MapNode = null) -> int:
	return STRIP_POINTS

## Whether affix `a` can come off part `m` here and now.
## Why: docs/why/Science.md#whether-affix-a-can-come-off
static func can_strip(m: ModuleData, a: AffixData, n: MapGen.MapNode) -> bool:
	if Run.science_off or not lab_here(n) or not _yours(m) or a == null:
		return false
	var i := _index_of(m, a)
	if i < 0:
		return false
	if Run.installed.has(m) and a.raw_for(&"reactor") > 0.0 and not _powered_without(m, i):
		return false
	return can_pay(strip_cost(n))

## Whether the fitted parts still have the cells they draw with affix `i` off
## fitted part `m`. Asked of `Run.power_cap()` and `Run.power_draw()` with the
## affix really off for the question and put back before anything can see it,
## so no copy of the cap's arithmetic lives here: whatever else raises the cap
## (SPARE CELLS, say) counts the way the ship counts it.
static func _powered_without(m: ModuleData, i: int) -> bool:
	var keep := m.affixes
	var list: Array[AffixData] = keep.duplicate()
	list.remove_at(i)
	m.affixes = list
	var ok := Run.power_draw() <= Run.power_cap()
	m.affixes = keep
	return ok

## Where affix `a` sits on the part, by name (a loaded part's affixes are the
## catalogue's own objects, but a caller may hold a copy), or -1.
static func _index_of(m: ModuleData, a: AffixData) -> int:
	for i in m.affixes.size():
		if (m.affixes[i] as AffixData).name == a.name:
			return i
	return -1

## Take affix `a` off part `m`, paid with `items` (the cheapest when none). The AUGMENTED mark
## stays. Its numbers go with it: STRIP of Reinforced on a fitted part takes 47/47 back to
## 40/40, and of Deregulated makes the part clean (`ModuleData.contraband` reads the list).
static func strip(m: ModuleData, a: AffixData, n: MapGen.MapNode, items: Array = []) -> String:
	if not can_strip(m, a, n):
		return ""
	var cost := strip_cost(n)
	if not pay(items if not items.is_empty() else cheapest(cost), cost):
		return ""
	var list: Array[AffixData] = m.affixes.duplicate()
	list.remove_at(_index_of(m, a))
	m.affixes = list
	var line := "The Lab took %s off %s." % [a.name, m.name]
	Run.log_line(line, &"good")
	Sig.ship_changed.emit()
	return line

# ------------------------------------------------------------------ the grade step

## The grade step's price from the hull's grade, or 0 at S (no step left).
static func grade_cost() -> int:
	var t := Run.hull.tier if Run.hull != null else 0
	return GRADE_POINTS[t] if t >= 0 and t < GRADE_POINTS.size() else 0


## Whether the hull can go up a grade here: a Lab, a grade left, and the hold to pay for it.
static func can_grade_up(n: MapGen.MapNode) -> bool:
	if Run.science_off or not lab_here(n) or next_grade(Run.hull) == null:
		return false
	return can_pay(grade_cost(), true)


## The hull one grade up: the catalogue's frame at the next grade, or null at S.
## Why: docs/why/Science.md#the-grade-step
static func next_grade(h: HullData) -> HullData:
	if h == null or h.tier >= GRADE_POINTS.size():
		return null
	for f in DB.hull_frames:
		if f.manufacturer == h.manufacturer and f.weight == h.weight and f.name == h.name:
			return DB.at_tier(f, h.tier + 1)
	return null


## Take the hull up a grade with `items` (the cheapest when none), the damage carried over.
## Returns the log line, or "".
static func grade_up(n: MapGen.MapNode, items: Array = []) -> String:
	if not can_grade_up(n):
		return ""
	var up := next_grade(Run.hull)
	var cost := grade_cost()
	if not pay(items if not items.is_empty() else cheapest(cost, true), cost, true):
		return ""
	var lost := Run.max_hp() - Run.hp
	Run.hull = up
	Run.hp = maxi(1, Run.max_hp() - lost)
	var line := "The Lab took the %s up to %s grade." % [up.name, up.tier_letter()]
	Run.log_line(line, &"good")
	Sig.ship_changed.emit()
	return line
