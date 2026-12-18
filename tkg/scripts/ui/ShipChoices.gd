class_name ShipChoices
extends Control

## THE CHOICES ON YOUR OWN SHIP (Jon, Nov 15, C with BEAT): LOCAL's event with no band. The event tag pins
## to whoever talks; a second after its text is in, the choices settle onto the parts of your ship
## that would do the work (`ShipParts`); then the answer replaces the event tag, what you got rises over
## your ship and the bow flies on. LOCAL's one layout. Why: docs/why/ShipChoices.md#on-your-ship

## After the text is in, before the choices come (BEAT, Jon); the brackets' settle.
const BEAT_S := 1.0
const SETTLE_S := 0.22
const SETTLE_PX := 2.0
## The bracket under the mouse, and the rest.
const HOT_A := 0.95
const DIM_A := 0.5
const FS := UITheme.FS_SMALL
## The goal line's row under the HUD, and the screen's edge, kept clear.
const TOP := 18.0
const EDGE := 8.0
## A label's stand-off from the ship as drawn (`ShipView.drawn_rect`: its turrets and flame too), and
## the air past it (Jon, Dec 8: "a little more space"); labels in a row, apart.
## Why: docs/why/ShipChoices.md#clear-of-the-ship
const LEAD := 14.0
const AIR := 4.0
const GAP := 6.0
## The event tag's tick to whoever talks, at its shortest.
const TICK := 10.0
## How far whoever talks may drift before the event tag and labels are laid again.
const PIN_SLACK := 24.0
const ROW_H := 11.0
const FILL := Color(0.039, 0.063, 0.094)
const WHITE := Color(1, 1, 1)
## The danger tags' red (the low hull's own glow, `LowHull`).
const DANGER := Color("#e0563f")
## One pulse of a danger tag, s.
const PULSE_S := 1.2

var drawer: LocalEventDrawer = null
var event_tag: EventTag = null
## &"event" or &"result".
var mode: StringName = &""
## The choices are on the ship (after the beat).
var showing := false
## This page's text was printed before: shown whole, and the choices with no beat.
var whole := false
var _wait := -1.0
var _in := 1.0
var _hover := -1
var _marks: Array[Mark] = []
## The reward stack's plain lines (nothing to press): [text, ink, position].
var _rows: Array = []
var _hull := Rect2()
## The ship as drawn, held still: what every label stands clear of (`_hull` is its hull alone, where
## the parts sit).
var _drawn := Rect2()
var _bow_left := false
var _pin := Rect2()
var _key := ""
## Where the event tag stands for this event, kept from step 1 to step 3: its side of whoever talks,
## its width, its tick and its slide along that side.
var _spot: Dictionary = {}
## What is on your ship, faded in once the ship has stood still (`_settle_on_ship`).
var _on_ship := 0.0
var _still := 0.0
var _last_hull := Vector2.INF
const STILL_S := 0.2
const FADE_S := 0.15
var _age := 0.0
## How long after an event opens its event tag may still be placed again.
const SPOT_SETTLE_S := 0.25
## The pieces of the scene round whoever talks (other ships, loose bits): the event tag keeps off them.
var _others: Array[Rect2] = []
## A desk's haul, for the hold's one flash (`ShipTagArt.flash_on`): {tier, t}; empty, none.
var _haul: Dictionary = {}
## The result box, while one is up, and its words one by one (`result_words`).
var _box: Mark = null
var _said: Array[String] = []
## A science site has no one talking: an empty text stands in for the event tag's, so the page runs
## the way an event's does.
var _quiet: SignalText = null
## What the idle tags were laid from (`_idle_key`), and the dock they name.
var _tags_key := ""
## The SECTOR LOOT door here with GAP round it while it shows (`LootDoor`): nothing of ours lands on it.
var _door := Rect2()
var _dock_key := Vector2i(-1, -1)
## The pointed-at choice's malfunction card (`_show_card`).
var _card: CardView = null
var _card_id: StringName = &""
## Its keywords explained beside it, the card and its box in the shop's look (`ModuleIcon.card_tip`).
var _info: Control = null
var _tip: ModuleIcon.ReadoutRow = null
var _dock_at: Dictionary[String, Variant] = {}


## One choice on the ship: the part, its box, its label, the box you can click, and what it does.
class Mark:
	var part: StringName = &""
	## Where its label stands: up, down, left or right of the hull.
	var side: StringName = &""
	var rect := Rect2()
	var tag: Tag = null
	var hit: Tag = null
	var act := Callable()
	## What taking it would close, said on its label while you point at it.
	var warn := ""
	## Where its brackets were last drawn (riding with the ship).
	var drawn := Rect2()
	## The malfunction taking it can lodge, shown whole while it is pointed at; &"" for none.
	var malf: StringName = &""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# (the hold's and the danger tags follow the ship and the gauges as they change)
	for s: Signal in [Sig.ship_changed, Sig.resources_changed]:
		s.connect(_retag)


# --------------------------------------------------------------- the pages

## Step 1: the event tag on whoever talks, nothing on your ship yet. Returns the event tag's text, to play.
func event(title: String, tag: String, tag_ink: Color, words: String) -> SignalText:
	_clear(&"event")
	_spot = {}
	_age = 0.0
	_event_tag(title, tag, tag_ink, words, UITheme.CHILL)
	var n := drawer.node
	var o := OptionTable.by_id(n.options[drawer.opt])
	var choices: Array = o.get("choices", [])
	# A WALK-AWAY OF ITS OWN TAKES THE BOW, and NOT NOW goes (Jon, Nov 15, A): to put it off you fly
	# off, and the place's tag keeps OPEN IT. Why: docs/why/ShipParts.md#parts
	var walk := ShipParts.walks_away(choices)
	var parts := ShipParts.assign(choices, not walk)
	for j in choices.size():
		var c: Dictionary = choices[j]
		var said := EncounterDrawer.choice_note(n, c)
		var words_j := OptionTable.label_of(c, n).to_upper()
		var m := _mark(parts[j], "%s: %s" % [ShipParts.word_of(parts[j]), words_j],
			String(said[&"note"]).to_upper(), said[&"tone"], "Choice%d" % j, drawer.choose.bind(j))
		m.tag.live = bool(said[&"open"])
		m.hit.live = bool(said[&"open"])
		m.warn = drawer.closes_line(c)
		m.malf = said[&"malf"]
		m.tag.price = said[&"price"]
		m.tag.size = m.tag.want()
	if not walk:
		_mark(ShipParts.LEAVE, "%s: NOT NOW" % ShipParts.word_of(ShipParts.LEAVE), "", UITheme.COLD, "NotNow", drawer.not_now)
	showing = false
	_in = 0.0
	_show_marks(false)
	return event_tag.body


## A SCIENCE SITE ON YOUR SHIP (Jon, Nov 28, A): no one talks and nothing is sold. One DESK bracket on
## the bridge, its tag showing the pay before you go; NOT NOW on the bow. `d`: `ShipTagArt.desk_want`'s.
## Why: docs/why/ShipTagArt.md#the-desk-tag-and-the-result-box
func desk(d: Dictionary, c: Dictionary) -> SignalText:
	_clear(&"event")
	_spot = {}
	_age = 0.0
	var said := EncounterDrawer.choice_note(drawer.node, c)
	var tag := d.duplicate()
	# (what it burns, as every reading's label says it; FLARE when the tank cannot pay it)
	tag.note = String(said[&"note"]).to_upper()
	tag.note_ink = said[&"tone"]
	var m := _mark(&"bridge", String(d.get("site", "")), "", UITheme.COLD, "Desk", drawer.choose.bind(0))
	m.tag.desk = tag
	m.tag.size = m.tag.want()
	m.tag.live = bool(said[&"open"])
	m.hit.live = m.tag.live
	_mark(ShipParts.LEAVE, "%s: NOT NOW" % ShipParts.word_of(ShipParts.LEAVE), "", UITheme.COLD, "NotNow", drawer.not_now)
	showing = false
	_in = 0.0
	_show_marks(false)
	_quiet = SignalText.new()
	_quiet.name = "DeskText"
	_quiet.visible = false
	add_child(_quiet)
	return _quiet


## The text is all here: the choices come onto the ship a beat later (at once with no motion).
func text_done() -> void:
	if mode != &"event" or showing:
		return
	if Router.animating() and is_inside_tree() and not whole:
		_wait = BEAT_S
	else:
		_arrive(false)


## Step 3: their answer in the event tag, what you got over your ship, the bow flying on.
func result(out: Dictionary) -> SignalText:
	_clear(&"result")
	var o := OptionTable.by_id(drawer.node.options[drawer.opt])
	var res: Dictionary = out.get("res", {})
	var fight := bool(res.get("fight", false)) and not bool(out.get("stay", false))
	var word := "RESOLVED"
	var ink := UITheme.MARK
	if out.get("stay", false):
		word = "LEFT ALONE · STILL OPEN"
		ink = UITheme.COLD
	elif out.get("checked", false):
		word = SkillCheck.band_name(out.band)
		ink = SkillColours.band_colour(out.band)
	elif fight:
		word = "ENGAGED"
		ink = UITheme.LEAVE
	# (the same event tag, where it stood, with their answer in it: who spoke has not changed; a
	# science site had no one talking, and its result is the box alone)
	var said := String(res.get("text", ""))
	if not OptionTable.is_science(o) or said != "":
		_event_tag(String(o.get("title", "")).to_upper(), "", UITheme.COLD, said, UITheme.CHILL)
	else:
		_quiet = SignalText.new()
		_quiet.visible = false
		add_child(_quiet)
	_result_box(out, word, ink)
	if out.get("stay", false):
		_loot("CHOOSE AGAIN", "ChooseAgain", drawer.open.bind(drawer.opt))
	if fight:
		var m := _mark(ShipParts.LEAVE, "%s: THEY ARE FIRING" % ShipParts.word_of(ShipParts.LEAVE), "", UITheme.LEAVE, "TheyAreFiring", drawer.fight_on)
		m.tag.ink = UITheme.LEAVE
	else:
		_bridge()
	_arrive(false)
	return event_tag.body if event_tag != null else _quiet


## THE ONE RESULT BOX over your ship (Jon, Nov 28): what you got, then what you paid. A desk's haul
## first, in its tier's colour, with its container; then the band or ENGAGED; then the gains; the
## pile's count (pressed, it opens SECTOR LOOT); and what it cost on one line.
## Why: docs/why/ShipTagArt.md#the-desk-tag-and-the-result-box
func _result_box(out: Dictionary, word: String, ink: Color) -> void:
	var rows: Array = []
	_said.clear()
	var edge := UITheme.MARK
	var icon := {}
	var h: Dictionary = out.get("haul", {})
	if not h.is_empty():
		var tier := StringName(h.get("tier", &"common"))
		edge = MaterialArt.ink(tier)
		icon = {source = StringName(h.get("source", &"mining")), tier = tier}
		rows.append({text = "%s · %s" % [String(h.get("name", "")).to_upper(), String(tier).to_upper()], ink = edge})
		if not bool(h.get("held", true)):
			rows.append({text = "NO ROOM · IN %s" % LocalEventDrawer.LOOT_WORD, ink = UITheme.FLARE})
		_haul = {tier = tier, t = 0.0}
	if out.get("checked", false):
		rows.append({text = "%s · %s" % [String(out.get("odds", "")), word], ink = ink})
	elif word != "RESOLVED":
		rows.append({text = word, ink = ink})
	var paid: PackedStringArray = []
	for b: Dictionary in out.get("bill", []):
		if int(b.n) == 0:
			continue
		if bool(b.good):
			rows.append({text = "%+d %s" % [int(b.n), String(b.name)], ink = UITheme.HOT})
			_said.append(String(rows[-1].text))
		else:
			paid.append("%+d %s" % [int(b.n), String(b.name)])
	var open := false
	if OptionResolve.shows_reward(out) and not Run.dead:
		open = Run.jetsam_left(drawer.node, Run.sector_jetsam(drawer.node, false)) > 0
		rows.append({text = "%s · TAKE" % _loot_word(out) if open else "%s · TAKEN" % _loot_word(out),
			ink = UITheme.HOT if open else UITheme.COLD})
	if not paid.is_empty():
		rows.append({text = "  ".join(paid), ink = UITheme.LEAVE})
		_said.append_array(paid)
	# (a lodged malfunction by name, in the price's red: Jon, Dec 8)
	var lodged := StringName(out.get("lodged", &""))
	if lodged != &"":
		rows.append({text = EncounterText.malfunction_word(lodged), ink = DANGER})
		_said.append(String(rows[-1].text))
	if rows.is_empty():
		return
	_box = _mark(&"", "", "", UITheme.COLD, "Reward" if open else "ResultBox",
		drawer.open_reward if open else func() -> void: pass)
	_box.tag.rows = rows
	_box.tag.icon = icon
	_box.tag.edge = edge
	# (the pile's word, +1 ITEM, as the stack's loot word said it)
	_box.tag.verb = _loot_word(out) if open else ""
	_box.tag.loot = true
	_box.tag.size = _box.tag.want()


## The result box's stat words one by one, what you got then what you paid: "+60 CREDITS", "-5 HULL".
func result_words() -> Array[String]:
	return _said.duplicate()


## The result box, once it is laid out and shown over the ship; null before.
func result_box() -> Control:
	return _box.tag if _box != null and _box.tag.visible else null


## How many pictures of the desk's haul are drawn now: the box's, and nothing that moves.
func hauls_drawn() -> int:
	return 1 if _box != null and not (_box.tag.icon as Dictionary).is_empty() else 0


## "+1 ITEM", "+2 ITEMS": how many things landed on the pile (Jon, Nov 15: a count, not pictures).
static func _loot_word(out: Dictionary) -> String:
	var k := maxi(int(out.get("loot", 0)), 1)
	return "+%d ITEM%s" % [k, "" if k == 1 else "S"]


func clear() -> void:
	_clear(&"")


## What is drawn on the scene now, in global px: the event tag, the labels and part boxes, the reward
## stack's rows. For A.S.H. and the goal line to keep off; the rest of this full-screen layer is clear.
func drawn_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for c in get_children():
		var k := c as Control
		if k != null and k.is_visible_in_tree() and k.size.x > 0.0 and k.size.y > 0.0:
			out.append(k.get_global_rect())
	if not showing or _on_ship <= 0.0:
		return out
	var f := UITheme.pixel_font()
	var xf := get_global_transform()
	for row: Array in _rows:
		if row.size() >= 3:
			var w := f.get_string_size(String(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x
			out.append(xf * Rect2(row[2] as Vector2, Vector2(w, ROW_H)))
	return out


## AT REST, THE ONE WAY ON (Jon, Nov 15): nothing up on LOCAL, the bridge's SCAN SECTOR, dim
## until pointed at. Not in a fight, and not while an event is about to open (`_process`).
func idle() -> void:
	_clear(&"idle")
	event_tag = null
	_danger_tags()
	_hold_tag()
	_bridge()
	_arrive(false)
	_tags_key = _idle_key()


## BRIDGE: SCAN SECTOR, LOCAL zooming out to the sector map (as SECTOR does); PLOT A JUMP, the
## starchart, when nothing is left here (the tutorial's screen fix 1, Dec 8).
## Why: docs/why/ShipChoices.md#scan-sector
func _bridge() -> void:
	if not LocalEventDrawer.jump_open():
		return
	if not open_event_here():
		_mark(&"bridge", "%s: PLOT A JUMP" % ShipParts.word_of(&"bridge"), "", UITheme.COLD, "PlotJump",
			func() -> void: Router.show_starchart())
		return
	_mark(&"bridge", "%s: SCAN SECTOR" % ShipParts.word_of(&"bridge"), "", UITheme.COLD, "ScanSector", drawer.scan_sector)


## An event still open to take in this system (SCAN SECTOR has somewhere to go).
static func open_event_here() -> bool:
	var n: MapGen.MapNode = Run.node_at()
	if n == null:
		return false
	OptionTable.ensure(n)
	var lay := SystemLayout.of(n)
	for i in n.options.size():
		if lay.place_of(i) >= 0 and EncounterDrawer.option_state(n, i).kind == &"open":
			return true
	return false


## STORAGE: FIT THE NEW PART, while a part in the hold fits a free mount: it opens your ship.
func _hold_tag() -> void:
	if Hints.fitting_part() == null:
		return
	_mark(&"hold", "%s: FIT THE NEW PART" % ShipParts.word_of(&"hold"), "", UITheme.COLD, "FitPart", func() -> void:
		if drawer != null and drawer.screen != null and drawer.screen.has_method(&"open_cutaway"):
			drawer.screen.call(&"open_cutaway"))


## THE DANGER TAGS, every run (rule 7, "danger must be obvious"): the tank under a third, the hull
## under a quarter. Red and pulsing; a click opens the chart on the nearest dock.
func _danger_tags() -> void:
	if Run.hull == null or Run.map.is_empty() or Run.node_at() == null:
		return
	if Run.fuel_low():
		_danger(&"engines", "%s: FUEL LOW" % ShipParts.word_of(&"engines"), dock_line(), "FuelLow")
	if Run.hp * 4 < Run.max_hp():
		_danger(&"plating", "%s: HULL LOW" % ShipParts.word_of(&"plating"), "REPAIR AT A DOCK", "HullLow")


func _danger(p: StringName, verb: String, second: String, nm: String) -> void:
	var m := _mark(p, verb, second, DANGER, nm, _to_dock)
	m.tag.danger = true
	m.tag.size = m.tag.want()


## The starchart, on the nearest dock the tank can reach.
func _to_dock() -> void:
	var d := _dock()
	if d.is_empty():
		Router.show_starchart()
		return
	StarchartScreen.open_on((d.node as MapGen.MapNode).index)


## The engines tag's second line: the nearest dock the tank can reach, and its jumps.
func dock_line() -> String:
	return dock_words(_dock())


## The engines tag's second line for `Run.nearest_dock`'s answer `d`.
static func dock_words(d: Dictionary) -> String:
	if d.is_empty():
		return "NO DOCK IN REACH"
	var j := int(d.jumps)
	if j == 0:
		return "DOCK HERE"
	return "DOCK %d JUMP%s: %s" % [j, "" if j == 1 else "S", MapGen.star_name(d.node)]


## `Run.nearest_dock`, worked out once per place and tank.
func _dock() -> Dictionary[String, Variant]:
	var k := Vector2i(Run.at, Run.fuel)
	if k != _dock_key:
		_dock_key = k
		_dock_at.assign(Run.nearest_dock())
	return _dock_at


## What the idle tags are drawn from: a change lays them again.
func _idle_key() -> String:
	var fit := Hints.fitting_part()
	return "%s|%s|%s|%s" % [Run.fuel_low(), Run.hp * 4 < Run.max_hp() if Run.hull != null else false,
		fit.get_instance_id() if fit != null else 0, open_event_here()]


## The ship or a gauge changed: at rest, the tags are laid again if what they say changed.
func _retag() -> void:
	if mode != &"idle" or not is_inside_tree() or Run.hull == null or Run.map.is_empty():
		return
	if _idle_key() != _tags_key:
		idle.call_deferred()


## The tag named `nm` on your ship now, or null.
func tag_named(nm: String) -> Tag:
	for m in _marks:
		if m.tag != null and String(m.tag.name) == nm and m.tag.is_visible_in_tree():
			return m.tag
	return null


## The tutorial's cue on tag `nm` (0..1, the pointing look's light): the tag and its part's brackets.
func set_cue(nm: String, k: float) -> void:
	for m in _marks:
		if m.tag != null and String(m.tag.name) == nm and not is_equal_approx(m.tag.cue, k):
			m.tag.cue = k
			m.tag.queue_redraw()
			queue_redraw()


func _clear(m: StringName) -> void:
	mode = m
	showing = false
	# (each page's marks fade in once laid out, never at their unplaced corner)
	_on_ship = 0.0
	_wait = -1.0
	_hover = -1
	# (out of the tree at once, so the next page's words keep their names: "Choice0", "ScanSector")
	for mk in _marks:
		for t: Control in [mk.tag, mk.hit]:
			if t != null:
				remove_child(t)
				t.queue_free()
	_marks.clear()
	_drop_card()
	_rows.clear()
	_box = null
	_said.clear()
	_haul = {}
	if _quiet != null:
		remove_child(_quiet)
		_quiet.queue_free()
		_quiet = null
	if event_tag != null:
		remove_child(event_tag)
		event_tag.queue_free()
		event_tag = null
	_key = ""
	queue_redraw()


func _event_tag(title: String, tag: String, tag_ink: Color, words: String, ink: Color) -> void:
	event_tag = EventTag.new()
	event_tag.name = "EventTag"
	add_child(event_tag)
	event_tag.setup(title, tag, tag_ink, words, ink)


## A choice's label and its click box on part `p` (or, with `p` empty, a word in the reward stack).
func _mark(p: StringName, verb: String, cost: String, cost_ink: Color, nm: String, act: Callable) -> Mark:
	var m := Mark.new()
	m.part = p
	m.act = act
	var k := _marks.size()
	m.tag = Tag.new()
	m.tag.name = nm
	m.tag.verb = verb
	m.tag.cost = cost
	m.tag.cost_ink = cost_ink
	add_child(m.tag)
	m.tag.size = m.tag.want()
	m.tag.pressed.connect(_press.bind(k))
	m.tag.hovered.connect(_hovered.bind(k))
	if p != &"":
		m.hit = Tag.new()
		m.hit.bare = true
		m.hit.name = nm + "Part"
		add_child(m.hit)
		m.hit.pressed.connect(_press.bind(k))
		m.hit.hovered.connect(_hovered.bind(k))
	_marks.append(m)
	return m


func _loot(word: String, nm: String, act: Callable) -> void:
	var m := _mark(&"", word, "", UITheme.COLD, nm, act)
	m.tag.loot = true
	m.tag.size = m.tag.want()


func _arrive(settle: bool) -> void:
	_wait = -1.0
	showing = true
	_in = 0.0 if settle else 1.0
	_show_marks(true)
	_key = ""


func _show_marks(on: bool) -> void:
	for m in _marks:
		m.tag.visible = on and _on_ship > 0.0
		m.tag.modulate.a = _in * _on_ship
		if m.hit != null:
			m.hit.visible = on and _on_ship > 0.0


func _press(k: int) -> void:
	if not showing or k < 0 or k >= _marks.size():
		return
	var m := _marks[k]
	if not m.tag.live:
		return
	m.act.call()


func _hovered(on: bool, k: int) -> void:
	var was := _hover
	if on:
		_hover = k
	elif _hover == k:
		_hover = -1
	if was == _hover:
		return
	for i in _marks.size():
		var t := _marks[i].tag
		t.hot = i == _hover and t.live
		t.note = _marks[i].warn if t.hot else ""
		var tall := t.size.y
		t.size = t.want()
		# (a label over the hull grows up, away from it, into the room kept for it in `_lay`)
		if _marks[i].side == &"up":
			t.position.y -= t.size.y - tall
		t.queue_redraw()
	_show_card()
	queue_redraw()


## LOOK B (Jon, Dec 8): the pointed-at choice's malfunction as its whole card beside its label, deaf to the pointer.
## Why: docs/why/OptionTable.md#malfunctions
func _show_card() -> void:
	var id: StringName = _marks[_hover].malf if _hover >= 0 and _hover < _marks.size() else &""
	if _card != null and id == _card_id:
		return
	_drop_card()
	if id == &"":
		return
	_card_id = id
	# (the card can't be pointed at, so its words are explained beside it, as the Exchange explains a part's: Dec 17)
	_tip = ModuleIcon.card_tip(DB.malfunction(id))
	_tip.name = "MalfunctionTip"
	_info = _tip.get_child(0) as Control
	_card = _tip.find_children("*", "CardView", true, false)[0] as CardView
	_card.name = "MalfunctionCard"
	add_child(_tip)
	_place_card()


func _drop_card() -> void:
	if _tip != null:
		remove_child(_tip)
		_tip.queue_free()
	_tip = null
	_card = null
	_info = null
	_card_id = &""


## The card and its words beside its label, on the side that keeps them on the screen and off the other labels and
## the event tag; the card nearest the label.
func _place_card() -> void:
	if _card == null or _hover < 0 or _hover >= _marks.size():
		return
	var t := _marks[_hover].tag.get_rect()
	var cs := _tip.get_combined_minimum_size()
	var room := Rect2(Vector2(EDGE, TOP), size - Vector2(2.0 * EDGE, TOP + EDGE))
	var right := t.end.x + GAP
	var left := t.position.x - GAP - cs.x
	var spots: Array[Vector2] = [Vector2(right, t.position.y), Vector2(right, t.end.y - cs.y),
		Vector2(left, t.position.y), Vector2(left, t.end.y - cs.y),
		Vector2(t.position.x, t.position.y - GAP - cs.y), Vector2(t.position.x, t.end.y + GAP),
		Vector2(t.end.x - cs.x, t.position.y - GAP - cs.y), Vector2(t.end.x - cs.x, t.end.y + GAP)]
	var best := Rect2()
	var least := INF
	for at in spots:
		var r := clamp_into(Rect2(at, cs), room)
		var hit := 0.0
		for m in _marks:
			if m.tag.visible:
				hit += r.intersection(m.tag.get_rect()).get_area()
		if event_tag != null:
			hit += r.intersection(event_tag.get_rect()).get_area()
		if hit < least:
			least = hit
			best = r
	# (the card nearest the label: left of it the box goes outside, as the shop lays a part; elsewhere the card leads)
	var flip := best.end.x <= t.position.x
	if (_info.get_index() == 0) != flip:
		_tip.move_child(_info, 0 if flip else 1)
	_tip.position = best.position
	_tip.size = cs
	_tip.modulate.a = _marks[_hover].tag.modulate.a


## The malfunction card up beside a pointed-at label, else null (the harnesses).
func malfunction_card() -> CardView:
	return _card if _card != null and _card.is_visible_in_tree() else null


## The card and its box together (the harnesses: its look is the Exchange's part hover).
func malfunction_tip() -> Control:
	return _tip if _tip != null and _tip.is_visible_in_tree() else null


## Its keywords' readout beside it, else null (the harnesses).
func malfunction_words() -> Control:
	return _info if _info != null and _info.is_visible_in_tree() else null


# --------------------------------------------------------------- where things go

func _process(delta: float) -> void:
	# (stood down under the pile and the cutaway: nothing of ours drawn through either)
	var want := not covered(drawer) and not (mode == &"idle" and not drawer.idle_ok())
	if visible != want:
		visible = want
	if mode == &"" or not is_visible_in_tree():
		return
	if _wait >= 0.0:
		_wait -= delta
		if _wait < 0.0:
			_arrive(true)
	_age += delta
	if not _haul.is_empty() and showing and _on_ship > 0.0:
		_haul.t = float(_haul.t) + delta
		if float(_haul.t) < ShipTagArt.FLASH_AT + ShipTagArt.FLASH_S + 0.1:
			queue_redraw()
	if _age <= SPOT_SETTLE_S + delta and not _spot.is_empty():
		_key = ""
	if showing and _in < 1.0:
		_in = minf(1.0, _in + delta / SETTLE_S)
		for m in _marks:
			m.tag.modulate.a = _in * _on_ship
		queue_redraw()
	if mode == &"idle" and _on_ship > 0.0:
		_pulse_danger()
	_hull = _hull_now()
	_drawn = _drawn_now()
	# (a tumbling subject's box changes every frame: nothing that can be clicked follows it closely)
	var pin := _pin_now()
	_door = _door_now()
	if pin.has_area() != _pin.has_area() or pin.position.distance_to(_pin.position) > PIN_SLACK 			or pin.end.distance_to(_pin.end) > PIN_SLACK:
		_pin = pin
	var key := "%s|%s|%s|%s|%s|%s|%s" % [_hull, _drawn, _pin, size, event_tag.size if event_tag != null else Vector2.ZERO, showing, _door]
	if key != _key:
		_key = key
		_lay()
		queue_redraw()
	_settle_on_ship(delta)
	_place_card()


## The SECTOR LOOT door as it stands, here, GAP round it; `Rect2()` while it is not up.
## Why: docs/why/ShipChoices.md#sector-loot-door
func _door_now() -> Rect2:
	var g := LootDoor.rect_on(drawer.screen if drawer != null else null)
	return (get_global_transform().affine_inverse() * g).grow(GAP) if g.has_area() else Rect2()


## The danger tags and their brackets pulse, a frame at a time.
func _pulse_danger() -> void:
	var any := false
	for m in _marks:
		if m.tag.danger:
			m.tag.queue_redraw()
			any = true
	if any:
		queue_redraw()


## NOTHING OF OURS ON A MOVING SHIP (Jon, Nov 15: SCAN SECTOR sat at the screen's edge, then rode in
## with the ship): what is on your ship shows once the ship has stopped (LOCAL settled, no arrival,
## its box still for `STILL_S`) and fades in over `FADE_S`; it goes at once when the ship moves.
func _settle_on_ship(delta: float) -> void:
	# (the brackets ride with the ship, drawn where it is this frame: `_draw`)
	if showing:
		queue_redraw()
	var still := _settled() and _hull.has_area() and _hull.position.distance_to(_last_hull) < 0.5
	_last_hull = _hull.position
	_still = _still + delta if still else 0.0
	var was := _on_ship
	if _still < STILL_S:
		_on_ship = 0.0
	else:
		_on_ship = minf(1.0, _on_ship + delta / FADE_S)
	for m in _marks:
		var on := showing and _on_ship > 0.0
		m.tag.visible = on
		m.tag.modulate.a = _in * _on_ship
		if m.hit != null:
			m.hit.visible = on
	if was != _on_ship:
		queue_redraw()


func _settled() -> bool:
	var view := _view()
	var sv := view.ship_view() if view != null else null
	if sv == null or not sv.is_visible_in_tree() or sv.arriving():
		return false
	var sc := drawer.screen
	if sc != null and sc.has_method(&"settled_local") and not bool(sc.call(&"settled_local")):
		return false
	return not (sc != null and (bool(sc.get("_flyin")) or bool(sc.get("_flyin_wait"))))


## Your hull's drawn box here (its opaque pixels, the bob taken out), and which way it faces.
## Whether the loot screen or the cutaway is up over LOCAL: what is drawn on the scene stands down.
static func covered(d: LocalEventDrawer) -> bool:
	if d == null:
		return false
	if d.get("_transfer") != null:
		return true
	var cut: Variant = d.screen.get("_cutaway") if d.screen != null and is_instance_valid(d.screen) else null
	return cut is CutawayView and is_instance_valid(cut)


func _hull_now() -> Rect2:
	var view := _view()
	var sv := view.ship_view() if view != null else null
	if sv == null or not sv.is_visible_in_tree():
		return Rect2()
	var r := sv.ship_rect()
	var xf := get_global_transform().affine_inverse() * sv.get_global_transform()
	var a := xf * r.position
	var b := xf * r.end
	_bow_left = b.x < a.x
	return Rect2(a, b - a).abs()


## Your ship as drawn, held still (`ShipView.drawn_rect`), here; the hull alone with no view.
func _drawn_now() -> Rect2:
	var view := _view()
	var sv := view.ship_view() if view != null else null
	if sv == null or not sv.is_visible_in_tree():
		return _hull
	var r := sv.drawn_rect()
	var xf := get_global_transform().affine_inverse() * sv.get_global_transform()
	return Rect2(xf * r.position, Vector2.ZERO).expand(xf * r.end).merge(_hull)


## Part `p`'s box here: on the point this hull's picture declares for it (`HullParts`), sized as
## `ShipParts` sizes it; on `ShipParts`' fractions of the hull for a picture with none.
func _part_rect(p: StringName, hull: Rect2 = Rect2()) -> Rect2:
	if not hull.has_area():
		hull = _hull
	var base := ShipParts.rect_of(p, hull, _bow_left)
	var at := _spot_at(p)
	if not at.is_finite():
		return base
	var pos := (at - base.size * 0.5).clamp(hull.position, hull.end - base.size)
	return Rect2(pos.round(), base.size)


## The point the hull's picture declares for part `p`, here; INF when it declares none.
func _spot_at(p: StringName) -> Vector2:
	var view := _view()
	var sv := view.ship_view() if view != null else null
	if sv == null or Run.hull == null:
		return Vector2.INF
	var d := HullParts.of(DB.hull_art_key(Run.hull.weight, Run.hull.tier, Run.hull.manufacturer))
	if not d.has(p):
		return Vector2.INF
	var v: Vector2i = d[p]
	var local := sv.canvas_to_local(Vector2(v) + Vector2(0.5, 0.5)) - Vector2(0.0, float(sv.bob_offset() * sv.zoom_level()))
	return get_global_transform().affine_inverse() * (sv.get_global_transform() * local)


func _view() -> EncounterView:
	if drawer == null or drawer.screen == null or not is_instance_valid(drawer.screen):
		return null
	return drawer.screen.get("_view") as EncounterView


## Whoever talks: the event's subject as drawn, else the world you orbit; `Rect2()` for no one.
func _pin_now() -> Rect2:
	var view := _view()
	if view == null:
		return Rect2()
	var inv := get_global_transform().affine_inverse()
	var s := LocalSubject.of(view)
	if s != null and s.is_visible_in_tree():
		var u := Rect2()
		# (the biggest piece is who talks: far ships and loose bits round them are not)
		_others.clear()
		for r in s.ink_rects():
			_others.append(inv * r)
			if r.get_area() > u.get_area():
				u = r
		if u.has_area():
			return inv * u
	if view.backdrop != null:
		var ni := view.backdrop.near_info()
		if not ni.is_empty():
			var at: Vector2 = ni.at
			var rr := float(ni.r)
			return inv * Rect2(at - Vector2(rr, rr), Vector2(rr, rr) * 2.0)
	return Rect2()


func _lay() -> void:
	var room := Rect2(Vector2(EDGE, TOP), size - Vector2(EDGE * 2.0, TOP + EDGE))
	var taken: Array[Rect2] = []
	if _hull.has_area():
		taken.append(_drawn)
		_lay_tags(room)
		for m in _marks:
			if m.part != &"":
				var r := m.tag.get_rect()
				# (the room its warning takes while pointed at)
				if m.warn != "" and m.tag.note == "":
					r = r.grow_individual(0.0, 11.0 if m.side == &"up" else 0.0, 0.0, 0.0 if m.side == &"up" else 11.0)
				taken.append(r)
	if event_tag != null:
		_lay_event_tag(room, taken)
		# (where the event tag found no clear place beside whoever talks, the labels give way to it)
		for m in _marks:
			if m.part != &"" and m.tag.get_rect().intersects(event_tag.get_rect()):
				_free(m, room)
	if _hull.has_area():
		_lay_stack(room, taken)


## Each label off its part, on its side; a row that collides spreads, then splits in two lanes.
func _lay_tags(room: Rect2) -> void:
	var up: Array[Mark] = []
	var down: Array[Mark] = []
	for m in _marks:
		if m.part == &"":
			continue
		m.rect = _part_rect(m.part)
		if m.hit != null:
			m.hit.position = m.rect.position
			m.hit.size = m.rect.size
		var w := m.tag.size
		var c := m.rect.get_center()
		m.side = ShipParts.side_of(m.part, _bow_left)
		if m.side == &"left" or m.side == &"right":
			var x := _drawn.position.x - LEAD - AIR - w.x if m.side == &"left" else _drawn.end.x + LEAD + AIR
			var r := Rect2(Vector2(x, c.y - w.y * 0.5), w)
			# (no room beside the hull, or whoever talks is there: it stands under it instead)
			if room.encloses(r) and not (_pin.has_area() and r.intersects(_pin)) and not r.intersects(_door):
				m.tag.position = r.position.round()
				continue
			m.side = &"down"
		if m.side == &"up":
			m.tag.position = Vector2(c.x - w.x * 0.5, _drawn.position.y - LEAD - AIR - w.y)
			up.append(m)
		else:
			m.tag.position = Vector2(c.x - w.x * 0.5, _drawn.end.y + LEAD + AIR)
			down.append(m)
		m.tag.position = clamp_into(Rect2(m.tag.position, w), room).position.round()
	_spread(up, room, -1.0)
	_spread(down, room, 1.0)
	for row: Array[Mark] in [up, down]:
		_dodge_row(row, room)
		for m in row:
			_dodge(m, room)
	for m in up + down:
		_free(m, room)


## A label still on whoever talks, the event tag or another label finds the nearest clear place in a lane
## over or under the hull (the nearest lanes first), searched out from its part.
func _free(m: Mark, room: Rect2) -> void:
	if _clear_at(m, m.tag.get_rect(), room):
		return
	var w := m.tag.size
	var cx := m.rect.get_center().x
	var other := &"down" if m.side == &"up" else &"up"
	var lanes: Array[Array] = []
	for k in 4:
		lanes.append([m.side, k])
		lanes.append([other, k])
	for lane: Array in lanes:
		var y := _drawn.position.y - LEAD - AIR - w.y if lane[0] == &"up" else _drawn.end.y + LEAD + AIR
		y += (-1.0 if lane[0] == &"up" else 1.0) * float(lane[1]) * (w.y + 4.0)
		for k in range(0, 60):
			for sgn: float in [1.0, -1.0]:
				var r := Rect2(Vector2(cx - w.x * 0.5 + sgn * k * 8.0, y), w)
				if _clear_at(m, r, room):
					m.tag.position = r.position.round()
					m.side = StringName(lane[0])
					return


func _clear_at(m: Mark, r: Rect2, room: Rect2) -> bool:
	if not room.encloses(r) or r.intersects(_drawn.grow(AIR)) or (_pin.has_area() and r.intersects(_pin)) \
			or r.intersects(_door):
		return false
	if event_tag != null and event_tag.is_inside_tree() and r.intersects(event_tag.get_rect()):
		return false
	for o in _marks:
		if o != m and o.part != &"" and o.tag.get_rect().intersects(r):
			return false
	return true


## A row with a label on whoever talks slides whole along itself, off them, when the room allows.
func _dodge_row(row: Array[Mark], room: Rect2) -> void:
	if row.is_empty() or not _pin.has_area():
		return
	var lo := INF
	var hi := -INF
	var hit := false
	for m in row:
		var t := m.tag.get_rect()
		lo = minf(lo, t.position.x)
		hi = maxf(hi, t.end.x)
		hit = hit or t.intersects(_pin)
	if not hit:
		return
	var moves: Array[float] = [_pin.position.x - GAP - hi, _pin.end.x + GAP - lo]
	moves.sort_custom(func(a: float, b: float) -> bool: return absf(a) < absf(b))
	for dx in moves:
		if lo + dx >= room.position.x and hi + dx <= room.end.x:
			for m in row:
				m.tag.position.x = roundf(m.tag.position.x + dx)
			return


## A label on whoever talks slides off them along its row, if the row has room there.
func _dodge(m: Mark, room: Rect2) -> void:
	var t := m.tag.get_rect()
	if not _pin.has_area() or not t.intersects(_pin):
		return
	var moves: Array[float] = [_pin.position.x - GAP - t.end.x, _pin.end.x + GAP - t.position.x]
	moves.sort_custom(func(a: float, b: float) -> bool: return absf(a) < absf(b))
	for dx in moves:
		var r := Rect2(t.position + Vector2(dx, 0.0), t.size)
		if not room.encloses(r) or r.intersects(_door):
			continue
		var clear := true
		for o in _marks:
			if o != m and o.part != &"" and o.tag.get_rect().intersects(r):
				clear = false
		if clear:
			m.tag.position = r.position.round()
			return


func _spread(row: Array[Mark], room: Rect2, dir: float) -> void:
	if row.size() < 2:
		return
	row.sort_custom(func(a: Mark, b: Mark) -> bool: return a.tag.position.x < b.tag.position.x)
	var need := -GAP
	for m in row:
		need += m.tag.size.x + GAP
	if need > room.size.x:
		# two lanes: every other label one lane further off the hull
		for i in range(1, row.size(), 2):
			var t := row[i].tag
			t.position.y += dir * (t.size.y + 4.0)
		var odd: Array[Mark] = []
		var even: Array[Mark] = []
		for i in row.size():
			(odd if i % 2 == 1 else even).append(row[i])
		_spread(even, room, dir)
		_spread(odd, room, dir)
		return
	for i in range(1, row.size()):
		var prev := row[i - 1].tag
		var t := row[i].tag
		t.position.x = maxf(t.position.x, prev.position.x + prev.size.x + GAP)
	var over := row[row.size() - 1].tag.get_rect().end.x - room.end.x
	if over > 0.0:
		for m in row:
			m.tag.position.x -= over
		var under := room.position.x - row[0].tag.position.x
		if under > 0.0:
			for m in row:
				m.tag.position.x += under


## The reward stack, over your ship's middle, the nearest line lowest.
func _lay_stack(room: Rect2, taken: Array[Rect2]) -> void:
	var loot: Array[Mark] = []
	for m in _marks:
		if m.part == &"":
			loot.append(m)
	if loot.is_empty() and _rows.is_empty():
		return
	var cx := _hull.get_center().x
	var y := _drawn.position.y - 10.0
	if event_tag != null:
		cx = _off_event_tag(loot, cx, y, room)
	# (over the labels standing over the hull, the bridge's among them: nothing under another)
	var wide := 0.0
	for m in loot:
		wide = maxf(wide, m.tag.size.x)
	var f0 := UITheme.pixel_font()
	for row: Array in _rows:
		wide = maxf(wide, f0.get_string_size(String(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x)
	for m in _marks:
		var r := m.tag.get_rect()
		if m.part != &"" and m.side == &"up" and r.end.x > cx - wide * 0.5 - GAP and r.position.x < cx + wide * 0.5 + GAP:
			y = minf(y, r.position.y - 4.0)
	for i in range(loot.size() - 1, -1, -1):
		var t := loot[i].tag
		y -= t.size.y
		t.position = clamp_into(Rect2(Vector2(cx - t.size.x * 0.5, y), t.size), room).position.round()
		taken.append(t.get_rect())
		y -= 2.0
	var f := UITheme.pixel_font()
	for i in range(_rows.size() - 1, -1, -1):
		var w := f.get_string_size(String(_rows[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x
		y -= ROW_H
		var r := clamp_into(Rect2(Vector2(cx - w * 0.5, y), Vector2(w, ROW_H)), room)
		if _rows[i].size() < 3:
			_rows[i].append(Vector2.ZERO)
		_rows[i][2] = r.position.round()
		taken.append(r)


## THE EVENT TAG RIGHT BESIDE WHOEVER TALKS (Jon, Nov 15): over them, else under, else beside, a short
## tick between; wider (to `EventTag.W_MAX`) before it goes further off. Never on a ship, a label or the
## HUD, and never in a corner. Kept where it stood from step 1 to step 3 (`_spot`).
func _lay_event_tag(room: Rect2, taken: Array[Rect2]) -> void:
	# (labels can give way to the event tag, `_free`; the ships, the HUD and the goal line cannot)
	var soft := taken.duplicate()
	var keep: Array[Rect2] = [_drawn]
	if Router.hud != null and Router.hud.goal != null and Router.hud.goal.is_visible_in_tree():
		keep.append(get_global_transform().affine_inverse() * UiRect.of(Router.hud.goal))
	keep.append_array(_others)
	if _door.has_area():
		keep.append(_door)
	var at := _pin
	if not at.has_area():
		# no one talks: over your ship and what is on it
		at = _drawn
		for t in taken:
			at = at.merge(t)
	keep.append(at)
	# (chosen again while the scene settles round the opening -- the subject is built a frame or two
	# in -- and again if your ship's place moved or the kept place is no longer clear)
	var moved := not _spot.is_empty() and (_spot.hull as Rect2).position.distance_to(_hull.position) > PIN_SLACK
	if not _spot.is_empty() and _age > SPOT_SETTLE_S and not moved:
		event_tag.set_w(float(_spot.w))
		var kept := _kept_rect(at, event_tag.size, room)
		if mode == &"result" or _cover(kept, keep) + _cover(kept, soft) <= 0.0:
			event_tag.position = kept.position.round()
			return
	var best := {}
	var least := INF
	var best_r := Rect2()
	for gap: float in [TICK, TICK + 30.0, TICK + 70.0]:
		for w: float in [EventTag.W, EventTag.W + 20.0, EventTag.W_MAX]:
			event_tag.set_w(w)
			# UNDER whoever it is about, else beside, never over (Jon, Nov 15)
			for side: StringName in [&"down", &"right", &"left"]:
				# (slid along the side, but never past the one it is pinned to)
				for off: float in [0.0, 60.0, -60.0, 120.0, -120.0, 180.0, -180.0, 240.0, -240.0]:
					var r := clamp_into(_spot_rect(at, side, gap, off, event_tag.size), room)
					var cover := _cover(r, keep) * 100.0 + _cover(r, soft) + (0.0 if _faces(r, at, side) else 1e6)
					if cover < least:
						least = cover
						best = {side = side, w = w}
						best_r = r
					if cover <= 0.0:
						break
				if least <= 0.0:
					break
			if least <= 0.0:
				break
		if least <= 0.0:
			break
	event_tag.set_w(float(best.w))
	best_r.size = event_tag.size
	best.hull = _hull
	# (where it stands against whoever talks, so step 3's taller or shorter event tag stands there too:
	# over them it keeps its foot, under or beside them its head)
	best.dx = best_r.position.x - at.position.x
	match StringName(best.side):
		&"up":
			best.dy = at.position.y - best_r.end.y
		&"down":
			best.dy = best_r.position.y - at.end.y
		_:
			best.dy = best_r.position.y - at.position.y
	_spot = best
	event_tag.position = best_r.position.round()


## The kept place, for a event tag of size `hs` now.
func _kept_rect(at: Rect2, hs: Vector2, room: Rect2) -> Rect2:
	var p := Vector2(at.position.x + float(_spot.dx), 0.0)
	match StringName(_spot.side):
		&"up":
			p.y = at.position.y - float(_spot.dy) - hs.y
		&"down":
			p.y = at.end.y + float(_spot.dy)
		_:
			p.y = at.position.y + float(_spot.dy)
	return clamp_into(Rect2(p, hs), room)


## Whether a event tag at `r` still faces `at` across its side (so its tick is short and straight).
static func _faces(r: Rect2, at: Rect2, side: StringName) -> bool:
	if side == &"up":
		return r.end.y <= at.position.y and r.end.x - 12.0 > at.position.x and r.position.x + 12.0 < at.end.x
	if side == &"down":
		return r.position.y >= at.end.y and r.end.x - 12.0 > at.position.x and r.position.x + 12.0 < at.end.x
	if side == &"right":
		return r.position.x >= at.end.x and r.end.y - 12.0 > at.position.y and r.position.y + 12.0 < at.end.y
	return r.end.x <= at.position.x and r.end.y - 12.0 > at.position.y and r.position.y + 12.0 < at.end.y


## The event tag's box on `side` of `at`, `gap` off it, slid `off` along the side.
static func _spot_rect(at: Rect2, side: StringName, gap: float, off: float, hs: Vector2) -> Rect2:
	var c := at.get_center()
	var p: Vector2
	match side:
		&"up":
			p = Vector2(c.x - hs.x * 0.5 + off, at.position.y - gap - hs.y)
		&"down":
			p = Vector2(c.x - hs.x * 0.5 + off, at.end.y + gap)
		&"right":
			p = Vector2(at.end.x + gap, c.y - hs.y * 0.5 + off)
		_:
			p = Vector2(at.position.x - gap - hs.x, c.y - hs.y * 0.5 + off)
	return Rect2(p, hs)


## The reward stack's middle, slid along its row off the event tag when the event tag stood there first.
func _off_event_tag(loot: Array[Mark], cx: float, y: float, room: Rect2) -> float:
	var wide := 0.0
	var top := y
	for m in loot:
		wide = maxf(wide, m.tag.size.x)
		top -= m.tag.size.y + 2.0
	var f := UITheme.pixel_font()
	for row: Array in _rows:
		wide = maxf(wide, f.get_string_size(String(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x)
		top -= ROW_H
	var box := Rect2(cx - wide * 0.5, top, wide, y - top)
	var h := event_tag.get_rect().grow(GAP)
	if not box.intersects(h):
		return cx
	var dl := h.position.x - box.end.x
	var dr := h.end.x - box.position.x
	if absf(dl) < absf(dr) and box.position.x + dl >= room.position.x or box.end.x + dr > room.end.x:
		return cx + dl
	return cx + dr


static func _cover(r: Rect2, keep: Array) -> float:
	var cover := 0.0
	for t: Rect2 in keep:
		cover += r.grow(2.0).intersection(t).get_area()
	return cover


## A line's ink rows against its baseline at `FS`: (cap top, foot) as offsets, the foot exclusive;
## read off the font's own glyphs, as the pixel face's ascent and descent are not its ink.
static var _inks := {}


static func ink_of(text: String) -> Vector2:
	if _inks.has(text):
		return _inks[text]
	var f := UITheme.pixel_font()
	var rid: RID = f.get_rids()[0]
	var ts := TextServerManager.get_primary_interface()
	var top := INF
	var bot := -INF
	for i in text.length():
		var g := ts.font_get_glyph_index(rid, FS, text.unicode_at(i), 0)
		var sz := ts.font_get_glyph_size(rid, Vector2i(FS, 0), g)
		if sz.x <= 0.0 or sz.y <= 0.0:
			continue
		var off := ts.font_get_glyph_offset(rid, Vector2i(FS, 0), g)
		top = minf(top, off.y)
		bot = maxf(bot, off.y + sz.y)
	var out := Vector2(top, bot) if top < INF else Vector2(-float(FS) + 2.0, 0.0)
	_inks[text] = out
	return out


static func clamp_into(r: Rect2, room: Rect2) -> Rect2:
	var p := r.position
	p.x = clampf(p.x, room.position.x, maxf(room.position.x, room.end.x - r.size.x))
	p.y = clampf(p.y, room.position.y, maxf(room.position.y, room.end.y - r.size.y))
	return Rect2(p, r.size)


# --------------------------------------------------------------- drawing

func _draw() -> void:
	if event_tag != null and _pin.has_area():
		_draw_tick()
	var f := UITheme.pixel_font()
	var asc := f.get_ascent(FS)
	for row: Array in _rows:
		if row.size() >= 3:
			draw_string(f, Vector2(row[2]) + Vector2(0, asc), String(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, FS, Color(row[1] as Color, (row[1] as Color).a * _on_ship))
	if not showing:
		return
	# (the hold's one flash in the haul's grade: still, a beat long; nothing flies)
	if not _haul.is_empty() and _on_ship > 0.0 and ShipTagArt.flash_on(float(_haul.t)):
		draw_brackets(self, _part_rect(&"hold").grow(2.0), MaterialArt.ink(StringName(_haul.tier)))
	# THE RETICLE RIDES WITH THE SHIP (Jon, Nov 15: "the reticle can stay 'fixed' to the ship"): each
	# bracket on its part where the ship is as this frame is drawn, arriving or zooming; the words
	# wait for the ship to stop (`_settle_on_ship`). Why: docs/why/ShipChoices.md#nothing-on-a-moving-ship
	var hull := _hull_now()
	for k in _marks.size():
		var m := _marks[k]
		if m.part == &"":
			continue
		var live := _part_rect(m.part, hull) if hull.has_area() else m.rect
		m.drawn = live
		var hot := k == _hover and _on_ship > 0.0
		var a := (HOT_A if hot else lerpf(DIM_A, HOT_A, m.tag.cue)) * _in
		var bc := UITheme.MARK
		if m.tag.danger and not hot:
			bc = DANGER
			a = (0.55 + 0.4 * Tag.pulse()) * _in
		draw_brackets(self, live.grow((1.0 - _in) * SETTLE_PX), Color(bc, a))
		if _on_ship > 0.0:
			_draw_leader(m, Color(UITheme.MARK, (0.8 if hot else 0.4) * _in * _on_ship))


## The event tag's tick down (or across) to whoever talks.
func _draw_tick() -> void:
	var h := event_tag.get_rect()
	var col := Color(UITheme.MARK, 0.7)
	var x := clampf(_pin.get_center().x, maxf(h.position.x, _pin.position.x) + 6.0, minf(h.end.x, _pin.end.x) - 6.0)
	if _pin.position.y - 3.0 > h.end.y:
		draw_rect(Rect2(x, h.end.y, 1, _pin.position.y - 3.0 - h.end.y), col)
		return
	if _pin.end.y + 3.0 < h.position.y:
		draw_rect(Rect2(x, _pin.end.y + 3.0, 1, h.position.y - _pin.end.y - 3.0), col)
		return
	var y := clampf(_pin.get_center().y, maxf(h.position.y, _pin.position.y) + 6.0, minf(h.end.y, _pin.end.y) - 6.0)
	if _pin.position.x - 3.0 > h.end.x:
		draw_rect(Rect2(h.end.x, y, _pin.position.x - 3.0 - h.end.x, 1), col)
	elif _pin.end.x + 3.0 < h.position.x:
		draw_rect(Rect2(_pin.end.x + 3.0, y, h.position.x - _pin.end.x - 3.0, 1), col)


## From the part's edge to its label: straight out, then along to the label if it was pushed aside.
func _draw_leader(m: Mark, col: Color) -> void:
	var t := m.tag.get_rect()
	var c := m.rect.get_center().round()
	match m.side:
		&"up", &"down":
			var up := m.side == &"up"
			var y0 := m.rect.position.y - 2.0 if up else m.rect.end.y + 1.0
			var y1 := t.end.y if up else t.position.y
			var x1 := clampf(c.x, t.position.x + 3.0, t.end.x - 4.0)
			var mid := roundf((y0 + y1) * 0.5)
			_vline(c.x, y0, mid, col)
			_hline(mid, c.x, x1, col)
			_vline(x1, mid, y1, col)
		_:
			var right := t.position.x > m.rect.end.x
			var x0 := m.rect.end.x + 1.0 if right else m.rect.position.x - 2.0
			var x1b := t.position.x if right else t.end.x
			var y1b := clampf(c.y, t.position.y + 3.0, t.end.y - 4.0)
			var midx := roundf((x0 + x1b) * 0.5)
			_hline(c.y, x0, midx, col)
			_vline(midx, c.y, y1b, col)
			_hline(y1b, midx, x1b, col)


func _vline(x: float, a: float, b: float, col: Color) -> void:
	draw_rect(Rect2(x, minf(a, b), 1, absf(b - a) + 1.0), col)


func _hline(y: float, a: float, b: float, col: Color) -> void:
	draw_rect(Rect2(minf(a, b), y, absf(b - a) + 1.0, 1), col)


## Four L corners on a box, the maps' R1 mark (`MarkOutline.draw_bracket_mark`) stretched to a
## rectangle: each arm `MarkOutline.BRACKET_ARM` px on from its corner, 1 px, whole pixels.
static func draw_brackets(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var q := Rect2(r.position.round(), r.size.round())
	var k := float(MarkOutline.BRACKET_ARM + 1)
	for s: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var cx := q.position.x + s.x * (q.size.x - 1.0)
		var cy := q.position.y + s.y * (q.size.y - 1.0)
		ci.draw_rect(Rect2(cx - s.x * (k - 1.0), cy, k, 1), col)
		ci.draw_rect(Rect2(cx, cy - s.y * (k - 1.0), 1, k), col)


# --------------------------------------------------------------- the pieces

## A label on your ship, a word in the reward stack, or (bare) the click box on a part.
class Tag extends Control:
	signal pressed
	signal hovered(on: bool)
	var verb := ""
	var cost := ""
	var cost_ink := UITheme.COLD
	var ink := UITheme.ICE
	## The malfunction it lodges, in red under the price (`EncounterDrawer.choice_note`'s `price`).
	var price := ""
	## A third line while pointed at: what taking it would close (the band's warning).
	var note := ""
	var hot := false
	## Pressable now (a price you cannot pay is not).
	var live := true
	## A word in the reward stack: no box, brackets round it.
	var loot := false
	## The click box on a part: draws nothing.
	var bare := false
	## The DESK tag's pieces (`ShipTagArt.draw_desk`); empty, a plain label.
	var desk: Dictionary = {}
	## The result box's rows (`ShipTagArt.draw_box`), its material's icon ({source, tier}, or none)
	## and its edge.
	var rows: Array = []
	var icon: Dictionary = {}
	var edge := UITheme.MARK
	## The tutorial's cue on it (0..1): the pointing look's light, breathing (`Hints`).
	var cue := 0.0
	## A danger tag: red, its edge pulsing, on every run.
	var danger := false
	## The SECTOR LOOT door (`LootDoor`): a loot word at twice the size, every pixel doubled.
	var big := false

	## A danger tag's pulse now, 0..1 (the game's clock, so a film plays it at true speed).
	static func pulse() -> float:
		return 0.5 - 0.5 * cos(TAU * GameClock.now() / ShipChoices.PULSE_S)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(func() -> void: hovered.emit(true))
		mouse_exited.connect(func() -> void: hovered.emit(false))

	## The rows a label's lines stand on: its first baseline, so the ink (cap tops to the last
	## line's foot) has as many empty rows over it as under it inside the box (Jon, Nov 15).
	func baseline() -> float:
		var lines: Array[String] = [verb]
		if cost != "" and not loot:
			lines.append(cost)
		if price != "" and not loot:
			lines.append(price)
		if note != "" and not loot:
			lines.append(note)
		var top := ShipChoices.ink_of(lines[0]).x
		var bot := ShipChoices.ink_of(lines[lines.size() - 1]).y
		var h := size.y / (2.0 if big else 1.0)
		return floorf((h - top - float(lines.size() - 1) * LINE - bot) * 0.5)

	const LINE := 11.0

	func want() -> Vector2:
		if not desk.is_empty():
			return ShipTagArt.desk_want(desk)
		if not rows.is_empty():
			return ShipTagArt.box_want(rows, icon)
		var f := UITheme.pixel_font()
		var w := f.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS).x
		var lines := 1
		for more in [cost, price, note]:
			if more != "":
				w = maxf(w, f.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS).x)
				lines += 1
		if loot:
			return Vector2(ceilf(w) + 12.0, 16.0) * (2.0 if big else 1.0)
		return Vector2(ceilf(w) + 12.0, 16.0 + LINE * float(lines - 1))

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pressed.emit()

	func _draw() -> void:
		if bare:
			return
		if not desk.is_empty():
			ShipTagArt.draw_desk(self, size, desk, hot, live)
			return
		if not rows.is_empty():
			ShipTagArt.draw_box(self, size, rows, icon, edge, hot)
			return
		var f := UITheme.pixel_font()
		var asc := f.get_ascent(ShipChoices.FS)
		var r := Rect2(Vector2.ZERO, size)
		var b0 := baseline()
		if loot:
			# (big: the same look drawn at 2x, so the 8 px face lands on FS_HEAD's 16 and every line is 2 px)
			var k := 2.0 if big else 1.0
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
			ShipChoices.draw_brackets(self, Rect2(r.position, r.size / k), Color(UITheme.MARK, ShipChoices.HOT_A if hot else ShipChoices.DIM_A))
			draw_string(f, Vector2(6, b0), verb, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS, UITheme.HOT)
			draw_set_transform(Vector2.ZERO)
			return
		var lit := 1.0 if hot else cue
		draw_rect(r, Color(ShipChoices.FILL, 0.92 if danger else lerpf(0.75, 0.92, lit)))
		if lit > 0.0 or danger:
			var e := Color(UITheme.MARK, 0.9 * lit)
			if danger and not hot:
				e = Color(ShipChoices.DANGER, 0.5 + 0.5 * pulse())
			draw_rect(Rect2(0, 0, size.x, 1), e)
			draw_rect(Rect2(0, size.y - 1, size.x, 1), e)
			draw_rect(Rect2(0, 0, 1, size.y), e)
			draw_rect(Rect2(size.x - 1, 0, 1, size.y), e)
		var vi := ShipChoices.WHITE if hot else Color(ink, 0.8 if live else 0.5).lerp(ShipChoices.WHITE, cue)
		if danger and not hot:
			vi = ShipChoices.DANGER.lightened(0.15)
		draw_string(f, Vector2(6, b0), verb, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS, vi)
		var y := b0
		if cost != "":
			# the price and the odds stay legible on a dim label: danger is read at a glance
			y += LINE
			var ci := Color(cost_ink, 1.0 if hot else 0.85)
			if danger:
				ci = UITheme.ICE if hot else Color(UITheme.ICE, 0.9)
			draw_string(f, Vector2(6, y), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS, ci)
		if price != "":
			y += LINE
			draw_string(f, Vector2(6, y), price, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS,
				Color(ShipChoices.DANGER.lightened(0.15 if hot else 0.0), 1.0 if hot or live else 0.6))
		if note != "":
			y += LINE
			draw_string(f, Vector2(6, y), note, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS, UITheme.WARN)


## The event tag: the title (gold) and its tag word, who or where it is from, then the text as it arrives.
class EventTag extends Control:
	const W := 280.0
	const W_MAX := 320.0
	var title := ""
	var tag := ""
	var tag_ink := UITheme.COLD
	var body: SignalText = null
	var _below := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(t: String, tg: String, ti: Color, words: String, ink: Color) -> void:
		title = t
		tag = tg
		tag_ink = ti
		var f := UITheme.pixel_font()
		var w := W
		var head := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS).x
		if tag != "":
			head += 8.0 + f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS).x
		if head + 18.0 > w:
			w = clampf(head + 18.0, w, W_MAX)
		_below = head + 18.0 > w
		body = SignalText.new()
		body.name = "Text"
		body.by_word = true
		body.ink = ink
		body.text = words
		add_child(body)
		body.position = Vector2(9, _head_h())
		body.size = Vector2(w - 18.0, 10)
		size = Vector2(w, _head_h() + 14.0)

	func _head_h() -> float:
		return 19.0 + (12.0 if _below else 0.0)

	## A wider box for a tall text: the words laid again at the new width, the height to match.
	func set_w(w: float) -> void:
		var f := UITheme.pixel_font()
		var head := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS).x
		if tag != "":
			head += 8.0 + f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS).x
		_below = head + 18.0 > w
		body.position = Vector2(9, _head_h())
		body.size = Vector2(w - 18.0, maxf(body.size.y, 1.0))
		size = Vector2(w, _head_h() + body.custom_minimum_size.y + 4.0)
		body.size.y = body.custom_minimum_size.y
		queue_redraw()

	func _process(_d: float) -> void:
		if body == null:
			return
		var want := _head_h() + body.custom_minimum_size.y + 4.0
		if not is_equal_approx(size.y, want):
			size.y = want
			body.size.y = body.custom_minimum_size.y
			queue_redraw()

	func _draw() -> void:
		var f := UITheme.pixel_font()
		var asc := f.get_ascent(ShipChoices.FS)
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(ShipChoices.FILL, 0.88))
		var e := Color(UITheme.MARK, 0.8)
		draw_rect(Rect2(0, 0, size.x, 1), e)
		draw_rect(Rect2(0, size.y - 1, size.x, 1), e)
		draw_rect(Rect2(0, 0, 1, size.y), e)
		draw_rect(Rect2(size.x - 1, 0, 1, size.y), e)
		draw_string(f, Vector2(9, 7 + asc), title, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS, UITheme.HOT)
		if tag != "":
			if _below:
				draw_string(f, Vector2(9, 19 + asc), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS, tag_ink)
			else:
				var x := 17.0 + f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS).x
				draw_string(f, Vector2(x, 7 + asc), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, ShipChoices.FS, tag_ink)