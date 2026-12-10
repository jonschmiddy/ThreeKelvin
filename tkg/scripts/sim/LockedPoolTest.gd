extends Node

## Jon, Oct 20: Thalpyr must not show until unlocked by a win. Sources roll as in play.
## Also checks a stale save does not unlock it, and a party uses the host's unlocks.
## Why: docs/why/LockedPoolTest.md#locked-manufacturer-pools

var h := Harness.new()

const SEEDS := 6
## Hull rolls per profile for the undrawn-frame check: cheap, and every danger.
const HULL_ROLLS := 2000
const HISTORY := "user://lockedpool_history.json"
const SAVE := "user://lockedpool_run.save"

var _history_was: String
var _save_was: String
var _dev_was: bool


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	_history_was = RunHistory.path
	_save_was = SaveGame.path
	_dev_was = DevMode.enabled
	RunHistory.path = HISTORY
	SaveGame.path = SAVE

	_profile("fresh", 0, false)
	_profile("a Korvan win", 1, false)
	_profile("a Thalpyr win", 2, false)
	_profile("developer mode", 0, true)
	_continue_keeps()
	_party()

	_drop(HISTORY)
	_drop(SAVE)
	RunHistory.path = _history_was
	SaveGame.path = _save_was
	DevMode.enabled = _dev_was
	h.verdict("lockedpooltest")
	get_tree().quit(h.code())


# ------------------------------------------------------------------ profiles

## The record holds one Korvan win, or nothing.
func _record(korvan_won: bool) -> void:
	_record_wins(1 if korvan_won else 0)


## The record holds a win with each of the chain's first `n` manufacturers.
func _record_wins(n: int) -> void:
	_drop(HISTORY)
	if n <= 0:
		return
	var runs: Array = []
	for m: StringName in Unlocks.CHAIN.slice(0, n):
		runs.append({outcome = int(RunHistory.Outcome.WON), chassis_manufacturer = String(m)})
	var f := FileAccess.open(HISTORY, FileAccess.WRITE)
	f.store_string(JSON.stringify({version = RunHistory.VERSION, runs = runs}))
	f.close()


## `wins`: how many of the chain's rungs the record has won (a Thalpyr win is 2, and opens Probate).
func _profile(label: String, wins: int, dev: bool) -> void:
	print("=== %s ===" % label.to_upper())
	_record_wins(wins)
	DevMode.enabled = dev
	var want_thalpyr := wins >= 1 or (dev and DevMode.enabled)
	# Probate's parts drop once a Thalpyr win opens it (Jon, Dec 3)
	var want_probate := wins >= 2 or (dev and DevMode.enabled)
	if dev and not DevMode.enabled:
		h._fail("developer mode is not available in this binary, so it cannot be tested")
		return
	var seen: Dictionary = {}      # manufacturer -> count, every part and hull
	var by_source: Dictionary = {}  # source -> {manufacturer -> count}
	var empty: Array[String] = []
	var read_ok := true
	for i in SEEDS:
		h.seed_run(7100 + i)
		Run.start_new_run(&"korvan", i % 3)
		var expect: Array[StringName] = Unlocks.CHAIN.slice(0, wins + 1)
		if not dev:
			read_ok = read_ok and Run.unlocked_manufacturers == expect
		else:
			read_ok = read_ok and Run.unlocked_manufacturers.size() == Unlocks.CHAIN.size()
		_roll_everything(seen, by_source, empty)
	h._ok("the run read %s off the record at its start" % label, read_ok)
	# the yard's pick is the unlock AND the art, in every mode (Jon, Dec 3); the banner is named
	# where it can be picked, and in developer mode everywhere
	var odd: Array[String] = []
	for m: StringName in Unlocks.CHAIN:
		var fly := Unlocks.unlocked(m) and DB.has_own_hulls(m)
		if Unlocks.flyable(m) != fly or Unlocks.named(m) != (fly or dev):
			odd.append(String(m))
		if not DB.has_own_hulls(m) and Unlocks.lock_line(m) != "Coming soon":
			odd.append("%s's lock line" % m)
	h._ok("the yard can pick what is unlocked and drawn%s" % (
		"" if odd.is_empty() else ", not " + ", ".join(odd)), odd.is_empty()
		and not Unlocks.flyable(&"calyx"))

	var names := PackedStringArray()
	for m in seen:
		names.append("%s %d" % [String(m) if m != &"" else "unbranded", int(seen[m])])
	print("  found: %s" % ", ".join(names))
	h._ok("Korvan parts appear", int(seen.get(&"korvan", 0)) > 0)
	h._ok("unbranded parts appear", int(seen.get(&"", 0)) > 0)
	if want_thalpyr:
		h._ok("Thalpyr appears", int(seen.get(&"thalpyr", 0)) > 0)
		for src in by_source:
			if src in ["contract fetch item"]:
				continue
			var row: Dictionary = by_source[src]
			if not h._ok("  and in %s" % src, int(row.get(&"thalpyr", 0)) > 0):
				print("    %s: %s" % [src, str(row)])
	else:
		var leaks: Array[String] = []
		for src in by_source:
			var row: Dictionary = by_source[src]
			if int(row.get(&"thalpyr", 0)) > 0:
				leaks.append("%s %d" % [src, int(row[&"thalpyr"])])
		h._ok("no Thalpyr part, hull or name anywhere%s" % (
			"" if leaks.is_empty() else ": " + ", ".join(leaks)), leaks.is_empty())
	if want_probate:
		h._ok("Probate parts appear (%d)" % int(seen.get(&"probate", 0)), int(seen.get(&"probate", 0)) > 0)
	# Past what is unlocked, or off the active list: never, on any profile.
	var past: Array[String] = []
	for m in seen:
		if m == &"" or m == &"korvan" or m == &"thalpyr" or (m == &"probate" and want_probate):
			continue
		past.append("%s %d" % [String(m), int(seen[m])])
	h._ok("nothing from a manufacturer that is locked or switched off%s" % (
		"" if past.is_empty() else ": " + ", ".join(past)), past.is_empty())
	h._ok("every roll rolled something%s" % (
		"" if empty.is_empty() else ": " + ", ".join(empty)), empty.is_empty())
	# The hull pool itself, which a derelict and a yard both draw from.
	var frames: Dictionary = {}
	for f in LootGen.hull_pool():
		frames[f.manufacturer] = true
	var want_frames := [&"", &"korvan"]
	if want_thalpyr:
		want_frames.append(&"thalpyr")
	if want_probate:
		want_frames.append(&"probate")
	h._ok("the yard and derelict frames are %s" % str(want_frames),
		frames.size() == want_frames.size() and want_frames.all(func(m) -> bool: return frames.has(m)))
	# No undrawn manufacturer's frame, in any mode, over many seeds (Jon, Dec 3: "1A")
	var undrawn: Dictionary = {}
	for i in HULL_ROLLS:
		var x := LootGen.roll_hull(1 + i % 5, Rng.derive(&"lockedhulls", i))
		if x.manufacturer != &"" and not DB.has_own_hulls(x.manufacturer):
			undrawn[x.manufacturer] = int(undrawn.get(x.manufacturer, 0)) + 1
	h._ok("%d hull rolls, none from a manufacturer with no ships drawn%s" % [HULL_ROLLS,
		"" if undrawn.is_empty() else ": " + str(undrawn)], undrawn.is_empty())
	# and the art gate on its own, should the active list ever open them: the frames wait for it
	var gate_odd: Array[String] = []
	for f in DB.hull_frames:
		if LootGen.frame_drawn(f) != (f.manufacturer == &"" or DB.has_own_hulls(f.manufacturer)):
			gate_odd.append("%s/%d" % [f.manufacturer, int(f.weight)])
	h._ok("the hull pool's art gate shuts every undrawn frame (%d of them)%s" % [
		DB.hull_frames.filter(func(f: HullData) -> bool: return not LootGen.frame_drawn(f)).size(),
		"" if gate_odd.is_empty() else ": " + ", ".join(gate_odd)], gate_odd.is_empty()
		and DB.hull_frames.any(func(f: HullData) -> bool: return not LootGen.frame_drawn(f)))


## Every source, rolled as the game rolls it, into `seen` and `by_source`.
func _roll_everything(seen: Dictionary, by_source: Dictionary, empty: Array[String]) -> void:
	var kinds: Array[EnemyTemplate] = []
	for id in DB.enemies:
		var t: EnemyTemplate = DB.enemies[id]
		if not (t.boss or t.miniboss or t.fauna):
			kinds.append(t)
	var stocker := StationScreen.new()
	var at_was := Run.at
	for raw in Run.map:
		var n: MapGen.MapNode = raw
		match n.type:
			MapGen.NodeType.SYSTEM:
				for k in kinds.size():
					var items := Combat.roll_wreck(n, kinds[k], k, 1)
					_count(items, "wrecks", seen, by_source)
				n.bagged = false
				n.bag.clear()
				Run.open_bag(n, 2, 1)
				if n.bag.is_empty():
					empty.append("a kill bag at %d" % n.index)
				_count(n.bag, "kill bags", seen, by_source)
				var r := Rng.derive(&"salvage", n.index)
				for j in 3:
					_count([LootGen.roll_hull(n.danger, r)], "derelict hulls", seen, by_source)
				# The derelict hauler's frame, rolled where it lies.
				_count([OptionTable.derelict_frame(n)], "derelict hauler frames", seen, by_source)
				_count([LootGen.roll_module(n.danger)], "event floor parts", seen, by_source)
				_count([LootGen.roll_module(n.danger, &"", true)], "relic analysis", seen, by_source)
				# Territory space forcing each manufacturer in turn, which is the
				# path that has to fall back rather than empty its pool.
				for m in Unlocks.CHAIN:
					var forced := LootGen.roll_module(n.danger, m, false, Rng.derive(&"lockedforce", n.index))
					if forced == null:
						empty.append("forced %s at %d" % [m, n.index])
					_count([forced], "forced territory rolls", seen, by_source)
			MapGen.NodeType.STATION:
				Run.at = n.index
				n.stocked = false
				n.shop.clear()
				n.shop_hull = null
				stocker._stock_up()
				if n.shop.is_empty():
					empty.append("the shelf at %d" % n.index)
				_count(n.shop, "station shelves", seen, by_source)
				if n.shop_hull != null:
					_count([n.shop_hull], "yard hulls", seen, by_source)
				for c in Contracts.board(n):
					var cd := c as ContractData
					if cd.item == "":
						continue
					var who := _named(cd.item)
					_tally(who, "contract fetch item", seen, by_source)
			MapGen.NodeType.CORE:
				var custodian: EnemyTemplate = DB.enemies[&"custodian"]
				var body := Combat.core_body(n, custodian)
				var parts := 0
				for it in body.items:
					if it is ModuleData:
						parts += 1
				if parts < Combat.CORE_PARTS:
					empty.append("the custodian's body (%d parts)" % parts)
				_count(body.items, "the custodian's body", seen, by_source)
	Run.at = at_was
	stocker.free()


## Which manufacturer makes the part a contract names, or &"" for an unmarked crate.
func _named(item: String) -> StringName:
	for id in DB.modules:
		var m: ModuleData = DB.modules[id]
		if m.name == item:
			return m.manufacturer
	return &""


func _count(items: Array, src: String, seen: Dictionary, by_source: Dictionary) -> void:
	for it in items:
		if it is ModuleData:
			_tally((it as ModuleData).manufacturer, src, seen, by_source)
		elif it is HullData:
			_tally((it as HullData).manufacturer, src, seen, by_source)


func _tally(m: StringName, src: String, seen: Dictionary, by_source: Dictionary) -> void:
	seen[m] = int(seen.get(m, 0)) + 1
	if not by_source.has(src):
		by_source[src] = {}
	by_source[src][m] = int(by_source[src].get(m, 0)) + 1


# ------------------------------------------------------------- mid-run change

## A run started fresh, saved, and loaded after a Korvan win: the world it is
## already in keeps rolling from the pool it started with. The next run is new.
func _continue_keeps() -> void:
	print("=== CONTINUE ===")
	DevMode.enabled = false
	_record(false)
	h.seed_run(7200)
	Run.start_new_run(&"korvan", 1)
	SaveGame.save()
	_record(true)
	h._ok("the save loads", SaveGame.load_into_run())
	h._ok("and keeps the pool it started with, Korvan alone",
		Run.unlocked_manufacturers == ([&"korvan"] as Array[StringName]))
	var thalpyr := 0
	for raw in Run.map:
		var n: MapGen.MapNode = raw
		if n.type != MapGen.NodeType.SYSTEM:
			continue
		for i in 4:
			var m := LootGen.roll_module(n.danger, &"thalpyr", false, Rng.derive(&"lockedkeep", n.index * 4 + i))
			if m.manufacturer == &"thalpyr":
				thalpyr += 1
		if LootGen.roll_hull(n.danger, Rng.derive(&"lockedkeep", n.index)).manufacturer == &"thalpyr":
			thalpyr += 1
	h._ok("so it still finds no Thalpyr (%d)" % thalpyr, thalpyr == 0)
	Run.start_new_run(&"korvan", 1)
	h._ok("the next new run has Thalpyr", Run.unlocked_manufacturers.has(&"thalpyr"))
	_record(false)


# ---------------------------------------------------------------------- party

## In a party the host's unlocks are the world's, on every machine.
func _party() -> void:
	print("=== PARTY ===")
	DevMode.enabled = false
	_record(false)
	var probe := NetSession.new()
	probe._apply_dive(4242, ["korvan", "thalpyr", "nobody"])
	h._ok("a dive's unlocks are read off the wire, unknown ids dropped",
		probe.dive_unlocked == ([&"korvan", &"thalpyr"] as Array[StringName]))
	probe.free()
	var was_state := Net.state
	var was_seed := Net.dive_seed
	var was_open := Net.dive_unlocked.duplicate()
	Net.state = NetSession.State.DIVING
	Net.dive_seed = 4242
	Net.dive_unlocked = [&"korvan", &"thalpyr"] as Array[StringName]
	var got := Unlocks.for_new_run()
	Net.state = was_state
	Net.dive_seed = was_seed
	Net.dive_unlocked = was_open
	h._ok("a fresh profile in a host's dive rolls from the host's unlocks (%s)" % str(got),
		got == ([&"korvan", &"thalpyr"] as Array[StringName]))
	h._ok("and alone, from its own (Korvan)", Unlocks.for_new_run() == ([&"korvan"] as Array[StringName]))


func _drop(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
