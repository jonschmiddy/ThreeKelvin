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
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var n := _system()
	var cases: Dictionary = await OutcomeCheck.find_cases(n)
	for c in ["jon", "gain", "mix", "card", "nothing", "credits", "big", "reading"]:
		_ok("a real outcome for the case '%s' (%s)" % [c, cases.get(c, {}).get("sig", "none")], cases.has(c))
	Router.animate_in_harness = false
	for c in cases:
		await _looks(n, String(c), cases[c])
	if cases.has("reading"):
		await _bill_row(n, cases["reading"], "the sheet's row", {credits = 180, fuel = 40, heat = 2, hp = 30},
			{credits = 180, fuel = 38, heat = 2, hp = 30}, ["-2 FUEL"])
		# ALL FOUR AT THEIR WIDEST (DATA's fifth row left on Nov 28)
		await _bill_row(n, cases["reading"], "all four", {credits = 180, fuel = 40, heat = 2, hp = 40},
			{credits = 252, fuel = 38, heat = 5, hp = 12}, ["+72 CREDITS", "+3 HEAT", "-28 HULL", "-2 FUEL"])
		await _haul_box(n, cases["reading"])
	_named(n)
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


## A DESK'S HAUL IN THE BOX (Jon, Nov 28: "why is there a ghost of the box of the platinum ore
## floating outside the box?"): one picture of the haul once the box has settled, the box apart from
## everything, and its container centred on its rows. Why: docs/why/ShipTagArt.md#the-desk-tag-and-the-result-box
func _haul_box(n: MapGen.MapNode, f: Dictionary) -> void:
	OutcomeCheck.reset(n, StringName(f.id), int(f.seed))
	n.visited = true
	SectorScreen._approached_at = n.index
	LocalEventDrawer.request(n.index, 0)
	Router.show_local()
	var d: LocalEventDrawer = null
	for i in 240:
		await _tree.process_frame
		var lo := Router.current as SectorScreen
		d = lo.get("_events") if lo != null else null
		if d != null and d.page == &"event" and not ZoomLadder.busy():
			break
	if not _ok("the haul's reading is up", d != null and d.page == &"event"):
		return
	var site := StringName(OptionTable.by_id(n.options[0]).get("site", &""))
	var r: Dictionary = await OptionResolve.take(n, 0, 0, func() -> Dictionary: return ScienceHaul.pay(2, site, n, 0))
	d.show_taken(r, 0)
	await _settled(d)
	var ship: ShipChoices = d._ship
	# (Jon, Nov 29: nothing flies; the box's one picture from the first frame it shows, every frame)
	var most := 0
	var least := 9
	for i in 90:
		await _tree.process_frame
		if ship.result_box() != null:
			most = maxi(most, ship.hauls_drawn())
			least = mini(least, ship.hauls_drawn())
	var box := ship.result_box()
	var bad := OutcomeCheck.boxes(d)
	var centred := false
	if box != null:
		var cell := ShipTagArt.icon_at(box.size)
		var rows: Array = (box as ShipChoices.Tag).rows
		var top := ShipTagArt.row_y(box.size, rows.size(), 0)
		var block := rows.size() * ShipTagArt.LINE
		centred = absf((cell.y + MaterialArt.H * 0.5) - (top + block * 0.5)) <= 1.0 and cell.x == ShipTagArt.PAD
	_ok("the haul's box holds exactly one picture of it every frame, nothing flying (%d to %d), apart from everything (%s), its icon centred on its rows" % [least, most, ", ".join(bad)],
		box != null and most == 1 and least == 1 and bad.is_empty() and centred)
	d._drop()
	await _tree.process_frame


## Until the result's words are on your ship and laid out (a ship at rest), or two seconds.
func _settled(d: LocalEventDrawer) -> void:
	for i in 120:
		await _tree.process_frame
		if d._ship != null and d._ship.showing and d._ship.result_box() != null:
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


## A made-up bill on a real result (Jon's 2A, Nov 4; DATA's fifth stat gone Nov 28): the stack reads `rows`,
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
		_ok("%s: the map's card keeps \"%s\"" % [what, line], line == "FUEL -2")
	d._drop()
	await _tree.process_frame


## WHAT THE LINE NAMES, PAID (Dec 17, the reward review): six outcomes land on the pile exactly what
## their line names; the_sorting its film and one case of supplies (an event roll beside it).
## Why: docs/why/OptionTable.md#two-named-materials
const NAMED_CASES := [
	[&"the_wrong_writ", 1, "effect", ["RATION BRICKS"]],
	[&"the_tow_cable", 0, "met", ["SPINE SECTION"]],
	[&"the_tow_cable", 0, "clean", ["SPINE SECTION"]],
	[&"the_grazing", 0, "met", ["HIDE SCRAP", "SHED PLATE"]],
	[&"in_the_wake", 0, "met", ["HIDE SCRAP", "SPINE SECTION"]],
	[&"the_sorting", 1, "effect", ["SURVEY FILM", "event"]],
]


func _named(n: MapGen.MapNode) -> void:
	Run.at = n.index
	for c: Array in NAMED_CASES:
		var o := OptionTable.by_id(c[0])
		var res: Dictionary = (((o.choices as Array)[c[1]] as Dictionary)[c[2]] as Callable).call()
		var was := OptionResolve.pile_now(n)
		OptionTable.pay(res, n, c[0])
		var want: Array = (c[3] as Array).duplicate()
		var got: Array[String] = []
		var extra := 0
		for it in Run.sector_jetsam(n).items:
			if was.has(it) or not it is MaterialData:
				continue
			var m := it as MaterialData
			got.append(m.name)
			# ("event" stands for one rolled event row: the line says "a case of supplies")
			if want.has(m.name):
				want.erase(m.name)
			elif want.has("event") and m.source == &"event" and not MaterialTable.by_id(m.id).get("named", false):
				want.erase("event")
			else:
				extra += 1
		_ok("%s %s pays what its line names: %s" % [c[0], c[2], ", ".join(got)], want.is_empty() and extra == 0)


func _system() -> MapGen.MapNode:
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type == MapGen.NodeType.SYSTEM:
			OptionTable.ensure(m)
			Run.at = m.index
			return m
	return null
