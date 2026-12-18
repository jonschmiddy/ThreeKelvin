extends Node

## The hull perks said as they fire, in real fights: Hold Fire's "+2 ENERGY  HOLD FIRE", MELTDOWN over your ship, a
## Cut into a full hold's "N SCRAP LEFT OUTSIDE" (with "+N SCRAP" for a part that fit), a partner's hit saying none of
## them, and nothing ever naming Hoard. `shots=<dir>` (windowed) saves the screen as each is said.
## Why: docs/why/PerkShow.md#the-test

var h := Harness.new()
var _tree: SceneTree
var _shots := ""
## Every pop drawn since the last `_listen`: [text, colour].
var _seen: Array = []
## The pops already up when `_listen` was called (still rising from the case before), by instance id.
var _old: Dictionary = {}
## Words to photograph when first drawn, and the frame each is due.
var _want: Dictionary = {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await _tree.process_frame
	_shots = Harness.arg("shots", "")
	if _shots != "":
		DisplayServer.window_set_size(DisplaySettings.HARNESS_WINDOW)
		DirAccess.make_dir_recursive_absolute(_shots)
		await Harness.frames(_tree, 4)
		Router.animate_in_harness = true
	elif _tree.root.size.x < 1000:
		_tree.root.size = Vector2i(1920, 1080)
	await _hold_fire()
	await _meltdown()
	await _full_hold()
	h.verdict("perkwordstest")
	_tree.quit(h.code())


func _process(_delta: float) -> void:
	for fx: CombatFx in _tree.root.find_children("*", "CombatFx", true, false) if _tree != null else []:
		for p: CombatFx.Pop in fx._pops:
			if _old.has(p.get_instance_id()):
				continue
			if not _seen.has([p.text, p.col]):
				_seen.append([p.text, p.col])
			if _want.has(p.text) and int(_want[p.text]) < 0:
				_want[p.text] = Engine.get_frames_drawn() + 10
	for t: String in _want.keys():
		if int(_want[t]) >= 0 and Engine.get_frames_drawn() >= int(_want[t]):
			_want.erase(t)
			var name := t.to_lower().replace(" ", "_").replace("+", "")
			_tree.root.get_texture().get_image().save_png("%s/%s.png" % [_shots, name])
			print("perkwords: shot %s" % name)


## From now on, every pop drawn is gathered afresh, and `words` are photographed as they appear (with `shots=`).
func _listen(words: Array = []) -> void:
	_seen.clear()
	_old.clear()
	for fx: CombatFx in _tree.root.find_children("*", "CombatFx", true, false):
		for p: CombatFx.Pop in fx._pops:
			_old[p.get_instance_id()] = true
	if _shots != "":
		for w: String in words:
			_want[w] = -1


func _said(text: String, col: Color) -> bool:
	return _seen.has([text, col])


func _texts() -> Array:
	return _seen.map(func(s: Array) -> String: return s[0])


## No pop names Hoard or the Block it gives (Jon, Dec 16: both its words cut; HOARD +N in the top bar says it).
func _no_hoard(what: String) -> void:
	var bad := []
	for t: String in _texts():
		if "HOARD" in t or ("BLOCK" in t and not t.begins_with("BLOCKED")):
			bad.append(t)
	h._ok("%s: nothing names Hoard (%s)" % [what, bad], bad.is_empty())


## A fresh run on `mk`'s medium hull, in a fight with `foes` Cutters on the first system.
func _fight(mk: StringName, foes: int, scrap: int = -1) -> Combat:
	Rng.forced = Harness.seed_arg(4242)
	Run.start_new_run(mk, int(HullData.Weight.MEDIUM))
	Run.hand_size_override = 5
	if scrap >= 0:
		Run.store_scrap(scrap)
	for n: MapGen.MapNode in Run.map:
		n.ambush_rolled = true
		n.ambush_pending = false
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM and not n.cleared:
			Run.at = n.index
			n.visited = true
			SectorScreen._approached_at = n.index
			break
	Router.show_local()
	await Harness.frames(_tree, 30)
	var extras: Array = []
	for i in foes - 1:
		extras.append(DB.enemies[&"cutter"])
	Router.start_combat(DB.enemies[&"cutter"], extras, true, false)
	await Harness.frames(_tree, 150)
	return Router.combat


## The fight won outright, back to LOCAL, so the next case starts clean.
func _end(cb: Combat) -> void:
	if cb != null and not cb.finished:
		for e in cb.enemies:
			if e.hp > 0:
				cb.damage_enemy(9999, 1, "harness", e)
	for i in 900:
		await Harness.frames(_tree, 1)
		if Router.current is SectorScreen and not (Router.current as SectorScreen).fighting():
			break
	await Harness.frames(_tree, 30)


## The first playable card in the hand that `want` takes, played at the first enemy.
func _play(cb: Combat, want: Callable) -> bool:
	for i in cb.hand.size():
		var c: CardData = cb.hand[i]
		if cb.can_play(c) and want.call(c):
			cb.play(i, 0)
			return true
	return false


## HOLD FIRE (Graevor): END TURN with no attack, and the next turn's +2 is said off the energy box.
func _hold_fire() -> void:
	var cb := await _fight(&"graevor", 1)
	if not h._ok("Hold Fire: a fight on a Graevor hull", cb != null and Run.hull.has_perk(&"hold_fire")):
		return
	_listen(["+2 ENERGY  HOLD FIRE"])
	(Router.current as SectorScreen)._on_end_turn()
	for i in 600:
		await Harness.frames(_tree, 1)
		if _said("+2 ENERGY  HOLD FIRE", HitText.colour(&"gain")):
			break
	h._ok("Hold Fire: turn 2 paid +2 (held_fire %d, turn %d)" % [cb.held_fire, cb.turn], cb.held_fire == 2)
	h._ok("Hold Fire: \"+2 ENERGY  HOLD FIRE\" in the gain colour (%s)" % [_texts()],
		_said("+2 ENERGY  HOLD FIRE", HitText.colour(&"gain")))
	_no_hoard("Hold Fire")
	await Harness.frames(_tree, 40)
	await _end(cb)


## MELTDOWN (Pyrath): a hot card over the line, END TURN, and MELTDOWN over your ship with the burn's own pop.
func _meltdown() -> void:
	var cb := await _fight(&"pyrath", 2)
	if not h._ok("Meltdown: a fight on a Pyrath hull", cb != null and Run.hull.has_perk(&"meltdown")):
		return
	Run.heat = Run.heat_cap() - 1
	Sig.resources_changed.emit()
	Sig.player_combat_state_changed.emit()
	await Harness.frames(_tree, 20)
	_listen([SectorScreen.MELTDOWN])
	var hot := _play(cb, func(c: CardData) -> bool: return c.heat > 0)
	await Harness.frames(_tree, 25)
	(Router.current as SectorScreen)._on_end_turn()
	for i in 600:
		await Harness.frames(_tree, 1)
		if _said(SectorScreen.MELTDOWN, HitText.colour(&"damage")):
			break
	await Harness.frames(_tree, 30)
	var said := _texts()
	h._ok("Meltdown: a hot card took it over the line (%s)" % hot, hot)
	h._ok("Meltdown: MELTDOWN in the damage colour, once (%s)" % [said], _said(SectorScreen.MELTDOWN,
		HitText.colour(&"damage")) and said.count(SectorScreen.MELTDOWN) == 1)
	h._ok("Meltdown: with the burn's own OVERHEAT", said.any(func(t: String) -> bool: return t.ends_with("OVERHEAT")))
	_no_hoard("Meltdown")
	await _end(cb)


## A CUT INTO A FULL HOLD (Orvaken, the hold full so Hoard is at 8): what did not fit is said as left outside, with
## "+N SCRAP" first for a part that fit; then a partner's hit, as `Combat` draws one, says none of it.
func _full_hold() -> void:
	_listen()
	var cb := await _fight(&"orvaken", 1, 0)
	if not h._ok("Full hold: a fight on an Orvaken hull", cb != null and Run.hull.has_perk(&"hoard")):
		return
	_no_hoard("Hoard's fight opening (%d Block)" % cb.block)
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
	var free := Run.cargo_slots() - Run.cargo_used()
	Run.store_scrap(Run.scrap_room() + free * ScrapPile.SMALL_CAP - 1)
	h._ok("Full hold: room for 1 more scrap (%d)" % Run.scrap_room(), Run.scrap_room() == 1)
	_listen(["+1 SCRAP", SectorScreen.LEFT_OUTSIDE % 1])
	cb.hand.insert(0, cut)
	cb.play(0, 0)
	await Harness.frames(_tree, 40)
	h._ok("Full hold: 1 of 2 fit, +1 SCRAP in rust then 1 SCRAP LEFT OUTSIDE (%s)" % [_texts()],
		_said("+1 SCRAP", HitText.colour(&"scrap")) and _said(SectorScreen.LEFT_OUTSIDE % 1, HitText.colour(&"miss"))
		and not "+2 SCRAP" in _texts())
	await Harness.frames(_tree, 40)
	_listen([SectorScreen.LEFT_OUTSIDE % 2])
	cb.hand.insert(0, cut)
	cb.play(0, 0)
	await Harness.frames(_tree, 40)
	h._ok("Full hold: none fit, 2 SCRAP LEFT OUTSIDE and no +N SCRAP (%s)" % [_texts()],
		_said(SectorScreen.LEFT_OUTSIDE % 2, HitText.colour(&"miss"))
		and not _texts().any(func(t: String) -> bool: return t.begins_with("+") and t.ends_with(" SCRAP")))
	await Harness.frames(_tree, 40)
	# A partner's card played elsewhere lands here as this (`Combat._on_fight_changed`): about their ship, not yours.
	_listen()
	Sig.combat_hit.emit(false, 0, 5, 0, 0, 1)
	await Harness.frames(_tree, 40)
	var mine := []
	for t: String in _texts():
		if "SCRAP" in t or "HOLD FIRE" in t or t == SectorScreen.MELTDOWN:
			mine.append(t)
	h._ok("A partner's hit with your hold full: its -5 and no words of yours (%s)" % [_texts()],
		"-5" in _texts() and mine.is_empty())
	_no_hoard("Full hold")
	await _end(cb)
