extends Node

## The tutorial audit (Oct 22): chips name the card's keyword, the discard says what goes there.
## Why: docs/why/FightWordsTest.md#fight-words

var h := Harness.new()
var _tree: SceneTree


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


## Whether `s` holds a dash between words: a spaced hyphen, an en or an em dash.
static func _dashed(s: String) -> bool:
	return s.contains(" - ") or s.contains("–") or s.contains("—")


## A real card of the catalogue that `has` accepts, or null.
static func _card_where(has: Callable) -> CardData:
	for id in DB.modules:
		for c in (DB.modules[id] as ModuleData).resolved_cards():
			if has.call(c):
				return c
	return null


## The keyword a card prints for a rule, by its definition's first words.
static func _keyword(c: CardData, starts: String) -> String:
	if c == null:
		return ""
	for kw: Array in c.keywords():
		if String(kw[1]).begins_with(starts):
			return String(kw[0])
	return ""


## Each chip in the row, by its tooltip's heading (the line before the blank).
static func _chip_heads(row: Control) -> PackedStringArray:
	var out := PackedStringArray()
	for c in row.get_children():
		if c is StatusChip:
			out.append((c as Control).tooltip_text.split("\n")[0])
	return out


func _run() -> void:
	_tree = get_tree()
	await _tree.process_frame
	if _tree.root.size.x < 1000:
		_tree.root.size = Vector2i(1920, 1080)
	Rng.forced = 4242
	Run.start_new_run(&"korvan", int(HullData.Weight.MEDIUM))
	var idx := -1
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM:
			idx = n.index
			break
	Run.at = idx
	SectorScreen._approached_at = idx
	for raw in Run.map:
		(raw as MapGen.MapNode).ambush_rolled = true
		(raw as MapGen.MapNode).ambush_pending = false

	# 3. THE BAR'S LINE, everywhere and on LOCAL
	var dashed: Array[String] = []
	for n: MapGen.MapNode in Run.map:
		var line := SectorScreen.here_line(n)
		if _dashed(line):
			dashed.append(line)
	_ok("no place's bar line holds a dash (%d places, %d with one%s)" % [Run.map.size(), dashed.size(),
		": " + dashed[0] if not dashed.is_empty() else ""], dashed.is_empty())
	Router.show_local()
	await Harness.frames(_tree, 30)
	var sc := Router.current as SectorScreen
	if not _ok("LOCAL is up", sc != null):
		_end()
		return
	var bar := ""
	var lt := sc.find_child("LocalTag", false, false) as LocalTag
	if lt != null and lt.is_visible_in_tree():
		bar = SectorScreen.here_line(Run.node_at())
	if bar == "":
		# (an event up instead of the place's tag: the line above covers it)
		print("  --   LOCAL opened on an event, or its tag has nothing to do, so its line is not drawn")
	else:
		_ok("LOCAL's bar line has no dash (\"%s\")" % bar,
			not _dashed(bar) and bar == SectorScreen.here_line(Run.node_at()))

	# A FIGHT on LOCAL
	Router.start_combat(DB.enemies[&"hulk"], [], false, false)
	await Harness.frames(_tree, 40)
	sc = Router.current as SectorScreen
	var cb: Combat = Router.combat
	if not _ok("a fight opens on LOCAL", sc != null and sc.fighting() and cb != null):
		_end()
		return

	# 1. THE CHIPS
	var negate := _card_where(func(c: CardData) -> bool: return c.negate_next)
	var grows := _card_where(func(c: CardData) -> bool: return c.adapt > 0)
	var kw_negate := _keyword(negate, "Stops the next attack on you")
	var kw_grows := _keyword(grows, "Playing it makes every Grows card")
	_ok("a card that negates prints its keyword (%s: \"%s\")" % [negate.name if negate else "none", kw_negate],
		kw_negate != "")
	_ok("a card that grows prints its keyword (%s: \"%s\")" % [grows.name if grows else "none", kw_grows],
		kw_grows != "")
	cb.negate_next = true
	cb.adapt_bonus = 2
	sc._refresh_player()
	var heads := _chip_heads(sc._player_chips)
	_ok("the negate chip is headed with the card's keyword, %s (%s)" % [kw_negate.to_upper(), ", ".join(heads)],
		heads.has(kw_negate.to_upper()))
	_ok("the grows chip is headed with the card's keyword, %s" % kw_grows.to_upper(),
		heads.has(kw_grows.to_upper()))
	_ok("no chip says SLIP or ADAPT", not heads.has("SLIP") and not heads.has("ADAPT"))
	cb.negate_next = false
	cb.adapt_bonus = 0
	sc._refresh_player()

	# 2. THE DISCARD: one card played, END TURN with the rest still in hand
	var played: CardData = null
	for i in cb.hand.size():
		if cb.can_play(cb.hand[i]) and not cb.hand[i].unplayable and not cb.hand[i].self_decommission:
			played = cb.hand[i]
			cb.play(i, 0)
			break
	await Harness.frames(_tree, 10)
	var left: Array[CardData] = []
	for c in cb.hand:
		if not c.fused:
			left.append(c)
	_ok("a card was played and %d stay in the hand unplayed" % left.size(), played != null and not left.is_empty())
	if not cb.finished:
		cb.end_turn()
	await Harness.frames(_tree, 10)
	var all_in := cb.discard.has(played)
	for c in left:
		all_in = all_in and cb.discard.has(c)
	_ok("after END TURN the discard holds the played card and every unplayed one (%d in it)" % cb.discard.size(),
		all_in)
	var tip := sc._discard_pile.tooltip_text
	_ok("the discard's tooltip is the one that says so (%s)" % tip.c_escape(),
		tip == Widgets.tip(SectorScreen.DISCARD_TIP) and SectorScreen.DISCARD_TIP.contains("played")
		and SectorScreen.DISCARD_TIP.contains("rest of your hand at END TURN")
		and not tip.contains("What you have played so far"))
	# 4. LOCK-ON STACKS (Jon, Oct 23). Two sight cards add up, and the next
	# attack spends the lot.
	var sight := _card_where(func(c: CardData) -> bool: return c.lock_on > 0 and c.damage <= 0)
	if _ok("a lock-on card exists (%s)" % (sight.name if sight else "none"), sight != null):
		cb.lock_on = 0
		CardResolver.resolve(sight, cb, false)
		CardResolver.resolve(sight, cb, false)
		_ok("two %s add up to lock-on +%d" % [sight.name, cb.lock_on], cb.lock_on == sight.lock_on * 2)
		var gun := _card_where(func(c: CardData) -> bool: return c.damage > 0 and not c.damage_equals_heat)
		if gun != null and not cb.alive().is_empty():
			CardResolver.resolve(gun, cb, false)
			_ok("the next attack spends it all (lock-on %d after %s)" % [cb.lock_on, gun.name], cb.lock_on == 0)
	# 5. VENT'S TRUE TOTAL (Jon, Nov 16, 2A): the face, the heat corner and the keyword say
	# the card's vent plus the ship's dissipation, what CardResolver sheds; no ship, its own.
	var vc := _card_where(func(c: CardData) -> bool: return c.vent > 0 and not c.vent_all)
	if _ok("a vent card exists (%s)" % (vc.name if vc else "none"), vc != null):
		var want := vc.vent + Run.dissipation()
		var cv := CardView.new()
		cv.setup(vc, true)
		var corner := cv._heat_text()
		cv.free()
		var net := vc.heat - want
		var corner_want := str(net) if net >= 0 else "-%d" % -net
		var def := ""
		for kw: Array in vc.keywords():
			if String(kw[0]) == "Vent":
				def = String(kw[1])
		# The keyword is the one general sentence, no number (Jon, Nov 29); the face and corner carry it.
		_ok("%s: face \"%s\" and corner %s say %d (vent %d + dissipation %d), keyword \"%s\" has no number"
			% [vc.name, vc.describe(), corner, want, vc.vent, Run.dissipation(), def],
			Run.dissipation() > 0 and vc.describe().contains("Vent %d" % want)
			and corner == corner_want and def == CardData.DEFS["Vent"])
		var ship := Run.hull
		Run.hull = null
		_ok("with no ship it is the card's own %d (%s)" % [vc.vent, vc.describe()],
			vc.vent_total() == vc.vent and vc.describe().contains("Vent %d" % vc.vent))
		Run.hull = ship
	await _haul(sc, cb)
	Run.hp = Run.max_hp()
	_end()


## The number on one chip in a row, by its tooltip's heading, or "".
static func _chip_number(row: Control, head: String) -> String:
	for c in row.get_children():
		if c is StatusChip and (c as Control).tooltip_text.split("\n")[0] == head:
			for l in (c as Node).find_children("*", "Label", true, false):
				return (l as Label).text
	return ""


## 6. THE HAUL (Jon's F1A; the lead's calls, Dec 3): a Cut that lands pops "+N SCRAP" in rust over
## the hull and the enemy's HAUL chip counts it; the win pops the whole haul over your ship on LOCAL.
func _haul(sc: SectorScreen, cb: Combat) -> void:
	if not _ok("the fight is still on for the haul's words", not cb.finished):
		return
	var e: Combat.EnemyState = cb.enemies[0]
	e.max_hp = 9999
	e.hp = 9999
	e.block = 0
	e.brace = 0
	var cut := CardData.new()
	cut.name = "Test Cut"
	cut.energy = 0
	cut.damage = 2
	cut.hits = 2
	cut.cut = true
	cb.energy = 9
	cb.hand.insert(0, cut)
	cb.play(0, 0)
	await Harness.frames(_tree, 30)
	var row := sc._view.chips_for(0)
	_ok("a Cut that lands puts HAUL under the enemy's hull, counting %s (%s)" % [_chip_number(row, "HAUL"),
		", ".join(_chip_heads(row))], _chip_heads(row).has("HAUL") and _chip_number(row, "HAUL") == "2")
	var popped := sc._view.fx._pops.filter(func(p: CombatFx.Pop) -> bool: return p.text.ends_with("SCRAP"))
	_ok("and pops %s in rust over it" % str(popped.map(func(p: CombatFx.Pop) -> String: return p.text)),
		popped.size() == 1 and popped[0].text == "+2 SCRAP" and popped[0].col == UITheme.RUST)
	# The kill: the first hit lands on a live hull and pays, the second falls on the wreck.
	e.hp = 1
	cb.energy = 9
	cb.hand.insert(0, cut)
	cb.play(0, 0)
	var won: SectorScreen = null
	for i in 900:
		await _tree.process_frame
		var now := Router.current as SectorScreen
		if now != null and now != sc and not now.fighting() and now.paid_shown > 0:
			won = now
			break
	_ok("the win pays it out on LOCAL: +%d SCRAP over your ship (the fight cut %d)"
		% [won.paid_shown if won != null else 0, cb.haul], won != null and won.paid_shown == cb.haul
		and cb.haul == 3)


func _end() -> void:
	h.verdict("fightwordstest")
	_tree.quit(h.code())
