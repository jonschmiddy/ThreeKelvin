extends Node

## Scrap as piles in the hold (Jon, Dec 2): the start, top-up order, merges, overflow to SECTOR
## LOOT, fight scrap landing after the fight, spend order, the hold rows, the save (VERSION 48)
## with old purses made into piles, and no SCRAP on the HUD. Used runs, not empty ones.
## Why: docs/why/ScrapPile.md#scrap-piles

var h := Harness.new()
var _tree: SceneTree


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await Harness.frames(_tree, 2)
	SaveGame.clear()
	h.seed_run(4646)
	_starts()
	_hold_rows()
	_top_up()
	_overflow()
	_fight()
	_spend()
	_merges()
	_drops()
	_round_trip()
	_old_saves()
	_shrunk_hold()
	_damaged()
	await _hud()
	SaveGame.clear()
	h.verdict("scraptest")
	_tree.quit(h.code())


## A run a few jumps in, with money moved and no pile, so a field the save forgot cannot pass
## as a default.
func _used(manufacturer: StringName, w: int = int(HullData.Weight.MEDIUM)) -> void:
	Run.start_new_run(manufacturer, w)
	for i in 3:
		for n in Run.in_range():
			if Run.can_jump_to(n):
				Run.jump_to(n.index)
				break
	Run.add_credits(29)
	Run.hp = maxi(1, Run.hp - 7)
	for p in Run.piles():
		Run.take_from_hold(p)


## One-cell crates until `left` cells are free.
func _fill(left: int) -> void:
	while Run.cargo_slots() - Run.cargo_used() > left:
		if not Run.place_in_hold(MaterialData.of(MaterialTable.by_id(&"coil_stock"))):
			break


func _amounts() -> String:
	return str(Run.piles().map(func(p: ScrapPile) -> String: return "%s%d" % ["B" if p.is_big() else "s", p.amount]))


func _floor_scrap() -> int:
	var pile := Run.sector_jetsam(Run.node_at(), false)
	var n := 0
	if pile != null:
		for it in pile.items:
			if it is ScrapPile:
				n += (it as ScrapPile).amount
	return n


func _starts() -> void:
	print("a new run's scrap")
	for m in [&"korvan", &"solari", &"calyx"]:
		Run.start_new_run(m, int(HullData.Weight.MEDIUM))
		h._ok("%s starts with no pile" % m, Run.piles().is_empty() and Run.scrap_total() == 0)
	Run.start_new_run(&"probate", int(HullData.Weight.MEDIUM))
	var ps := Run.piles()
	h._ok("probate starts with one small pile of %d in the hold" % Run.START_SCRAP, ps.size() == 1
		and not ps[0].is_big() and ps[0].amount == Run.START_SCRAP and ps[0].hold_at.x >= 0)
	Run.add_scrap(40)
	Run.start_new_run(&"korvan", int(HullData.Weight.MEDIUM))
	h._ok("a new run after a used one starts clean", Run.piles().is_empty() and Run.scrap_owed == 0)


## Korvan and Solari one row fewer (Jon, Dec 2); Probate and the rest as before.
func _hold_rows() -> void:
	print("hold rows")
	var base := {0: Vector2i(4, 3), 1: Vector2i(5, 4), 2: Vector2i(6, 5)}
	for m: StringName in DB.MANUFACTURER_HULLS:
		var got: Array[String] = []
		var ok := true
		for w in [0, 1, 2]:
			var hull := DB.hull_for(m, w)
			var want: Vector2i = base[w] - (Vector2i(0, 1) if m in [&"korvan", &"solari"] else Vector2i.ZERO)
			got.append("%dx%d" % [hull.hold_grid.x, hull.hold_grid.y])
			ok = ok and hull.hold_grid == want and hull.cargo_slots == want.x * want.y
		h._ok("%s holds %s" % [m, " ".join(got)], ok)
	Run.start_new_run(&"korvan", int(HullData.Weight.LIGHT))
	h._ok("a light Korvan flies a 4x2 hold", Run.hold_grid() == Vector2i(4, 2))
	Run.fit_chassis(&"korvan", HullData.Weight.LIGHT, 3)
	h._ok("and an S-grade one too (grades do not move the hold)", Run.hold_grid() == Vector2i(4, 2))


func _top_up() -> void:
	print("new scrap tops up the piles first")
	_used(&"probate")
	Run.place_in_hold(ScrapPile.of(4))
	Run.place_in_hold(ScrapPile.of(20, true))
	Run.place_in_hold(ScrapPile.of(9))
	var cells := Run.cargo_used()
	Run.add_scrap(35)
	h._ok("35 fills the big pile to 50 first, then the first small to 9 (%s)" % _amounts(),
		_amounts() == str(["s9", "s9", "B50"]) and Run.cargo_used() == cells)
	Run.add_scrap(4)
	h._ok("4 tops both smalls to 10, then starts a new small pile of 2 (%s)" % _amounts(),
		_amounts() == str(["s10", "s10", "s2", "B50"]) and Run.cargo_used() == cells + 1)
	Run.add_scrap(25)
	h._ok("25 more: the 2 to 10, then new small piles of 10 and 7 (%s)" % _amounts(),
		_amounts() == str(["s10", "s10", "s10", "s10", "s7", "B50"]))
	h._ok("the total is every pile (%d)" % Run.scrap_total(), Run.scrap_total() == 97)
	h._ok("the ledger carries the total, so an event's change is measured",
		int(Run.ledger().get("scrap", -1)) == 97)


func _overflow() -> void:
	print("no room: SECTOR LOOT")
	_used(&"korvan")
	_fill(1)
	Run.add_scrap(6)
	h._ok("one free cell: a new pile of 6 takes it", Run.scrap_total() == 6 and _floor_scrap() == 0)
	Run.add_scrap(27)
	h._ok("27 more: 4 tops the pile up, 23 go to SECTOR LOOT (%d)" % _floor_scrap(),
		Run.scrap_total() == 10 and _floor_scrap() == 23)
	var on_floor := Run.sector_jetsam(Run.node_at(), false).items.filter(
		func(it: HoldItem) -> bool: return it is ScrapPile)
	h._ok("as small piles (%d of them), never more than 10 each" % on_floor.size(), on_floor.size() == 3
		and on_floor.all(func(p: ScrapPile) -> bool: return p.amount <= ScrapPile.SMALL_CAP and not p.is_big()))
	h._ok("SECTOR LOOT shows them", Run.sector_loot(Run.node_at()) != null)
	var loot: ScrapPile = on_floor[0]
	h._ok("a full hold with full piles has no room for a floor pile", not Run.has_room_for(loot))
	Run.spend_scrap(4)
	var three := ScrapPile.of(3)
	h._ok("with 4 room in the piles a pile of 3 fits", Run.has_room_for(three))
	h._ok("and stowing it pours it in, no cell taken", Run.stow(three) and three.amount == 0
		and not Run.cargo.has(three) and Run.scrap_total() == 9)


func _fight() -> void:
	print("fight scrap lands after the fight")
	_used(&"probate")
	Run.place_in_hold(ScrapPile.of(5))
	var c := Combat.new()
	Router.combat = c
	Run.add_scrap(3)
	Run.add_scrap(8)
	h._ok("in a fight it counts up and stays out of the hold (owed %d)" % Run.scrap_owed,
		Run.scrap_owed == 11 and _amounts() == str(["s5"]) and Run.scrap_total() == 16)
	Run.add_scrap(-2)
	h._ok("a spend in the fight takes the fight's winnings first", Run.scrap_owed == 9
		and _amounts() == str(["s5"]))
	c._finish(&"fled", "")
	h._ok("it lands when the fight ends: tops up, then a new pile (%s)" % _amounts(),
		Run.scrap_owed == 0 and _amounts() == str(["s10", "s4"]))
	Router.combat = null


func _spend() -> void:
	print("spending: small piles before big")
	_used(&"probate")
	Run.place_in_hold(ScrapPile.of(30, true))
	Run.place_in_hold(ScrapPile.of(6))
	Run.place_in_hold(ScrapPile.of(9))
	h._ok("more than aboard is refused, nothing taken", not Run.spend_scrap(46) and Run.scrap_total() == 45)
	h._ok("17: both small piles gone, 2 off the big",
		Run.spend_scrap(17) and _amounts() == str(["B28"]))
	Run.add_scrap(-40)
	h._ok("an overspend through add_scrap floors at 0", Run.scrap_total() == 0 and Run.piles().is_empty())


func _merges() -> void:
	print("a pile dropped on a pile")
	_used(&"probate")
	var a := ScrapPile.of(4)
	var b := ScrapPile.of(5)
	Run.place_in_hold(a, Vector2i(0, 0))
	Run.place_in_hold(b, Vector2i(3, 3))
	h._ok("small 4 on small 5: one small 9, the 4 gone", Run.merge_piles(a, b) and b.amount == 9
		and not Run.cargo.has(a) and not b.is_big())
	var c := ScrapPile.of(7)
	Run.place_in_hold(c, Vector2i(0, 0))
	h._ok("small 7 on small 9 with room: one big 16 on a 2x2 holding the target's cell",
		Run.merge_piles(c, b) and b.is_big() and b.amount == 16 and not Run.cargo.has(c)
		and HoldPacking.cells_of(b, b.hold_at).has(Vector2i(3, 3)))
	_used(&"probate")
	var d := ScrapPile.of(7)
	var e := ScrapPile.of(6)
	Run.place_in_hold(e, Vector2i(0, 0))
	Run.place_in_hold(d, Vector2i(4, 3))
	_fill(0)
	h._ok("no 2x2 for a big pile: the target tops up to 10, the 3 left stay put",
		Run.merge_box(d, e) == -Vector2i.ONE and Run.merge_piles(d, e) and e.amount == 10 and d.amount == 3
		and d.hold_at == Vector2i(4, 3))
	h._ok("a full small on a full small with no 2x2 is refused", Run.merge_refusal(d, e) == &"full"
		and not Run.merge_piles(d, e) and e.amount == 10 and d.amount == 3)
	_used(&"probate")
	var big := ScrapPile.of(45, true)
	var s := ScrapPile.of(8)
	Run.place_in_hold(big)
	Run.place_in_hold(s)
	h._ok("small 8 on big 45: the big to 50, the 3 left in the small", Run.merge_piles(s, big)
		and big.amount == 50 and s.amount == 3 and Run.cargo.has(s))
	h._ok("onto a full big pile: refused", Run.merge_refusal(s, big) == &"full")
	h._ok("big on small pours into the small, up to 10", Run.merge_piles(big, s) and s.amount == 10
		and big.amount == 43)
	h._ok("a pile on itself is no merge", Run.merge_refusal(s, s) != &"")
	h._ok("merging moved no scrap in or out (53)", Run.scrap_total() == 53)


## Through a real hold grid, as a drag lets go: the drop lights the pile and merges it.
func _drops() -> void:
	print("the hold grid's drop")
	_used(&"probate")
	var a := ScrapPile.of(3)
	var b := ScrapPile.of(4)
	Run.place_in_hold(a, Vector2i(0, 0))
	Run.place_in_hold(b, Vector2i(2, 1))
	var g := HoldGrid.new()
	add_child(g)
	g.refresh()
	var said: Array = []
	g.dropped.connect(func(pl: Dictionary, at: Vector2i) -> void: said.append([pl.module, at]))
	var over := Vector2(2.5, 1.5) * float(HoldGrid.CELL)
	var data := {module = a, origin = &"cargo"}
	h._ok("a pile carried over a pile can drop there", g._can_drop_data(over, data))
	h._ok("it lights the target's cell", g._beam.keys() == [Vector2i(2, 1)])
	g._drop_data(over, data)
	h._ok("the drop merges (7) and says so as the target dropped where it lies", b.amount == 7
		and not Run.cargo.has(a) and said.size() == 1 and said[0][0] == b and said[0][1] == Vector2i(2, 1))
	var crate := MaterialData.of(MaterialTable.by_id(&"coil_stock"))
	Run.place_in_hold(crate, Vector2i(0, 0))
	h._ok("a crate over a pile is not a merge", g.pile_under(crate, over) == null)
	var full := ScrapPile.of(10)
	b.amount = 10
	Run.place_in_hold(full, Vector2i(4, 3))
	_fill(0)
	g.refresh()
	h._ok("a full pile over a full pile with no room: refused there",
		not g._can_drop_data(over, {module = full, origin = &"cargo"}))
	g.queue_free()


func _round_trip() -> void:
	print("the save, VERSION %d" % SaveGame.VERSION)
	h._ok("piles are in the save (VERSION 48 on)", SaveGame.VERSION >= 48)
	_used(&"probate")
	Run.place_in_hold(ScrapPile.of(7))
	Run.place_in_hold(ScrapPile.of(33, true))
	var want := _amounts()
	var cells := str(Run.piles().map(func(p: ScrapPile) -> Vector2i: return p.hold_at))
	SaveGame.save()
	var on_disk := SaveGame._read()
	h._ok("the file has no purse keys", not on_disk.has("scrap") and not on_disk.has("scrap_seen"))
	for p in Run.piles():
		Run.take_from_hold(p)
	var loaded := SaveGame.load_into_run()
	h._ok("the piles load back as %s, in their cells" % want, loaded and _amounts() == want
		and str(Run.piles().map(func(p: ScrapPile) -> Vector2i: return p.hold_at)) == cells)
	Run.sector_jetsam(Run.node_at()).items.append(ScrapPile.of(9))
	SaveGame.save()
	Run.sector_jetsam(Run.node_at()).items.clear()
	h._ok("and one in SECTOR LOOT (9)", SaveGame.load_into_run() and _floor_scrap() == 9)


## A 46 or 47 save's purse becomes piles, big while a 2x2 fits; an older one gets its hull's start.
func _old_saves() -> void:
	print("purses from before piles")
	for row in [[47, &"probate", 73, ["B50", "B23"]], [46, &"korvan", 12, ["B12"]], [47, &"probate", 7, ["s7"]],
			[47, &"korvan", 0, []], [45, &"probate", 99, ["s10"]], [SaveGame.OLDEST_READ, &"korvan", 40, []]]:
		_used(row[1])
		SaveGame.save()
		var d := SaveGame._read()
		d["version"] = row[0]
		d["scrap"] = row[2]
		d["scrap_seen"] = true
		_write(d)
		var loaded := SaveGame.load_into_run()
		h._ok("a %d save on %s with scrap %d loads as %s (%s)" % [row[0], row[1], row[2], str(row[3]), _amounts()],
			loaded and _amounts() == str(row[3]))
	_used(&"probate")
	_fill(3)
	SaveGame.save()
	var d2 := SaveGame._read()
	d2["version"] = 47
	d2["scrap"] = 64
	_write(d2)
	var ok := SaveGame.load_into_run()
	var padded := 0
	for it in Run.pad:
		if it is ScrapPile:
			padded += (it as ScrapPile).amount
	h._ok("64 into 3 free cells: 30 in three small piles, 34 on the pad (%d), none lost" % padded,
		ok and Run.scrap_total() == 30 and padded == 34)
	Run.pad.clear()


## A Korvan saved with the old, bigger hold: what no longer fits goes on the pad, not overboard.
func _shrunk_hold() -> void:
	print("an old save's bigger hold")
	_used(&"korvan", int(HullData.Weight.LIGHT))
	Run.hull.hold_grid = Vector2i(4, 3)
	_fill(0)
	var count := Run.cargo.size()
	SaveGame.save()
	var d := SaveGame._read()
	d["version"] = 47
	d["scrap"] = 0
	_write(d)
	var ok := SaveGame.load_into_run()
	h._ok("%d crates in the old 4x3 load as %d in the 4x2 and %d on the pad, none lost"
		% [count, Run.cargo.size(), Run.pad.size()], ok and Run.hold_grid() == Vector2i(4, 2)
		and Run.cargo.size() == 8 and Run.pad.size() == count - 8)
	Run.pad.clear()


func _damaged() -> void:
	print("damaged piles")
	for bad: Variant in [[5], -12]:
		_used(&"probate")
		Run.place_in_hold(ScrapPile.of(5))
		SaveGame.save()
		var d := SaveGame._read()
		for row in (d["cargo"] as Array):
			if String((row as Dictionary).get("kind", "")) == "scrap":
				row["amount"] = bad
		_write(d)
		var loaded := SaveGame.load_into_run()
		if typeof(bad) == TYPE_ARRAY:
			h._ok("a pile whose amount is a list is refused whole", not loaded)
		else:
			h._ok("a pile of less than 1 is dropped, not drawn as 0", loaded and Run.piles().is_empty())


## No SCRAP on the bar now: the piles show their own count.
func _hud() -> void:
	print("the HUD")
	SaveGame.clear()
	_used(&"probate")
	Run.place_in_hold(ScrapPile.of(6))
	Router.show_local()
	await Harness.frames(_tree, 40)
	var hud: HudBar = Router.hud
	if not h._ok("the HUD is up", hud != null and hud.is_visible_in_tree()):
		return
	hud.refresh()
	await Harness.frames(_tree, 2)
	h._ok("the bar has no SCRAP readout", hud.stat_nodes("scrap").is_empty() and not _has_label(hud, "SCRAP"))
	var icon := ItemIcon.make(Run.piles()[0], &"cargo")
	h._ok("a pile's icon is a ScrapIcon and its tip says its count and cap first", icon is ScrapIcon
		and icon.tooltip_text.begins_with("SCRAP 6 / %d" % ScrapPile.SMALL_CAP))
	var want_small := "SCRAP 7 / %d
A small bin of scrap.
Probate ships patch their hull with scrap. The max stack size is %d." % [ScrapPile.SMALL_CAP, ScrapPile.SMALL_CAP]
	var want_big := "SCRAP 35 / %d
A large bin of scrap.
Probate ships patch their hull with scrap. The max stack size is %d." % [ScrapPile.BIG_CAP, ScrapPile.BIG_CAP]
	h._ok("Jon's words, small and big (Dec 2)", ScrapIcon.tip_text(ScrapPile.of(7)) == Widgets.tip(want_small)
		and ScrapIcon.tip_text(ScrapPile.of(35, true)) == Widgets.tip(want_big))
	var card := MaterialIcon.tip_for(ScrapPile.of(7)) as Label
	h._ok("the cutaway's card says the same", card != null and card.text == ScrapIcon.tip_text(ScrapPile.of(7)))
	card.free()
	icon.free()
	_totes()


## The tote's fill stage by count, every picture on disk, and no count on a preview's small cells.
func _totes() -> void:
	print("the totes")
	var got: Array[String] = []
	for row in [[1, false, 5], [5, false, 5], [6, false, 10], [10, false, 10],
			[11, true, 20], [20, true, 20], [34, true, 20], [35, true, 35], [49, true, 35], [50, true, 50]]:
		got.append("%d%s>%d" % [row[0], "B" if row[1] else "s", ScrapIcon.stage(row[0], row[1])])
		h._ok("%d in a %s tote shows the %d picture" % [row[0], "big" if row[1] else "small", row[2]],
			ScrapIcon.stage(row[0], row[1]) == row[2])
	for n in [5, 10]:
		var t := ScrapIcon.tote(n, false)
		h._ok("small %d is on disk, 40x40" % n, t != null and t.get_size() == Vector2(40, 40))
	for n in [20, 35, 50]:
		var t := ScrapIcon.tote(n, true)
		h._ok("big %d is on disk, 80x80" % n, t != null and t.get_size() == Vector2(80, 80))
	var icon := ItemIcon.make(ScrapPile.of(10), &"cargo") as ScrapIcon
	add_child(icon)
	icon.size = Vector2(40, 40)
	h._ok("at a 40 px cell the count is drawn", icon.shows_count())
	icon.size = Vector2(16, 16)
	h._ok("at a 16 px preview cell only the tote", not icon.shows_count())
	var f := UITheme.pixel_font()
	h._ok("a bold \"10\" (1 px wider) fits the small tote's panel (%d px)" % int(f.get_string_size("10", HORIZONTAL_ALIGNMENT_LEFT, -1, ScrapIcon.SMALL_FS).x + 1.0),
		f.get_string_size("10", HORIZONTAL_ALIGNMENT_LEFT, -1, ScrapIcon.SMALL_FS).x + 1.0 <= 24.0)
	h._ok("\"50\" fits the big tote's panel left of the stripes (%d px)" % int(f.get_string_size("50", HORIZONTAL_ALIGNMENT_LEFT, -1, ScrapIcon.BIG_FS).x),
		ScrapIcon.BIG_AT.x + f.get_string_size("50", HORIZONTAL_ALIGNMENT_LEFT, -1, ScrapIcon.BIG_FS).x * 0.5 <= 43.0)
	icon.queue_free()


func _has_label(n: Node, text: String) -> bool:
	if n is Label and (n as Label).text == text and (n as Label).is_visible_in_tree():
		return true
	for c in n.get_children():
		if _has_label(c, text):
			return true
	return false


func _write(d: Dictionary) -> void:
	var w := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	if w != null:
		w.store_string(JSON.stringify(d, "", true, true))
		w.close()
