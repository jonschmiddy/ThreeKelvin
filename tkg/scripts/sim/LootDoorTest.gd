extends Node

## SECTOR LOOT AT ONE FIXED SPOT (Jon, Dec 8, pick C): the door at LOCAL's bottom middle whenever the
## system has loose things, twice a tag's size; hidden with none, in the salvage view, a fight, an
## open event and your ship open; nothing else on it; lit by the stall cue.
##   tools/dev/godot.sh --headless --fixed-fps 60 --path tkg -- sheet=LootDoorTest [shots=<dir>]
## Why: docs/why/LootDoorTest.md#test-purpose

var h := Harness.new()
var _tree: SceneTree
var _shots := ""


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await Harness.frames(_tree, 2)
	_shots = Harness.arg("shots", "")
	Hints.forced = true
	Hints.set_tutorial(true)
	Hints.reset()
	await _medium()
	await _heavy()
	await _cue()
	Hints.reset()
	Hints.forced = false
	h.verdict("lootdoortest")
	_tree.quit(h.code())


# ------------------------------------------------------------------ the door

## A medium: no door with nothing loose; a jettisoned part puts it up at the bottom middle, big,
## counting it; its press opens the pile, which hides it; a wreck's leftovers count too.
func _medium() -> void:
	print("  [MEDIUM]")
	Rng.forced = 4242
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var n := _system()
	if not _ok("a system to stand in", n != null):
		return
	var sc := await _local(n)
	_ok("nothing loose: no door (%s)" % LootDoor.rect_on(sc), not LootDoor.rect_on(sc).has_area()
		and LocalTag.word_on(sc, "SectorLoot") == null)
	# A JETTISONED PART: out of the hold into the system's pile
	var m := DB.modules.values().filter(func(x: ModuleData) -> bool: return not x.starter_only)[0] as ModuleData
	var item := m.duplicate(true) as ModuleData
	_ok("a part in the hold", Run.place_in_hold(item))
	_ok("a part jettisoned from the hold", Run.jettison(item))
	sc = await _local(n)
	var door := LocalTag.word_on(sc, "SectorLoot")
	await _at_spot(sc, door, "a jettisoned part", "SECTOR LOOT · 1")
	await _clear(sc, "a jettisoned part")
	await _shot("a_jettisoned_part")
	# ITS PRESS OPENS THE PILE, and the door sits the view out
	door.pressed.emit()
	await Harness.frames(_tree, 20)
	var tv: TransferView = sc._transfer
	_ok("its press opens the system's pile", tv != null and tv._title.text == "SECTOR LOOT")
	_ok("the pile open: the door is hidden", not LootDoor.rect_on(sc).has_area())
	if tv != null:
		tv._done.pressed.emit()
		for i in 120:
			await _tree.process_frame
			if sc._transfer == null:
				break
	await Harness.frames(_tree, 6)
	_ok("shut: the door is back", LootDoor.rect_on(sc).has_area())
	# A WRECK'S LEFTOVERS: an opened wreck with three things left counts in the pile
	var wreck := Run.new_wreck(n, DB.enemies[&"cutter"])
	for k in 3:
		wreck.items.append(CreditChit.of(10 + k))
	wreck.opened = true
	sc = await _local(n)
	door = LocalTag.word_on(sc, "SectorLoot")
	await _at_spot(sc, door, "a wreck's leftovers", "SECTOR LOOT · 4")
	await _clear(sc, "a wreck's leftovers")
	await _shot("b_wreck_leftovers")
	await _hidden_when(sc, n)
	# EMPTIED: no door
	wreck.items.clear()
	Run.sector_jetsam(n, false).items.clear()
	sc = await _local(n)
	_ok("everything taken: no door", not LootDoor.rect_on(sc).has_area())


## A heavy with its danger tags, the hold's tag and a put-off event's tag: none on the door.
func _heavy() -> void:
	print("  [HEAVY]")
	Rng.forced = 4242
	Run.start_new_run(&"orvaken", int(HullData.Weight.HEAVY))
	var n := _system()
	if n == null:
		return
	Run.sector_jetsam(n, true).items.append(CreditChit.of(25))
	Run.fuel = 3
	Run.hp = maxi(1, Run.max_hp() / 5)
	Sig.resources_changed.emit()
	var sc := await _local(n)
	var door := LocalTag.word_on(sc, "SectorLoot")
	await _at_spot(sc, door, "a heavy, both danger tags up", "SECTOR LOOT · 1")
	var ch := sc._events.ship_choices()
	_ok("a heavy: both danger tags are up (%s)" % [ch != null and ch.tag_named("FuelLow") != null],
		ch != null and ch.tag_named("FuelLow") != null and ch.tag_named("HullLow") != null)
	await _clear(sc, "a heavy, both danger tags up")
	await _shot("c_heavy_danger_tags")
	Run.fuel = Run.fuel_cap()
	Run.hp = Run.max_hp()
	Sig.resources_changed.emit()


## The stall cue: a part to fit lights first; then 6 s idle on LOCAL with loose things, the door lit
## in the cue look; its press is done and puts it out. (HintTest steps the rule itself; this lights it on the real clock.)
func _cue() -> void:
	print("  [CUE]")
	Rng.forced = 4242
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var n := _system()
	if n == null:
		return
	Run.sector_jetsam(n, true).items.append(CreditChit.of(40))
	Hints.reset()
	# A PART TO FIT OUTRANKS IT: STORAGE: FIT THE NEW PART lights first, the door stays dark
	var gun: ModuleData = null
	for x in Run.installed:
		if x.slot == ModuleData.Slot.WEAPON:
			gun = x
	if gun != null:
		Run.uninstall_module(gun)
	var sc := await _local(n)
	var first: StringName = &""
	for i in 60 * 9:
		await _tree.process_frame
		if Hints.lit() != &"":
			first = Hints.lit()
			break
	_ok("a part to fit and loose things: STORAGE: FIT THE NEW PART lights, not the door (%s)" % first,
		gun != null and first == &"hold")
	if gun != null:
		Run.install_module(gun)
	sc = await _local(n)
	var lit := false
	for i in 60 * 9:
		await _tree.process_frame
		if Hints.lit() == &"loot":
			lit = true
			break
	_ok("6 s on LOCAL, loose things: SECTOR LOOT's door is lit (%s)" % Hints.lit(), lit)
	# (the still at the breath's peak)
	for i in 120:
		await _tree.process_frame
		if Hints._mark != null and Hints._mark.level > 0.95:
			break
	await _shot("d_cue_lit")
	var door := LocalTag.word_on(sc, "SectorLoot")
	if door != null:
		door.pressed.emit()
	await Harness.frames(_tree, 10)
	_ok("its press: out (%s)" % Hints.lit(), Hints.lit() == &"")
	if sc._transfer != null:
		sc._transfer._done.pressed.emit()
		await Harness.frames(_tree, 60)


# ------------------------------------------------------------------ checks

## The door shown, big, at the bottom middle, saying `verb`.
func _at_spot(sc: SectorScreen, door: ShipChoices.Tag, why: String, verb: String) -> void:
	await Harness.frames(_tree, 4)
	if not _ok("%s: the door is up (%s)" % [why, door.verb if door != null else "none"], door != null and door.verb == verb):
		return
	var r := door.get_global_rect()
	var room := sc.get_global_rect()
	var small := door.want() / 2.0
	_ok("%s: at the bottom middle (%s in %s)" % [why, r, room],
		absf(r.get_center().x - room.get_center().x) <= 1.0 and is_equal_approx(r.end.y, room.end.y - LootDoor.FOOT))
	_ok("%s: twice a loot word's size on whole pixels (%s)" % [why, r.size],
		door.big and door.loot and r.size == small * 2.0 and r.size == r.size.round() and r.position == r.position.round())


## Nothing else on the door: your ship's tags, the event tag, the reward stack, LOCAL's tag; and
## A.S.H. keeps off it.
func _clear(sc: SectorScreen, why: String) -> void:
	await Harness.frames(_tree, 30)
	var d := LootDoor.rect_on(sc)
	var on: Array[Rect2] = []
	var ch := sc._events.ship_choices()
	if ch != null:
		for r: Rect2 in ch.drawn_rects():
			if r.intersects(d):
				on.append(r)
	for c in sc.get_children():
		if c is LocalTag and (c as LocalTag).is_visible_in_tree() and (c as Control).get_global_rect().intersects(d):
			on.append((c as Control).get_global_rect())
	_ok("%s: nothing on the door (%s)" % [why, on if not on.is_empty() else "clear"], d.has_area() and on.is_empty())
	_ok("%s: A.S.H. keeps off it" % why, Ash.avoid_rects(sc).has(d))


## Hidden: an event open, a fight, your ship open.
func _hidden_when(sc: SectorScreen, n: MapGen.MapNode) -> void:
	var i := _plant_event(n)
	if i >= 0:
		sc._events.open(i)
		await Harness.frames(_tree, 30)
		_ok("an event open: the door is hidden", sc._events.page != &"" and not LootDoor.rect_on(sc).has_area())
		sc._events._drop()
		await Harness.frames(_tree, 10)
		_ok("the event gone: the door is back", LootDoor.rect_on(sc).has_area())
	var cut := sc.open_cutaway()
	for k in 120:
		await _tree.process_frame
		if cut != null and cut.t >= 0.98:
			break
	_ok("your ship open: the door is hidden", cut != null and not LootDoor.rect_on(sc).has_area())
	if cut != null:
		cut.close_now()
	await Harness.frames(_tree, 20)
	Router.start_combat(DB.enemies[&"cutter"], [], false, false)
	await Harness.frames(_tree, 20)
	var fs := Router.current as SectorScreen
	_ok("a fight: the door is hidden", fs != null and fs.fighting() and not LootDoor.rect_on(fs).has_area())
	if Router.combat != null:
		Router.combat.release()
	Router.combat = null


# ------------------------------------------------------------------ helpers

func _shot(nm: String) -> void:
	if _shots == "":
		return
	await Harness.frames(_tree, 2)
	DirAccess.make_dir_recursive_absolute(_shots)
	get_viewport().get_texture().get_image().save_png(_shots.path_join(nm + ".png"))


func _local(n: MapGen.MapNode) -> SectorScreen:
	LocalEventDrawer._auto[n.index] = LocalEventDrawer.visit_key(n)
	Router.show_local()
	await Harness.frames(_tree, 40)
	return Router.current as SectorScreen


func _system() -> MapGen.MapNode:
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type == MapGen.NodeType.SYSTEM and not m.cleared:
			Run.at = m.index
			m.visited = true
			SectorScreen._approached_at = m.index
			OptionTable.ensure(m)
			return m
	return null


func _plant_event(n: MapGen.MapNode) -> int:
	for o in OptionTable.all():
		if (o.get("choices", []) as Array).size() >= 2 and not (o.get("tags", []) as Array).has(&"fight"):
			n.options.append(StringName(o.id))
			return n.options.size() - 1
	return -1
