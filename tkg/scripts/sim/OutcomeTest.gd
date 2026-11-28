extends Node

## Runs the real outcomes through LOCAL on your own ship: the reward stack over it says what moved.
## Why: docs/why/OutcomeTest.md#outcome-test

var _tree: SceneTree
var h := Harness.new()


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await _tree.process_frame
	LocalEventDrawer.quiet = true
	Rng.forced = 4242
	Run.start_new_run(&"korvan", int(HullData.Weight.MEDIUM))
	var n := _system()
	var cases: Dictionary = await OutcomeCheck.find_cases(n)
	for c in ["jon", "gain", "mix", "card", "nothing", "credits", "big", "data", "data_toll"]:
		_ok("a real outcome for the case '%s' (%s)" % [c, cases.get(c, {}).get("sig", "none")], cases.has(c))
	if cases.has("data_toll"):
		_ok("the toll reading moves three stats or more (%s)" % cases["data_toll"].sig,
			String(cases["data_toll"].sig).split(", ").size() >= 3)
	Router.animate_in_harness = false
	for c in cases:
		await _looks(n, String(c), cases[c])
	if cases.has("data"):
		await _bill_row(n, cases["data"], "the sheet's row", {credits = 180, fuel = 40, heat = 2, hp = 30, data = 16},
			{credits = 180, fuel = 38, heat = 2, hp = 30, data = 21}, ["-2 FUEL", "+5 DATA"])
		# ALL FIVE AT THEIR WIDEST (DATA made five stats possible in one result)
		await _bill_row(n, cases["data"], "all five", {credits = 180, fuel = 40, heat = 2, hp = 40, data = 16},
			{credits = 252, fuel = 38, heat = 5, hp = 12, data = 44}, ["+72 CREDITS", "+3 HEAT", "-28 HULL", "-2 FUEL", "+28 DATA"])
	LocalEventDrawer.quiet = false
	print("")
	h.verdict("outcometest")
	_tree.quit(h.code())


## Case f on the real LOCAL, its event up and its choice taken; the drawer.
func _take(n: MapGen.MapNode, f: Dictionary) -> Array:
	OutcomeCheck.reset(n, StringName(f.id), int(f.seed))
	n.visited = true
	SectorScreen._approached_at = n.index
	ParkedShips.spots.erase(n.index)
	LocalEventDrawer.request(n.index, 0)
	Router.show_local()
	var d: LocalEventDrawer = null
	for i in 240:
		await _tree.process_frame
		var lo := Router.current as SectorScreen
		d = lo.get("_events") if lo != null else null
		if d != null and d.page == &"event" and not ZoomLadder.busy():
			break
	if d == null or d.page != &"event":
		return [null, {}]
	for i in 10:
		if d.text != null and not d.text.done:
			d.text.skip()
		await _tree.process_frame
	Rng.event.seed = int(f.seed)
	Rng.loot.seed = int(f.seed) * 7 + 1
	Rng.world.seed = int(f.seed) * 13 + 5
	var before := OutcomeCheck.snapshot(n)
	var r: Dictionary = await d.choose(int(f.j))
	await _settled(d)
	return [d, OutcomeCheck.expect(n, before, r.get("res", {}))]


## Until the result's words are on your ship and laid out (a ship at rest), or two seconds.
func _settled(d: LocalEventDrawer) -> void:
	for i in 120:
		await _tree.process_frame
		if d._ship != null and d._ship.showing and not d._ship._rows.is_empty() and (d._ship._rows[0] as Array).size() >= 3:
			return
	await _tree.process_frame


func _looks(n: MapGen.MapNode, c: String, f: Dictionary) -> void:
	var got := await _take(n, f)
	var d: LocalEventDrawer = got[0]
	if not _ok("%s: the result is up" % c, d != null and d.page == &"result"):
		return
	var bad := OutcomeCheck.check(d, got[1])
	_ok("%s: the stack over your ship says what moved [%s] and keeps off itself%s" % [c,
		", ".join(OutcomeCheck.stack(d)), "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 4))], bad.is_empty())
	d._drop()
	await _tree.process_frame


## A made-up bill on a real result (Jon's 2A, Nov 4: DATA a fifth stat): the stack reads `rows`,
## in the bill's order, and the map's card keeps the same line.
## Why: docs/why/OutcomeTest.md#the-lab-sheets-row
func _bill_row(n: MapGen.MapNode, f: Dictionary, what: String, was: Dictionary, now: Dictionary, rows: Array) -> void:
	var got := await _take(n, f)
	var d: LocalEventDrawer = got[0]
	if not _ok("%s: the result is up" % what, d != null and d.page == &"result"):
		return
	d.out["bill"] = EncounterDrawer.bill_rows(was, now)
	d.out["got"] = []
	var stats := {}
	for k in OutcomeCheck.WORDS:
		stats[k] = [int(now[k]) - int(was[k]), int(was[k]), int(now[k])]
	var want := {stats = stats, gained = {}, lost = {}, kind = {}, frame = false, place = false}
	d._show_result()
	await _settled(d)
	var said := OutcomeCheck.stack(d)
	_ok("%s: the stack reads [%s]" % [what, ", ".join(said)], str(said) == str(rows))
	var bad := OutcomeCheck.check(d, want)
	_ok("%s: and keeps off itself%s" % [what, "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 4))], bad.is_empty())
	if what == "the sheet's row":
		var line := EncounterText.moved_line(d.out.bill)
		_ok("%s: the map's card keeps \"%s\"" % [what, line], line == "FUEL -2 · DATA +5")
	d._drop()
	await _tree.process_frame


func _system() -> MapGen.MapNode:
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type == MapGen.NodeType.SYSTEM:
			OptionTable.ensure(m)
			Run.at = m.index
			return m
	return null
