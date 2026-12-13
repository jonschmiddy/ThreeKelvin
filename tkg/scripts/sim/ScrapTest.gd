extends Node

## Scrap as piles in the hold (Jon, Dec 2): the start, top-up order, merges, overflow to SECTOR
## LOOT, fight scrap going into the hold as it is won (Dec 4), spend order, the hold rows, the save
## (VERSION 48) with old purses made into piles, and no SCRAP on the HUD. Then the fight side (Dec 3):
## Cut, the haul, Spend, the pile, a full hold (Dec 4), kill totes, a Cut's flat pay, foreign heat and
## the Exchange. Used runs, never empty ones. Why: docs/why/ScrapPile.md#scrap-piles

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
	print("\n=== the fight side (Dec 3) ===")
	_cuts()
	_not_cuts()
	_cut_more()
	_no_set_pay()
	_spending()
	_spend_up_to()
	_pile_cards()
	_full_hold()
	await _kill_totes()
	_foreign_heat()
	_exchange()
	_seven_parts()
	await _sounds()
	Router.combat = null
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
	for m in [&"graevor", &"pyrath", &"vitrene"]:
		Run.start_new_run(m, int(HullData.Weight.MEDIUM))
		h._ok("%s starts with no pile" % m, Run.piles().is_empty() and Run.scrap_total() == 0)
	Run.start_new_run(&"orvaken", int(HullData.Weight.MEDIUM))
	var ps := Run.piles()
	h._ok("orvaken starts with one small pile of %d in the hold" % Run.START_SCRAP, ps.size() == 1
		and not ps[0].is_big() and ps[0].amount == Run.START_SCRAP and ps[0].hold_at.x >= 0)
	Run.add_scrap(40)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	h._ok("a new run after a used one starts clean", Run.piles().is_empty() and Run.scrap_total() == 0)


## Graevor and Pyrath one row fewer (Jon, Dec 2); Orvaken and the rest as before.
func _hold_rows() -> void:
	print("hold rows")
	var base := {0: Vector2i(4, 3), 1: Vector2i(5, 4), 2: Vector2i(6, 5)}
	for m: StringName in DB.MANUFACTURER_HULLS:
		var got: Array[String] = []
		var ok := true
		for w in [0, 1, 2]:
			var hull := DB.hull_for(m, w)
			var want: Vector2i = base[w] - (Vector2i(0, 1) if m in [&"graevor", &"pyrath"] else Vector2i.ZERO)
			got.append("%dx%d" % [hull.hold_grid.x, hull.hold_grid.y])
			ok = ok and hull.hold_grid == want and hull.cargo_slots == want.x * want.y
		h._ok("%s holds %s" % [m, " ".join(got)], ok)
	Run.start_new_run(&"graevor", int(HullData.Weight.LIGHT))
	h._ok("a light Graevor flies a 4x2 hold", Run.hold_grid() == Vector2i(4, 2))
	Run.fit_chassis(&"graevor", HullData.Weight.LIGHT, 3)
	h._ok("and an S-grade one too (grades do not move the hold)", Run.hold_grid() == Vector2i(4, 2))


func _top_up() -> void:
	print("new scrap tops up the piles first")
	_used(&"orvaken")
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
	_used(&"graevor")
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
	print("fight scrap goes into the hold as it is won (Dec 4)")
	_used(&"orvaken")
	Run.place_in_hold(ScrapPile.of(5))
	var c := Combat.new()
	Router.combat = c
	var floor0 := _floor_scrap()
	c.stow_scrap(3)
	h._ok("in a fight it goes straight in: the pile tops up (%s)" % _amounts(),
		_amounts() == str(["s8"]) and Run.scrap_total() == 8)
	c.stow_scrap(8)
	h._ok("then a new pile in a free cell (%s)" % _amounts(), _amounts() == str(["s10", "s6"]))
	Run.add_scrap(-2)
	h._ok("a spend in the fight takes it back out of the piles (%s)" % _amounts(),
		_amounts() == str(["s8", "s6"]) and Run.scrap_total() == 14)
	c._finish(&"fled", "")
	h._ok("the fight's end moves nothing more (%s, floor +%d)" % [_amounts(), _floor_scrap() - floor0],
		_amounts() == str(["s8", "s6"]) and _floor_scrap() == floor0 and c.overflow == 0)
	Router.combat = null


func _spend() -> void:
	print("spending: small piles before big")
	_used(&"orvaken")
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
	_used(&"orvaken")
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
	_used(&"orvaken")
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
	_used(&"orvaken")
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
	_used(&"orvaken")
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
	_used(&"orvaken")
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
	for row in [[47, &"orvaken", 73, ["B50", "B23"]], [46, &"graevor", 12, ["B12"]], [47, &"orvaken", 7, ["s7"]],
			[47, &"graevor", 0, []], [45, &"orvaken", 99, ["s10"]], [SaveGame.OLDEST_READ, &"graevor", 40, []]]:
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
	_used(&"orvaken")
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


## A Graevor saved with the old, bigger hold: what no longer fits goes on the pad, not overboard.
func _shrunk_hold() -> void:
	print("an old save's bigger hold")
	_used(&"graevor", int(HullData.Weight.LIGHT))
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
		_used(&"orvaken")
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
	_used(&"orvaken")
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
Orvaken ships patch their hull with scrap. The max stack size is %d." % [ScrapPile.SMALL_CAP, ScrapPile.SMALL_CAP]
	var want_big := "SCRAP 35 / %d
A large bin of scrap.
Orvaken ships patch their hull with scrap. The max stack size is %d." % [ScrapPile.BIG_CAP, ScrapPile.BIG_CAP]
	h._ok("Jon's words, small and big (Dec 2; Orvaken since Dec 11)", ScrapIcon.tip_text(ScrapPile.of(7)) == Widgets.tip(want_small)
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


# ------------------------------------------------------------ the fight side (Dec 3)

## A fight on a used run with 27 scrap aboard (a small 7 and a big 20), against a cutter that
## soaks everything; Router's fight.
func _war(manufacturer: StringName = &"orvaken", extra: Array = []) -> Combat:
	_used(manufacturer)
	Run.place_in_hold(ScrapPile.of(7))
	Run.place_in_hold(ScrapPile.of(20, true))
	var c := Combat.new()
	c.plan(DB.enemies[&"cutter"], 1, extra)
	c.begin(null)
	_soak(c)
	Router.combat = c
	return c


func _soak(c: Combat) -> void:
	for e in c.enemies:
		e.max_hp = 9999
		e.hp = 9999
		e.brace = 0
		e.block = 0


func _card(fields: Dictionary, who: StringName = &"orvaken") -> CardData:
	var c := CardData.new()
	c.name = "Test card"
	c.manufacturer = who
	c.energy = 0
	for k in fields:
		c.set(k, fields[k])
	return c


## Plays `card` at enemy `at`: [the damage that enemy took, what the fight's haul gained].
func _hit(cb: Combat, card: CardData, at: int = 0) -> Array:
	cb.energy = 9
	cb.hand.insert(0, card)
	var hp0 := cb.enemies[at].hp
	var haul0 := cb.haul
	cb.play(0, at)
	return [hp0 - cb.enemies[at].hp, cb.haul - haul0]


func _cuts() -> void:
	print("cut: per hit that reaches a live hull, into the hold as it lands")
	var cb := _war()
	var got := _hit(cb, _card({damage = 4, cut = true}))
	h._ok("a Cut hit pays 1 (dealt %d, cut %d)" % [got[0], got[1]], got == [4, 1])
	h._ok("in the hold at once: the big tote tops up (piles %s)" % _amounts(),
		_amounts() == str(["s7", "B21"]) and Run.scrap_total() == 28)
	h._ok("three hits pay 3", _hit(cb, _card({damage = 6, hits = 3, cut = true}))[1] == 3)
	cb.enemies[0].block = 10
	h._ok("block eats two hits whole and part of the third: the third alone pays",
		_hit(cb, _card({damage = 4, hits = 3, cut = true}))[1] == 1)
	cb.enemies[0].brace = 8
	h._ok("brace the same", _hit(cb, _card({damage = 4, hits = 3, cut = true}))[1] == 1)
	h._ok("the fight's haul is every Cut, all of it aboard (%d, %d held)" % [cb.haul, Run.scrap_total()],
		cb.haul == 6 and Run.scrap_total() == 33 and cb.overflow == 0)
	h._ok("a gun with no Cut pays nothing", _hit(cb, _card({damage = 5}))[1] == 0)
	# Two ships, so the kill does not end the fight: the hits after the killing one fall on a wreck.
	var two := _war(&"orvaken", [DB.enemies[&"cutter"]])
	two.enemies[0].hp = 3
	var after := _hit(two, _card({damage = 6, hits = 3, cut = true}), 0)
	h._ok("three hits on a hull at 3: the killing one pays, the two on the wreck do not (%d)" % after[1],
		after[1] == 1 and two.enemies[0].hp <= 0 and not two.finished)
	two._finish(&"fled", "")
	h._ok("fled, what was cut stays in the hold (%s, %d)" % [_amounts(), Run.scrap_total()],
		Run.scrap_total() == 28)


## Drones, Feedback, Evoke and Meltdown hit without a Cut card: none of them pays.
func _not_cuts() -> void:
	print("what never cuts")
	var cb := _war()
	var d := Combat.Drone.new()
	d.damage = 5
	cb.drones.append(d)
	cb.begin_turn()
	h._ok("a drone's hit pays nothing", cb.haul == 0 and cb.enemies[0].hp < 9999)
	cb.feedback = 3
	var swing := IntentData.new()
	swing.name = "TEST"
	swing.damage = 2
	cb.enemies[0].intent = swing
	var hp0 := cb.enemies[0].hp
	cb._act_one(cb.enemies[0])
	h._ok("Feedback's hit back pays nothing", cb.haul == 0 and cb.enemies[0].hp == hp0 - 3)
	h._ok("Evoke pays nothing", _hit(cb, _card({evoke = 4}))[1] == 0 and cb.drones.is_empty())
	Run.hull.perk_id = &"meltdown"
	Run.heat = Run.heat_cap() + 4
	hp0 = cb.enemies[0].hp
	cb._overheat()
	h._ok("Meltdown pays nothing", cb.haul == 0 and cb.enemies[0].hp == hp0 - 4)


func _cut_more() -> void:
	print("Cuts pay more: this turn, and this fight")
	var cb := _war()
	_hit(cb, _card({cut_more = 1, draw = 1}))
	h._ok("Mark the Seams: two Cut hits pay 4 this turn",
		_hit(cb, _card({damage = 4, hits = 2, cut = true}))[1] == 4)
	cb.begin_turn()
	h._ok("and 2 the next", _hit(cb, _card({damage = 4, hits = 2, cut = true}))[1] == 2)
	h._ok("Dibs: its own Cut misses its bonus",
		_hit(cb, _card({damage = 6, cut = true, cut_more_fight = 1}))[1] == 1)
	cb.begin_turn()
	h._ok("and every Cut after it pays 1 more, the next turn too",
		_hit(cb, _card({damage = 4, hits = 2, cut = true}))[1] == 4)


## No set pays more since Deep Cuts went with the set bonuses (Jon, Dec 7): a Cut pays 1 however many
## Orvaken parts are fitted, 2 after Mark the Seams, and nothing for a hit block eats.
func _no_set_pay() -> void:
	print("a Cut's pay does not grow with Orvaken parts")
	for more in [false, true]:
		var cb := _war()
		if more:
			Run.installed.append((DB.modules[&"claw"] as ModuleData).duplicate(true))
		var said := "%d Orvaken" % Run.manufacturer_count(&"orvaken")
		h._ok("%s: a Cut pays 1" % said, _hit(cb, _card({damage = 4, cut = true}))[1] == 1)
		_hit(cb, _card({cut_more = 1}))
		h._ok("%s, after Mark the Seams: 2" % said, _hit(cb, _card({damage = 4, cut = true}))[1] == 2)
		cb.enemies[0].block = 50
		h._ok("%s, a hit block eats: 0" % said, _hit(cb, _card({damage = 4, cut = true}))[1] == 0)


## Spend N: refused whole when short (the card and its energy kept, no +energy), then paid from the
## piles, the fight's winnings among them.
func _spending() -> void:
	print("Spend N scrap")
	var cb := _war()
	var line := _card({scrap_cost = 2, energy_gain = 1, draw = 1})
	Run.spend_scrap(26)
	h._ok("1 aboard: Spend 2 is not playable", Run.scrap_total() == 1 and not cb.can_play(line))
	cb.energy = 3
	cb.hand.insert(0, line)
	var hand0 := cb.hand.size()
	cb.play(0)
	h._ok("played anyway, the card and the energy stay (%d cards, %d energy)" % [cb.hand.size(), cb.energy],
		cb.hand.size() == hand0 and cb.energy == 3)
	CardResolver.resolve(line, cb, false)
	h._ok("resolved anyway, nothing: no +energy, no draw, no scrap spent (%d energy, %d scrap)"
		% [cb.energy, Run.scrap_total()], cb.energy == 3 and cb.hand.size() == hand0 and Run.scrap_total() == 1)
	cb.stow_scrap(1)
	cb.play(0)
	h._ok("with 2 (1 of it won in the fight), it pays, the piles empty (%d left), and +1 energy (%d)"
		% [Run.scrap_total(), cb.energy], Run.scrap_total() == 0
		and Run.piles().is_empty() and cb.energy == 4)


func _spend_up_to() -> void:
	print("Spend up to N")
	var cb := _war()
	var hopper := _card({scrap_spend = 12, spend_damage = 2})
	h._ok("Empty the Hopper reads as an Attack, aims at a ship, \"%s\"" % hopper.describe(),
		hopper.type_name() == "Attack" and hopper.aims_at_enemy() and hopper.glyph_kind() == &"slug"
		and hopper.describe() == "Spend up to 12 scrap. Deal 2 for each.")
	h._ok("at 27 it shows 24 as one hit", cb.card_output(hopper) == 24 and cb.preview_damage(hopper) == 24)
	var got := _hit(cb, hopper)
	h._ok("and deals 24 in one hit, 12 spent (%d dealt, %d left)" % [got[0], Run.scrap_total()],
		got[0] == 24 and Run.scrap_total() == 15)
	Run.spend_scrap(8)
	got = _hit(cb, hopper)
	h._ok("at 7 it spends 7 for 14 (%d)" % got[0], got[0] == 14 and Run.scrap_total() == 0)
	h._ok("at 0 it cannot be played (it would only cost energy)", not cb.can_play(hopper))
	cb.stow_scrap(5)
	var b0 := cb.brace
	_hit(cb, _card({scrap_spend = 8, spend_brace = 2}))
	h._ok("Pile It On at 5: brace 2 for each, 10 (%d)" % (cb.brace - b0),
		cb.brace - b0 == 10 and Run.scrap_total() == 0)


## The pile read at play, its caps kept, nothing spent; Full Load and Everything Goes are Attacks.
func _pile_cards() -> void:
	print("cards that read the pile")
	var cb := _war()
	var load := _card({pile_damage = 3, pile_cap = 15})
	h._ok("Full Load: an Attack that aims at a ship, a slug, \"%s\"" % load.describe(),
		load.type_name() == "Attack" and load.aims_at_enemy() and load.glyph_kind() == &"slug"
		and load.describe() == "Deal 1 per 3 scrap you hold, up to 15.")
	h._ok("at 27 it shows 9 and deals 9, spending nothing", cb.card_output(load) == 9
		and _hit(cb, load)[0] == 9 and Run.scrap_total() == 27)
	cb.stow_scrap(33)
	h._ok("at 60, its cap: 15", _hit(cb, load)[0] == 15)
	var goes := _card({pile_damage = 2, pile_cap = 30, cut = true})
	var got := _hit(cb, goes)
	h._ok("Everything Goes at 60: 30 in one hit, and it Cuts (%s)" % str(got), got == [30, 1]
		and goes.describe() == "Deal 1 per 2 scrap you hold, up to 30. Cut.")
	var rows := [
		[_card({damage = 5, cut = true, pile_block = 4}), "Deal 5. Cut. Block 1 per 4 scrap you hold.", &"block", 15],
		[_card({block = 4, pile_block = 5}), "Block 4, +1 per 5 scrap you hold.", &"block", 16],
		[_card({brace = 5, pile_brace = 6}), "Brace 5, +1 per 6 scrap you hold.", &"brace", 15],
		[_card({pile_brace = 2, pile_cap = 25}), "Brace 1 per 2 scrap you hold, up to 25.", &"brace", 25],
	]
	for row in rows:
		var c: CardData = row[0]
		var block0 := cb.block
		var brace0 := cb.brace
		var held := Run.scrap_total()
		_hit(cb, c)
		var gave: int = (cb.block - block0) if row[2] == &"block" else (cb.brace - brace0)
		h._ok("\"%s\" at %d gives %d %s (want %d), spending nothing" % [c.describe(), held, gave, row[2], row[3]],
			c.describe() == row[1] and gave == row[3] and Run.scrap_total() == held + (1 if c.cut else 0))


## THE FULL HOLD (Jon, Dec 4, pick A), on a used hold with every cell taken: a Cut tops up the totes,
## then takes free cells, and what still will not fit waits for SECTOR LOOT, out of everything that
## reads the pile, until the player takes it. Spend and Cut on one card, a Spend that frees a cell,
## "Cuts pay more" before the placing, a card's +scrap, and a flee.
func _full_hold() -> void:
	print("a nearly full hold, a full one, a Spend that frees room, a flee")
	var cb := _war()
	var n: MapGen.MapNode = Run.node_at()
	var floor0 := _floor_scrap()
	_fill(0)
	Run.stow_scrap(30)
	h._ok("every cell taken, the big tote full, the small at 7 (%s, room %d)" % [_amounts(), Run.scrap_room()],
		Run.cargo_used() == Run.cargo_slots() and _amounts() == str(["s7", "B50"]) and Run.scrap_room() == 3)
	var load := _card({pile_damage = 3, pile_cap = 30})
	var got := _hit(cb, _card({damage = 4, hits = 2, cut = true}))
	h._ok("nearly full: a two-hit Cut tops the small tote up to 9, nothing over (%s, over %d)"
		% [_amounts(), cb.overflow], got[1] == 2 and _amounts() == str(["s9", "B50"]) and cb.overflow == 0)
	h._ok("and the pile cards read it at once: Full Load %d (want 19)" % cb.card_output(load),
		cb.card_output(load) == 19)
	got = _hit(cb, _card({damage = 4, hits = 3, cut = true}))
	h._ok("full: 3 cut, 1 fits, 2 wait (%s, over %d, %d held)" % [_amounts(), cb.overflow, Run.scrap_total()],
		got[1] == 3 and _amounts() == str(["s10", "B50"]) and cb.overflow == 2 and Run.scrap_total() == 60)
	h._ok("what did not fit is not held: Full Load %d, Hoard %d (all of 60)"
		% [cb.card_output(load), mini(Combat.HOARD_MAX, Run.scrap_total() / Combat.HOARD_PER)],
		cb.card_output(load) == 20 and Run.scrap_total() == 60)
	h._ok("and is not in SECTOR LOOT yet, mid-fight", _floor_scrap() == floor0)
	# Spend and Cut on one card: the Spend is paid first, so its own Cut has the room.
	got = _hit(cb, _card({scrap_cost = 3, damage = 4, cut = true}))
	h._ok("Spend 3 and Cut on one card: 3 out of the small tote, 1 back in, none over (%s, over %d)"
		% [_amounts(), cb.overflow], got[1] == 1 and _amounts() == str(["s8", "B50"]) and cb.overflow == 2)
	# A Spend that empties the small tote frees its cell for the next Cut.
	_hit(cb, _card({scrap_spend = 8, spend_damage = 1}))
	h._ok("a Spend of 8 empties the small tote and frees its cell (%s, %d free)"
		% [_amounts(), Run.cargo_slots() - Run.cargo_used()],
		_amounts() == str(["B50"]) and Run.cargo_slots() - Run.cargo_used() == 1)
	# "Cuts pay 1 more" pays before the hold places it.
	cb.cut_more_turn = 1
	got = _hit(cb, _card({damage = 4, hits = 3, cut = true}))
	h._ok("with Cuts paying 1 more a three-hit Cut pays 6 into the freed cell as a new tote (%s, over %d)"
		% [_amounts(), cb.overflow], got[1] == 6
		and _amounts() == str(["s6", "B50"]) and cb.overflow == 2)
	cb.cut_more_turn = 4
	got = _hit(cb, _card({damage = 4, cut = true}))
	h._ok("Cuts paying 4 more: one hit pays 5, 4 fit, 1 over (%s, over %d)"
		% [_amounts(), cb.overflow], got[1] == 5 and _amounts() == str(["s10", "B50"]) and cb.overflow == 3)
	_hit(cb, _card({scrap_gain = 4}))
	h._ok("a card's +4 scrap into the full hold waits too (over %d, %d held)" % [cb.overflow, Run.scrap_total()],
		cb.overflow == 7 and Run.scrap_total() == 60)
	h._ok("the recap is what went in: %d (cut %d, +4 from the card, %d over)" % [cb.landed, cb.haul, cb.overflow],
		cb.landed == 14 and cb.haul == 17 and cb.landed + cb.overflow == cb.haul + 4)
	cb._finish(&"fled", "")
	var lying := Run.sector_jetsam(n, false).items.filter(func(it: HoldItem) -> bool: return it is ScrapPile)
	h._ok("fled: the hold keeps its 60 and the 7 over wait in SECTOR LOOT (+%d, %d tote(s))"
		% [_floor_scrap() - floor0, lying.size()], Run.scrap_total() == 60 and _floor_scrap() - floor0 == 7
		and Run.sector_loot(n) != null)
	cb._finish(&"fled", "")
	h._ok("left once, however often the fight is finished (+%d)" % (_floor_scrap() - floor0),
		_floor_scrap() - floor0 == 7)
	Run.spend_scrap(10)
	var tote: ScrapPile = lying.back()
	var total0 := Run.scrap_total()
	h._ok("made room, the tote is taken and only then held (%d to %d)" % [total0, total0 + tote.amount],
		Run.stow(tote) and Run.scrap_total() == total0 + 7)


## Every kill's tote lies in its wreck (Jon, Dec 3: 1C), in SECTOR LOOT once the wreck is opened,
## and any ship takes it into its own totes. The tables are WreckLootTest's.
func _kill_totes() -> void:
	print("kill totes")
	var cb := _war(&"graevor")
	var n: MapGen.MapNode = Run.node_at()
	var before := n.jetsam.size()
	for e in cb.enemies:
		e.hp = 1
	cb.damage_enemy(5, 1, "test")
	var wreck: MapGen.Jetsam = n.jetsam[n.jetsam.size() - 1] if n.jetsam.size() > before else null
	var last: HoldItem = wreck.items.back() if wreck != null and not wreck.items.is_empty() else null
	h._ok("a ship killed leaves a tote of %d last in its wreck (%s)" % [Combat.KILL_SCRAP, last.name if last else "none"],
		cb.result == &"victory" and last is ScrapPile and (last as ScrapPile).amount == Combat.KILL_SCRAP)
	if wreck == null or last == null:
		return
	var shown := Run.sector_loot(n)
	h._ok("not in SECTOR LOOT while its wreck is unopened", shown == null or not shown.items.has(last))
	wreck.opened = true
	shown = Run.sector_loot(n)
	h._ok("and in it once the wreck is opened", shown != null and shown.items.has(last))
	var total0 := Run.scrap_total()
	var took: bool = await Run.take_from_jetsam(n, wreck, wreck.items.size() - 1)
	h._ok("a Graevor ship takes it into its own totes (%d to %d)" % [total0, Run.scrap_total()],
		took and Run.scrap_total() == total0 + Combat.KILL_SCRAP)
	var body := Combat.core_body(n, DB.enemies[&"custodian"])
	var tail: Array = body.items.slice(body.items.size() - 2)
	h._ok("the Custodian's body ends in its 20, as two totes of 10",
		tail.all(func(p: HoldItem) -> bool: return p is ScrapPile and (p as ScrapPile).amount == 10))


## ANOTHER MANUFACTURER'S CARD COSTS A HEAT ON A ORVAKEN HULL (Nov 29, 4A), shown and charged alike.
func _foreign_heat() -> void:
	print("foreign heat")
	_used(&"orvaken")
	var kh: Array[CardData] = (DB.modules[&"kh20"] as ModuleData).resolved_cards()
	var own: CardData = kh[1] if kh[0].shared else kh[0]
	var shared: CardData = kh[0] if kh[0].shared else kh[1]
	h._ok("a Graevor card, heat %d, is %d on a Orvaken hull" % [own.heat, own.heat_now()],
		own.foreign() and own.heat_now() == own.heat + 1)
	h._ok("its corner and its net say so", own.shown_heat() == own.heat_now() - own.vent_total()
		and own.net_heat() == own.heat_now() - own.vent)
	h._ok("a shared card off a Graevor part is the part's: +1 too", shared.shared and shared.foreign()
		and shared.heat_now() == shared.heat + 1)
	var beam: CardData = (DB.modules[&"beam"] as ModuleData).resolved_cards()[0]
	var breaker: CardData = (DB.modules[&"breaker"] as ModuleData).resolved_cards()[0]
	h._ok("an unbranded yard card and a Orvaken card are not foreign", not beam.foreign()
		and beam.heat_now() == beam.heat and not breaker.foreign() and breaker.heat_now() == breaker.heat)
	h._ok("nor is a malfunction", not DB.malfunction(&"slag").foreign())
	var cb := _war()
	Run.heat = 0
	cb.energy = 9
	cb.hand.insert(0, own)
	cb.play(0)
	h._ok("played on a Orvaken hull, the Graevor card makes %d heat" % Run.heat, Run.heat == own.heat + 1)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	h._ok("on a Graevor hull it is not foreign", not own.foreign() and own.heat_now() == own.heat)


## Totes sell at the Exchange like a part, 3 scrap a credit, 1 at least (Jon, Dec 3: 3B); the shop
## never sells scrap; and a tote sale is not a trade (the lead's call).
func _exchange() -> void:
	print("the Exchange")
	_used(&"graevor")
	for row in [[10, false, 3], [7, false, 2], [2, false, 1], [50, true, 16], [35, true, 11]]:
		var p := ScrapPile.of(row[0], row[1])
		h._ok("a tote of %d sells for %d" % [row[0], row[2]],
			TradeCounter.offer(p) == row[2] and Market.scrap_bid(p) == row[2])
	var tote := ScrapPile.of(10)
	h._ok("the paying counter takes it; the shop's never sells it",
		TradeCounter.refusal(TradeCounter.Side.PAYS, tote) == ""
		and TradeCounter.offer(tote, TradeCounter.Side.CHARGES) == 0
		and TradeCounter.refusal(TradeCounter.Side.CHARGES, tote) == "NOT FOR SALE")
	var part: ModuleData = (DB.modules[&"plating"] as ModuleData).duplicate(true)
	h._ok("a tote sale is not a trade; a part's is", not TradeCounter.saturates(tote) and TradeCounter.saturates(part))


## Orvaken's sounds (Jon, Dec 7): the pile and spend guns fire a shot, a card's +scrap sets a tote down,
## and in a fight a new tote rings no loot pickup. Why: docs/why/Audio.md#orvaken-sounds
func _sounds() -> void:
	print("sounds")
	_used(&"orvaken")
	Audio.taping = true
	for pair in [[&"bailiff", "Full Load"], [&"hopper", "Empty the Hopper"], [&"keelsaw", "Everything Goes"]]:
		var card: CardData = null
		for c: CardData in (DB.modules[pair[0]] as ModuleData).cards:
			if c.name == pair[1]:
				card = c
		Audio.tape.clear()
		if card != null:
			Sig.card_played.emit(card)
		var heard := _heard()
		h._ok("%s fires a shot (%s)" % [pair[1], ", ".join(heard)],
			card != null and heard.any(func(s: String) -> bool: return s.begins_with("shot_")))
	Audio.tape.clear()
	Sig.card_played.emit(_card({scrap_gain = 2}))
	h._ok("a card's +scrap sets a tote down (%s)" % ", ".join(_heard()), _heard().any(func(s: String) -> bool: return s.begins_with("hold_stow")))
	# Hoard's block opens a Orvaken fight with the Block card's full take; Graevor's opens without it.
	Audio.tape.clear()
	_war(&"graevor")
	h._ok("a Graevor fight opens with no Hoard sound", _asked(Audio.HOARD_SFX) == 0)
	Audio.tape.clear()
	# (the loot pickup is rate limited to one in 200 ms, so each check waits past it)
	var cb := _war()
	h._ok("Hoard's block opens a Orvaken fight with its sound (%d block, %s)" % [cb.block, ", ".join(_heard())],
		cb.block > 0 and _asked(Audio.HOARD_SFX) == 1)
	Sig.resources_changed.emit()
	await _tree.create_timer(0.3).timeout
	Audio.tape.clear()
	Run.place_in_hold(ScrapPile.of(3))
	Sig.resources_changed.emit()
	h._ok("in a fight, a new tote rings no loot pickup (%s)" % ", ".join(_heard()), not _heard().any(func(s: String) -> bool: return s.begins_with("loot_drop")))
	cb._finish(&"fled", "")
	Sig.resources_changed.emit()
	await _tree.create_timer(0.3).timeout
	Audio.tape.clear()
	Run.place_in_hold(ScrapPile.of(3))
	Sig.resources_changed.emit()
	h._ok("out of a fight it still does (%s)" % ", ".join(_heard()), _heard().any(func(s: String) -> bool: return s.begins_with("loot_drop")))
	await _cut_heard()
	Audio.taping = false
	Audio.tape.clear()


## Through the real fight screen: a Cut volley's scrap is heard as it lands, once; a plain hit makes none.
func _cut_heard() -> void:
	_used(&"orvaken")
	for m: MapGen.MapNode in Run.map:
		if m.type == MapGen.NodeType.SYSTEM and not Router.no_fights_at(m):
			Run.at = m.index
			break
	Run.map[Run.at].visited = true
	SectorScreen._approached_at = Run.at
	Router.show_local()
	await Harness.frames(_tree, 12)
	Router.start_combat(DB.enemies[&"cutter"], [], false, false)
	await Harness.frames(_tree, 20)
	var fight := Router.combat
	if not h._ok("a fight screen opens", fight != null and Router.current is SectorScreen):
		return
	_soak(fight)
	Audio.tape.clear()
	var got := _hit(fight, _card({damage = 6, hits = 3, cut = true}))
	await Harness.frames(_tree, 10)
	h._ok("a Cut volley lands with its scrap sound, once (cut %d; %s)" % [got[1], ", ".join(_heard())],
		got[1] > 0 and _asked(Audio.CUT_SFX) == 1)
	Audio.tape.clear()
	_hit(fight, _card({damage = 4}))
	await Harness.frames(_tree, 10)
	h._ok("a plain hit makes none (%s)" % ", ".join(_heard()), _asked(Audio.CUT_SFX) == 0)
	fight._finish(&"fled", "")
	await Harness.frames(_tree, 10)


func _heard() -> Array[String]:
	var out: Array[String] = []
	for row in Audio.tape:
		out.append(str((row as Array)[0]))
	return out


## How many times `name` was asked for (a round robin's take is in `_heard`).
func _asked(name: StringName) -> int:
	return Audio.tape.filter(func(r: Array) -> bool: return StringName(r[6]) == name).size()


## The seven Orvaken parts in the game take their new cards (the parts page, Nov 30): name, energy,
## heat on a Orvaken hull, face.
func _seven_parts() -> void:
	print("the seven parts' cards")
	_used(&"orvaken")
	var want := {
		&"breaker": ["Break Down|1|0|Deal 5. Cut.", "Shear|1|0|Deal 2 × 3. Cut."],
		&"ripper": ["Tear Down|2|0|Deal 6 × 3. Cut.", "Tear Down|2|0|Deal 6 × 3. Cut."],
		&"claw": ["Strip Mine|1|0|Deal 4. Cut. Draw 1.", "Strip Mine|1|0|Deal 4. Cut. Draw 1."],
		&"slag": ["Slag Plate|1|0|Brace 5, +1 per 6 scrap you hold.", "Slag Plate|1|0|Brace 5, +1 per 6 scrap you hold."],
		&"refinery": ["Smelt|1|0|Spend 4 scrap. Brace 12.", "Pour Slag|1|0|Spend 3 scrap. Deal 4 × 3."],
		&"reclaim": ["Reclaim|1|0|Spend 4 scrap. Emergency repair 6.", "Patch|1|0|Emergency repair 1."],
		&"trunkline": ["Cannibalise|1|0|Brace 6. Decommission 1.", "Scrap Line|0|0|Spend 2 scrap. Draw 1. +1 energy."],
	}
	for id: StringName in want:
		var got: Array = []
		for c in (DB.modules[id] as ModuleData).resolved_cards():
			got.append("%s|%d|%d|%s" % [c.name, c.energy, c.heat_now(), c.describe()])
		h._ok("%s: %s" % [id, " / ".join(got)], got == want[id])
