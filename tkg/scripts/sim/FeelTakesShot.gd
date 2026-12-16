extends Node

## The two feel mocks photographed in the real screens (Jon, Dec 16: "mock first"): a part fitted in the
## refit view (`-- deckfly=N`), and the three hull perks in a fight (`-- perkshow=N`).
## Why: docs/why/FeelTakes.md#the-harness

var _out := ""
var _k := 0
var _rec := ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	# the game's own 1920x1080 window, shell and all: the scale Jon sees it at
	DisplayServer.window_set_size(DisplaySettings.HARNESS_WINDOW)
	for i in 4:
		await RenderingServer.frame_post_draw
	Router.animate_in_harness = true
	_out = Harness.arg("out", "user://feeltakes")
	DirAccess.make_dir_recursive_absolute(_out)
	CutawayView.fixed_step = 1.0 / 30.0
	ShipView.shot_clock = 0.0
	match Harness.arg("what", "fit"):
		"fit":
			await _fit()
		"fight":
			await _fight()
		"patch":
			await _patch()
	tree.quit()


## Waits `n` drawn frames, saving each to `<out>/<_rec>/f_NNNN.png` while `_rec` names a clip.
func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw
		if ShipView.shot_clock >= 0.0:
			ShipView.shot_clock += 1.0 / 30.0
		if _rec != "":
			get_tree().root.get_texture().get_image().save_png("%s/%s/f_%04d.png" % [_out, _rec, _k])
			_k += 1


func _clip(name: String) -> void:
	_rec = name
	_k = 0
	if name != "":
		DirAccess.make_dir_recursive_absolute("%s/%s" % [_out, name])


func _still(name: String) -> void:
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("feeltakes: %s" % name)


# ------------------------------------------------------------------ the refit

## A part fitted from the hold onto an empty mount, then taken off again, filmed.
func _fit() -> void:
	Rng.forced = Harness.seed_arg(4242)
	var mk := StringName(Harness.arg("manufacturer", "graevor"))
	Run.start_new_run(mk, int(HullData.Weight.MEDIUM))
	# a weapon off the ship into the hold, so there is a mount to fit it back on
	var m: ModuleData = null
	for im: ModuleData in Run.installed:
		if im.slot == ModuleData.Slot.WEAPON and im.resolved_cards().size() >= 2:
			m = im
	if m == null:
		m = Run.installed[0]
	var slot := m.slot
	var index := m.mount
	Run.uninstall_module(m)
	var idx := -1
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM and not n.cleared:
			idx = n.index
			break
	Run.at = idx
	Run.map[idx].visited = true
	SectorScreen._approached_at = idx
	Router.show_local()
	await _frames(60)
	var sc := Router.current as SectorScreen
	var cut := sc.open_cutaway() if sc != null else null
	if cut == null:
		print("feeltakes: the cutaway would not open")
		return
	await _frames(40)
	print("feeltakes: fitting %s (%d cards) at %s %d" % [m.name, m.resolved_cards().size(), slot, index])
	_still("fit_before")
	_clip("fit_clip")
	await _frames(6)
	cut._on_mount_drop({"module": m, "origin": &"hold"}, slot, index)
	await _frames(1)
	if cut._deck_fly != null:
		print("feeltakes: stack %s, lands at %s, fly %s, view %s" % [UiRect.of(cut._deck_stack), cut._deck_fly._stack_mid(),
			UiRect.of(cut._deck_fly), UiRect.of(cut)])
	var mid := int(Harness.arg("mid", "8")) - 1
	await _frames(mid)
	_still("fit_mid")
	await _frames(40 - mid)
	_still("fit_after")
	# and off again, to the hold
	cut._on_lift(m)
	await _frames(2)
	cut._on_hold_drop({"module": m, "origin": &"hold"}, Run.find_hold_slot(m))
	await _frames(int(Harness.arg("mid", "8")))
	_still("unfit_mid")
	await _frames(40)
	_clip("")


# ------------------------------------------------------------------ the fight

## One perk at work in a fight, `perk=holdfire|meltdown|hoard|spend|overflow`: a still in the state, then (`film=F`)
## the moment it changes, filmed: an attack (Hold Fire), a hot card over the line (Meltdown), Cash Out (a spend), a
## Cut into a full hold and the win after it (overflow, then LOCAL with the scrap left outside).
func _fight() -> void:
	var perk := Harness.arg("perk", "holdfire")
	var mk: StringName = {"holdfire": &"graevor", "meltdown": &"pyrath"}.get(perk, &"orvaken")
	Rng.forced = Harness.seed_arg(4242)
	Run.start_new_run(mk, int(HullData.Weight.MEDIUM))
	Run.hand_size_override = 5
	if mk == &"orvaken" and perk != "overflow":
		Run.store_scrap(int(Harness.arg("scrap", "30")))
	if perk == "overflow":
		var free := Run.cargo_slots() - Run.cargo_used()
		Run.store_scrap(Run.scrap_room() + free * ScrapPile.SMALL_CAP)
	var idx := -1
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM and not n.cleared:
			idx = n.index
			break
	Run.at = idx
	Run.map[idx].visited = true
	SectorScreen._approached_at = idx
	var extras: Array = []
	if perk == "meltdown":
		extras.append(DB.enemies[&"cutter"])
	Router.start_combat(DB.enemies[&"cutter"], extras, true, false)
	await _frames(int(Harness.arg("wait", "150")))
	var cb := Router.combat
	if cb == null:
		print("feeltakes: no fight")
		return
	if perk == "meltdown":
		# heat one under the line, then (filmed) a hot card takes it over
		Run.heat = Run.heat_cap() + (3 if Harness.arg("film", "0") == "0" else -1)
		Sig.resources_changed.emit()
		Sig.player_combat_state_changed.emit()
		await _frames(20)
	if perk == "spend":
		_to_hand(cb, &"seal", "Cash Out")
	_say(cb, perk)
	_still("%s_%s" % [perk, Harness.arg("tag", "today")])
	var film := int(Harness.arg("film", "0"))
	if film <= 0:
		return
	_clip("%s_clip" % perk)
	await _frames(15)
	match perk:
		"holdfire", "overflow":
			_play(cb, func(c: CardData) -> bool: return c.cut if perk == "overflow" else c.deals_damage())
		"meltdown":
			_play(cb, func(c: CardData) -> bool: return c.heat > 0)
		"spend":
			_play(cb, func(c: CardData) -> bool: return c.name == "Cash Out")
	await _frames(int(Harness.arg("mid", "20")))
	_say(cb, perk)
	_still("%s_%s_mid" % [perk, Harness.arg("tag", "today")])
	await _frames(film - 15 - int(Harness.arg("mid", "20")))
	_clip("")
	if perk == "overflow":
		await _win(cb)


func _say(cb: Combat, perk: String) -> void:
	print("feeltakes: %s turn %d energy %d attacks %d block %d heat %d/%d burn %d scrap %d overflow %d" % [perk,
		cb.turn, cb.energy, cb.attacks_this_turn, cb.block, Run.heat, Run.heat_cap(), cb.end_turn_burn(),
		Run.scrap_total(), cb.overflow])


## A card of part `mid` named `nm` put in the hand (the harness's, not a draw).
func _to_hand(cb: Combat, mid: StringName, nm: String) -> void:
	for c in (DB.modules[mid] as ModuleData).resolved_cards():
		if c.name == nm:
			cb.hand.append(c)
	Sig.hand_changed.emit()


## The first playable card in the hand that `want` takes, played at the first enemy.
func _play(cb: Combat, want: Callable) -> void:
	for i in cb.hand.size():
		var c: CardData = cb.hand[i]
		if cb.can_play(c) and want.call(c):
			print("feeltakes: plays %s" % c.name)
			cb.play(i, 0)
			return
	print("feeltakes: no card to play")


## The fight won outright, then LOCAL with what the hold turned away waiting in SECTOR LOOT.
func _win(cb: Combat) -> void:
	for e in cb.enemies:
		if e.hp > 0:
			cb.damage_enemy(9999, 1, "harness", e)
	for i in 600:
		await _frames(1)
		if Router.current is SectorScreen and not (Router.current as SectorScreen).fighting():
			break
	await _frames(int(Harness.arg("after", "240")))
	_still("overflow_%s_local" % Harness.arg("tag", "today"))


# ------------------------------------------------------------------ a patch in the refit view

## An Orvaken hull holed, the refit view open, one patch: its scrap lowers next fight's Hoard.
func _patch() -> void:
	Rng.forced = Harness.seed_arg(4242)
	Run.start_new_run(&"orvaken", int(HullData.Weight.MEDIUM))
	Run.hp = int(ceil(Run.max_hp() * 0.5))
	Run.store_scrap(int(Harness.arg("scrap", "30")))
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM and not n.cleared:
			Run.at = n.index
			n.visited = true
			SectorScreen._approached_at = n.index
			break
	Router.show_local()
	await _frames(60)
	var sc := Router.current as SectorScreen
	var cut := sc.open_cutaway() if sc != null else null
	if cut == null:
		print("feeltakes: the cutaway would not open")
		return
	await _frames(40)
	var holes := Run.open_spots()
	print("feeltakes: %d holes, scrap %d" % [holes.size(), Run.scrap_total()])
	_clip("patch_clip")
	await _frames(10)
	if not holes.is_empty():
		cut._patches.press(holes[0])
	await _frames(int(Harness.arg("mid", "12")))
	_still("patch_%s_mid" % Harness.arg("tag", "today"))
	print("feeltakes: patched, scrap %d" % Run.scrap_total())
	await _frames(70)
	_clip("")
