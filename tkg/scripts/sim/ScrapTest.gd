extends Node

## Probate's scrap, part 1 (Jon's Dec 1 picks): the pile on `Run`, its start, the save
## (VERSION 46) and an older save's pile, and the HUD's SCRAP shown per 2B. Used runs, not empty.
## Why: docs/why/RunState.md#scrap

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
	_purse()
	_round_trip()
	_old_saves()
	_damaged()
	await _hud()
	SaveGame.clear()
	h.verdict("scraptest")
	_tree.quit(h.code())


## A run a few jumps in, with money moved, so a field the save forgot cannot pass as a default.
func _used(manufacturer: StringName) -> void:
	Run.start_new_run(manufacturer, int(HullData.Weight.MEDIUM))
	for i in 3:
		for n in Run.in_range():
			if Run.can_jump_to(n):
				Run.jump_to(n.index)
				break
	Run.add_credits(29)
	Run.hp = maxi(1, Run.hp - 7)


func _starts() -> void:
	print("a new run's pile")
	for m in [&"korvan", &"solari"]:
		Run.start_new_run(m, int(HullData.Weight.MEDIUM))
		h._ok("%s starts with 0 scrap, unseen, SCRAP hidden" % m,
			Run.scrap == 0 and not Run.scrap_seen and not Run.scrap_shown() and not Run.is_probate())
	Run.start_new_run(&"probate", int(HullData.Weight.MEDIUM))
	h._ok("probate starts with %d scrap, SCRAP shown (got %d)" % [Run.START_SCRAP, Run.scrap],
		Run.is_probate() and Run.scrap == Run.START_SCRAP and Run.scrap_shown())
	# a used Probate run, then a new Korvan one: nothing carries over
	Run.add_scrap(40)
	Run.start_new_run(&"korvan", int(HullData.Weight.MEDIUM))
	h._ok("a new run after a used one starts clean", Run.scrap == 0 and not Run.scrap_seen)


func _purse() -> void:
	print("the purse")
	_used(&"korvan")
	var said := [0]
	var count := func() -> void: said[0] += 1
	Sig.resources_changed.connect(count)
	Run.add_scrap(0)
	h._ok("adding 0 does not count as a first gain", not Run.scrap_seen and not Run.scrap_shown())
	Run.add_scrap(-5)
	h._ok("spending from an empty pile floors at 0, still unseen", Run.scrap == 0 and not Run.scrap_seen)
	Run.add_scrap(12)
	h._ok("a gain adds and marks the pile seen (12)", Run.scrap == 12 and Run.scrap_seen and Run.scrap_shown())
	Run.add_scrap(-30)
	h._ok("an overspend floors at 0, and SCRAP stays shown", Run.scrap == 0 and Run.scrap_shown())
	h._ok("every change says so on the bus (4 of 4)", said[0] == 4)
	Sig.resources_changed.disconnect(count)
	Run.add_scrap(7)
	h._ok("the ledger carries scrap, so an event's change is measured", int(Run.ledger().get("scrap", -1)) == 7)


func _round_trip() -> void:
	print("the save, VERSION %d" % SaveGame.VERSION)
	h._ok("the save holds scrap (VERSION 46 on)", SaveGame.VERSION >= 46)
	for m in [&"korvan", &"probate"]:
		_used(m)
		Run.add_scrap(17)
		var want := Run.scrap
		var credits := Run.credits
		SaveGame.save()
		var on_disk := SaveGame._read()
		h._ok("%s: the file holds scrap %d, seen" % [m, want],
			int(on_disk.get("scrap", -1)) == want and bool(on_disk.get("scrap_seen", false)))
		Run.scrap = 999
		Run.scrap_seen = false
		Run.credits = 0
		var loaded := SaveGame.load_into_run()
		h._ok("%s: it loads back as %d scrap, seen, credits kept" % [m, want],
			loaded and Run.scrap == want and Run.scrap_seen and Run.credits == credits)
	# seen with nothing left: the readout must stay after a load
	_used(&"korvan")
	Run.add_scrap(3)
	Run.add_scrap(-3)
	SaveGame.save()
	Run.scrap_seen = false
	h._ok("an empty pile once gained loads still shown",
		SaveGame.load_into_run() and Run.scrap == 0 and Run.scrap_seen and Run.scrap_shown())


## A save from before scrap (45 back to the oldest read) gets a new run's pile for its hull.
func _old_saves() -> void:
	print("saves from before scrap")
	for m in [&"korvan", &"probate"]:
		for v in [45, 40, SaveGame.OLDEST_READ]:
			_used(m)
			Run.add_scrap(31)
			SaveGame.save()
			var d := SaveGame._read()
			d["version"] = v
			d.erase("scrap")
			d.erase("scrap_seen")
			_write(d)
			Run.scrap = 999
			Run.scrap_seen = true
			var want := Run.START_SCRAP if m == &"probate" else 0
			var loaded := SaveGame.load_into_run()
			h._ok("a %d save on %s loads with %d scrap, unseen (got %d)" % [v, m, want, Run.scrap],
				loaded and Run.scrap == want and not Run.scrap_seen)
	# a 45 file that somehow carries the key still reads as 45: no pile from a build that had none
	_used(&"korvan")
	SaveGame.save()
	var d := SaveGame._read()
	d["version"] = 45
	d["scrap"] = 80
	_write(d)
	h._ok("a 45 save's stray scrap key is not read", SaveGame.load_into_run() and Run.scrap == 0)


func _damaged() -> void:
	print("damaged piles")
	_used(&"korvan")
	SaveGame.save()
	var d := SaveGame._read()
	d["scrap"] = [4]
	_write(d)
	Run.scrap = 55
	h._ok("scrap as a list is refused whole, the run untouched",
		not SaveGame.load_into_run() and Run.scrap == 55)
	_used(&"korvan")
	SaveGame.save()
	d = SaveGame._read()
	d["scrap"] = -12
	_write(d)
	h._ok("a negative pile reads 0", SaveGame.load_into_run() and Run.scrap == 0)


## SCRAP after CREDITS, before FUEL; hidden on a Korvan hull until the first gain, then kept.
func _hud() -> void:
	print("the HUD")
	SaveGame.clear()
	_used(&"korvan")
	Router.show_local()
	await Harness.frames(_tree, 40)
	var hud: HudBar = Router.hud
	if not h._ok("the HUD is up", hud != null and hud.is_visible_in_tree()):
		return
	hud.refresh()
	await Harness.frames(_tree, 2)
	var box := hud.stat_nodes("scrap")[0] as Control
	h._ok("korvan, none gained: SCRAP is not on the bar", not box.is_visible_in_tree())
	Run.add_scrap(6)
	await Harness.frames(_tree, 2)
	var v := box.get_node("Value") as Label
	h._ok("korvan, first gain: SCRAP shows \"%s\"" % v.text, box.is_visible_in_tree() and v.text == "6")
	var cr := (hud.stat_nodes("credits")[0] as Control).get_global_rect()
	var fu := (hud.stat_nodes("fuel")[0] as Control).get_global_rect()
	var sc := box.get_global_rect()
	h._ok("it sits after CREDITS and before FUEL, overlapping neither",
		sc.position.x >= cr.end.x and sc.end.x <= fu.position.x)
	var label := box.get_child(0) as Label
	h._ok("its label reads SCRAP", label != null and label.text == "SCRAP")
	var cv := (hud.stat_nodes("credits")[0] as Control).get_node("Value") as Label
	h._ok("its figure is CREDITS' colour (Jon, Dec 1)",
		v.get_theme_color("font_color") == cv.get_theme_color("font_color"))
	h._ok("its tip is one sentence and names no berth",
		box.tooltip_text != "" and not box.tooltip_text.to_lower().contains("berth"))
	Run.add_scrap(-6)
	await Harness.frames(_tree, 2)
	h._ok("spent to 0, SCRAP stays (\"%s\")" % v.text, box.is_visible_in_tree() and v.text == "0")
	Run.start_new_run(&"probate", int(HullData.Weight.MEDIUM))
	Router.show_local()
	await Harness.frames(_tree, 40)
	hud.refresh()
	await Harness.frames(_tree, 2)
	h._ok("probate: SCRAP shows its starting %d" % Run.START_SCRAP,
		box.is_visible_in_tree() and v.text == str(Run.START_SCRAP))


func _write(d: Dictionary) -> void:
	var w := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	if w != null:
		w.store_string(JSON.stringify(d, "", true, true))
		w.close()
