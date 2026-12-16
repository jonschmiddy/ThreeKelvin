extends Node

## THE SHIP SHOWS YOU (Jon, Dec 8): no lessons. When the player stops for STALL_S, the next thing
## lights in the game's own pointing look and breathes until it is used, one at a time, the highest
## row of the cue rule winning. Also A.S.H.'s remarks after firsts.
## Why: docs/why/Hints.md#the-ship-shows-you

const SECTION := "hints"
## No progress for this long and the next thing lights, s; in the first fight, no card picked up.
const STALL_S := 6.0
## One breath of a lit cue, s (look A: it breathes until it is used, Jon, Dec 8).
const BREATH_S := 1.8
## The cue rule's stall rows, highest first (the page's rows 3 and 5 to 11).
const CUES: Array[StringName] = [&"card", &"part", &"wreck", &"hold", &"loot", &"dock", &"event", &"local", &"scan", &"plot", &"star"]
## A cue retires once its thing was done this many times before it lit; kept in the profile.
const RETIRE_AT := 2
## A.S.H.'s remarks after a first (the page's drafts; text only until her re-voice).
const REMARKS := {
	&"jump": "That jump took %d fuel.",
	&"kill": "That wreck still has parts in it.",
	&"fit": "The new part put its cards in our deck.",
	&"dock": "The yard here can repair our hull and sell us fuel.",
	&"heat": "Running that hot cost us %d hull.",
}

## On for a harness that drives it by hand.
var forced := false
## Every cue that lit since launch, in order, and every remark asked of A.S.H. (the harnesses).
var cue_log: Array[StringName] = []
var remark_log: Array[StringName] = []
## The hints' own clock (the deltas `poll` is given), s.
var clock := 0.0

var _store := {}
var _loaded := false
var _tutorial := true
var _tutorial_read := false
## Seconds since the last progress (`note_progress`); in the first fight, `_fight_t` since the hand settled.
var _idle := 0.0
## Where things stood at the last poll (`_progress_mark`): a change is progress.
var _was_mark: Array[int] = []
## The last row that was the candidate (`_cand` may blink to none between).
var _last_cand: StringName = &""
## The row that lit, kept while it blinks out (a click on it can take its screen first).
var _was_lit: StringName = &""
var _was_cut := false
var _fight_t := 0.0
## The highest true row now, the cue lit (its subject as last applied) and how long it has been lit.
var _cand: StringName = &""
var _lit: StringName = &""
var _lit_cue: Cue = null
var _lit_t := 0.0
var _mark: CueMark = null
## What was so on the last poll, for the things done (`_track`).
var _was_screen: Object = null
var _was_sel := -1
var _was_mode: StringName = &""
var _was_open := -1
## SECTOR LOOT's view was open at the last poll.
var _was_loot := false
var _was_place := Vector2i(-9, -9)
var _was_fit: Array[int] = []
var _was_grab := false
var _was_fuel := 0
## The fight now, the one the card cue may light in (the profile's first), and a card picked up in it.
var _fight_of: Object = null
var _first_fight: Object = null
var _picked := false
## The Lock On card the first fight's cue points at before its attack; picking it up or playing it
## leaves the cue on, and once it is played after it lit the attack lights at once (`_lock_led`).
var _lock_card: CardData = null
var _lock_led := false
## A remark waiting for LOCAL at rest: after the first win, after the first part fitted.
var _kill_due := false
var _fit_due := false
## The star the chart's cue lights, per chart.
var _star_of := {}
## A part picked up in your ship's hold since it opened: the part's cue stays out till it shuts.
var _part_picked := false
var _was_held := false


func _ready() -> void:
	Sig.card_played.connect(func(c: CardData) -> void: _picked = _picked or c != _lock_card)
	Sig.run_started.connect(_on_run_started)
	Sig.jumped.connect(_on_jumped)
	Sig.combat_ended.connect(_on_fight_end)
	Sig.overheated.connect(func(burn: int) -> void: _first(&"heat", burn))
	# Progress, not input, starts the stall again. Why: docs/why/Hints.md#the-stall
	for s: Signal in [Sig.ship_changed, Sig.screen_changed, Sig.contracts_changed]:
		s.connect(note_progress)
	for s: Signal in [Sig.card_played, Sig.jumped, Sig.turn_started, Sig.combat_started]:
		s.connect(note_progress.unbind(1))
	Sig.combat_ended.connect(note_progress.unbind(2))


# ------------------------------------------------------------------ the switch and the store

func store_path() -> String:
	return DisplaySettings.hints_path()


## Cues and her remarks run: the player's TUTORIAL (Settings), and in a
## harness only when it asks. A party keeps them, each on its own screen.
func enabled() -> bool:
	if not tutorial_on():
		return false
	if forced:
		return true
	return "hints" in OS.get_cmdline_user_args() or not TestRun.active()


## THE TUTORIAL SWITCH (Settings' TUTORIAL), read once: `[hints] tutorial` in the settings file.
const TUTORIAL_KEY := "tutorial"


func tutorial_on() -> bool:
	if not _tutorial_read:
		var cfg := ConfigFile.new()
		_tutorial = true
		if cfg.load(DisplaySettings.path) == OK:
			_tutorial = bool(cfg.get_value(SECTION, TUTORIAL_KEY, true))
		_tutorial_read = true
	return _tutorial


## On or off, kept in the settings file. Off puts out a lit cue at once.
func set_tutorial(v: bool) -> void:
	_tutorial = v
	_tutorial_read = true
	var cfg := ConfigFile.new()
	cfg.load(DisplaySettings.path)
	cfg.set_value(SECTION, TUTORIAL_KEY, v)
	cfg.save(DisplaySettings.path)
	if not v:
		_out()


func _load() -> void:
	_store.clear()
	var cfg := ConfigFile.new()
	if cfg.load(store_path()) == OK and cfg.has_section(SECTION):
		for k in cfg.get_section_keys(SECTION):
			_store[k] = cfg.get_value(SECTION, k)
	_loaded = true


func _flag(k: String) -> bool:
	if not _loaded:
		_load()
	return bool(_store.get(k, false))


func _count(k: String) -> int:
	if not _loaded:
		_load()
	return int(_store.get(k, 0))


func _put(k: String, v: Variant) -> void:
	if not _loaded:
		_load()
	var cfg := ConfigFile.new()
	cfg.load(store_path())
	cfg.set_value(SECTION, k, v)
	cfg.save(store_path())
	_store[k] = v


func seen(id: StringName) -> bool:
	return _flag(String(id))


func mark_seen(id: StringName, v: bool = true) -> void:
	_put(String(id), v)


## How often the player did cue `id`'s thing before it lit (`RETIRE_AT` retires it).
func unprompted(id: StringName) -> int:
	return _count("cue_%s_n" % id)


func retired(id: StringName) -> bool:
	return unprompted(id) >= RETIRE_AT


## REPLAY TUTORIAL: every cue unretired, the first fight's card again, her remarks unsaid.
func reset() -> void:
	var cfg := ConfigFile.new()
	cfg.load(store_path())
	var keep := [TUTORIAL_KEY, DockMouth.HINT_KEY]
	if cfg.has_section(SECTION):
		for k in cfg.get_section_keys(SECTION):
			if not keep.has(k):
				cfg.erase_section_key(SECTION, k)
	cfg.save(store_path())
	_load()
	_out()
	_first_fight = null
	_last_cand = &""
	_was_lit = &""


## Re-read the file (a harness that wrote it behind our back).
func reload() -> void:
	_load()
	_tutorial_read = false


# ------------------------------------------------------------------ the clock

func _process(delta: float) -> void:
	poll(delta)


## One step: what the player did, then the highest true row, lit after a stall. Public so a
## harness can step it on its own clock.
func poll(delta: float) -> void:
	clock += delta
	_idle += delta
	_track()
	var mark := _progress_mark()
	if mark != _was_mark:
		_was_mark = mark
		note_progress()
	if not enabled():
		_out()
		return
	_firsts()
	var c := _pick()
	var id: StringName = c.id if c != null else &""
	if id != _cand:
		_out()
		# (a row that blinks out for a frame, a tag re-laid, keeps its stall clock)
		if id != &"" and id != _last_cand:
			_idle = 0.0
			_last_cand = id
			_was_lit = &""
		_cand = id
	if c == null:
		return
	if c.id == &"card":
		_fight_t += delta
	var stalled := (_fight_t if c.id == &"card" else _idle) >= STALL_S - 0.001
	if _lit == &"" and stalled and not retired(c.id):
		_lit = c.id
		_was_lit = c.id
		_lit_t = 0.0
		cue_log.append(c.id)
		print("[cue] %s lit after %.1f s" % [c.id, STALL_S])
	if _lit == &"":
		return
	_lit_t += delta
	_apply(c, breath(_lit_t))


## Look A's breath at `t` s lit: dark to full and back, from dark.
static func breath(t: float) -> float:
	return 0.5 - 0.5 * cos(TAU * t / BREATH_S)


## Progress (Jon, Dec 16): something moved forward, so the stall clock starts again. A click on
## nothing, a key that does nothing, the wheel or the pointer is not progress. Why: docs/why/Hints.md#the-stall
func note_progress() -> void:
	_idle = 0.0


## Where things stand, as the stall reads it: the place, the screen, and each panel open or shut.
## A change between two polls is progress (a screen or panel opened or shut, an option picked).
func _progress_mark() -> Array[int]:
	var cur: Object = Router.current if is_instance_valid(Router.current) else null
	var n: MapGen.MapNode = Run.node_at() if Run.hull != null and not Run.map.is_empty() else null
	var out: Array[int] = [Run.at, cur.get_instance_id() if cur != null else 0, int(menu_up()),
		int(Router.docked), int(_cut_of(cur) != null), n.taken.size() if n != null else -1]
	var sc := cur as SectorScreen
	if sc != null:
		var d := sc._events
		out.append_array([int(sc.fighting()), int(visible_transfer(sc) != null),
			String(d.page).hash() if d != null and is_instance_valid(d) else 0])
	var map := cur as SystemMapScreen
	if map != null and map.panel != null and is_instance_valid(map.panel):
		out.append(String(map.panel.mode).hash())
	var ch := cur as StarchartScreen
	if ch != null:
		out.append(ch._selected)
	return out


## The cue lit now (`card`, `plot`...), or &"" (the harnesses).
func lit() -> StringName:
	return _lit


## The highest true row now, lit or not.
func candidate() -> StringName:
	return _cand


# ------------------------------------------------------------------ what lights

## One row's subject this frame: what lights, and how.
class Cue:
	var id: StringName = &""
	## &"tag", &"wreck", &"bay", &"rect", &"card", &"part".
	var kind: StringName = &""
	var ship: ShipChoices = null
	var tag := ""
	var slot: EnemySlot = null
	var mouth: DockMouth = null
	var view: CardView = null
	var icon: ItemIcon = null
	var rect := Rect2()
	## The map's beacon lit with its card: [map, body, beacon].
	var beacon: Array = []

	func _init(i: StringName, k: StringName) -> void:
		id = i
		kind = k


## The highest true row of the cue rule, or null. Danger (row 1) and heat past the cap (row 2)
## outrank every stall cue on their screens, and light nothing after a stall.
func _pick() -> Cue:
	var cur := Router.current
	if cur == null or not is_instance_valid(cur) or not (cur as Node).is_inside_tree() or menu_up():
		return null
	if Run.hull == null or Run.dead:
		return null
	var cut := _cut_of(cur)
	if cut != null:
		var pc := _part_cue(cut)
		return pc if pc != null and not retired(pc.id) else null
	var sc := cur as SectorScreen
	if sc != null and sc.fighting():
		if Run.heat > Run.heat_cap():
			return null
		return _card_cue(sc)
	if sc != null:
		if not local_idle(sc) or danger_now():
			return null
		# (a retired row steps aside for the next one down)
		for c: Cue in [_wreck_cue(sc), _tag_cue(sc, &"hold", "FitPart"), _loot_cue(sc), _bay_cue(sc),
				_tag_cue(sc, &"scan", "ScanSector"), _tag_cue(sc, &"plot", "PlotJump")]:
			if c != null and not retired(c.id):
				return c
		return null
	var one: Cue = null
	if cur is SystemMapScreen:
		one = _event_cue(cur as SystemMapScreen)
		if one == null:
			one = _local_cue()
	elif cur is StarchartScreen:
		one = _star_cue(cur as StarchartScreen)
	return one if one != null and not retired(one.id) else null


## Row 4: your ship open, a new part in the hold a free mount takes, none picked up since it
## opened: that part's plate, lit and hopping (Jon, Dec 8: "the fight treatment").
func _part_cue(cut: CutawayView) -> Cue:
	if _part_picked or cut.t < 0.98 or cut.popup_open() or cut._mounts == null or cut._mounts._lit != null:
		return null
	var m := fitting_part()
	var icon := part_icon(cut, m) if m != null else null
	if icon == null:
		return null
	var q := Cue.new(&"part", &"part")
	q.icon = icon
	return q


## The hold's plate for part `m` in `cut`, or null.
static func part_icon(cut: CutawayView, m: ModuleData) -> ItemIcon:
	if cut == null or cut._hold == null:
		return null
	for c in cut._hold.get_children():
		if c is ItemIcon and (c as ItemIcon).held_item() == m and (c as Control).is_visible_in_tree():
			return c as ItemIcon
	return null


## Row 1: the tank under a third or the hull under a quarter (the danger tags are up).
static func danger_now() -> bool:
	if Run.hull == null or Run.map.is_empty() or Run.node_at() == null:
		return false
	return Run.fuel_low() or Run.hp * 4 < Run.max_hp()


## Row 3: the profile's first fight, no card picked up yet: its first attack card.
func _card_cue(sc: SectorScreen) -> Cue:
	var cb: Combat = Router.combat
	if cb == null or cb != _first_fight or _picked or not hand_settled(sc):
		return null
	var views: Array[CardView] = []
	for v in sc._hand._views:
		var cv := v as CardView
		if cv != null and is_instance_valid(cv) and cv.is_visible_in_tree():
			views.append(cv)
	# A free Lock On first, when an attack is still affordable after it (Jon, Dec 15).
	# Why: docs/why/Hints.md#lock-on-first
	if cb.lock_on == 0:
		for cv in views:
			var l := cv.card
			if l.lock_on > 0 and l.damage <= 0 and not l.unplayable and cb.can_play(l) \
					and _attack_view(cb, views, cb.energy - l.energy) != null:
				_lock_card = l
				var lq := Cue.new(&"card", &"card")
				lq.view = cv
				return lq
	var av := _attack_view(cb, views, cb.energy)
	if av == null:
		return null
	_lock_card = null
	var q := Cue.new(&"card", &"card")
	q.view = av
	return q


## The first attack in the hand playable with `energy`, or null: the card the cue lights.
static func _attack_view(cb: Combat, views: Array[CardView], energy: int) -> CardView:
	for cv in views:
		var c := cv.card
		if not c.unplayable and c.damage > 0 and c.aims_at_enemy() and cb.can_play(c) and c.energy <= energy:
			return cv
	return null


## Row 5: a wreck here with parts left, one a click opens.
func _wreck_cue(sc: SectorScreen) -> Cue:
	var sl := wreck_slot(sc)
	if sl == null:
		return null
	var q := Cue.new(&"wreck", &"wreck")
	q.slot = sl
	return q


## The first wreck in view with something left in it, or null.
static func wreck_slot(sc: SectorScreen) -> EnemySlot:
	var n := Run.node_at() if not Run.map.is_empty() else null
	if n == null or sc._view == null:
		return null
	var k := 0
	for raw in Run.wrecks_here(n):
		var h: MapGen.Jetsam = raw
		if Run.jetsam_left(n, h) > 0:
			var sl := sc._view.slot(k) as EnemySlot
			if sl != null and sl.is_visible_in_tree() and sl.opened.is_valid():
				return sl
		k += 1
	return null


## Under STORAGE: FIT THE NEW PART (Jon, Dec 8: "the tutorial could have it glow or something"): loose
## things in the system's pile, the SECTOR LOOT door at LOCAL's bottom middle (`LootDoor`).
## Why: docs/why/Hints.md#sector-loot
func _loot_cue(sc: SectorScreen) -> Cue:
	var d := LocalTag.word_on(sc, "SectorLoot")
	if d == null:
		return null
	var q := Cue.new(&"loot", &"rect")
	q.rect = d.get_global_rect()
	return q


## Rows 6, 9, 10: a tag on your ship (STORAGE: FIT THE NEW PART, BRIDGE: SCAN SECTOR or PLOT A JUMP).
func _tag_cue(sc: SectorScreen, id: StringName, nm: String) -> Cue:
	var ch := ship_choices(sc)
	if ch == null or ch.tag_named(nm) == null:
		return null
	var q := Cue.new(id, &"tag")
	q.ship = ch
	q.tag = nm
	return q


## Row 7: a station in view whose bay takes a click.
func _bay_cue(sc: SectorScreen) -> Cue:
	var m := sc._mouth
	if m == null or not is_instance_valid(m) or not m.live():
		return null
	var q := Cue.new(&"dock", &"bay")
	q.mouth = m
	return q


## Row 8: the sector map's list with an open event: its first open card, and its beacon.
func _event_cue(map: SystemMapScreen) -> Cue:
	if ZoomLadder.busy() or map.panel == null or not is_instance_valid(map.panel) or map.panel.mode != &"list":
		return null
	var first: Array[Variant] = map.panel.first_open_card()
	if first.is_empty():
		return null
	var card := first[0] as Control
	if card == null or not card.is_visible_in_tree():
		return null
	var q := Cue.new(&"event", &"rect")
	q.rect = card.get_global_rect()
	q.beacon = [map, first[1], first[2]]
	return q


## Row 8's other half (Jon, Dec 8, yes to gap 1): the sector map with no open event, and LOCAL
## holding the next thing: the HUD's LOCAL tab.
## Why: docs/why/Hints.md#the-local-tab
func _local_cue() -> Cue:
	if ZoomLadder.busy() or danger_now() or ShipChoices.open_event_here() or local_next() == &"":
		return null
	var hud := Router.hud
	if hud == null or not is_instance_valid(hud) or not hud.is_visible_in_tree() or hud._tab_sector.disabled:
		return null
	var r := hud.tab_rect(&"local")
	if not r.has_area():
		return null
	var q := Cue.new(&"local", &"rect")
	q.rect = r
	return q


## The row LOCAL would light, read from what is so rather than its screen (it is not up): a wreck
## with parts left, a part to fit, the bay; a retired row steps aside. &"" for none.
func local_next() -> StringName:
	var n := Run.node_at() if Run.hull != null and not Run.map.is_empty() else null
	if n == null or Run.dead:
		return &""
	var wreck := false
	for raw in Run.wrecks_here(n):
		if Run.jetsam_left(n, raw as MapGen.Jetsam) > 0:
			wreck = true
			break
	var bay := n.type == MapGen.NodeType.STATION and not Router.final_loot and not Router.docked \
		and ZoomLadder.chosen() and Router.at_station(n) and not (Run.hellbender_alive() and Run.hellbender_at == n.index)
	var loot := LootDoor.count_at(n) > 0
	for row: Array in [[&"wreck", wreck], [&"hold", fitting_part() != null], [&"loot", loot], [&"dock", bay]]:
		if bool(row[1]) and not retired(StringName(row[0])):
			return StringName(row[0])
	return &""


## Row 11: the chart with no star picked: the nearest easy star's row.
func _star_cue(ch: StarchartScreen) -> Cue:
	if ZoomLadder.busy() or ch._selected >= 0 or ch._neigh == null or not ch._neigh.is_visible_in_tree():
		return null
	var row := _easy_row(ch)
	if row == null or not row.is_visible_in_tree():
		return null
	var q := Cue.new(&"star", &"rect")
	q.rect = row.get_global_rect()
	return q


## The in-range row to light: one JUMP can reach, least danger first, then nearest; kept per chart.
func _easy_row(ch: StarchartScreen) -> Control:
	var key := ch.get_instance_id()
	var have: Variant = _star_of.get(key)
	if have is Control and is_instance_valid(have) and (have as Control).get_parent() == ch._neigh:
		return have as Control
	var here := Run.node_at()
	var best: Control = null
	var best_k := INF
	for c in ch._neigh.get_children():
		var b := c as Button
		if b == null or here == null:
			continue
		var i := int(b.get_meta(&"node", -1))
		if i < 0 or i >= Run.map.size():
			continue
		var n: MapGen.MapNode = Run.map[i]
		if not Run.can_jump_to(n):
			continue
		var k := float(n.danger) * 100.0 + MapGen.hop_distance(here, n)
		if k < best_k:
			best_k = k
			best = b
	_star_of = {key: best}
	return best


## Lights cue `c` at level `k` (0 puts it out): each subject wears its own pointing look.
func _apply(c: Cue, k: float) -> void:
	_lit_cue = c
	match c.kind:
		&"tag":
			c.ship.set_cue(c.tag, k)
		&"wreck":
			c.slot.set_cue(k)
		&"bay":
			c.mouth.cue = k
		&"card":
			c.view.set_cued(k > 0.0 or _lit == &"card")
		&"part":
			c.icon.set_cued(k > 0.0 or _lit == &"part")
		&"rect":
			_mark_on().light_rect(c.rect, k)
			if c.beacon.size() == 3 and is_instance_valid(c.beacon[0]):
				(c.beacon[0] as SystemMapScreen).card_hover(int(c.beacon[1]), c.beacon[2], k > 0.3)


## The lit cue goes out (used, or its subject gone).
func _out() -> void:
	if _lit_cue != null:
		var c := _lit_cue
		_lit_cue = null
		if (c.ship != null and is_instance_valid(c.ship)) or (c.slot != null and is_instance_valid(c.slot)) \
				or (c.mouth != null and is_instance_valid(c.mouth)) or (c.view != null and is_instance_valid(c.view)) \
				or (c.icon != null and is_instance_valid(c.icon)) \
				or c.kind == &"rect":
			var was := _lit
			_lit = &""
			if c.kind != &"rect" or c.beacon.is_empty() or is_instance_valid(c.beacon[0]):
				_apply(c, 0.0)
			_lit = was
	if _mark != null and is_instance_valid(_mark):
		_mark.light_rect(Rect2(), 0.0)
	_lit = &""
	_lit_cue = null
	_cand = &""


func _mark_on() -> CueMark:
	if _mark == null or not is_instance_valid(_mark):
		_mark = CueMark.new()
	var host := Ash.host_node()
	if host != null and _mark.get_parent() != host:
		if _mark.get_parent() != null:
			_mark.get_parent().remove_child(_mark)
		host.add_child(_mark)
	return _mark


# ------------------------------------------------------------------ what the player did

## Things done since the last poll: a cue used (it goes out) or done unprompted (counted toward
## retiring it), and the firsts her remarks wait on.
func _track() -> void:
	var cur := Router.current
	if cur != _was_screen:
		_was_screen = cur
		# (only while that row was the one: a jump's arrival on the map is not a scan)
		if cur is StarchartScreen and _last_cand == &"plot":
			_did(&"plot")
		elif cur is SystemMapScreen and _last_cand == &"scan":
			_did(&"scan")
		elif cur is SectorScreen and _last_cand == &"local":
			_did(&"local")
		elif cur is StationScreen:
			if _last_cand == &"dock":
				_did(&"dock")
			_first(&"dock")
	_track_chart(cur as StarchartScreen)
	_track_map(cur as SystemMapScreen)
	_track_fight(cur as SectorScreen)
	_track_wrecks()
	_track_loot(cur as SectorScreen)
	_track_fit(cur)
	_track_part(cur)
	_was_fuel = Run.fuel


func _track_chart(ch: StarchartScreen) -> void:
	var sel := ch._selected if ch != null else -1
	if ch != null and sel >= 0 and _was_sel < 0:
		_did(&"star")
	_was_sel = sel


func _track_map(map: SystemMapScreen) -> void:
	var mode: StringName = &""
	if map != null and map.panel != null and is_instance_valid(map.panel):
		mode = map.panel.mode
	if mode == &"event" and _was_mode == &"list":
		_did(&"event")
	_was_mode = mode


## A fight: the first one this profile gets the card cue; a card picked up uses it.
func _track_fight(sc: SectorScreen) -> void:
	var cb: Combat = Router.combat if sc != null and sc.fighting() else null
	if cb != _fight_of:
		_fight_of = cb
		_picked = false
		_fight_t = 0.0
		_lock_card = null
		_lock_led = false
		if cb != null and enabled() and not seen(&"first_fight"):
			_first_fight = cb
			mark_seen(&"first_fight")
	if cb == null:
		_was_grab = false
		return
	if not hand_settled(sc) and not _picked and not _lock_led:
		_fight_t = 0.0 if _lit != &"card" else _fight_t
	var held := sc._grab_view if sc._grab_view != null else sc._aim_view
	var grab := held != null
	if grab and not _was_grab and not _picked:
		if _lock_card != null and is_instance_valid(held) and held.card == _lock_card:
			# (the lit Lock On picked up: the clock stays run, so its attack lights once it lands)
			_lock_led = _lit == &"card"
		else:
			_picked = true
			if cb == _first_fight:
				_did(&"card")
	_was_grab = grab


func _track_wrecks() -> void:
	var here := Run.hull != null and Run.at >= 0 and Run.at < Run.map.size()
	var place := Vector2i(Run.at, Run.site_here()) if here else Vector2i(-9, -9)
	var op := _opened_here()
	if place == _was_place and op > _was_open and _was_open >= 0:
		_did(&"wreck")
	if place != _was_place:
		_kill_due = false
	_was_place = place
	_was_open = op


## The system's pile opened (SECTOR LOOT's door, or anything else that opens it).
func _track_loot(sc: SectorScreen) -> void:
	# (SECTOR LOOT's view is the pile and the opened wrecks as one, `MapGen.PileView`; a wreck's own is not)
	var open := sc != null and sc._transfer != null and is_instance_valid(sc._transfer) \
		and sc._transfer._jetsam is MapGen.PileView
	if open and not _was_loot:
		_did(&"loot")
	_was_loot = open


## A part from the hold fitted (a new part on the ship while your ship is open).
func _track_fit(cur) -> void:
	var now: Array[int] = []
	for m in Run.installed:
		now.append(m.get_instance_id())
	var open := _cut_of(cur) != null
	if open:
		for i in now:
			if not _was_fit.has(i):
				_did(&"part")
				_fit_due = true
				break
	_was_fit = now


## Your ship's hold: a part picked up (any part: the mounts light for it) puts the part's cue
## out till your ship is shut and opened again.
func _track_part(cur) -> void:
	var cut := _cut_of(cur)
	if cut == null:
		_part_picked = false
		_was_held = false
		_was_cut = false
		return
	# (your ship opened is the hold tag's thing: STORAGE: FIT THE NEW PART)
	if not _was_cut:
		_was_cut = true
		if _last_cand == &"hold":
			_did(&"hold")
	var held := (cut._mounts != null and cut._mounts._lit != null) or cut.get_viewport().gui_is_dragging()
	if held and not _was_held:
		_part_picked = true
		if _lit == &"part":
			print("[cue] part used")
			_out()
	_was_held = held


## Cue `id`'s thing was done: lit, it goes out; not lit, it counts toward retiring it.
func _did(id: StringName) -> void:
	if not enabled():
		return
	note_progress()
	if _lit == id or _was_lit == id:
		print("[cue] %s used" % id)
		_out()
		_was_lit = &""
		return
	var n := unprompted(id) + 1
	if n <= RETIRE_AT:
		_put("cue_%s_n" % id, n)
		if n == RETIRE_AT:
			print("[cue] %s retired: done twice before it lit" % id)


func _on_run_started() -> void:
	_was_fit.clear()
	for m in Run.installed:
		_was_fit.append(m.get_instance_id())
	_was_open = -1
	_kill_due = false
	_fit_due = false
	_was_fuel = Run.fuel
	_star_of.clear()


func _on_jumped(_i: int) -> void:
	_first(&"jump", maxi(0, _was_fuel - Run.fuel))


func _on_fight_end(res: StringName, _text: String) -> void:
	if res == &"victory" or res == &"won":
		_kill_due = true


## The remarks that wait for LOCAL at rest.
func _firsts() -> void:
	var sc := Router.current as SectorScreen
	if sc == null or not local_idle(sc):
		return
	if _kill_due and wreck_slot(sc) != null:
		_kill_due = false
		_first(&"kill")
	if _fit_due and sc._cutaway == null:
		_fit_due = false
		_first(&"fit")


## A.S.H.'s remark after a first, once a profile (`n` fills its number).
func _first(id: StringName, n: int = 0) -> void:
	if not enabled() or seen(StringName("remark_" + String(id))):
		return
	mark_seen(StringName("remark_" + String(id)))
	var line := String(REMARKS[id])
	if line.contains("%d"):
		line = line % n
	remark_log.append(id)
	Ash.remark(id, line)


# ------------------------------------------------------------------ the hold

## A part in the hold that a free mount takes, or null (STORAGE: FIT THE NEW PART names it).
static func fitting_part() -> ModuleData:
	for it in Run.cargo:
		var m := it as ModuleData
		if m == null:
			continue
		var fm := Run.free_mount(m.slot)
		if fm >= 0 and Run.refit_allowed(m, m.slot, fm, -1):
			return m
	return null


# ------------------------------------------------------------------ the screens

## The cutaway open on `cur` (LOCAL's or the station's), or null.
func _cut_of(cur) -> CutawayView:
	var cut: CutawayView = null
	if cur is SectorScreen:
		cut = (cur as SectorScreen)._cutaway
	elif cur is StationScreen:
		cut = (cur as StationScreen)._cutaway
	if cut == null or not is_instance_valid(cut) or not cut.is_open():
		return null
	return cut


static func ship_choices(sc: SectorScreen) -> ShipChoices:
	var d := sc._events
	if d == null or not is_instance_valid(d):
		return null
	return d.ship_choices()


## The wrecks here opened so far.
func _opened_here() -> int:
	var n := Run.node_at() if Run.hull != null and not Run.map.is_empty() else null
	if n == null:
		return 0
	var k := 0
	for raw in Run.wrecks_here(n):
		var h: MapGen.Jetsam = raw
		if h.is_wreck() and h.opened:
			k += 1
	return k


## LOCAL at rest, nothing coming up on it: no event held or open, your ship shut.
static func local_idle(sc: SectorScreen) -> bool:
	if sc == null or not sc.cutaway_ready() or ZoomLadder.busy():
		return false
	if not LocalEventDrawer.pending.is_empty():
		return false
	var d := sc._events
	if d != null and is_instance_valid(d) and (d.page != &"" or not d.deferred.is_empty()):
		return false
	return true


## A fight's hand is up and yours to play: the band settled, END TURN live.
static func hand_settled(sc: SectorScreen) -> bool:
	if sc == null or not sc.fighting() or sc._hand == null or not sc._hand.is_visible_in_tree():
		return false
	if sc._hold or sc._opening:
		return false
	return sc._end_button != null and sc._end_button.is_visible_in_tree() and not sc._end_button.disabled


## The wreck's (or an event reward's) window, if one is open on LOCAL.
func visible_transfer(sc: SectorScreen) -> TransferView:
	if sc == null:
		return null
	if sc._transfer != null and is_instance_valid(sc._transfer) and sc._transfer.is_visible_in_tree():
		return sc._transfer
	var d := sc._events
	if d != null and is_instance_valid(d) and d._transfer != null and is_instance_valid(d._transfer) \
			and d._transfer.is_visible_in_tree():
		return d._transfer
	return null


## The escape menu is up. It is Main's (`Main.toggle_menu`), and Main sits above the screens
## inside the game's picture, not at the scene's root.
func menu_up() -> bool:
	var n: Node = Router.content
	while n != null:
		if n.get_script() != null and "_menu" in n:
			return n.get("_menu") != null
		n = n.get_parent()
	return false


# ------------------------------------------------------------------ the pieces

## THE CUE'S RECTANGLE: the mint outline the game draws round a pointed-at row or card, at the
## breath's level. Over the picture, under the escape menu.
class CueMark extends Control:
	var rect := Rect2()
	var level := 0.0

	func _init() -> void:
		name = "CueMark"
		top_level = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		z_index = 48
		position = Vector2.ZERO

	func light_rect(r: Rect2, k: float) -> void:
		if r == rect and is_equal_approx(k, level):
			return
		rect = r
		level = k
		size = get_viewport_rect().size
		queue_redraw()

	func _draw() -> void:
		if level <= 0.0 or not rect.has_area():
			return
		MarkOutline.draw_rect_mark(self, rect, float(UITheme.MARK_PX), Color(UITheme.MARK, level))
