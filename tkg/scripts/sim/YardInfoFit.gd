extends Node

## WHAT A SHIP COMES WITH, BOX-TESTED (Jon's B2, Nov 12): every open manufacturer's three ships picked, and
## its band with nothing picked (Jon's G, Dec 7), an unmade one's in developer mode, a fresh profile's locked and
## COMING SOON bands; every word, emblem, stack, LAUNCH and chip clear of each other and inside the band; the
## fitted list is what launches; the weapons on the hull, sharp under the hover. `-- sheet=YardInfoFit`
## Why: docs/why/ChassisSelect.md#what-a-ship-comes-with, docs/why/YardBand.md#rest-band

var harness := Harness.new()


func _ok(what: String, c: bool) -> bool:
	if not c:
		harness._fail(what)
	return c


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await Harness.frames(get_tree(), 2)
	var dev_was := DevMode.enabled
	if DevMode.available:
		DevMode.enabled = true
	Router.new_run(4242)
	await Harness.frames(get_tree(), 6)
	var cs := Router.current as ChassisSelect
	if not _ok("the hull pick opens", cs != null):
		_finish(dev_was)
		return
	var picks := 0
	var rests := 0
	var bad := 0
	for m: StringName in DB.STARTABLE:
		cs._select(DB.STARTABLE.find(m))
		cs.deselect()
		await Harness.frames(get_tree(), 3)
		if not cs.open():
			# an unmade manufacturer in developer mode: tarps, its badge by name, COMING SOON
			bad += _fit(cs, "%s under tarps (dev)" % m)
			_ok("%s under tarps (dev): its name, COMING SOON, no lore" % m, _says(cs, DB.manufacturer_name(m).to_upper())
				and _says(cs, "COMING SOON") and not _says(cs, "SELECT A SHIP"))
			_in_column(cs, "%s under tarps (dev)" % m, ["COMING SOON"])
			continue
		bad += _fit(cs, "%s, nothing picked" % m)
		_rest_words(cs, DB.manufacturers[m])
		var md: ManufacturerData = DB.manufacturers[m]
		var bonus: Dictionary = DB.hull_perks.get(DB.hull_bonus(m), {})
		_in_column(cs, "%s, nothing picked" % m, [md.lore[0].to_upper(), md.lore[1].to_upper(), str(bonus.get("name", "")).to_upper()])
		rests += 1
		for w: HullData.Weight in [HullData.Weight.LIGHT, HullData.Weight.MEDIUM, HullData.Weight.HEAVY]:
			cs._pick_weight(w)
			await Harness.frames(get_tree(), 3)
			var tag := "%s %s" % [m, HullData.weight_name(w)]
			bad += _fit(cs, tag)
			_loadout(cs, w, tag)
			_ok("%s: picked, no one-liner under the ship's name (Jon's B, Dec 7)" % tag,
				not _says(cs, (DB.manufacturers[m] as ManufacturerData).identity.to_upper()))
			picks += 1
			if m == &"graevor" and w == HullData.Weight.MEDIUM:
				await _deck_popup(cs, tag)
		cs.deselect()
	_ok("every open manufacturer's band with nothing picked was checked (%d)" % rests, rests >= 3)
	bad += await _locked_bands()
	print("  yardinfofit: %d picks, %d rest bands, %d boxes out of place" % [picks, rests, bad])
	_ok("every open manufacturer's three ships were picked (%d)" % picks, picks >= 3)
	_finish(dev_was)


## THE DECK'S POPUP (Jon, Dec 16: "Can we open a popup instead?"): a click on the picked ship's stack opens every card
## over the whole yard, in deck order, on screen; the pick stays; Esc shuts it, then CLOSE does.
## Why: docs/why/DeckPopup.md#the-deck-popup
func _deck_popup(cs: ChassisSelect, tag: String) -> void:
	var stack: DeckStack = null
	for n in cs._band.find_children("*", "Control", true, false):
		if n is DeckStack:
			stack = n as DeckStack
	if not _ok("%s: the deck's stack is on the band" % tag, stack != null):
		return
	var picked := cs._picked
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	stack._gui_input(mb)
	await Harness.frames(get_tree(), 3)
	var pop: DeckPopup = null
	for c in cs.get_children():
		if c is DeckPopup and not c.is_queued_for_deletion():
			pop = c as DeckPopup
	if not _ok("%s: a click on the stack opens the deck's popup over the whole yard" % tag, pop != null
			and pop.get_index() == cs.get_child_count() - 1):
		return
	var deck := YardInfo.deck()
	var views := pop.scroller().find_children("*", "CardView", true, false)
	var same := views.size() == deck.size()
	for i in mini(views.size(), deck.size()):
		same = same and (views[i] as CardView).card.name == deck[i].name
	var case := pop.scroller().get_parent().get_parent().get_parent() as Control
	_ok("%s: it holds the deck in order, %s, inside the window (%s)" % [tag, pop.count_line(), case.get_global_rect()],
		same and pop.count_line() == "%d CARDS" % Run.deck_size()
		and Rect2(0, 0, YardFront.W, YardFront.H).encloses(case.get_global_rect()))
	_ok("%s: the ship stays picked under it" % tag, cs._picked == picked and picked >= 0)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	pop._input(esc)
	await Harness.frames(get_tree(), 2)
	_ok("%s: Esc shuts it, the ship still picked" % tag, not is_instance_valid(pop) and cs._picked == picked)
	stack._gui_input(mb)
	await Harness.frames(get_tree(), 2)
	var again: DeckPopup = null
	for c in cs.get_children():
		if c is DeckPopup and not c.is_queued_for_deletion():
			again = c as DeckPopup
	var close: Button = null
	if again != null:
		for b in again.find_children("*", "Button", true, false):
			if (b as Button).text == "CLOSE":
				close = b as Button
	if _ok("%s: opened again, it has CLOSE" % tag, close != null):
		close.pressed.emit()
		await Harness.frames(get_tree(), 2)
		_ok("%s: CLOSE shuts it" % tag, not is_instance_valid(again))


## The badge's name, the two lines of lore, the bonus's name over its rule, SELECT A SHIP; no LAUNCH.
func _rest_words(cs: ChassisSelect, m: ManufacturerData) -> void:
	var bonus: Dictionary = DB.hull_perks.get(DB.hull_bonus(m.id), {})
	var lore := true
	for ln in m.lore:
		lore = lore and _says(cs, ln.to_upper())
	_ok("%s, nothing picked: its name, its lore (%d lines), %s and its rule, SELECT A SHIP, no LAUNCH" % [m.id,
		m.lore.size(), bonus.get("name", "no bonus")], _says(cs, m.name.to_upper()) and m.lore.size() == 2 and lore
		and not bonus.is_empty() and _says(cs, str(bonus.name).to_upper()) and _says(cs, str(bonus.text).to_upper())
		and _says(cs, "SELECT A SHIP") and not cs._band.key.visible)


## A fresh profile, developer mode off: Pyrath locked (the ??? box, LOCKED MANUFACTURER, its unlock line)
## and Rasken unmade (COMING SOON), each band's words inside it and clear of each other.
func _locked_bands() -> int:
	DevMode.enabled = false
	var f := FileAccess.open(RunHistory.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": RunHistory.VERSION, "runs": []}))
	f.close()
	Router.new_run(4242)
	await Harness.frames(get_tree(), 6)
	var cs := Router.current as ChassisSelect
	if not _ok("a fresh profile opens the hull pick", cs != null):
		return 1
	var bad := 0
	for c in [[&"pyrath", Unlocks.lock_line(&"pyrath").to_upper()], [&"rasken", "COMING SOON"]]:
		var m: StringName = c[0]
		cs._select(DB.STARTABLE.find(m))
		await Harness.frames(get_tree(), 3)
		bad += _fit(cs, "%s locked" % m)
		var empty := false
		for e in cs._band.find_children("*", "Control", true, false):
			empty = empty or (e is YardInfo.BigEmblem and (e as YardInfo.BigEmblem).manufacturer == null)
		_in_column(cs, "%s locked" % m, [String(c[1])])
		_ok("%s locked: the ??? box, LOCKED MANUFACTURER, \"%s\", no lore" % [m, c[1]], not cs.open() and empty
			and _says(cs, "???") and _says(cs, "LOCKED MANUFACTURER") and _says(cs, String(c[1]))
			and not _says(cs, "SELECT A SHIP") and not _says(cs, DB.manufacturer_name(m).to_upper()))
	return bad


## The lore, the bonus and the lock line start in one column for every manufacturer, open, locked or unmade, so a
## switch moves no words (Jon, Dec 10: "the description text for the manufacturers shifts to the right oddly").
func _in_column(cs: ChassisSelect, when: String, words: Array) -> void:
	var at: Array[int] = []
	for s: String in words:
		var x := -1
		for c in cs._band.find_children("*", "Label", true, false):
			var l := c as Label
			if l.is_visible_in_tree() and l.text.replace("
", " ").contains(s):
				x = int(l.position.x)
		at.append(x)
	_ok("%s: the words start at the band's one column %d (%s)" % [when, YardBand.text_x(), at],
		at.all(func(x: int) -> bool: return x == YardBand.text_x()))


## Does a band word say `s`? A stacked label's lines read as one line.
func _says(cs: ChassisSelect, s: String) -> bool:
	for c in cs._band.find_children("*", "Label", true, false):
		var l := c as Label
		if l.is_visible_in_tree() and l.text.replace("
", " ").contains(s):
			return true
	return false


func _finish(dev_was: bool) -> void:
	DevMode.enabled = dev_was
	harness.verdict("yardinfofit")
	get_tree().quit(harness.code())


## Every box on the band against every other and against the band's own box.
func _fit(cs: ChassisSelect, when: String) -> int:
	var boxes: Array[Rect2] = []
	var names: Array[String] = []
	for n in cs._band.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree():
			continue
		if c is Label and (c as Label).text.strip_edges() != "":
			boxes.append(_ink(c as Label))
			names.append((c as Label).text.left(20))
		elif c is DeckStack or c is YardInfo.Emblem or c is YardInfo.BigEmblem or c is Button:
			boxes.append(c.get_global_rect())
			names.append((c as Button).text if c is Button else ("emblem" if c is YardInfo.BigEmblem
				else String(c.get_script().get_global_name())))
	var band := Rect2(YardBand.BAND)
	var bad := 0
	for i in boxes.size():
		# (the developer's grade chips hang 2 px under the band, as they did before)
		if not band.grow(0.5).encloses(boxes[i]) and not names[i] in ["C", "B", "A", "S"]:
			bad += 1
			_ok("%s: %s inside the band (%s in %s)" % [when, names[i], boxes[i], band], false)
		for j in range(i + 1, boxes.size()):
			var r := boxes[i].intersection(boxes[j])
			# (a locked set's ??? is written in its empty emblem box, on purpose)
			var inside := names[i] == "emblem" and names[j] == "???" and boxes[i].encloses(boxes[j])
			if r.size.x > 0.0 and r.size.y > 0.0 and not inside:
				bad += 1
				_ok("%s: %s clear of %s" % [when, names[i], names[j]], false)
	return bad


## The fitted list is what launches; the weapons are on the hull and the hover keeps them sharp.
func _loadout(cs: ChassisSelect, w: HullData.Weight, when: String) -> void:
	var said: Array[String] = []
	for c in cs._band.find_children("*", "Label", true, false):
		said.append((c as Label).text)
	var parts := true
	for p: ModuleData in Run.installed:
		parts = parts and said.has(p.name.to_upper())
	_ok("%s: the band names every fitted part and the hand, and leaves the deck to the stack" % when, parts
		and said.has("HAND SIZE %d" % Run.hand_size()) and not said.has("DECK %d CARDS" % Run.deck_size()))
	var s: YardStandSet = cs._yard.set_of(w)
	var guns := 0
	if s.mounts != null:
		for p: ModuleData in s.mounts.fitted:
			guns += 1 if p.slot == ModuleData.Slot.WEAPON else 0
	_ok("%s: the hull carries its weapons (%d)" % [when, guns], guns > 0 and s.mounts.is_inside_tree())
	_ok("%s: and the blur leaves its guns sharp with it" % when, _guns_kept(s))
	_ok("%s: the stack's deck is the deck" % when, YardInfo.deck().size() == Run.deck_size())
	# the weapons fill from the nose back (Jon, Nov 13): no empty weapon mount ahead of a filled one
	var n := Run.slots_for(ModuleData.Slot.WEAPON)
	var pts := Run.hull.mounts_along(ModuleData.Slot.WEAPON, n)
	var front := true
	for i in n:
		for j in n:
			if Run.module_at(ModuleData.Slot.WEAPON, i) != null and Run.module_at(ModuleData.Slot.WEAPON, j) == null:
				front = front and pts[i].x >= pts[j].x
	_ok("%s: the starting weapons are on the foremost weapon mounts" % when, front)


## Every gun pixel hanging off the hull is inside what the hover keeps sharp (`YardStandSet.focus_mask`).
static func _guns_kept(s: YardStandSet) -> bool:
	var tex := s.focus_mask()
	if tex == null:
		return false
	var img := tex.get_image()
	var at := s.focus_rect().position - (s.position + s.view().position)
	var n := 0
	for p: Array in s.mounts.gun_pictures_canvas():
		var r: Rect2 = p[0]
		var g := p[1] as Image
		if g == null or r.size.x < 1.0 or r.size.y < 1.0:
			continue
		for gy in g.get_height():
			for gx in g.get_width():
				if g.get_pixel(gx, gy).a8 == 0:
					continue
				var c := Vector2i((r.position + Vector2(gx, gy) * r.size / Vector2(g.get_size()) - at).floor())
				if c.x < 0 or c.y < 0 or c.x >= img.get_width() or c.y >= img.get_height() or img.get_pixel(c.x, c.y).a8 < 128:
					return false
				n += 1
	return n > 0


## A label's box as its text is set, not its control's.
static func _ink(l: Label) -> Rect2:
	var f := l.get_theme_font(&"font")
	var px := l.get_theme_font_size(&"font_size")
	var w := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if l.text.contains("
"):
		# stacked lines (the rest band's badge, lore, SELECT A SHIP): the widest, aligned as drawn, at its pitch
		var ls := l.text.split("
")
		w = 0.0
		for ln in ls:
			w = maxf(w, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		var x := l.global_position.x + (l.size.x - w) / 2.0 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER 			else l.global_position.x
		var pitch := f.get_height(px) + float(l.get_theme_constant(&"line_spacing"))
		return Rect2(Vector2(x, l.global_position.y), Vector2(w, (ls.size() - 1) * pitch + float(px) + 2.0))
	if l.autowrap_mode != TextServer.AUTOWRAP_OFF and l.custom_minimum_size.x > 0.0:
		var n := YardInfo.lines(l.text, int(l.custom_minimum_size.x))
		# A label set to its own pitch (the perk, at the parts' 11 px: `YardInfo.PERK_SPACING`) is
		# measured at it: at LINE, Hoard's three lines read 3 px past their ink. Why: docs/why/YardInfoFit.md#pitch
		if l.has_theme_constant_override(&"line_spacing"):
			var lh := float(l.get_line_height())
			var pitch := lh + float(l.get_theme_constant(&"line_spacing"))
			return Rect2(l.global_position, Vector2(minf(w, l.custom_minimum_size.x), (n - 1) * pitch + lh))
		return Rect2(l.global_position, Vector2(minf(w, l.custom_minimum_size.x), n * YardInfo.LINE - 3))
	return Rect2(l.global_position, Vector2(w, float(px) + 2.0))
