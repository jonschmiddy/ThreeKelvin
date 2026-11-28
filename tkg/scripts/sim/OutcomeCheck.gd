class_name OutcomeCheck
extends RefCounted

## Expectations come from the run, not from the result's own words, or it would agree with itself.
## Shared by `-- localeventtest` and `-- sheet=OutcomeTest`; also checks the stack's boxes do not overlap.
## Why: docs/why/OutcomeCheck.md#outcome-check

const WORDS := {"credits": "CREDITS", "heat": "HEAT", "hp": "HULL", "fuel": "FUEL", "data": "DATA"}


## Everything a choice could move, before it runs.
static func snapshot(n: MapGen.MapNode) -> Dictionary:
	var pile := Run.sector_jetsam(n, false)
	return {
		ledger = Run.ledger(),
		pile = (pile.items as Array).duplicate() if pile != null else [],
		hold = Run.cargo.duplicate(),
		frame = Run.found_hull,
	}


## What it did move: {stats: {key: [n, was, now]}, gained: {name: count},
## lost: {name: count}, frame, place}.
static func expect(n: MapGen.MapNode, before: Dictionary, res: Dictionary) -> Dictionary:
	var now := Run.ledger()
	var stats := {}
	for k in WORDS:
		stats[k] = [int(now[k]) - int(before.ledger[k]), int(before.ledger[k]), int(now[k])]
	var gained := {}
	var kind := {}
	var pile := Run.sector_jetsam(n, false)
	if pile != null:
		for it in pile.items:
			if not (before.pile as Array).has(it):
				var nm := String((it as Resource).get("name")).to_upper()
				gained[nm] = int(gained.get(nm, 0)) + 1
				kind[nm] = "part" if it is ModuleData else ("material" if it is MaterialData else "item")
	var lost := {}
	for it in before.hold:
		if not Run.cargo.has(it):
			var nm2 := String((it as Resource).get("name")).to_upper()
			lost[nm2] = int(lost.get(nm2, 0)) + 1
			kind[nm2] = "part" if it is ModuleData else ("material" if it is MaterialData else "item")
	return {
		stats = stats, gained = gained, lost = lost, kind = kind,
		frame = Run.found_hull != null and Run.found_hull != before.frame,
		place = res.has("place"),
	}


## The stats that moved, as the reward stack over your ship says them ("+60 CREDITS", "-5 HULL"),
## in the bill's order (`EncounterDrawer.BILL`).
static func stat_rows(want: Dictionary) -> Array[String]:
	var rows: Array[String] = []
	for row: Array in EncounterDrawer.BILL:
		var n := int((want.stats[String(row[1])] as Array)[0])
		if n != 0:
			rows.append("%+d %s" % [n, String(row[0])])
	return rows


## The stat rows drawer d's reward stack holds now.
static func stack(d: LocalEventDrawer) -> Array[String]:
	var names: Array = EncounterDrawer.BILL.map(func(r: Array) -> String: return String(r[0]))
	var out: Array[String] = []
	if d._ship == null:
		return out
	for row: Array in d._ship._rows:
		var t := String(row[0])
		var bits := t.split(" ")
		if bits.size() == 2 and bits[0].left(1) in ["+", "-"] and names.has(bits[1]):
			out.append(t)
	return out


## The failures, as lines; empty when the stack said what moved, and its words keep off each other.
## Why: docs/why/OutcomeCheck.md#outcome-check
static func check(d: LocalEventDrawer, want: Dictionary) -> Array:
	var bad: Array = []
	if d._ship == null or d._ship.mode != &"result":
		return ["no result on your ship"]
	var said := stack(d)
	var rows := stat_rows(want)
	if said != rows:
		bad.append("the stack says [%s], not [%s]" % [", ".join(said), ", ".join(rows)])
	# (what landed on the pile is a count you press, +1 ITEM: never a stat row)
	var landed := (want.gained as Dictionary).size() > 0
	var reward := d._ship.find_child("Reward", false, false)
	if landed and reward == null and Run.jetsam_left(d.node, Run.sector_jetsam(d.node, false)) > 0:
		bad.append("things landed on the pile and there is no +N ITEM to open it")
	bad.append_array(boxes(d))
	return bad


## The box test, once the stack is laid out over a ship: every row and word apart, none on the event tag.
static func boxes(d: LocalEventDrawer) -> Array:
	var bad: Array = []
	var sc := d._ship
	var boxed: Array = []
	var f := UITheme.pixel_font()
	for row: Array in sc._rows:
		if row.size() < 3:
			return bad
		var w := f.get_string_size(String(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS).x
		boxed.append([String(row[0]), Rect2(row[2] as Vector2, Vector2(w, ShipChoices.ROW_H))])
	for c in sc.get_children():
		if c is ShipChoices.Tag and (c as Control).visible and not (c as ShipChoices.Tag).bare:
			boxed.append([String(c.name), (c as Control).get_rect()])
	for i in boxed.size():
		var r: Rect2 = boxed[i][1]
		if sc.event_tag != null and r.intersects(sc.event_tag.get_rect()):
			bad.append("'%s' %s is on the event tag %s" % [boxed[i][0], r, sc.event_tag.get_rect()])
		for j in range(i + 1, boxed.size()):
			if r.intersects(boxed[j][1]):
				bad.append("'%s' and '%s' overlap" % [boxed[i][0], boxed[j][0]])
	return bad


# ------------------------------------------------------------------ real cases

## Seeds of the event stream each choice is tried on.
const SEEDS := 8

## The starting ship every try is made from, so a found case replays.
static func reset(n: MapGen.MapNode, id: StringName, seed_v: int) -> void:
	n.options.clear()
	n.options.append(id)
	n.taken.clear()
	n.results.clear()
	n.left.clear()
	n.said.clear()
	n.jetsam.clear()
	n.cleared = false
	n.ambush_pending = false
	Run.at = n.index
	Run.dead = false
	Run.cargo.clear()
	Run.found_hull = null
	Run.hp = Run.max_hp() - 4
	Run.heat = 2
	Run.fuel = 120
	Run.credits = 180
	Run.data = 0
	Rng.event.seed = seed_v
	Rng.loot.seed = seed_v * 7 + 1
	Rng.world.seed = seed_v * 13 + 5


static func find_cases(n: MapGen.MapNode, verbose: bool = false) -> Dictionary:
	var found := {}
	var best_big := -1
	var sigs := {}
	for o in OptionTable.all():
		var choices: Array = o.get("choices", [])
		for j in choices.size():
			var c: Dictionary = choices[j]
			if c.has("needs_material"):
				continue
			for s in SEEDS:
				reset(n, StringName(o.id), s + 1)
				var before := OutcomeCheck.snapshot(n)
				var r: Dictionary = await OptionResolve.take(n, 0, j)
				if not r.get("ok", false) or r.get("dead", false) or r.get("fight_now", false):
					continue
				var res: Dictionary = r.get("res", {})
				var want := OutcomeCheck.expect(n, before, res)
				var sg := sig(want)
				var fight := bool(res.get("fight", false))
				var key := ", ".join(sg) if not sg.is_empty() else "nothing"
				sigs[key] = int(sigs.get(key, 0)) + 1
				var rec := {id = String(o.id), j = j, seed = s + 1, sig = key, stay = bool(r.get("stay", false))}
				var st: Dictionary = want.stats
				var moved := func(k: String) -> int: return int((st[k] as Array)[0])
				var parts := 0
				for nm in want.gained:
					if want.kind.get(nm, "") == "part":
						parts += 1
				var lostn := (want.lost as Dictionary).size()
				if not found.has("jon") and o.id == &"drifting_lifepod" and j == 0 and moved.call("hp") < 0 \
						and sg.size() == 1:
					found["jon"] = rec
				if not found.has("gain") and moved.call("credits") > 0 and parts > 0 and moved.call("hp") >= 0 \
						and moved.call("fuel") >= 0 and moved.call("heat") <= 0 and lostn == 0 and not fight:
					found["gain"] = rec
				# Credits up, fuel down with heat up is in no authored choice, so heat is dropped.
				if moved.call("credits") > 0 and moved.call("fuel") < 0 and (not found.has("mix")
						or (moved.call("heat") > 0 and not String(found["mix"].sig).contains("heat+"))):
					found["mix"] = rec
				if not found.has("card") and parts > 0 and sg.size() == 1 and not fight:
					found["card"] = rec
				if not found.has("nothing") and sg.is_empty() and not rec.stay and not fight:
					found["nothing"] = rec
				if not found.has("credits") and sg == ["credits+"] and not rec.stay and not fight:
					found["credits"] = rec
				# A READING (science, Nov 4): DATA up and the fuel it burned
				# down, and nothing else when there is one like it (the
				# careful line), so the stack reads "-N FUEL", "+N DATA"
				if moved.call("data") > 0 and moved.call("fuel") < 0 and not rec.stay and not fight \
						and (not found.has("data") or (sg.size() == 2 and String(found["data"].sig).count(",") > 1)):
					found["data"] = rec
				# A READING WITH A TOLL: DATA up, fuel down and the hull or the
				# heat paying too (a risky reading's partial), three stats or
				# more, so the stack holds three rows
				if not found.has("data_toll") and moved.call("data") > 0 and moved.call("fuel") < 0 \
						and (moved.call("hp") < 0 or moved.call("heat") > 0) and not rec.stay and not fight:
					found["data_toll"] = rec
				# THE MOST LINES: every stat moved and every different thing named
				var lines := (sg.size() - (1 if sg.has("part+") else 0) - (1 if sg.has("material+") else 0)
					+ (want.gained as Dictionary).size())
				# (a tie goes to the one with a part: its cards make the longest line)
				lines = lines * 10 + (1 if parts > 0 else 0)
				if lines > best_big and not fight:
					best_big = lines
					found["big"] = rec
	# WHAT A RESULT CAN MOVE, counted over every choice and seed
	var keys := sigs.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(sigs[a]) > int(sigs[b]))
	var kinds := {}
	for k: String in keys:
		for bit in k.split(", "):
			kinds[bit] = int(kinds.get(bit, 0)) + int(sigs[k])
	print("  outcomecheck: survey %d outcome shapes; each kind of change, by count: %s" % [keys.size(), kinds])
	if verbose:
		for k: String in keys:
			print("    %5d  %s" % [int(sigs[k]), k])
	return found


## The change kinds an outcome made: "hp-", "credits+", "part+", "frame+".
static func sig(want: Dictionary) -> Array:
	var outs: Array = []
	for k in ["hp", "fuel", "credits", "data", "heat"]:
		var d := int((want.stats[k] as Array)[0])
		if d != 0:
			outs.append("%s%s" % [k, "+" if d > 0 else "-"])
	var g := {}
	for nm in want.gained:
		g["%s+" % want.kind.get(nm, "item")] = true
	for nm in want.lost:
		g["%s-" % want.kind.get(nm, "item")] = true
	outs.append_array(g.keys())
	if want.frame:
		outs.append("frame+")
	if want.place:
		outs.append("place+")
	return outs
