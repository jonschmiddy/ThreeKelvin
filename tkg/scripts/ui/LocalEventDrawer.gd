class_name LocalEventDrawer
extends Control

## An event on LOCAL, resolved through `OptionResolve`, the one rule. It shows on your own ship
## (`ShipChoices`): the event tag, the choices on its parts, the rewards above it. The only layout.
## Why: docs/why/ShipChoices.md#on-your-ship

## Up or down: LOCAL's tag redraws (OPEN IT only while it is down).
signal changed

## The fade in from the map's zoom, s.
const FADE_S := 0.22


## `-- localeventtest`: the screens a fight or a death would swap in are not
## opened; `fought` and `died` say they would have been.
static var quiet := false
var fought := false
var died := false
## An event asked for from the map, to open when LOCAL comes up: [node, option].
static var pending: Array = []
## The event last opened on LOCAL, for the bar's line and OPEN IT: [node, option].
static var last: Array = []

var screen: Control = null
var node: MapGen.MapNode = null
## The option up, the choice taken, and what `OptionResolve.take` said.
var opt := -1
var choice := -1
var out: Dictionary = {}
## &"event", &"result" or &"" (down).
var page: StringName = &""
## The text arriving now: the event tag's.
var text: SignalText
var _transfer: TransferView = null
## The choices on your ship.
var _ship: ShipChoices = null
var _busy := false
## An event or its result is up.
var _up := false


# --------------------------------------------------------------- the map's half

## The map asks for event i at node `index` to be opened when LOCAL comes up.
static func request(index: int, i: int) -> void:
	pending = [index, i]


## Which body holds option i (-1 the star, -2 none).
static func body_of(n: MapGen.MapNode, i: int) -> int:
	return SystemLayout.of(n).place_of(i)


## The event about to open on LOCAL here or open there now (`pending` first,
## so LOCAL's sky can compose for it before the event is up), or -1.
static func open_here(n: MapGen.MapNode) -> int:
	if n == null:
		return -1
	if pending.size() >= 2 and int(pending[0]) == n.index:
		var p := int(pending[1])
		return p if p >= 0 and p < n.options.size() and here_now(n, p) else -1
	return bar_option(n)


## Whether the ship is parked where option i stands (the map leaves it there).
## (an option placed nowhere, -2, is at no place a ship can be: `is_place`)
static func here_now(n: MapGen.MapNode, i: int) -> bool:
	var b := body_of(n, i)
	# a comet's reading: here once the ship has met the comet on a spot (`CometCatch`)
	if b == SystemLayout.COMET:
		return CometPath.caught_at(n) >= 0
	var d: Dictionary = ParkedShips.spots.get(n.index, {})
	if d.is_empty():
		return true
	return SystemLayout.is_place(b) and int(d.get("at", -9)) == b


## The bar's event, if it has one here: the last opened, while the ship is still
## where it stands.
static func bar_option(n: MapGen.MapNode) -> int:
	if n == null or last.size() < 2 or int(last[0]) != n.index:
		return -1
	var i := int(last[1])
	if i < 0 or i >= n.options.size() or not here_now(n, i):
		return -1
	return i


## "THE AUTOMATIC DOCK · PARTIAL · 2 MORE IN THIS SECTOR", or "" for the plain bar.
static func bar_line(n: MapGen.MapNode) -> String:
	var i := bar_option(n)
	if i < 0:
		return ""
	var title := String(OptionTable.by_id(n.options[i]).get("title", "")).to_upper()
	var st := EncounterDrawer.option_state(n, i)
	if st.kind == &"open":
		return "%s · OPEN" % title
	if st.kind == &"left":
		return "%s · LEFT ALONE, STILL OPEN" % title
	var more := EncounterDrawer.untaken(n).size()
	return "%s · %s · %d MORE IN THIS SECTOR" % [title, st.word, more]


## Whether OPEN IT is offered: the bar's event is still there to take.
static func can_reopen(n: MapGen.MapNode) -> bool:
	var i := bar_option(n)
	if i < 0:
		return false
	var k: StringName = EncounterDrawer.option_state(n, i).kind
	return k == &"open" or k == &"left"


# --------------------------------------------------------------- the screen's half

## LOCAL is GO (Jon, Oct 21): its own doors open the event at the ship's place as GO would.
## Why: docs/why/LocalEventDrawer.md#attach-and-auto-open
static func attach(on: Control, fighting: bool, auto: bool = false, held: bool = false) -> LocalEventDrawer:
	var d := LocalEventDrawer.new()
	d.screen = on
	d.node = Run.node_at()
	on.add_child(d)
	# (on your ship, the bridge's SCAN SECTOR from the first frame: the one way on)
	d._on_ship().idle()
	d.visible = true
	var want: Array = []
	if not pending.is_empty():
		want = pending
		pending = []
		# (GO, pressed: this visit's event opened, so LOCAL again after NOT NOW
		# leaves it closed, `auto_open`)
		if not fighting and d.node != null and int(want[0]) == d.node.index:
			_auto[d.node.index] = visit_key(d.node)
	elif auto and not fighting and d.node != null:
		var i := auto_open(d.node)
		if i >= 0:
			want = [d.node.index, i]
	if not want.is_empty():
		if not fighting and d.node != null and int(want[0]) == d.node.index:
			# On the one camera the event opens after the move down lands, with no dip to black.
			d.deferred = want.duplicate()
			# (what LOCAL composes its scene for -- the event's subject, its sky -- is
			# this event from the first frame, as it was when the event opened at once)
			last = [d.node.index, int(want[1])]
			if held:
				return d
			var go := func() -> void:
				if is_instance_valid(d) and d.is_inside_tree() and not d.deferred.is_empty():
					d.deferred = []
					d.open(int(want[1]))
			if not ZoomLadder.when_landed(go):
				d.deferred = []
				d._fade_in()
				d.open(int(want[1]))
	return d


## The event held for LOCAL's own arrival, opened now it has settled (or been
## pressed through).
func open_held() -> void:
	if deferred.size() < 2 or not is_inside_tree():
		return
	var i := int(deferred[1])
	deferred = []
	# (no fade from black: LOCAL has been on screen through its own arrival, and a black frame
	# here flashed the whole screen as the event opened -- Jon, Nov 16)
	open(i)


## Which visit's event LOCAL has opened, by system: `visit_key` (GO's press or
## LOCAL's own door).
static var _auto := {}


## The place the ship is and the visit it is on (`SectorScreen._visit`).
static func visit_key(n: MapGen.MapNode) -> String:
	return "%d:%d" % [Run.site_here(n), SectorScreen._visit(n)]


## The first still-open event at the ship's place, as GO opens it. NOT NOW keeps it closed.
static func auto_open(n: MapGen.MapNode) -> int:
	if n == null:
		return -1
	var site := Run.site_here(n)
	if not SystemLayout.is_place(site):
		return -1
	var key := visit_key(n)
	if str(_auto.get(n.index, "")) == key:
		return -1
	for bc in SystemLayout.of(n).beacons_at(site):
		var i := int(bc.opt)
		if i < 0 or i >= n.options.size() or OptionTable.by_id(n.options[i]).is_empty():
			continue
		var k: StringName = EncounterDrawer.option_state(n, i).kind
		if k == &"open" or k == &"left":
			_auto[n.index] = key
			return i
	return -1


## Forget which visits' events were opened: one system (a jump in) or all.
static func forget_auto(index: int = -1) -> void:
	if index < 0:
		_auto.clear()
		printed.clear()
		_put_off.clear()
	else:
		_auto.erase(index)


## THE TEXTS ALREADY PRINTED, by "system:option:page" (Jon, Nov 15: a text you watched arrive
## never arrives again; after the loot, OPEN IT or LOCAL again it is shown whole).
static var printed := {}
## This visit's event was put off (NOT NOW, or walked away from), by system: the visit it was
## (`visit_key`). Only then does the place's tag offer OPEN IT, never while the event is about to
## open on its own.
static var _put_off := {}
var put_off: bool:
	get:
		return node != null and str(_put_off.get(node.index, "")) == visit_key(node)
	set(v):
		if node == null:
			return
		if v:
			_put_off[node.index] = visit_key(node)
		else:
			_put_off.erase(node.index)


## An event asked for here, waiting for the move to land (`attach`): handed
## back to `pending` if this LOCAL is thrown away unshown.
var deferred: Array = []



func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _moving() -> bool:
	return Router.animating() and is_inside_tree()


## The event goes: your ship back at rest, the bridge's SCAN SECTOR on it.
func _drop() -> void:
	page = &""
	_up = false
	_on_ship().idle()
	changed.emit()


## Out of the map's zoom: LOCAL comes up from black.
func _fade_in() -> void:
	if not _moving():
		return
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 1)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(black)
	var tw := black.create_tween()
	tw.tween_property(black, "color:a", 0.0, FADE_S)
	tw.tween_callback(black.queue_free)


## A click or a key while the text is still arriving finishes it, and is spent.
func _input(e: InputEvent) -> void:
	if page == &"" or text == null or text.done:
		return
	var press := (e is InputEventMouseButton and (e as InputEventMouseButton).pressed) \
		or (e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo)
	if press:
		text.skip()
		get_viewport().set_input_as_handled()


## The text is all here: the choices come onto the ship.
func _text_done() -> void:
	if _ship != null:
		_ship.text_done()


# --------------------------------------------------------------- the event

## Option i's page: the event tag on whoever talks, then its choices on your ship.
func open(i: int) -> void:
	if node == null or i < 0 or i >= node.options.size():
		return
	opt = i
	choice = -1
	out = {}
	last = [node.index, i]
	page = &"event"
	var o := OptionTable.by_id(node.options[i])
	if is_desk(o):
		_ship_desk(i, o)
		return
	_ship_event(i, o)


## A science site (one reading, Nov 28): the DESK on your ship in place of an event.
static func is_desk(o: Dictionary) -> bool:
	return OptionTable.is_science(o) and (o.get("choices", []) as Array).size() == 1


## NOT NOW: it goes, and the place's tag offers OPEN IT.
func not_now() -> void:
	if _busy:
		return
	put_off = true
	_drop()


## Choice j, through the one rule. Returns what `OptionResolve.take` said.
## Not until the text is all here (a click before then finishes the text).
func choose(j: int) -> Dictionary:
	if _busy or page != &"event" or node == null:
		return {}
	if text != null and not text.done:
		text.skip()
		return {}
	var o := OptionTable.by_id(node.options[opt])
	var choices: Array = o.get("choices", [])
	if j < 0 or j >= choices.size() or not OptionResolve.affordable(choices[j]):
		return {}
	_busy = true
	choice = j
	var r: Dictionary
	if not quiet and DeskScene.wants(choices[j]):
		r = await _at_desk(o, j)
		if r.is_empty():
			# left the desk before the reading: nothing taken, the event still up
			_busy = false
			choice = -1
			return r
	else:
		r = await OptionResolve.take(node, opt, j)
	_busy = false
	out = r
	if not r.get("ok", false):
		if r.get("why", "") == "too_late":
			var who := String(r.get("who", ""))
			Run.log_line("%s is already gone.%s" % [String(o.get("title", "")),
				" %s took it." % who.to_upper() if who != "" else ""], &"them")
			_drop()
		return r
	if r.get("dead", false):
		_drop()
		died = true
		if not quiet:
			Router.show_game_over()
		return r
	# A FIGHT WITH NOTHING TO READ goes straight to the fight (`OptionResolve`'s
	# `fight_now`): its line is in the log, and the hand comes up
	if r.get("fight_now", false):
		_drop()
		_fight()
		return r
	_show_result()
	return r


## A reading at your science desk (`DeskScene`): it takes choice `j` itself, once, on the tap.
func _at_desk(o: Dictionary, j: int) -> Dictionary[String, Variant]:
	var at := Vector2(-1, -1)
	var view: Variant = screen.get("_view") if screen != null else null
	var sv: ShipView = (view as EncounterView).ship_view() if view is EncounterView else null
	if sv != null and sv.is_visible_in_tree():
		var r := sv.ship_rect()
		at = sv.get_global_transform() * r.get_center()
	var n := node
	var i := opt
	# the reading's site picks the haul's source; the dev flag may stand in another (`-- minigame site=`)
	var site := StringName(MiniGames.force.get("site", o.get("site", &"")))
	# a mini game's tier pays its haul inside the take; -1, none (Why: docs/why/MiniGame.md#the-haul)
	var take := func(tier: int) -> Dictionary:
		var haul := Callable() if tier < 0 else func() -> Dictionary: return ScienceHaul.pay(tier, site, n, i)
		return await OptionResolve.take(n, i, j, haul)
	var deal := desk_deal(n, site, i)
	return await DeskScene.visit(screen if screen != null else self, String(o.get("title", "")).to_upper(), at, take, deal, place_name(n, i))


## What the desk deals for option `i` at `site` of system `n` (`MiniGames.deal`), with what it pays:
## `top`, the ceiling grade (`ScienceHaul.ceiling_at`), `site` and `source`. Empty with the games off.
static func desk_deal(n: MapGen.MapNode, site: StringName, i: int = -1) -> Dictionary[String, Variant]:
	if not MiniGames.enabled:
		return {}
	var d := MiniGames.deal(n, site, i)
	# (a developer's `top=` stands in another ceiling, as `-- minigame` forces the rest)
	d.top = int(MiniGames.force.get("top", ScienceHaul.ceiling_at(n, site)))
	d.site = site
	d.source = ScienceHaul.source_at(n, i, site)
	return d


## The place event i sits at, as LOCAL names it: the body's own name, else its kind; the star's
## system; a comet's name.
static func place_name(n: MapGen.MapNode, i: int) -> String:
	var L := SystemLayout.of(n)
	var p := L.place_of(i)
	if p >= 0 and p < L.bodies.size():
		var b: SystemLayout.Body = L.bodies[p]
		return b.name if b.name != "" else String(b.kind).to_upper()
	if p == -1:
		return MapGen.star_name(n)
	# (a comet by its name, "TAU BRINE COMET", as the map's panel names it)
	if p == SystemLayout.COMET:
		return L.comet.name if L.comet != null else "COMET"
	return ""


# --------------------------------------------------------------- on your ship

## The event on your own ship (`ShipChoices`): the event tag, then the choices on its parts.
func _ship_event(i: int, o: Dictionary) -> void:
	var words := String(o.get("body", ""))
	put_off = false
	_ship_play(_on_ship().event(String(o.get("title", "")).to_upper(), _tags(o),
		EncounterDrawer.tag_colour(o), words), &"event")


## The DESK's tag: the flask and the site, the game's line, the source's container and the pips.
func _ship_desk(i: int, o: Dictionary) -> void:
	put_off = false
	_ship_play(_on_ship().desk(desk_tag(node, i, o), (o.get("choices", []) as Array)[0]), &"event")


## What the DESK tag at option `i` of system `n` says: {site, line, source, top}.
static func desk_tag(n: MapGen.MapNode, i: int, o: Dictionary) -> Dictionary[String, Variant]:
	var site := StringName(o.get("site", &""))
	var deal := desk_deal(n, site, i)
	var g := MiniGames.make(StringName(deal.get("id", &""))) if not deal.is_empty() else null
	var where := place_name(n, i)
	var out: Dictionary[String, Variant] = {}
	out.assign({site = (where if where != "" else String(o.get("title", ""))).to_upper(),
		line = g.hint().to_upper() if g != null else "READ IT.",
		source = ScienceHaul.source_at(n, i, site), top = ScienceHaul.ceiling_at(n, site)})
	return out


## WHAT TAKING choice `c` WOULD CLOSE, on the pointed-at label, or "".
func closes_line(c: Dictionary) -> String:
	var names := ", ".join(_rivals(opt).map(func(j: int) -> String:
		return String(OptionTable.by_id(node.options[j]).get("title", "")).to_upper()))
	if names == "" or bool(c.get("stay", false)) or not OptionResolve.affordable(c):
		return ""
	return "WILL MAKE %s UNAVAILABLE" % names


## A take of choice `j` made elsewhere (`ScienceShot` stands in for the desk's game): its result,
## as `choose` would show it.
func show_taken(r: Dictionary, j: int) -> void:
	choice = j
	out = r
	_show_result()


func _show_result() -> void:
	page = &"result"
	_ship_play(_on_ship().result(out), &"result")


## Word `nm` on your ship (a choice's label, "Reward"), in and faded up, the text done; else null.
func shown_word(nm: String) -> Control:
	if _ship == null or not _ship.showing or _busy or (text != null and not text.done):
		return null
	var t := _ship.find_child(nm, false, false) as ShipChoices.Tag
	if t == null or not t.is_visible_in_tree() or t.modulate.a < 0.99 or not t.live:
		return null
	return t


## The choices' labels on your ship once they are in to be read, as one box; Rect2() before.
func choices_rect() -> Rect2:
	var r := Rect2()
	if page != &"event" or node == null:
		return r
	var choices: Array = OptionTable.by_id(node.options[opt]).get("choices", [])
	for j in choices.size():
		var t := shown_word("Choice%d" % j)
		if t != null:
			r = t.get_global_rect() if r.size == Vector2.ZERO else r.merge(t.get_global_rect())
	return r


## What the event draws on the scene now, in global px (`ShipChoices.drawn_rects`).
func drawn_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _ship != null and is_visible_in_tree():
		out = _ship.drawn_rects()
	return out


## The ship's tags drawn now, or null (the tutorial's cues light them).
func ship_choices() -> ShipChoices:
	if _ship == null or not is_instance_valid(_ship) or not is_visible_in_tree():
		return null
	return _ship


func _on_ship() -> ShipChoices:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _ship == null:
		_ship = ShipChoices.new()
		_ship.name = "ShipChoices"
		_ship.drawer = self
		add_child(_ship)
	return _ship


func _ship_play(t: SignalText, kind: StringName) -> void:
	text = t
	visible = true
	if not _up:
		_up = true
		changed.emit()
	var key := "%d:%s:%s" % [node.index, node.options[opt], kind]
	_ship.whole = printed.has(key)
	t.finished.connect(func() -> void: printed[key] = true, CONNECT_ONE_SHOT)
	t.finished.connect(_text_done, CONNECT_ONE_SHOT)
	if _ship.whole:
		t.skip()
	else:
		t.play()


## SCAN SECTOR, on the bridge: the event (if any) goes and LOCAL zooms out to the sector map, as the
## shelf's SCAN SECTOR did (`SectorScreen._plot_next_jump`).
func scan_sector() -> void:
	if not jump_open():
		return
	if text != null and not text.done and page != &"":
		text.skip()
		return
	if page != &"":
		_drop()
	if screen != null and is_instance_valid(screen) and screen.has_method(&"_plot_next_jump"):
		screen.call(&"_plot_next_jump")


## Whether the bridge's SCAN SECTOR may stand at rest: not in a fight, not while an event is held
## for the arrival or asked for, and only while the ship may leave (`jump_open`).
func idle_ok() -> bool:
	if not jump_open() or not deferred.is_empty() or not pending.is_empty():
		return false
	return not (screen != null and is_instance_valid(screen) and screen.has_method(&"fighting") and bool(screen.call(&"fighting")))


## Whether the ship may leave for the sector map: not while the Custodian's body waits to be
## stripped, where SALVAGE THE CUSTODIAN is the one way on (Jon's 3B, Nov 28; `Router.final_loot`).
static func jump_open() -> bool:
	return not Router.final_loot


## THEY ARE FIRING: the event goes, then the fight.
func fight_on() -> void:
	_drop()
	_fight()


## THEY ARE FIRING, or a fight with nothing to read: the fight starts.
func _fight() -> void:
	if fought:
		return
	fought = true
	if quiet:
		return
	if is_inside_tree():
		# the creature the event's text set up, or a ship (`OptionResolve.take`)
		Router.start_ambush(StringName(out.get("foe", &"")))


## The result goes and you stay on LOCAL, the place's tag saying how it went.
func continue_on() -> void:
	if text != null and not text.done:
		text.skip()
		return
	# (walked away from: the place's tag keeps OPEN IT)
	put_off = put_off or bool(out.get("stay", false))
	_drop()


## The pile's one name, here, on LOCAL's tag and on the map (Jon, Nov 9, stripped-down UI 6).
const LOOT_WORD := "SECTOR LOOT"

## SECTOR LOOT: the system's pile, your hold beside it (`TransferView`).
func open_reward() -> void:
	if _transfer != null or node == null:
		return
	var h := Run.sector_jetsam(node, false)
	if h == null:
		return
	_transfer = TransferView.new()
	screen.add_child(_transfer)
	# (the event tag, the reward stack and the labels stand down under the pile, `ShipChoices.covered`)
	Audio.play(&"wreck_open")
	_transfer.setup(h, node, func() -> void:
		_transfer.queue_free()
		_transfer = null
		if page == &"result":
			_show_result(), true, LOOT_WORD)


# --------------------------------------------------------------- words

func _tags(o: Dictionary) -> String:
	var bits: Array = []
	for t in o.get("tags", []):
		bits.append(String(t).to_upper())
	return " · ".join(bits)


## The others in option i's set that taking it would close.
func _rivals(i: int) -> Array:
	var g := StringName(OptionTable.by_id(node.options[i]).get("group", &""))
	var rv: Array = []
	if g == &"":
		return rv
	for j in node.options.size():
		if j == i or StringName(OptionTable.by_id(node.options[j]).get("group", &"")) != g:
			continue
		var k: StringName = EncounterDrawer.option_state(node, j).kind
		if k == &"open" or k == &"left":
			rv.append(j)
	return rv
