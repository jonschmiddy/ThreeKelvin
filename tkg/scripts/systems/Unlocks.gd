class_name Unlocks
extends RefCounted

## Unlocks reverse the flight-record ruling but grant no power, only doors; derived, never stored.
## Why: docs/why/Unlocks.md#meta-progression

## Each manufacturer unlocks by winning with the one before; order follows `DB.STARTABLE`.
const CHAIN: Array[StringName] = [
	&"graevor", &"pyrath", &"orvaken", &"rasken", &"heskard", &"elitaris", &"vitrene",
]

## The manufacturer you must win with to earn this one, or empty for the first.
static func prereq(manufacturer: StringName) -> StringName:
	var i := CHAIN.find(manufacturer)
	return CHAIN[i - 1] if i > 0 else &""

## Every manufacturer won with at least once, by id.
static func won_with() -> Dictionary:
	var out: Dictionary = {}
	for r in RunHistory.load_all():
		var e: Dictionary = r
		if int(e.get("outcome", -1)) != int(RunHistory.Outcome.WON):
			continue
		# Keep the old `chassis_maker` key: a version bump would delete the flight record.
		# Why: docs/why/Unlocks.md#old-key
		var m := StringName(str(e.get("chassis_manufacturer",
			e.get("chassis_maker", ""))))
		# A win with no manufacturer still counts (Geno, Oct 23), for the first opened not yet won.
		# Why: docs/why/Unlocks.md#blank-manufacturer
		if m == &"":
			m = _first_unwon(out)
		# A renamed manufacturer's win reads as today's (`RunHistory.load_all`); an id this build does not have
		# is skipped. Why: docs/why/SaveGame.md#old-manufacturer-ids
		if m != &"" and DB.manufacturers.has(m):
			out[m] = true
	return out

## The first manufacturer in the chain that is open (its prerequisite won, or
## the first) and not yet won with, given the wins so far.
static func _first_unwon(won: Dictionary) -> StringName:
	for m in CHAIN:
		if won.has(m):
			continue
		var need := prereq(m)
		if need == &"" or won.has(need):
			return m
	return &""

## Dev mode opens everything, as a build you cannot start as Vitrene in cannot test Vitrene.
static func unlocked(manufacturer: StringName) -> bool:
	if DevMode.enabled:
		return true
	var need := prereq(manufacturer)
	if need == &"":
		return true
	return won_with().has(need)

## Can this manufacturer's ships be picked in the yard? Only once unlocked AND drawn: the
## unfinished stand under tarps in every mode, their ships do not exist yet (Jon, Dec 3).
## Why: docs/why/Unlocks.md#unfinished-manufacturers
static func flyable(manufacturer: StringName) -> bool:
	return unlocked(manufacturer) and DB.has_own_hulls(manufacturer)

## Is its banner named and marked? Unlocked and drawn, or developer mode: a player meets ??? and
## COMING SOON until the ships exist (Jon, Dec 3: "just tarps and COMING SOON").
## Why: docs/why/Unlocks.md#unfinished-manufacturers
static func named(manufacturer: StringName) -> bool:
	return unlocked(manufacturer) and (DevMode.enabled or DB.has_own_hulls(manufacturer))

## Locked manufacturers' parts appear nowhere (Jon, Oct 20); the record is read once at run start.
## Why: docs/why/Unlocks.md#new-run-world
static func open_now() -> Array[StringName]:
	var out: Array[StringName] = []
	var won := {} if DevMode.enabled else won_with()
	for m in CHAIN:
		var need := prereq(m)
		if DevMode.enabled or need == &"" or won.has(need):
			out.append(m)
	return out

## In a party the host's unlocks decide the world, so shared positional rolls stay one pool.
## Why: docs/why/Unlocks.md#party-unlocks
static func for_new_run() -> Array[StringName]:
	if Net.state == NetSession.State.DIVING and Net.dive_seed != 0 \
			and not Net.dive_unlocked.is_empty():
		return Net.dive_unlocked.duplicate()
	return open_now()

## The prerequisite is named only once unlocked, so the chain reads as a horizon, not a checklist.
## Why: docs/why/Unlocks.md#lock-line
static func lock_line(manufacturer: StringName) -> String:
	if not DB.has_own_hulls(manufacturer):
		return "Coming soon"
	var need := prereq(manufacturer)
	if need == &"":
		return ""
	var known := unlocked(need)
	var who := DB.short_name(DB.manufacturer_name(need)).to_upper() if known else "???"
	return "Win a run with %s to unlock." % who


## A flight record's old manufacturer ids (a renamed manufacturer) read as today's, in memory only: the file and its
## VERSION stay as they are. Why: docs/why/SaveGame.md#old-manufacturer-ids
static func current_ids(r: Dictionary) -> void:
	for k in ["chassis_manufacturer", "chassis_maker"]:
		if r.has(k):
			r[k] = String(DB.current_id(r[k]))
	if typeof(r.get("manufacturers")) == TYPE_ARRAY:
		for m: Variant in r["manufacturers"]:
			if typeof(m) == TYPE_DICTIONARY and (m as Dictionary).has("id"):
				m["id"] = String(DB.current_id(m["id"]))
