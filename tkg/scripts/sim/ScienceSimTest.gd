extends Node

## The sim pilot's science (Phase 12, plan S12; materials since Nov 28): `-- sheet=ScienceSimTest`.
## Why: docs/why/ScienceSimTest.md#the-sim-pilots-science

var h := Harness.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	# (its purses are counted in base points, a common 1; `_runs` flies the real rates)
	Science.rate = 1.0
	_flags()
	_off_world()
	_choices()
	_haul()
	_dock()
	_keeps()
	_worst_fitted()
	_dock_pull()
	_strip_spare_cells()
	Science.rate = Science.PAY
	_runs()
	Run.science_off = false
	h.verdict("sciencesimtest")
	get_tree().quit(h.code())

# ---------------------------------------------------------------- the fixtures

func _start(seed_n: int) -> void:
	h.seed_run(seed_n)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))

func _station() -> MapGen.MapNode:
	for raw in Run.map:
		var n: MapGen.MapNode = raw
		if n.type == MapGen.NodeType.STATION:
			return n
	return null

func _affix(name: String) -> AffixData:
	for a in DB.affixes:
		if a.name == name:
			return a
	return null

func _give(id: StringName, k: int) -> void:
	for i in k:
		Run.stow(MaterialData.of(MaterialTable.by_id(id)))

## Every material out of the hold, so a check starts from a known count.
func _empty_materials() -> void:
	for m in Science.hold_materials():
		Run.take_from_hold(m)

func _augmented() -> int:
	var k := 0
	for m in Run.installed:
		if (m as ModuleData).augmented:
			k += 1
	return k

## A reading built the way OptionTable writes one since Nov 28: one line that reads.
func _reading(science := true) -> Dictionary:
	var noop := func() -> Dictionary: return {text = ""}
	return {id = &"test_reading", site = &"barren", tags = [&"science"] if science else [], choices = [
		{label = "Read it", burns = true, reads = 1, effect = noop},
	]}

# --------------------------------------------------------------------- the flag

func _flags() -> void:
	print("=== THE FLAG ===")
	var said := []
	for s in ["on", "off", "ignore", " OFF ", "maybe", ""]:
		said.append(HeadlessSim.parse_science(s))
	h._ok("science= reads on, off, ignore (any case), and nothing else (%s)" % [said],
		said == [&"on", &"off", &"ignore", &"off", &"", &""])
	var sim := HeadlessSim.new()
	var rows := []
	for mode in [&"on", &"off", &"ignore"]:
		sim.science_mode = mode
		sim.apply_science()
		rows.append([Run.science_off, sim.policy.science])
	h._ok("on flies science; off is the control cell (world and pilot); ignore keeps the world and takes no reading (%s)" % [rows],
		rows == [[false, true], [true, false], [false, false]])
	Run.science_off = false

# --------------------------------------------------------------- the off world

func _off_world() -> void:
	print("=== SCIENCE OFF ===")
	var counts := []
	for off in [true, false]:
		Run.science_off = off
		_start(4242)
		var sci := 0
		var all := 0
		for raw in Run.map:
			var n: MapGen.MapNode = raw
			if not OptionTable.ensure(n):
				continue
			for id in n.options:
				all += 1
				if OptionTable.is_science(OptionTable.by_id(id)):
					sci += 1
		counts.append([sci, all])
	h._ok("seed 4242 rolls no science event with science off (%d of %d), and some with it on (%d of %d)"
			% [counts[0][0], counts[0][1], counts[1][0], counts[1][1]],
		counts[0][0] == 0 and counts[0][1] > 0 and counts[1][0] > 0)

	Run.science_off = true
	_start(4242)
	var n := _station()
	if not h._ok("the run has a station", n != null):
		return
	_empty_materials()
	_give(&"elitaris_gaskets", 6)
	var sells := Science.can_grade_up(n)
	for b in DB.BRANCHES.size():
		sells = sells or Science.can_buy(b)
	var p := Policy.new()
	p.lab(n)
	h._ok("its Lab sells no step and no grade with 24 points aboard (owned %s, still %d points)"
			% [Array(Run.board_owned), Science.hold_points()],
		not sells and Array(Run.board_owned) == [0, 0, 0] and Science.hold_points() == 24)

	var sim := HeadlessSim.new()
	sim.science_mode = &"off"
	sim.apply_science()
	sim.policy.fight_cb = sim._option_fight
	sim.seed_base = 4242
	sim._play_one(&"graevor", -1, 0)
	h._ok("a played run with science off: board unbought (%s), %d readings, no haul, jumps %d"
			% [Array(Run.board_owned), int(sim.policy.sci.met), Run.jumps],
		Array(Run.board_owned) == [0, 0, 0] and int(sim.policy.sci.met) == 0
		and int(sim.policy.sci.haul_points) == 0 and Run.jumps > 0)
	var lines := sim.science_lines()
	h._ok("its report says `science: off` and nothing else science (%s)" % " | ".join(lines),
		lines.size() == 2 and lines[0].begins_with("science: off") and lines[1].begins_with("credits: "))
	Run.science_off = false

# ------------------------------------------------------------------ the choices

func _choices() -> void:
	print("=== A READING ===")
	Run.science_off = false
	_start(777)
	var p := Policy.new()
	var opt := _reading()
	var floor_n := Run.fuel_floor()
	var cost := OptionTable.science_fuel()
	h._ok("the start has a way out to keep (floor %d) and a full tank clears it (%d + %d of %d)"
			% [floor_n, floor_n, cost, Run.fuel_cap()],
		floor_n > 0 and floor_n + cost <= Run.fuel_cap())
	Run.fuel = Run.fuel_cap()
	var rng0 := Rng.state()
	var pilot0 := p.pilot.state
	var full := p._choose_line(opt)
	var real := p._choose_line(OptionTable.by_id(&"the_first_look"))
	Run.hp = int(Run.max_hp() * 0.3)
	var hurt := p._choose_line(opt)
	Run.hp = Run.max_hp()
	h._ok("a full tank reads it (%d), the real Dry world too (%d), and so does a hurt ship (%d): one line, no risk"
			% [full, real, hurt], full == 0 and real == 0 and hurt == 0)

	Run.fuel = floor_n
	var refused0 := int(p.sci.refused)
	var gated := p._choose_line(opt)
	Run.fuel = floor_n + cost
	var at_edge := p._choose_line(opt)
	Run.fuel = Run.fuel_cap()
	h._ok("fuel at the way out declines the reading (%d, counted %d); one reading over it reads (%d)"
			% [gated, int(p.sci.refused) - refused0, at_edge],
		gated == -1 and int(p.sci.refused) == refused0 + 1 and at_edge == 0)

	Run.board_owned = PackedInt32Array([3, 3, 3])
	var finished := p._choose_line(opt)
	Run.board_owned = PackedInt32Array([0, 0, 0])
	h._ok("a finished board still reads (%d): a material sells" % finished, finished == 0)

	p.science = false
	var off_pilot := p._choose_line(opt)
	p.science = true
	Run.science_off = true
	var off_world := p._choose_line(opt)
	Run.science_off = false
	h._ok("science off declines it, the pilot's (%d) or the world's (%d)" % [off_pilot, off_world],
		off_pilot == -1 and off_world == -1)

	var plain := p._choose_line(_reading(false))
	Run.fuel = floor_n
	var plain_low := p._choose_line(_reading(false))
	Run.fuel = Run.fuel_cap()
	h._ok("a non-science option gets the old answer (%d), and the fuel gate is science's alone (%d)"
			% [plain, plain_low], plain == 0 and plain_low == 0)
	h._ok("choosing drew from no stream, the pilot's included",
		Rng.state() == rng0 and p.pilot.state == pilot0)

# ---------------------------------------------------------------- the desk's haul

func _haul() -> void:
	print("=== THE DESK'S HAUL ===")
	_start(777)
	var n := Run.node_at()
	_empty_materials()
	var p := Policy.new()
	var top := ScienceHaul.ceiling_at(n, &"barren")
	var want := ScienceHaul.tier_under(Policy.DESK_SCORE, top)
	var rng0 := Rng.state()
	var k := p.desk_haul(n, &"barren")
	var got := Science.hold_materials()
	h._ok("a reading's haul lands in the hold: one %s material (grade %d, wanted %d under ceiling %d), counted %s, no stream drawn"
			% [String(got[0].source) if not got.is_empty() else "no", k, want, top, str(p.sci.hauls)],
		got.size() == 1 and got[0].source == &"mining" and k == want
		and int((p.sci.hauls as Array)[want]) == 1 and Rng.state() == rng0)
	_haul_read()


## THE SIM PAYS WHAT YOU READ (Dec 17): every reading on the map, hauled as the pilot hauls it (with
## its option), pays a row of its own body's profile at the grade won, the desk's list.
## Why: docs/why/MiniGame.md#pays-what-you-read
func _haul_read() -> void:
	var p := Policy.new()
	var seen := 0
	var bad: Array[String] = []
	var profiles := {}
	for raw in Run.map:
		var n := raw as MapGen.MapNode
		if n.type != MapGen.NodeType.SYSTEM or not OptionTable.ensure(n):
			continue
		for i in n.options.size():
			var opt := OptionTable.by_id(n.options[i])
			if not OptionTable.is_science(opt):
				continue
			var site := StringName(opt.get("site", &""))
			_empty_materials()
			var k := p.desk_haul(n, site, i)
			var got := Science.hold_materials()
			var prof := ScienceHaul.profile_of(n, i, site)
			profiles[prof] = true
			var names := ScienceHaul.reel(k, site, n, i)
			seen += 1
			if prof == &"" or got.size() != 1 or not names.has(got[0].name):
				bad.append("%s at %d: %s %s" % [opt.id, n.index, prof, got[0].name if not got.is_empty() else "nothing"])
	h._ok("every reading on the map (%d, profiles %s) pays a row of its body's profile at the grade won%s"
			% [seen, ", ".join(profiles.keys()), "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 4))],
		seen > 0 and bad.is_empty())
	_empty_materials()

# ---------------------------------------------------------------------- the dock

func _dock() -> void:
	print("=== AT A DOCK ===")
	Run.science_off = false
	_start(777)
	var n := _station()
	if not h._ok("the run has a station", n != null):
		return
	Run.at = n.index
	Run.hp = Run.max_hp()
	Run.fuel = Run.fuel_cap()
	Run.credits = 200
	_empty_materials()
	# 27 points, the DATA-era fixture's: four steps (4, 4, 4, then a 10) and 5 over
	_give(&"elitaris_gaskets", 6)
	_give(&"scrap_optics", 1)
	_give(&"coil_stock", 1)
	var worth := {}
	for m in Run.installed:
		worth[m] = [m.scrap_value, Market.bid(n, m as ModuleData), Market.base_value(m as ModuleData)]
	var p := Policy.new()
	p.lab(n)
	h._ok("27 points buy each branch's first step at 4 and one second at 10 (owned %s, %d points left)"
			% [Array(Run.board_owned), Science.hold_points()],
		Run.board_owned[0] >= 1 and Run.board_owned[1] >= 1 and Run.board_owned[2] >= 1
		and Run.board_owned[0] + Run.board_owned[1] + Run.board_owned[2] == 4 and int(p.sci.steps) == 4)
	var moved := []
	for m in Run.installed:
		var now := [m.scrap_value, Market.bid(n, m as ModuleData), Market.base_value(m as ModuleData)]
		if now != worth[m]:
			moved.append(m.name)
	h._ok("what is left is under AUGMENT's %d: no part augmented, no credit spent, no price moved %s"
			% [Science.AUGMENT_POINTS, moved],
		_augmented() == 0 and Run.credits == 200 and moved.is_empty())

	# The cheapest step first: FRAME's next is 10, the others' 4. (Two 2s pay the first 4 exactly
	# and a 4 the second: `Science.cheapest` pays low grades first and can overpay.)
	_empty_materials()
	Run.board_owned = PackedInt32Array([1, 0, 0])
	_give(&"elitaris_gaskets", 2)
	_give(&"scrap_optics", 2)
	var want := Policy.cheapest_step()
	p.research(n)
	h._ok("with 12 points it buys both 4s (the first branch %d), not FRAME's 10 (owned %s, %d points left)"
			% [want, Array(Run.board_owned), Science.hold_points()],
		want != 0 and Array(Run.board_owned) == [1, 1, 1] and Science.hold_points() == 4)

	# A finished board: the grade step, then one augment a visit, both in materials.
	_empty_materials()
	Run.board_owned = PackedInt32Array([3, 3, 3])
	var tier0 := Run.hull.tier
	var cost0 := Science.grade_cost()
	var k := cost0 / 4 + 1
	_give(&"elitaris_gaskets", k)
	var before := _augmented()
	p.lab(n)
	h._ok("a finished board's %d points take the hull a grade (%d to %d, cost %d); the %d left do not augment (%d to %d)"
			% [k * 4, tier0, Run.hull.tier, cost0, Science.hold_points(), before, _augmented()],
		cost0 > 0 and Run.hull.tier == tier0 + 1 and int(p.sci.grades) == 1 and _augmented() == before
		and Science.hold_points() == k * 4 - cost0 and Science.hold_points() < Science.AUGMENT_POINTS)
	_give(&"elitaris_gaskets", 1)
	p.lab(n)
	h._ok("then %d points: no grade (wants %d), one part augmented (%d), credits untouched (%d)"
			% [Science.hold_points() + Science.AUGMENT_POINTS, Science.grade_cost(), _augmented(), Run.credits],
		_augmented() == before + 1 and int(p.sci.augments) == 1 and int(p.sci.grades) == 1 and Run.credits == 200)
	_empty_materials()
	_give(&"relic", 1)
	var t1 := Run.hull.tier
	p.lab(n)
	h._ok("an artifact pays a whole grade step (%d to %d)" % [t1, Run.hull.tier],
		Run.hull.tier == t1 + 1 or t1 >= Science.GRADE_POINTS.size())

# ------------------------------------------------------------------ what the pilot keeps

func _keeps() -> void:
	print("=== MATERIALS KEPT FOR THE LAB ===")
	_start(777)
	var n := _station()
	if not h._ok("the run has a station", n != null):
		return
	Run.at = n.index
	_empty_materials()
	var p := Policy.new()
	var tier0 := Run.hull.tier
	Run.board_owned = PackedInt32Array([3, 3, 3])
	Run.hull.tier = Science.GRADE_POINTS.size()
	_give(&"elitaris_gaskets", 2)
	var c0 := Run.credits
	p.sell_hold(n)
	var done_sold := Science.hold_points() == 0 and Run.credits > c0
	Run.board_owned = PackedInt32Array([0, 0, 0])
	_give(&"elitaris_gaskets", 2)
	_give(&"coil_stock", 1)
	p.sell_hold(n)
	var kept := Science.hold_points()
	p.science = false
	p.sell_hold(n)
	Run.hull.tier = tier0
	h._ok("with nothing left to buy the pilot sells its materials (%s); with the board open it keeps them (%d points); science off sells all (%d left)"
			% [done_sold, kept, Science.hold_points()],
		done_sold and kept == 9 and Science.hold_points() == 0)

# ------------------------------------------------------------------ the cargo

func _worst_fitted() -> void:
	print("=== AN AUGMENTED PART STAYS ===")
	_start(777)
	var slot: ModuleData.Slot = ModuleData.Slot.WEAPON
	var found := false
	for m in Run.installed:
		var k := 0
		for x in Run.installed:
			if x.slot == m.slot:
				k += 1
		if k >= 2:
			slot = m.slot
			found = true
			break
	if not h._ok("the ship has a slot with two parts fitted", found):
		return
	var cheap: ModuleData = Policy._worst_fitted(slot)
	cheap.augmented = true
	var then: ModuleData = Policy._worst_fitted(slot)
	h._ok("the cheapest part in the slot (%s) is the one a find replaces, until it is augmented (then %s)"
			% [cheap.name, then.name if then != null else "none"],
		then != null and then != cheap and not then.augmented)
	for x in Run.installed:
		if x.slot == cheap.slot:
			x.augmented = true
	var all_aug: ModuleData = Policy._worst_fitted(slot)
	h._ok("with every part in the slot augmented, the cheapest is still the one (%s)" % all_aug.name,
		all_aug == cheap)
	for x in Run.installed:
		x.augmented = false

# ------------------------------------------------------------- the dock's pull

## OPEN CALL 19: a person holding the points for a step steers for a dock. The
## same star scored twice from one pilot state, so the noise is equal and the
## gap is the rule's alone.
func _dock_pull() -> void:
	print("=== POINTS PULL TOWARD A DOCK ===")
	Run.science_off = false
	_start(777)
	var p := Policy.new()
	var here := Run.node_at()
	var dock: MapGen.MapNode = null
	var star: MapGen.MapNode = null
	for raw in Run.map:
		var t: MapGen.MapNode = raw
		if t == here:
			continue
		if t.type == MapGen.NodeType.STATION and dock == null:
			dock = t
		elif t.type == MapGen.NodeType.SYSTEM and star == null:
			star = t
	if dock == null or star == null:
		h._ok("seed 777 has a dock and a plain star to score (%s, %s)" % [dock, star], false)
		return
	var b := Policy.cheapest_step()
	var gaps := []
	for t in [dock, star]:
		var st := p.pilot.state
		_empty_materials()
		var bare := p.human_score(here, t)
		p.pilot.state = st
		_give(&"elitaris_gaskets", 1)
		var held := p.human_score(here, t)
		p.pilot.state = st
		gaps.append(snappedf(held - bare, 0.01))
	_empty_materials()
	h._ok("points for a step (%d) add 6 to a dock and nothing to a star (%s)" % [Run.step_cost(b), gaps],
		gaps == [6.0, 0.0])

# ---------------------------------------------------------------- STRIP's guard

## S5's reactor guard asked of `Run.power_cap()`, with SPARE CELLS owned.
func _strip_spare_cells() -> void:
	print("=== STRIP WITH SPARE CELLS ===")
	_start(777)
	var lab := _station()
	if not h._ok("the run has a station", lab != null):
		return
	var m: ModuleData = Run.installed[0]
	var keep := m.affixes
	var bus := _affix("Bus-Fed")
	m.affixes = [bus] as Array[AffixData]
	_give(&"elitaris_gaskets", 2)
	var hull_reactor := Run.hull.reactor
	# Squeeze the reactor so the fitted parts need Bus-Fed's level: without it
	# the cap is 1 to 3 cells short, which SPARE CELLS' 3 covers.
	Run.hull.reactor -= Run.reactor_level() - int(ceil(float(Run.power_draw()) / Run.CELLS_PER_LEVEL))
	var bare := Science.can_strip(m, bus, lab)
	Run.routines_granted = [&"spare_cells"] as Array[StringName]
	var spare := Science.can_strip(m, bus, lab)
	var line := Science.strip(m, bus, lab)
	h._ok("Bus-Fed the reactor needs: refused bare (%s), off with SPARE CELLS owned (%s), and the ship still powers (draw %d, cap %d)"
			% [bare, spare, Run.power_draw(), Run.power_cap()],
		not bare and spare and line != "" and m.affixes.is_empty()
		and Run.power_draw() <= Run.power_cap())
	Run.routines_granted = [] as Array[StringName]
	Run.hull.reactor = hull_reactor
	m.affixes = keep
	Sig.ship_changed.emit()

# ----------------------------------------------------------------------- the runs

## Seeded runs played at most, looking for one that lives to buy a step.
const MAX_RUNS := 15

func _runs() -> void:
	print("=== FIVE RUNS ===")
	Run.science_off = false
	var sim := HeadlessSim.new()
	sim.science_mode = &"on"
	sim.apply_science()
	sim.policy.fight_cb = sim._option_fight
	sim.seed_base = h.seed_run(777)
	# Five runs, then on until one buys a step: a step needs a run that lives to a dock with the
	# points, which one seed in five did, so any loot change reshuffled it away (Dec 3).
	var hauls := 0
	var steps := 0
	var played := 0
	while played < MAX_RUNS and (played < 5 or steps == 0):
		var i := played
		sim._play_one(&"graevor", -1, i)
		print("  seed %d: hauls %d (%d points), steps %d, readings %d, jumps %d, %s" % [
			sim.seed_base + i, sim.sc_hauls[i], sim.sc_haul_points[i], sim.sc_steps[i], sim.sc_met[i], Run.jumps,
			"won" if Run.won else Run.death_reason.substr(0, 30)])
		hauls += int(sim.sc_hauls[i])
		steps += int(sim.sc_steps[i])
		played += 1
	h._ok("seeded runs win materials (%d) and buy steps (%d, in %d runs of at most %d)"
		% [hauls, steps, played, MAX_RUNS], hauls > 0 and steps >= 1)
	var lines := sim.science_lines()
	var heads := []
	for l in lines:
		heads.append(l.substr(0, l.find(" ")))
	h._ok("the report's lines are there (%s)" % [heads],
		heads == ["science:", "science:", "routines:", "grades:", "augments:", "strand:", "credits:"]
		and lines[0].begins_with("science: hauls ") and not lines[0].begins_with("science: hauls 0.0 a run"))
	for l in lines:
		print("  | " + l)
