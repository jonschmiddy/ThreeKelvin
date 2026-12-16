extends Node

## Each manufacturer's one hull bonus does what its text says, from a used run, and no set bonus is left:
## `-- sheet=HullBonusTest`. Why: docs/why/HullBonusTest.md#the-promise

var h := Harness.new()

const SEED := 5151


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	print("-- the texts and the hulls")
	_texts()
	_every_hull()
	_banners()
	print("-- hold fire (graevor)")
	_hold_fire()
	_hold_fire_charge()
	_hold_fire_other_hulls()
	print("-- meltdown (pyrath)")
	_meltdown()
	_meltdown_ends_the_fight()
	_meltdown_after_your_burn()
	_meltdown_as_you_die()
	_meltdown_other_hulls()
	print("-- hoard (orvaken)")
	_hoard()
	print("-- no set bonus left")
	_no_sets()
	print("-- kept from the set bonus test")
	_feed()
	_shared_stamp()
	print("-- meltdown's sound, on the fight screen")
	await _meltdown_heard(false)
	await _meltdown_heard(true)
	h.verdict("hullbonustest")
	get_tree().quit(h.code())


# ------------------------------------------------------------------- helpers

## A used run on a `manufacturer` medium: its kit fitted, 9 hull down, some heat.
func _used(manufacturer: StringName, at_seed := SEED) -> void:
	h.seed_run(at_seed)
	Run.start_new_run(manufacturer, int(HullData.Weight.MEDIUM))
	Run.hp = maxi(1, Run.max_hp() - 9)
	Run.heat = 5
	Sig.ship_changed.emit()


func _fight(extras: Array = []) -> Combat:
	var cb := Combat.new()
	cb.plan(DB.enemies[&"cutter"], 1, extras)
	cb.begin(null)
	_soak(cb)
	return cb


## The foes soak anything without dying, armour off.
func _soak(cb: Combat) -> void:
	for e in cb.enemies:
		e.max_hp = 9999
		e.hp = 9999
		e.brace = 0
		e.block = 0


func _card(who: StringName, fields: Dictionary) -> CardData:
	var c := CardData.new()
	c.name = "Test %s" % who
	c.manufacturer = who
	c.energy = 0
	for k in fields:
		c.set(k, fields[k])
	return c


## Plays `c` and returns the damage the first foe took.
func _play(cb: Combat, c: CardData) -> int:
	cb.energy = 9
	cb.hand.insert(0, c)
	var hp0 := cb.enemies[0].hp
	cb.play(0)
	return hp0 - cb.enemies[0].hp


## Ends the turn the game's way (the foe acts, the next turn begins) and returns the new turn's energy.
func _next(cb: Combat) -> int:
	_soak(cb)
	cb.end_turn()
	return cb.energy


func _hps(cb: Combat) -> Array[int]:
	var out: Array[int] = []
	for e in cb.enemies:
		out.append(e.hp)
	return out


# ------------------------------------------------------------------- checks

func _texts() -> void:
	var hf: Dictionary = DB.hull_perks[&"hold_fire"]
	h._ok("Hold Fire's text is its number (%d): \"%s\"" % [Combat.HOLD_FIRE, hf.text],
		hf.name == "Hold Fire" and hf.text == "A turn you don't attack gives +%d energy next turn." % Combat.HOLD_FIRE)
	var md: Dictionary = DB.hull_perks[&"meltdown"]
	h._ok("Meltdown's text: \"%s\"" % md.text,
		md.name == "Meltdown" and md.text == "When you overheat, every enemy takes the same damage.")
	var loose := DB.loose_perks()
	h._ok("both are their hulls' own: no derelict rolls them (%s)" % str(loose), bool(hf.get("own", false))
		and bool(md.get("own", false)) and not loose.has(&"hold_fire") and not loose.has(&"meltdown"))
	var bonus := {}
	for id in DB.manufacturers:
		bonus[String(id)] = String(DB.hull_bonus(id))
	h._ok("each manufacturer's one bonus: %s" % str(bonus), bonus == {"graevor": "hold_fire", "pyrath": "meltdown",
		"orvaken": "hoard", "rasken": "", "elitaris": "", "heskard": "", "vitrene": ""})
	var left: Array[String] = []
	for f in ["set3_name", "set3_text", "set5_name", "set5_text"]:
		if f in (DB.manufacturers[&"graevor"] as ManufacturerData):
			left.append(f)
	h._ok("a manufacturer carries no set bonus text (%s)" % str(left), left.is_empty())


## Every Graevor, Pyrath and Orvaken hull, at every weight and grade, carries its bonus with none of its parts
## fitted, and no hull lists a perk twice (the grade ladders did not change).
func _every_hull() -> void:
	var bad: PackedStringArray = []
	var twice: PackedStringArray = []
	for mf in DB.manufacturers:
		for w in [HullData.Weight.LIGHT, HullData.Weight.MEDIUM, HullData.Weight.HEAVY]:
			for grade in 4:
				var hull := DB.at_tier(DB.hull_for(mf, w), grade)
				var want := DB.hull_bonus(mf)
				if want != &"" and hull.perk_id != want:
					bad.append("%s %d: %s" % [hull.name, grade, hull.perk_id])
				var seen := {}
				for p in hull.perks():
					if seen.has(p):
						twice.append("%s %d: %s" % [hull.name, grade, p])
					seen[p] = true
	h._ok("every Graevor, Pyrath and Orvaken hull at every weight and grade has its bonus %s" % str(bad), bad.is_empty())
	h._ok("no hull lists a perk twice %s" % str(twice), twice.is_empty())
	for row in [[&"graevor", &"hold_fire"], [&"pyrath", &"meltdown"]]:
		_used(row[0])
		Run.installed = Run.installed.filter(func(m: ModuleData) -> bool: return m.manufacturer != row[0])
		Sig.ship_changed.emit()
		h._ok("a %s ship with none of its parts fitted has %s (%d of its own aboard)" % [row[0], row[1],
			Run.manufacturer_count(row[0])], Run.hull.has_perk(row[1]) and Run.manufacturer_count(row[0]) == 1)


## A banner's hover is the name and who they are (Jon, Dec 7: "just the description"): the lore, or the one-liner
## for an unmade four; no slogan, no set, no bonus. The ship-select banner's plain tooltip says the same.
func _banners() -> void:
	for id in DB.manufacturers:
		var m: ManufacturerData = DB.manufacturers[id]
		var box := Widgets.manufacturer_readout(id)
		var said: Array[String] = []
		for k in box.get_children():
			if k is Label:
				said.append((k as Label).text.replace("\n", " "))
		box.free()
		var want: Array[String] = [m.name.to_upper()]
		for line in m.about():
			want.append(line)
		var ok := said == want and not m.about().is_empty()
		for t in said:
			ok = ok and not _old_hover_line(t, m)
		var banner := YardBanner.new()
		banner.setup(0, id, true, 100)
		var plain := banner.tooltip_text.replace("\n", " ")
		banner.free()
		for line in m.about():
			ok = ok and plain.contains(line)
		ok = ok and (m.lore.is_empty() or not plain.contains(m.identity))
		h._ok("%s's banner hover: %s" % [id, " / ".join(said)], ok)


## A line the hover had before Dec 7: a set count, the hulls' bonus or the slogan (since Dec 12 the design
## philosophy, which stays off every screen).
static func _old_hover_line(t: String, m: ManufacturerData) -> bool:
	var pid := DB.hull_bonus(m.id)
	if t.contains("SET ·") or t.begins_with("HULLS"):
		return true
	if pid != &"" and t.to_upper().contains(String(DB.hull_perks[pid].name).to_upper()):
		return true
	return m.tagline != "" and t.contains(m.tagline)


## HOLD FIRE (Jon, Dec 7): the turn after one with no attack pays HOLD_FIRE more energy, the turn after one with
## an attack does not, and the first turn of a fight never does. Played through `end_turn`, so the game counts the
## quiet turns.
func _hold_fire() -> void:
	_used(&"graevor")
	var cb := _fight()
	var r := Run.reactor()
	h._ok("the first turn: %d energy, no bonus (reactor %d)" % [cb.energy, r], cb.energy == r)
	var quiet := _next(cb)
	h._ok("after a turn with no attack: %d (want %d)" % [quiet, r + Combat.HOLD_FIRE], quiet == r + Combat.HOLD_FIRE)
	_play(cb, _card(&"", {salvo = 2}))
	h._ok("a Feed is not an attack", cb.attacks_this_turn == 0)
	var fed := _next(cb)
	h._ok("after a turn with only a Feed: %d (want %d)" % [fed, r + Combat.HOLD_FIRE], fed == r + Combat.HOLD_FIRE)
	_play(cb, _card(&"graevor", {damage = 2}))
	var shot := _next(cb)
	h._ok("after a turn with an attack: %d (want %d)" % [shot, r], shot == r)
	var again := _next(cb)
	h._ok("and quiet again: %d (want %d)" % [again, r + Combat.HOLD_FIRE], again == r + Combat.HOLD_FIRE)


## A landed charge is an attack: the turn it is played is quiet, the turn it lands is not.
func _hold_fire_charge() -> void:
	_used(&"graevor")
	var cb := _fight()
	var r := Run.reactor()
	_play(cb, _card(&"graevor", {damage = 10, charge_turns = 1}))
	h._ok("a 1-turn charge waits its turn, not an attack yet", cb.charging.size() == 1
		and cb.charging[0].turns_left == 1 and cb.attacks_this_turn == 0)
	var landing := _next(cb)
	h._ok("the turn it lands: the charge landed (%d hit) and that turn pays for the quiet one: %d (want %d)" % [
		9999 - cb.enemies[0].hp, landing, r + Combat.HOLD_FIRE],
		cb.charging.is_empty() and cb.enemies[0].hp < 9999 and landing == r + Combat.HOLD_FIRE)
	var after := _next(cb)
	h._ok("the turn after it landed pays nothing: %d (want %d)" % [after, r], after == r)


func _hold_fire_other_hulls() -> void:
	for mf in [&"pyrath", &"orvaken"]:
		_used(mf)
		var cb := _fight()
		var r := Run.reactor()
		var quiet := _next(cb)
		h._ok("a %s hull after a quiet turn: %d, no bonus (reactor %d)" % [mf, quiet, r], quiet == r)


## MELTDOWN (Jon, Dec 7): the overheat burn hits every living enemy for what it burned you, after your own burn,
## and is not an attack. A wreck already down is not hit.
func _meltdown() -> void:
	_used(&"pyrath")
	var cb := _fight([DB.enemies[&"lancer"], DB.enemies[&"cutter"]])
	cb.enemies[2].hp = 0
	var hp0 := Run.hp
	Run.heat = Run.heat_cap() + 6
	var over := cb._overheat()
	h._ok("6 over the cap: your hull took %d, the fight goes on" % (hp0 - Run.hp), hp0 - Run.hp == 6 and not over)
	h._ok("the two living foes took 6 each, the wreck nothing (%s)" % str(_hps(cb)), _hps(cb) == [9993, 9993, 0])
	h._ok("Meltdown is not an attack", cb.attacks_this_turn == 0)
	_soak(cb)
	Run.heat = Run.heat_cap()
	h._ok("at the cap: no burn, no hit", not cb._overheat() and _hps(cb) == [9999, 9999, 9999])


## A Meltdown kill that ends the fight: ended through `end_turn`, a win, and the foes never swing.
func _meltdown_ends_the_fight() -> void:
	_used(&"pyrath")
	var cb := _fight([DB.enemies[&"cutter"]])
	for e in cb.enemies:
		e.hp = 4
	var hp0 := Run.hp
	Run.heat = Run.heat_cap() + 6
	cb.end_turn()
	h._ok("two foes at 4, 6 over: the fight is won (%s), your hull took the 6 and no swing (%d)" % [cb.result,
		hp0 - Run.hp], cb.finished and cb.result == &"victory" and hp0 - Run.hp == 6 and _hps(cb) == [0, 0])
	_used(&"pyrath")
	var one := _fight([DB.enemies[&"cutter"]])
	one.enemies[0].hp = 4
	Run.heat = Run.heat_cap() + 6
	one.end_turn()
	h._ok("one of two at 4: it is wreckage and the fight goes on (%s, %s)" % [str(_hps(one)), one.finished],
		not one.finished and one.enemies[0].hp <= 0 and one.enemies[1].hp > 0)


## Your burn comes first: it is taken whole, and the hits come after it.
func _meltdown_after_your_burn() -> void:
	_used(&"pyrath")
	var cb := _fight()
	var hp0 := Run.hp
	Run.heat = Run.heat_cap() + 6
	var hull_at_hit: Array[int] = []
	var see := func(to_player: bool, _w: int, _t: int, _a: int, _m: int, _h: int) -> void:
		if not to_player:
			hull_at_hit.append(Run.hp)
	Sig.combat_hit.connect(see)
	cb._overheat()
	Sig.combat_hit.disconnect(see)
	h._ok("your hull took the 6 before the foe was hit (your hull at the hit: %s, from %d)" % [str(hull_at_hit), hp0],
		hull_at_hit == [hp0 - 6] and _hps(cb) == [9993])


## AS YOU DIE (Jon, Dec 15: "wouldn't it be more fun to have it fire as you die? Like martyrdom in call
## of duty?"): a burn that kills you still hits every living foe, Block first, and the fight is a death.
func _meltdown_as_you_die() -> void:
	_used(&"pyrath")
	var cb := _fight([DB.enemies[&"lancer"], DB.enemies[&"cutter"]])
	cb.enemies[0].block = 2
	cb.enemies[2].hp = 0
	Run.hp = 3
	var kills := Run.kills
	Run.heat = Run.heat_cap() + 6
	var over := cb._overheat()
	h._ok("a burn that kills you hits each living foe, Block first, a wreck not (%s, block %d): the fight is a death (%s)" % [
		str(_hps(cb)), cb.enemies[0].block, cb.result],
		over and cb.finished and cb.result == &"dead" and Run.dead and _hps(cb) == [9995, 9993, 0] and cb.enemies[0].block == 0)
	h._ok("no kill counted for the dead ship (%d to %d)" % [kills, Run.kills], Run.kills == kills)
	# the last foes too: still dead, never a win, through the game's own END TURN
	_used(&"pyrath")
	var last := _fight([DB.enemies[&"cutter"]])
	for e in last.enemies:
		e.hp = 4
	Run.hp = 3
	Run.heat = Run.heat_cap() + 6
	last.end_turn()
	h._ok("a burn that kills you and the last foe: dead, not won (%s, %s, won %s)" % [last.result, str(_hps(last)), Run.won],
		last.finished and last.result == &"dead" and Run.dead and not Run.won and _hps(last) == [0, 0])
	# the Custodian is no exception: a dead ship never reaches the core (`PlayerDeathTest`'s bug)
	_used(&"pyrath")
	var core := Combat.new()
	core.plan(DB.enemies[&"custodian"], 1, [])
	core.begin(null)
	core.enemies[0].hp = 4
	core.enemies[0].block = 0
	core.enemies[0].brace = 0
	Run.hp = 3
	Run.heat = Run.heat_cap() + 6
	core._overheat()
	h._ok("the Custodian killed by your dying Meltdown: dead, the run not won (%s, %d, won %s)" % [
		core.result, core.enemies[0].hp, Run.won], core.result == &"dead" and core.enemies[0].hp <= 0 and not Run.won)


func _meltdown_other_hulls() -> void:
	for mf in [&"graevor", &"orvaken"]:
		_used(mf)
		var cb := _fight()
		var hp0 := Run.hp
		Run.heat = Run.heat_cap() + 6
		cb._overheat()
		h._ok("a %s hull's overheat burns %d and hits no foe (%s)" % [mf, hp0 - Run.hp, str(_hps(cb))],
			hp0 - Run.hp == 6 and _hps(cb) == [9999])
		_used(mf)
		var dies := _fight()
		Run.hp = 3
		Run.heat = Run.heat_cap() + 6
		dies._overheat()
		h._ok("a %s hull's lethal burn: dead, and no foe hit (%s)" % [mf, str(_hps(dies))],
			dies.result == &"dead" and Run.dead and _hps(dies) == [9999])


## Meltdown's sound (Jon, Dec 16) through the real fight screen's END TURN: asked once for a wall that
## hits two foes, on the burn's frame, at MELT_DB and its own pitch; with reduced motion too, where no
## wall moves but the hits land. Why: docs/why/Audio.md#meltdown-sound
func _meltdown_heard(calm: bool) -> void:
	_used(&"pyrath")
	for m: MapGen.MapNode in Run.map:
		if m.type == MapGen.NodeType.SYSTEM and not Router.no_fights_at(m):
			Run.at = m.index
			break
	Run.map[Run.at].visited = true
	SectorScreen._approached_at = Run.at
	DisplaySettings.reduced_motion = calm
	Router.animate_in_harness = not calm
	Router.show_local()
	await Harness.frames(get_tree(), 12)
	Router.start_combat(DB.enemies[&"cutter"], [DB.enemies[&"lancer"]], false, false)
	var sc := Router.current as SectorScreen
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000 and not (sc != null and sc.fighting() and Hints.hand_settled(sc)):
		await get_tree().process_frame
		sc = Router.current as SectorScreen
	var cb := Router.combat
	var how := "reduced motion" if calm else "the wall"
	if h._ok("%s: a fight screen opens" % how, sc != null and cb != null and sc.fighting()):
		_soak(cb)
		Run.heat = Run.heat_cap() + 6
		Audio.taping = true
		Audio.tape.clear()
		sc._on_end_turn()
		await get_tree().create_timer(3.0).timeout
		var melt: Array = Audio.tape.filter(func(r: Array) -> bool: return StringName(r[6]) == Audio.MELT_SFX)
		var burn: Array = Audio.tape.filter(func(r: Array) -> bool: return StringName(r[6]) == &"overheat")
		h._ok("%s: both foes hit (%s)" % [how, str(_hps(cb))], _hps(cb) == [9993, 9993])
		h._ok("%s: Meltdown's sound asked once (%d)" % [how, melt.size()], melt.size() == 1)
		if melt.size() == 1 and burn.size() == 1:
			h._ok("%s: on the burn's frame (%d, %d), at %.1f dB and pitch %.2f" % [how, melt[0][5], burn[0][5],
				melt[0][2], melt[0][3]], melt[0][5] == burn[0][5] and is_equal_approx(float(melt[0][2]),
				Audio.MELT_DB) and is_equal_approx(float(melt[0][3]), 1.0))
		else:
			h._ok("%s: the burn's own sound asked once (%d)" % [how, burn.size()], false)
		cb._finish(&"fled", "")
	Audio.taping = false
	Audio.tape.clear()
	DisplaySettings.reduced_motion = false
	Router.animate_in_harness = false
	await Harness.frames(get_tree(), 10)


## HOARD, Orvaken's hull perk (Jon, Dec 3): on every Orvaken hull, weight and grade, with no Orvaken
## part fitted; the first turn's block is a fifth of the scrap aboard, up to 8, and the first only.
func _hoard() -> void:
	var p: Dictionary = DB.hull_perks[&"hoard"]
	h._ok("Hoard's text is its numbers (%d, %d): \"%s\"" % [Combat.HOARD_PER, Combat.HOARD_MAX, p.text],
		p.text == "Start each fight with 1 Block for every %d scrap you hold, up to %d." % [Combat.HOARD_PER, Combat.HOARD_MAX])
	var bad: PackedStringArray = []
	for w in [HullData.Weight.LIGHT, HullData.Weight.MEDIUM, HullData.Weight.HEAVY]:
		for grade in 4:
			h.seed_run(SEED)
			Run.start_new_run(&"orvaken", int(w))
			Run.fit_chassis(&"orvaken", w, grade)
			Run.installed = Run.installed.filter(func(m: ModuleData) -> bool: return m.manufacturer != &"orvaken")
			Sig.ship_changed.emit()
			var alone := Run.manufacturer_count(&"orvaken") == 1
			var ok := alone and Run.hull.has_perk(&"hoard") and Run.hull.has_perk(&"salvage_rack") == (grade >= 2)
			if not ok:
				bad.append("%s grade %d: %s %s" % [Run.hull.name, grade, Run.hull.perk_id, str(Run.hull.tier_perks)])
	h._ok("every Orvaken hull has Hoard with no Orvaken part fitted, and Salvage Rack from grade A %s" % str(bad),
		bad.is_empty())
	for row in [[23, &"orvaken", 4], [60, &"orvaken", 8], [4, &"orvaken", 0], [60, &"graevor", 0]]:
		h.seed_run(SEED)
		Run.start_new_run(row[1], int(HullData.Weight.MEDIUM))
		for pile in Run.piles():
			Run.take_from_hold(pile)
		Run.store_scrap(row[0])
		var cb := _fight()
		var first := cb.block
		cb.block = 0
		cb.begin_turn()
		h._ok("%s with %d scrap: the first turn's block %d (want %d), the second's %d" % [row[1], row[0], first,
			row[2], cb.block], first == row[2] and cb.block == 0)


## What the fourteen set bonuses touched, the same with the hull alone as with five of a manufacturer's parts:
## reactor, hand, cards priced under their parts, the first attack negated, a Cut, a drone, a burn, a win's repair.
func _facts(id: StringName, n: int) -> Array:
	_used(&"graevor")
	while Run.installed.size() < 5:
		Run.installed.append((DB.modules[&"plate"] as ModuleData).duplicate(true))
	Run.hull.manufacturer = id
	for i in Run.installed.size():
		Run.installed[i].manufacturer = id if i < n - 1 else &""
	Sig.ship_changed.emit()
	# (cards the deck prices under what their parts say; Elitaris's thinner deck is its parts', not a set's)
	var said := {}
	for m in Run.installed:
		for c in m.resolved_cards():
			said[c.name] = c.energy
	var cheaper := 0
	for c in DeckBuilder.build():
		cheaper += 1 if said.has(c.name) and c.energy < int(said[c.name]) else 0
	var cb := _fight()
	var negated := cb.negate_next
	var cut := _play(cb, _card(id, {damage = 4, cut = true}))
	var haul := cb.haul
	_play(cb, _card(id, {drone_damage = 5}))
	_soak(cb)
	cb.begin_turn()
	var drone := 9999 - cb.enemies[0].hp
	Run.heat = Run.heat_cap() + 6
	var hp0 := Run.hp
	cb._overheat()
	var burn := hp0 - Run.hp
	Run.hp = Run.max_hp() - 10
	var before := Run.hp
	cb._victory()
	return [Run.reactor(), Run.hand_size(), cheaper, negated, cut, haul, drone, burn, Run.hp - before]


func _no_sets() -> void:
	for id in DB.manufacturers:
		var alone := _facts(id, 1)
		var five := _facts(id, 5)
		h._ok("%s: the hull alone and five parts play the same %s" % [id, str(five)], alone == five)


## Feed (salvo, no damage) is not an attack; every gun gets its Salvo until next turn ends.
func _feed() -> void:
	_used(&"graevor")
	var cb := _fight()
	_play(cb, _card(&"", {salvo = 2}))
	h._ok("Feed is not an attack", cb.attacks_this_turn == 0)
	cb.turn += 1
	cb.begin_turn()
	_soak(cb)
	_play(cb, _card(&"", {damage = 1}))
	var gun := _card(&"", {damage = 1, hits = 2})
	var preview := cb.card_output(gun)
	var hit := _play(cb, gun)
	h._ok("next turn a gun with no Salvo of its own gets 2 a hit: %d (shown %d a hit)" % [hit, preview],
		hit == 6 and preview == 3)
	cb.turn += 1
	cb.begin_turn()
	_play(cb, _card(&"", {damage = 1}))
	h._ok("and the turn after, it is gone", _play(cb, _card(&"", {damage = 1, hits = 2})) == 2)
	var cb2 := _fight()
	h._ok("the first attack of a turn gets no Salvo", _play(cb2, _card(&"graevor", {damage = 2, salvo = 3})) == 2)


## A shared card counts as its part's for the rules but is drawn unbranded (Jon, Oct 18).
func _shared_stamp() -> void:
	var slug: CardData = null
	for c in (DB.modules[&"kh20"] as ModuleData).resolved_cards():
		if (c as CardData).shared:
			slug = c
	h._ok("the Chatterbox grants a shared card", slug != null)
	if slug == null:
		return
	h._ok("its shared card is Graevor's for the rules (%s)" % slug.manufacturer, slug.manufacturer == &"graevor")
	h._ok("and drawn unbranded, common", slug.look_manufacturer() == &"" and slug.source_rarity == 0)
