extends Node

## Each wreck holds its own ship's loot (Jon, Oct 13); five claims guard the per-wreck roll.
## Why: docs/why/WreckLootTest.md#wreck-loot

var h := Harness.new()

const SHIPS: Array[StringName] = [&"cutter", &"lancer", &"hulk", &"marauder", &"sentinel"]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	h.seed_run(5150)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	_bounds()
	_own_template()
	_pair_sum()
	_coop()
	_save()
	h.verdict("wreckloottest")
	get_tree().quit(h.code())


## Every system a fight can happen at, in map order.
func _systems() -> Array[MapGen.MapNode]:
	var out: Array[MapGen.MapNode] = []
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM:
			out.append(n)
	return out


func _wrecks(n: MapGen.MapNode) -> Array[MapGen.Jetsam]:
	var out: Array[MapGen.Jetsam] = []
	for raw in n.jetsam:
		if (raw as MapGen.Jetsam).is_wreck():
			out.append(raw)
	return out


## One item, as text two machines (or a save) can be compared by.
static func _say(m: Variant) -> String:
	if m is CreditChit:
		return "cr:%d" % (m as CreditChit).amount
	if m is MaterialData:
		return "mat:%s" % (m as MaterialData).id
	if m is ScrapPile:
		return "scrap:%d" % (m as ScrapPile).amount
	var mod := m as ModuleData
	var affixes := PackedStringArray()
	for a in mod.affixes:
		affixes.append(String(a.name))
	return "%s/%d/%d/%s" % [mod.id, mod.rarity, mod.scrap_value, ",".join(affixes)]


static func _says(items: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for m in items:
		out.append(_say(m))
	return out


static func _credits(items: Array) -> int:
	var c := 0
	for m in items:
		if m is CreditChit:
			c += (m as CreditChit).amount
	return c


static func _parts(items: Array) -> int:
	var c := 0
	for m in items:
		if m is ModuleData:
			c += 1
	return c


## The scrap totes in `items`, in order, by amount.
static func _totes(items: Array) -> Array:
	var out: Array = []
	for m in items:
		if m is ScrapPile:
			out.append((m as ScrapPile).amount)
	return out


## Win a fight at `n` against `lead` and `extras` through the real fight: every
## hull shot to nothing, `_victory` from the last shot. Returns the fight.
func _win(n: MapGen.MapNode, lead: StringName, extras: Array[StringName] = []) -> Combat:
	Run.at = n.index
	var more: Array = []
	for id in extras:
		more.append(DB.enemies[id])
	var cb := Combat.new()
	cb.start(DB.enemies[lead], n.danger, more)
	for e in cb.enemies:
		cb.damage_enemy(9999, 1, "test", e)
	return cb


## The chance, the amount, the set pieces, fauna, and the parts table.
func _bounds() -> void:
	var nodes := _systems()
	var plain: Array[MapGen.MapNode] = []
	var lawless: Array[MapGen.MapNode] = []
	for n in nodes:
		if n.region == MapGen.Region.LAWLESS:
			lawless.append(n)
		elif n.region != MapGen.Region.FAUNA:
			plain.append(n)
	h._ok("the galaxy has ordinary and lawless systems to roll at (%d, %d)"
		% [plain.size(), lawless.size()], plain.size() >= 40 and lawless.size() >= 5)
	var mean_parts := {}
	for id in SHIPS:
		var t: EnemyTemplate = DB.enemies[id]
		var rolls := 0
		var paid := 0
		var outside := 0
		var ratio_sum := 0.0
		var lo := 9.0
		var hi := 0.0
		var parts := 0
		for n in plain:
			var purse := Combat.wreck_purse(t, n.danger)
			var low := maxi(1, int(round(purse * (1.0 - Combat.WRECK_CREDIT_SPREAD))))
			var high := int(round(purse * (1.0 + Combat.WRECK_CREDIT_SPREAD)))
			for k in 40:
				var got := Combat.roll_wreck(n, t, k)
				rolls += 1
				parts += _parts(got)
				var chits := 0
				for m in got:
					if m is CreditChit:
						chits += 1
						var a := (m as CreditChit).amount
						paid += 1
						if a < low or a > high:
							outside += 1
						var ratio := float(a) / purse
						ratio_sum += ratio
						lo = minf(lo, ratio)
						hi = maxf(hi, ratio)
				if chits > 1:
					outside += 1
		var rate := float(paid) / float(rolls)
		var mean := ratio_sum / float(maxi(1, paid))
		var per := float(parts) / float(rolls)
		mean_parts[id] = per
		h._ok("%s: pays in %.1f%% of %d wrecks (chance %.0f%%)" % [id, 100.0 * rate, rolls,
			100.0 * Combat.WRECK_CREDIT_CHANCE], absf(rate - Combat.WRECK_CREDIT_CHANCE) < 0.03)
		h._ok("%s: every chit inside its own purse +-%.0f%%, one at most (%d outside)"
			% [id, 100.0 * Combat.WRECK_CREDIT_SPREAD, outside], outside == 0)
		h._ok("%s: the amounts average the purse (x%.3f) and use the whole spread (x%.2f to x%.2f)"
			% [id, mean, lo, hi], absf(mean - 1.0) < 0.02 and lo < 0.84 and hi > 1.16)
		var want: float = Combat.WRECK_PARTS[id]
		h._ok("%s: %.3f parts a wreck against the table's %.2f" % [id, per, want],
			absf(per - want) < 0.04)
		# Lawless doubles it.
		var lparts := 0
		var lrolls := 0
		for n in lawless:
			for k in 40:
				lparts += _parts(Combat.roll_wreck(n, t, k))
				lrolls += 1
		var lper := float(lparts) / float(maxi(1, lrolls))
		h._ok("%s: %.3f parts a wreck in lawless space, double the table (%.2f)"
			% [id, lper, want * Combat.WRECK_LAWLESS],
			absf(lper - want * Combat.WRECK_LAWLESS) < 0.08)
	h._ok("bigger hulls lean to more parts (cutter %.2f < lancer %.2f < hulk %.2f, sentinel %.2f the most)"
		% [mean_parts[&"cutter"], mean_parts[&"lancer"], mean_parts[&"hulk"], mean_parts[&"sentinel"]],
		mean_parts[&"cutter"] < mean_parts[&"lancer"] and mean_parts[&"lancer"] < mean_parts[&"hulk"]
		and mean_parts[&"sentinel"] >= mean_parts[&"marauder"] and mean_parts[&"sentinel"] > mean_parts[&"hulk"])

	# The Hellbender always pays, its number exactly, and three parts, each
	# times the party's pay (`PartyScale.loot`, Jon, Nov 5)
	var hb: EnemyTemplate = DB.enemies[&"hellbender"]
	var hb_bad := 0
	for n in plain.slice(0, 30):
		for k in 8:
			for players in [1, 3]:
				var loot := PartyScale.loot(players)
				var got := Combat.roll_wreck(n, hb, k, loot)
				if _credits(got) != int(round(Combat.wreck_purse(hb, n.danger) * loot)) \
						or _parts(got) != int(round(Combat.HELLBENDER_PARTS * loot)):
					hb_bad += 1
	h._ok("the Hellbender always pays its purse exactly and 3 parts, times the party's pay (%d wrong)" % hb_bad,
		hb_bad == 0)
	_plate(plain, hb)
	# Fauna: exotic in the body, no money, no parts.
	for id in [&"whale", &"leviathan"]:
		var t2: EnemyTemplate = DB.enemies[id]
		var fauna_bad := 0
		for n in nodes.slice(0, 30):
			for k in 8:
				var got := Combat.roll_wreck(n, t2, k)
				var exotic := 0
				for m in got:
					if m is MaterialData and (m as MaterialData).id == &"exotic":
						exotic += 1
				if _credits(got) != 0 or _parts(got) != 0 or exotic != Combat.FAUNA_EXOTIC:
					fauna_bad += 1
		h._ok("%s: %d exotic in the body, no money, no parts (%d wrong)"
			% [id, Combat.FAUNA_EXOTIC, fauna_bad], fauna_bad == 0)
	_kill_totes(plain)


## HELLBENDER PLATE ONLY OFF THE HELLBENDER (Dec 17): its wreck carries one, whatever the party; no
## other ship's wreck ever does, at any danger. Why: docs/why/MaterialTable.md#trophy-drops
func _plate(plain: Array[MapGen.MapNode], hb: EnemyTemplate) -> void:
	var hb_plates := PackedInt32Array()
	var stray := 0
	var dangers := {}
	for n: MapGen.MapNode in plain.slice(0, 12):
		var d0 := n.danger
		# (every danger, the deep ones where epics open above all; put back after)
		for d in range(1, MapGen.DANGER_MAX + 1):
			n.danger = d
			dangers[d] = true
			for k in 4:
				for players in [1, 3]:
					hb_plates.append(_count_id(Combat.roll_wreck(n, hb, k, PartyScale.loot(players)), &"hellbender_plate"))
				for id in SHIPS:
					stray += _count_id(Combat.roll_wreck(n, DB.enemies[id], k, 1.0), &"hellbender_plate")
		n.danger = d0
	h._ok("a beaten Hellbender's wreck carries one HELLBENDER PLATE, solo or in a party (%s)" % str(Array(hb_plates).slice(0, 8)),
		Array(hb_plates).all(func(c: int) -> bool: return c == 1))
	h._ok("and no other ship's wreck ever does (%d over %d wrecks, dangers %s)" % [stray, 12 * 4 * SHIPS.size() * dangers.size(), str(dangers.keys())],
		stray == 0)


func _count_id(items: Array[HoldItem], id: StringName) -> int:
	var c := 0
	for m in items:
		if m is MaterialData and (m as MaterialData).id == id:
			c += 1
	return c


## EVERY KILL LEAVES ITS SCRAP (Jon, Dec 3: 1C): a tote last in the wreck, 5 a ship and 10 the
## Hellbender, times the party's pay; none from a creature. Company Rates (+50% credits) and Lien
## (Dec 7) are gone: the wreck is the same whoever rolls it.
## Why: docs/why/Combat.md#kill-scrap
func _kill_totes(plain: Array[MapGen.MapNode]) -> void:
	var bad := PackedStringArray()
	for id in SHIPS + [&"hellbender"]:
		var t: EnemyTemplate = DB.enemies[id]
		var base: int = Combat.KILL_SCRAP_MINIBOSS if t.miniboss else Combat.KILL_SCRAP
		for n in plain.slice(0, 12):
			for k in 4:
				for players in [1, 2, 4]:
					var loot := PartyScale.loot(players)
					var got := Combat.roll_wreck(n, t, k, loot)
					var want := Combat.totes(int(round(base * loot))).map(func(p: HoldItem) -> int: return (p as ScrapPile).amount)
					var tail := _totes(got.slice(got.size() - want.size()))
					if _totes(got) != want or tail != want:
						bad.append("%s x%d at %d/%d: %s" % [id, players, n.index, k, str(_totes(got))])
	h._ok("every ship's wreck ends in its tote, 5 a ship and 10 the Hellbender, times the party's pay (%s)"
		% ", ".join(bad.slice(0, 3)), bad.is_empty())
	var whale := Combat.roll_wreck(plain[0], DB.enemies[&"whale"], 0, 1.0)
	h._ok("a creature leaves no scrap (%s)" % str(_totes(whale)), _totes(whale).is_empty())


## A real fight won: each wreck holds its own template's roll at its own place,
## and the line says what they hold.
func _own_template() -> void:
	var n: MapGen.MapNode = null
	for c in _systems():
		if c.region != MapGen.Region.FAUNA and _wrecks(c).is_empty():
			n = c
			break
	var before := _wrecks(n).size()
	var cb := _win(n, &"cutter", [&"sentinel", &"hulk"])
	h._ok("the three-ship fight was won", cb.result == &"victory")
	var ws := _wrecks(n)
	h._ok("one wreck per hull (%d)" % (ws.size() - before), ws.size() - before == 3)
	var credits := 0
	var parts := 0
	var mats := 0
	var scrap := 0
	var empty := 0
	for i in range(before, ws.size()):
		var w := ws[i]
		var t: EnemyTemplate = cb.enemies[i - before].template
		h._ok("wreck %d is the %s's" % [i, t.id], w.art == t.id)
		var own := Combat.roll_wreck(n, DB.enemies[w.art], i)
		h._ok("wreck %d (%s) holds its own roll: %s" % [i, w.art, _says(w.items)],
			_says(w.items) == _says(own))
		var purse := Combat.wreck_purse(DB.enemies[w.art], n.danger)
		var c := _credits(w.items)
		h._ok("wreck %d's money, if any, is its own ship's purse (%d of %.0f)" % [i, c, purse],
			c == 0 or (c >= int(round(purse * 0.8)) and c <= int(round(purse * 1.2))))
		credits += c
		parts += _parts(w.items)
		mats += w.items.filter(func(m: HoldItem) -> bool: return m is MaterialData).size()
		for a in _totes(w.items):
			scrap += int(a)
		if w.items.is_empty():
			empty += 1
	var line := Combat.wreck_line(credits, parts, mats, 3, empty, scrap)
	print("  the line: %s" % cb.summary)
	h._ok("the victory line says what the wrecks hold (%s)" % line,
		cb.summary.begins_with(line))
	# Over many places, a wreck's money always falls in its own ship's band:
	# the sentinel's chit never in the cutter's range and the other way round.
	var crossed := 0
	var nodes := _systems()
	for i in 80:
		var m := nodes[(i * 7) % nodes.size()]
		var cb2 := _win(m, &"cutter", [&"sentinel"])
		var ws2 := _wrecks(m)
		for j in 2:
			var w2 := ws2[ws2.size() - 2 + j]
			var mine: EnemyTemplate = DB.enemies[w2.art]
			var c2 := _credits(w2.items)
			var p := Combat.wreck_purse(mine, m.danger)
			if c2 > 0 and (c2 < int(round(p * 0.8)) or c2 > int(round(p * 1.2))):
				crossed += 1
			if w2.art != cb2.enemies[j].template.id:
				crossed += 1
	h._ok("over 80 cutter-and-sentinel fights every chit is its own ship's (%d crossed)" % crossed,
		crossed == 0)


## A two-ship fight pays about what its two ships would have paid apart.
func _pair_sum() -> void:
	var nodes := _systems()
	var got := 0
	var want := 0.0
	var old := 0.0
	var fights := 0
	for n in nodes.slice(0, mini(nodes.size(), 150)):
		for k in 3:
			var cb := _win(n, &"cutter", [&"marauder"])
			if cb.result != &"victory":
				continue
			fights += 1
			var ws := _wrecks(n)
			for j in 2:
				got += _credits(ws[ws.size() - 2 + j].items)
			var c: EnemyTemplate = DB.enemies[&"cutter"]
			var m: EnemyTemplate = DB.enemies[&"marauder"]
			want += Combat.WRECK_CREDIT_CHANCE * (Combat.wreck_purse(c, n.danger)
				+ Combat.wreck_purse(m, n.danger))
			# The old rule: the last ship's purse, once.
			old += m.credit_reward * (1.0 + (n.danger - 1) * 0.2)
	var f := float(maxi(1, fights))
	print("  %d cutter-and-marauder fights: %.1f credits a fight, the two ships' own %.1f, the old rule %.1f"
		% [fights, got / f, want / f, old / f])
	h._ok("a two-ship fight pays the sum of its two ships (%.1f against %.1f a fight, %.1f%% off)"
		% [got / f, want / f, 100.0 * (got - want) / want], fights >= 300 and absf(got - want) / want < 0.06)


## Two machines, two seats, streams at different places: the same wrecks.
func _coop() -> void:
	var gseed := Run.galaxy_seed
	var pick := -1
	for n in _systems():
		if n.region != MapGen.Region.FAUNA and _wrecks(n).is_empty():
			pick = n.index
			break
	var seen: Array = []
	var loot_seeds: Array = []
	var parts_seen: Array = []
	for seat in [0, 1, 3]:
		Rng.forced = gseed
		Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
		# This machine's own seat, and its private streams somewhere else.
		Rng.reseed(Run.galaxy_seed, seat)
		for i in 17 + seat * 11:
			Rng.loot.randf()
			Rng.fight.randf()
			LootGen.roll_module(4)
		loot_seeds.append(Rng.loot.seed)
		var n: MapGen.MapNode = Run.map[pick]
		Run.at = n.index
		var cb := Combat.new()
		cb.start(DB.enemies[&"hulk"], n.danger, [DB.enemies[&"lancer"]])
		var f := SharedFight.new()
		f.paid = 2
		cb.shared = f
		cb.shared_at = n.index
		# a game of two (`PartyScale`): the wrecks pay for two
		cb.party = 2
		for e in cb.enemies:
			e.hp = 0
		cb._victory()
		var all := PackedStringArray()
		var parts := 0
		var expect := 0
		var ws := _wrecks(n)
		for i in ws.size():
			all.append("%s[%s]" % [ws[i].art, ",".join(_says(ws[i].items))])
			parts += _parts(ws[i].items)
			expect += _parts(Combat.roll_wreck(n, DB.enemies[ws[i].art], i, PartyScale.loot(2)))
		seen.append(all)
		parts_seen.append([parts, expect, cb.wreck_hands])
	h._ok("the three machines' private streams really were apart",
		loot_seeds[0] != loot_seeds[1] and loot_seeds[1] != loot_seeds[2])
	print("  seat 0: %s" % " | ".join(seen[0]))
	h._ok("every seat rolls every wreck identically",
		seen[0] == seen[1] and seen[1] == seen[2] and seen[0].size() == 2)
	h._ok("sized for a game of two: each wreck rolled for the party's pay (%s)" % str(parts_seen[0]),
		parts_seen[0][2] == 2 and parts_seen[0][0] == parts_seen[0][1])
	# A game of two holds about the party's pay times the parts of one, over
	# many wrecks (Jon, Nov 5: "loot pools are increased as the playercount
	# increases")
	var k2 := PartyScale.loot(2)
	var one := 0
	var two := 0
	for n2 in _systems().slice(0, 60):
		for k in 8:
			one += _parts(Combat.roll_wreck(n2, DB.enemies[&"hulk"], k, 1.0))
			two += _parts(Combat.roll_wreck(n2, DB.enemies[&"hulk"], k, k2))
	h._ok("a game of two holds about x%.2f the parts of one (%d against %d)" % [k2, two, one],
		absf(float(two) / float(maxi(1, one)) - k2) < 0.12)
	# And the money with it: each purse times the party's pay
	var purse1 := 0
	var purse2 := 0
	for n3 in _systems().slice(0, 60):
		for k in 8:
			purse1 += _credits(Combat.roll_wreck(n3, DB.enemies[&"hulk"], k, 1.0))
			purse2 += _credits(Combat.roll_wreck(n3, DB.enemies[&"hulk"], k, k2))
	h._ok("and x%.2f the money (%d, %d)" % [k2, purse1, purse2],
		absf(float(purse2) / float(maxi(1, purse1)) - k2) < 0.01)


## A save keeps every wreck, what it holds and what was taken out of it.
func _save() -> void:
	Rng.forced = 777
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var n: MapGen.MapNode = null
	for c in _systems():
		if c.region != MapGen.Region.FAUNA:
			n = c
			break
	_win(n, &"marauder", [&"lancer"])
	_win(n, &"whale")
	var ws := _wrecks(n)
	h._ok("two fights left three wrecks", ws.size() == 3)
	# Take something out of the first wreck that holds anything.
	var took := -1
	for w in ws:
		if not w.items.is_empty():
			took = w.option(0)
			n.taken.append(took)
			break
	var back := SaveGame._node_from(SaveGame._node_to(n))
	var bws := _wrecks(back)
	h._ok("the save kept three wrecks (%d)" % bws.size(), bws.size() == 3)
	for i in mini(ws.size(), bws.size()):
		h._ok("wreck %d (%s) comes back holding the same: %s" % [i, ws[i].art, _says(bws[i].items)],
			bws[i].art == ws[i].art and _says(bws[i].items) == _says(ws[i].items)
			and bws[i].slot == ws[i].slot)
	h._ok("a wreck had something to take", took >= 0)
	h._ok("and what was taken stays taken", took >= 0 and back.taken.has(took))
