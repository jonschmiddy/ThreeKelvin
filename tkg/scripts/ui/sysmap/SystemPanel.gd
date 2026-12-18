extends VBoxContainer

## Two pages, not six (Jon picked B on the Sector Panel Rethink mockup); the screen owns the rules.
## Why: docs/why/SystemPanel.md#panel-design

const SystemViewS := preload("res://scripts/ui/sysmap/SystemView.gd")
const KeyGlyphS := preload("res://scripts/ui/sysmap/KeyGlyph.gd")
const SunViewS := preload("res://scripts/ui/sysmap/SunView.gd")
const SkyWeatherS := preload("res://scripts/ui/sysmap/SkyWeather.gd")

## Wrap width leaves room for the scroll bar so the panel does not widen (Jon, Oct 20).
const W := 236
const TEXT_W := W - UITheme.BAR_W
const DIM := Color("#55647a")
## A finished card's stripe and ground: dimmed hard, so the open ones are the
## brightest things in the list.
const SPENT := Color("#3a4654")
const DONE_BG := Color("#0c1119")
const DONE_EDGE := Color("#182029")

var screen
var _box: VBoxContainer
var _foot: HBoxContainer
var _scroll: ScrollContainer
var _portrait: Node2D = null
## and any other picture stepped with it (star B's sun, of two)
var _portraits: Array[Node2D] = []
## Which page is up: &"list" or &"event".
var mode: StringName = &"list"
## Filter: a body, -1 star A, `SystemLayout.STAR_B` star B, -2 nowhere; negatives show the star.
var filter: int = -2
## The option whose page is up.
var open_opt: int = -1
## The list's cards by key -- an option index, or &"harvest", &"dock",
## &"core" -- so pointing at a beacon on the map can light its card.
var _cards: Dictionary = {}
## Under the choices: what taking the pointed-at one would close.
var _conseq: RichTextLabel = null


func _init() -> void:
	add_theme_constant_override("separation", 4)
	custom_minimum_size = Vector2(W, 0)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_scroll)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 4)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_box)
	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override("separation", 4)
	add_child(_foot)
	Sig.party_fight_changed.connect(_on_party_fight)


## Whether the list's foot is offering JOIN FIGHT. A partner's fight opening or
## ending here rebuilds the list; a push about one three systems away does not.
var _join_shown := Router.JOIN_NONE

func _on_party_fight(_at: int) -> void:
	if mode == &"list" and is_inside_tree() and Router.join_state() != _join_shown:
		_list()


func _clear() -> void:
	Widgets.clear(_box)
	Widgets.clear(_foot)
	_portrait = null
	_portraits = []
	_comet_now = null
	_spot_btns = []
	_cards = {}
	_conseq = null
	_scroll.scroll_vertical = 0


# ---------------------------------------------------------------- the chart's type
func _eyebrow(text: String, c: Color = UITheme.COLD) -> Label:
	var l := UITheme.body(text, c, UITheme.FS_SMALL)
	_box.add_child(l)
	return l


func _wrap(text: String, c: Color, sz: int, into: Container = null) -> Label:
	var l := UITheme.body(text, c, sz)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(TEXT_W, 0)
	(into if into != null else _box).add_child(l)
	return l


func _name(text: String, c: Color = UITheme.ICE) -> void:
	_wrap(text, c, UITheme.FS_HEAD)


func _class(text: String) -> void:
	if text != "":
		_wrap(text, UITheme.THEM, UITheme.FS_SMALL)


func _blurb(text: String, c: Color = UITheme.COLD) -> void:
	if text != "":
		_wrap(text, c, UITheme.FS_SMALL)


func _rule() -> void:
	_box.add_child(UITheme.hsep())


func _row(key: String, value: String, colour: Color = UITheme.CHILL) -> void:
	var row := HBoxContainer.new()
	row.add_child(UITheme.body(key, UITheme.COLD, UITheme.FS_SMALL))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	row.add_child(UITheme.body(value, colour, UITheme.FS_SMALL))
	_box.add_child(row)


func _gap(h := 4) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	_box.add_child(c)


## Words in more than one colour, wrapped: `[color=#..]` runs in the pixel face.
func _rich(bbcode: String, width: float = TEXT_W) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.custom_minimum_size = Vector2(width, 0)
	r.add_theme_font_override("normal_font", UITheme.pixel_font())
	r.add_theme_font_size_override("normal_font_size", UITheme.FS_SMALL)
	r.text = bbcode
	return r


static func _c(text: String, c: Color) -> String:
	return "[color=#%s]%s[/color]" % [c.to_html(false), text.replace("[", "[lb]")]


## A button at the foot, the chart's JUMP size. It clips its words rather than
## widening the panel: a long NEXT: title used to push the map frame narrower.
func _act(text: String, on: Callable, click := true) -> Button:
	var b := Widgets.button(text, on, click)
	b.custom_minimum_size = Vector2(0, 24)
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_foot.add_child(b)
	return b


## A small button inside a card or a page: DOCK, HARVEST.
func _small(text: String, on: Callable, off := false) -> Button:
	var b := Widgets.button(text, on)
	b.disabled = off
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## Docked, no flight is drawn as a greyed button: one plain line says how to leave
## (Jon, Oct 27: UNDOCK is the only way out; Nov 9, stripped-down UI 5).
const UNDOCK_FIRST := "UNDOCK FIRST"

func _undock_line() -> Label:
	var l := fact_line(UNDOCK_FIRST, Router.DOCKED_LINE)
	l.name = "UndockFirst"
	return l


## A plain line of fact where a greyed button used to stand (IN ORBIT, ON YOUR WAY):
## only pressable things look pressable (Jon).
static func fact_line(text: String, tip := "") -> Label:
	var l := UITheme.body(text, UITheme.COLD, UITheme.FS_SMALL)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if tip != "":
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.tooltip_text = Widgets.tip(tip)
	return l


## A flat link in the eyebrow's type: < ALL EVENTS, SHOW ALL, < and >.
func _link(text: String, on: Callable, tip := "") -> Button:
	var b := Button.new()
	Widgets.wear_pointer(b)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.text = text
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
	b.add_theme_color_override("font_color", UITheme.COLD)
	b.add_theme_color_override("font_hover_color", UITheme.FLARE)
	b.pressed.connect(on)
	return b


func _spacer() -> Control:
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sp


# ---------------------------------------------------------------- what is in the sector
# Cards read in place-name order like the satellites list; a binary once read III, IV, I.
# Why: docs/why/SystemPanel.md#event-order
func _events() -> Array:
	var L: SystemLayout = screen.view.layout
	var out: Array = []
	for bi: int in L.name_order():
		for bc in L.bodies[bi].beacons:
			out.append([bi, bc])
	# the star's own events (an option sited on it), from a close orbit of it
	for bc in L.star_beacons:
		out.append([-1, bc])
	if screen.view.node.type == MapGen.NodeType.PULSAR:
		out.append([-1, null])
	# a comet's readings, while it is still to come or passing
	var c: CometPath = L.comet
	if c != null and not c.gone(float(screen.view.t)):
		for bc in c.beacons:
			out.append([SystemLayout.COMET, bc])
	return out


## The encounters alone, as option indices in list order: what < and > step.
func _encounters() -> Array:
	var out: Array = []
	for pair in _events():
		if pair[1] != null and pair[1].opt >= 0:
			out.append(pair[1].opt)
	return out


func _key(bc) -> Variant:
	if bc == null:
		return &"harvest"
	if bc.dock:
		return &"dock"
	if bc.core:
		return &"core"
	if bc.hellbender:
		return &"hellbender"
	return bc.opt


func _body_of_opt(i: int) -> int:
	# (-1 the star, for an event sited on it; and where nothing holds it)
	var at: int = screen.view.layout.place_of(i)
	return at if SystemLayout.is_place(at) or at == SystemLayout.COMET else -1


## A star uses its own title; any other negative reads as the star, as before.
func _place_name(body: int) -> String:
	var v = screen.view
	if body == SystemLayout.COMET and v.layout.comet != null:
		return v.layout.comet.name
	if body < 0:
		return screen.overlay.star_name_of(SystemLayout.STAR_B if body == SystemLayout.STAR_B else -1)
	return v.layout.bodies[body].name


func _place_kind(body: int) -> String:
	var v = screen.view
	if body == SystemLayout.COMET:
		return "COMET"
	if body < 0:
		return screen.overlay.star_class_of(SystemLayout.STAR_B if body == SystemLayout.STAR_B else -1)
	return v.body_kind(v.layout.bodies[body])


## In orbit of it (or alongside it, or in a close orbit of the star): its events
## are open.
func _ship_at(body: int) -> bool:
	return screen.ship_reached(body)


## What being there is called at this place.
func _there_word(body: int) -> String:
	if body < 0:
		# (either star's close orbit)
		return "IN A CLOSE ORBIT"
	var k: StringName = screen.view.layout.bodies[body].kind
	return "ALONGSIDE" if k == &"belt" or k == &"station" or k == &"derelict" or k == &"contact" else "IN ORBIT"


## Shown when GO cannot fly there yet.
const WAIT_LINE := "GO ONCE YOU ARE IN AN ORBIT"
## on the way to it already
const COMING_LINE := "ON YOUR WAY THERE"


func _can_go() -> bool:
	return screen.flight != null and screen.flight.can_fly() and Router.may_cast_off()


## The ship may not leave where it is (`Router.cast_off`): docked, where UNDOCK
## is the only way out (Jon, Oct 27), or crates still on the pad.
func _held() -> bool:
	return not Router.may_cast_off()


const HELD_LINE := "CANNOT UNDOCK: SEE THE STATION"
## Docked: the map is a view from the berth, and its flights and GO say how to
## leave, in the HUD's words (`Router.DOCKED_LINE`).
const DOCKED_LINE := "DOCKED. PRESS UNDOCK TO LEAVE"


func _locked_line(body: int = -9) -> String:
	if Router.docked:
		return DOCKED_LINE
	if _held():
		return HELD_LINE
	return COMING_LINE if _heading_to(body) else WAIT_LINE


## Whether the flight under way is taking the ship to `body`.
func _heading_to(body: int) -> bool:
	return SystemLayout.is_place(body) and screen.flight != null and screen.flight.heading_to() == body


## An event's page drawn again as it stands.
func open_page(i: int) -> void:
	open_opt = i
	_event_page({})


func _state(i: int) -> Dictionary:
	return EncounterDrawer.option_state(screen.view.node, i)


func _is_open(i: int) -> bool:
	var k: StringName = _state(i).kind
	return k == &"open" or k == &"left"


## The others in option i's set that taking it would close.
func _rivals(i: int) -> Array:
	var n: MapGen.MapNode = screen.view.node
	var g := StringName(OptionTable.by_id(n.options[i]).get("group", &""))
	var out: Array = []
	if g == &"":
		return out
	for j in n.options.size():
		if j != i and StringName(OptionTable.by_id(n.options[j]).get("group", &"")) == g and _is_open(j):
			out.append(j)
	return out


func _title(i: int) -> String:
	return String(OptionTable.by_id(screen.view.node.options[i]).get("title", "")).to_upper()


## The tag words, the lead one in its colour: "FIGHT · HAZARD".
func _tags_bb(o: Dictionary) -> String:
	var lead := EncounterDrawer.lead_tag(o)
	var parts: Array = []
	if lead != &"":
		parts.append(_c(String(lead).to_upper(), EncounterDrawer.tag_colour(o)))
	for t in EncounterDrawer.TAG_ORDER:
		if t != lead and (o.get("tags", []) as Array).has(String(t)):
			parts.append(_c(String(t).to_upper(), UITheme.COLD))
	return _c(" · ", UITheme.COLD).join(parts)


# ---------------------------------------------------------------- the stamp
# Badge for a card that is not simply open: tick, cross, figure or arrow by state.
func _badge(st: Dictionary) -> Control:
	var ink: Color = st.ink
	var bg := ink
	var edge := ink
	var fg := UITheme.VOID
	var mark := &"tick"
	match st.kind:
		&"gone":
			bg = Color("#2a3442")
			edge = DIM
			fg = UITheme.CHILL
			mark = &"cross"
		&"who":
			mark = &"who"
		&"left":
			bg = Color(0, 0, 0, 0)
			edge = UITheme.CHILL
			fg = UITheme.CHILL
			mark = &"back"
	var p := PanelContainer.new()
	var sb := UITheme.flat(bg, edge, 0, 0, 3)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	var g: Control = KeyGlyphS.new()
	g.set("glyph", mark)
	g.set("colour", fg)
	g.call("small")
	row.add_child(g)
	row.add_child(UITheme.body(String(st.word), fg, UITheme.FS_SMALL))
	return p


## The line a card says under its tags, by its state.
func _card_line(i: int, st: Dictionary, o: Dictionary) -> String:
	var n: MapGen.MapNode = screen.view.node
	var hook := EncounterText.first_sentence(String(o.get("body", "")))
	match st.kind:
		&"left":
			var w := String(n.left.get(i, ""))
			return _c("STILL OPEN · ", UITheme.ICE) + _c(w if w != "" else hook, UITheme.COLD)
		&"band":
			# what it came to, off the node (`MapNode.said`); a save from before
			# the node kept it has only the band, and shows the first line
			var said: Array = n.said.get(i, [])
			if said.size() < 2:
				return _c(hook, UITheme.COLD)
			var moved := String(said[0])
			return (_c(moved + " · ", UITheme.CHILL) if moved != "" else "") + _c(String(said[1]), UITheme.COLD)
		&"gone":
			if String(st.by) == "":
				return _c("You took the other one in this set.", UITheme.COLD)
			var who := "you" if String(st.by_who) == "" else String(st.by_who)
			return _c("Closed when %s took %s." % [who, String(st.by).to_upper()], UITheme.COLD)
		&"who":
			return _c("%s got here first." % String(st.who), UITheme.COLD)
	return _c(hook, UITheme.CHILL)


# ---------------------------------------------------------------- LIST
func show_system() -> void:
	filter = -2
	_list()


## A world or the star clicked on the map: the list, narrowed to it.
func show_body(i: int) -> void:
	filter = i
	_list()


func _list() -> void:
	_clear()
	mode = &"list"
	# (narrowed to one place: a body, or the comet passing through)
	var narrowed := filter >= 0 or filter == SystemLayout.COMET
	if filter >= 0:
		_place_head(filter)
	elif filter == SystemLayout.COMET:
		_comet_head()
	else:
		# ONE PAGE FOR THE SECTOR AND ITS STAR (Jon: "why are there two pages
		# here?"): the star or empty space clicked, it is the same page
		_star_head()
		# the star's facts under its name, then the events, then the satellites (Jon, Dec 12)
		_head_facts()
		# A HULL ON OFFER, the one thing the sector's salvage rail still holds
		# (`SectorScreen._refresh_salvage`): the same row, the same DECIDE LATER.
		if Run.found_hull != null and not Run.salvage_hushed(screen.bag_here()):
			_eyebrow("A HULL, IF YOU WANT IT", UITheme.EMBER)
			_box.add_child(Widgets.hull_row(Run.found_hull, "TRANSFER", 0, func(what: String, h: Variant) -> void: screen.on_hull(what, h)))
			var later := Widgets.button("DECIDE LATER", func() -> void: screen.hush_hull())
			later.tooltip_text = Widgets.tip("You can return for this hull until you find or take another.")
			_box.add_child(later)
			_gap()
	# THE STAR HOLDS THE WHOLE SECTOR (Jon: "this panel should also have all
	# the BEACONS HERE for the sector"), so it narrows nothing.
	var all := _events()
	var shown: Array = all if not narrowed else all.filter(func(p: Array) -> bool: return p[0] == filter)
	var open := 0
	for pair in all:
		if _pair_open(pair):
			open += 1
	# (a comet with no readings on it says nothing here: its page above says what it is)
	if filter == SystemLayout.COMET and shown.is_empty():
		pass
	elif all.is_empty():
		_eyebrow("NO EVENTS HERE")
	elif narrowed:
		_eyebrow("ON %s · %d EVENT%s" % [_place_name(filter), shown.size(), "" if shown.size() == 1 else "S"])
	else:
		_eyebrow("EVENTS · %d OPEN OF %d" % [open, all.size()])
	for pair in shown:
		if narrowed and _open_event(pair):
			_place_event(pair[0], pair[1].opt)
		else:
			_box.add_child(_card(pair[0], pair[1]))
	if filter >= 0 and shown.is_empty() and not all.is_empty():
		_eyebrow("NO EVENTS HERE", DIM)
	if not narrowed:
		_gap(6)
		_satellites()
	# No SECTOR LOOT button with nothing on the floor (Jon): only pressable things look pressable.
	var n_loot: MapGen.MapNode = screen.view.node
	if Run.jetsam_left(n_loot, Run.sector_loot(n_loot)) > 0:
		_act("SECTOR LOOT", func() -> void: screen.open_sector_loot())
	# A PARTNER IS FIGHTING IN THIS SYSTEM: the way in, from wherever you are in
	# it (Oct 22 playtest: there was no way into a partner's fight at all)
	_join_shown = Router.join_state()
	if _join_shown != Router.JOIN_NONE:
		var jb := _act("JOIN FIGHT", Router.join_fight)
		jb.name = "JoinFight"
		# greyed while the Hellbender spools its escape, and saying why
		jb.disabled = _join_shown == Router.JOIN_SHUT
		jb.tooltip_text = Widgets.tip(Router.join_tip())
	# Shown once the system is done, lit as the one thing to do; till then the
	# STARCHART tab and Tab leave (Jon, Nov 9, stripped-down UI 4). Docked, UNDOCK is.
	if system_done() and not Router.docked:
		var plot := _act("PLOT NEXT JUMP", func() -> void: screen.plot_next_jump(), false)
		plot.name = "PlotNextJump"
		Widgets.commit(plot)


## No event in the system is still open to take: nothing left but to leave.
func system_done() -> bool:
	return not _encounters().any(func(i: int) -> bool: return _is_open(i))


func _pair_open(pair: Array) -> bool:
	var bc = pair[1]
	var n: MapGen.MapNode = screen.view.node
	if bc == null or bc.core:
		return not (n.cleared or n.fled)
	if bc.hellbender:
		return Run.hellbender_alive() and Run.hellbender_at == n.index
	if bc.dock:
		return true
	return _is_open(bc.opt)


## The event is taken on LOCAL (`LocalEventDrawer`), where GO takes you.
func _place_event(_body: int, i: int) -> void:
	var n: MapGen.MapNode = screen.view.node
	var o := OptionTable.by_id(n.options[i])
	_gap(2)
	_box.add_child(_rich(_tags_bb(o)))
	_wrap(String(o.get("title", "")).to_upper(), EncounterDrawer.tag_colour(o).lerp(UITheme.ICE, 0.5), UITheme.FS_SMALL)
	# No body line here: a body is one sentence now and pushed GO out of the panel;
	# the title says what it is, and the sentence is on LOCAL a click away (Nov 15).
	_go_button(i)


## GO, which flies you to the event (if you are not there) and down into LOCAL,
## where it is taken. The page's one action, so it is the whole text column
## wide (never into the scroll bar's gutter) and in the commit ink.
const GO_H := 20

func _go_button(i: int) -> void:
	_gap(2)
	if _body_of_opt(i) == SystemLayout.COMET:
		_spots(i)
		return
	if Router.docked:
		_box.add_child(_undock_line())
		return
	var go := _dress_go(_small("GO", func() -> void: screen.go_event(i), not (_ship_at(_body_of_opt(i)) or _can_go())), i)
	go.custom_minimum_size = Vector2(TEXT_W, GO_H)
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_box.add_child(go)


## Either GO (a world's page, an event's): the ink, and pointed at, what
## taking event i would close.
func _dress_go(go: Button, i: int) -> Button:
	Widgets.commit(go, 4, 8)
	go.name = "Go"
	var rivals := _rivals(i)
	if not rivals.is_empty():
		var names := ", ".join(rivals.map(func(j: int) -> String: return _title(j)))
		go.mouse_entered.connect(func() -> void: hover_choice(names))
		go.mouse_exited.connect(func() -> void: hover_choice(""))
	return go


## The sector's page is the star's; locked only when the star has an event of its own.
func _star_head() -> void:
	var v = screen.view
	if v.layout != null and v.layout.twin:
		_twin_head()
		return
	_eyebrow("SECTOR")
	if v.kind in ["ORDINARY", "RED", "BLUE"]:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(TEXT_W, 84)
		holder.clip_contents = true
		_box.add_child(holder)
		var sv: Node2D = SunViewS.new()
		sv.position = Vector2(TEXT_W / 2, 42)
		holder.add_child(sv)
		sv.call("setup", v.kind, v.node.index, 22.0)
		sv.call("set_fade", 22.0 + LIGHT_HELD, SUN_LIGHT)
		_portrait = sv
	_name(v.star_name())
	_class(v.star_class())
	_blurb(MapGen.place_line(v.node))
	_rule()


## The star's facts, under its name and above the events (`_list`): one star's, or each of a pair's.
func _head_facts() -> void:
	var v = screen.view
	if v.layout != null and v.layout.twin:
		_twin_facts()
		return
	var sf: Dictionary = SystemViewS.star_facts_of(null, v.kind, -1, v.node.index)
	_row("CLASS", sf.cls)
	_row("SURFACE", sf.temp)
	_row("MASS", sf.mass)
	_row("RADIUS", sf.radius)
	# Always shown (Jon): with nothing selected the star is the focus; locked if it has an event.
	_way_there(-1)
	_rule()


## The first open event's card in the list, its body and beacon, or [] (the tutorial's cue).
func first_open_card() -> Array[Variant]:
	for key: Variant in _cards:
		var card := _cards[key] as EventCard
		if card == null or not is_instance_valid(card) or card.finished:
			continue
		for pair in _events():
			var bc = pair[1]
			if bc != null and not bc.dock and not bc.core and not bc.hellbender and _key(bc) == key and _pair_open(pair):
				return [card, pair[0], bc]
	return []


## The two-suns page names the system BINARY (Jon, Nov 1) and shows each star's facts as drawn.
## Why: docs/why/SystemPanel.md#twin-panel
func _twin_head() -> void:
	var v = screen.view
	var L: SystemLayout = v.layout
	_eyebrow("SECTOR")
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(TEXT_W, 84)
	holder.clip_contents = true
	holder.name = "TwoSuns"
	_box.add_child(holder)
	for s: int in L.stars():
		var sv: Node2D = SunViewS.new()
		# star A left of the middle and star B right of it, B smaller by their
		# radii, both in the one sun's 84 px
		sv.position = Vector2(TEXT_W / 2 + (TWIN_SUN_DX_B if s == SystemLayout.STAR_B else -TWIN_SUN_DX_A), 42)
		holder.add_child(sv)
		var sr := 22.0 * L.star_radius(s) / maxf(L.star_r, 1.0)
		# (painted as the map paints star p: `SystemView.sun_setup`, star B
		# from its own roll, smaller and warmer)
		v.sun_setup(sv, s, sr)
		sv.call("set_fade", sr + LIGHT_HELD, TWIN_LIGHT)
		if _portrait == null:
			_portrait = sv
		else:
			_portraits.append(sv)
	_name(MapGen.star_name(v.node))
	_class(MapGen.BINARY)
	_blurb(MapGen.place_line(v.node))
	_rule()


## Each of a pair's facts, under the events.
func _twin_facts() -> void:
	var v = screen.view
	var L: SystemLayout = v.layout
	for s: int in L.stars():
		_gap(2)
		_wrap(screen.overlay.star_name_of(s), UITheme.ICE, UITheme.FS_SMALL)
		_class(screen.overlay.star_class_of(s))
		var sf: Dictionary = SystemViewS.star_facts_of(L, SystemViewS.KIND_NAMES[L.star_kind_of(s)], s, v.node.index)
		_row("CLASS", sf.cls)
		_row("SURFACE", sf.temp)
		_row("MASS", sf.mass)
		_row("RADIUS", sf.radius)
		# (where the ship is against either star, as a line: `_way_there`)
		_way_there(s)
	_rule()


## How far a sun's light reaches in its 84 px picture (half sizes), so no box shows.
## Why: docs/why/SystemPanel.md#sun-portrait-fade
const SUN_LIGHT := Vector2(50, 41)
const TWIN_LIGHT := Vector2(44, 41)
## How far past the limb its light is whole before it starts to fade (px).
const LIGHT_HELD := 7.0

## How far either sun of a pair stands off the picture's middle (px).
const TWIN_SUN_DX_A := 46
const TWIN_SUN_DX_B := 50


## A giant's weight as one fraction 1/n, held to 4 through 10 (ruling 20, Jon).
static func mass_line(frac: float, two: bool) -> String:
	var n := clampi(roundi(1.0 / maxf(frac, 0.001)), 4, 10)
	return "1/%d OF ITS STAR%s" % [n, "S" if two else ""]


## Worlds in name order (Jon, Nov 1): a binary's creation order read III, IV, I, V, II, VI.
func _satellites() -> void:
	var v = screen.view
	var L: SystemLayout = v.layout
	if L.bodies.is_empty():
		return
	_rule()
	_eyebrow("SATELLITES · %d" % L.bodies.size())
	for bi: int in L.name_order():
		var bd: SystemLayout.Body = L.bodies[bi]
		var row := HBoxContainer.new()
		row.add_child(_link(bd.name, func() -> void: screen.select_body(bi)))
		row.add_child(_spacer())
		row.add_child(UITheme.body(v.body_kind(bd), UITheme.COLD, UITheme.FS_SMALL))
		_box.add_child(row)
	# the comet, while it is still to come or passing: the way to its page
	var c: CometPath = L.comet
	if c != null and not c.gone(float(v.t)):
		var cr := HBoxContainer.new()
		cr.name = "CometRow"
		cr.add_child(_link(c.name, func() -> void: screen.select_body(SystemLayout.COMET)))
		cr.add_child(_spacer())
		cr.add_child(UITheme.body("COMET", UITheme.COLD, UITheme.FS_SMALL))
		_box.add_child(cr)


## The name of place i's way-there row (`_way_there`).
static func way_name(i: int) -> String:
	return "Way_" + str(i).replace("-", "m")


## An (event's place, beacon) pair that is an open encounter, which gets a GO.
func _open_event(pair: Array) -> bool:
	return pair[1] != null and pair[1].opt >= 0 and _is_open(pair[1].opt)


func _has_open_event(body: int) -> bool:
	return _events().any(func(p: Array) -> bool: return p[0] == body and _open_event(p))


## THE WAY THERE, as facts (Jon, Nov 11, F-C): no FLY HERE, as a second click on the
## place flies; a plain line says where the ship stands to it, or what holds it.
## Why: docs/why/SystemPanel.md#fly-by-click
func _way_there(i: int) -> void:
	var line: Label = null
	if _ship_at(i):
		line = fact_line(_there_word(i))
	elif Router.docked:
		line = _undock_line()
	elif _held():
		line = fact_line("CANNOT UNDOCK", HELD_LINE)
	elif _heading_to(i):
		line = fact_line("ON YOUR WAY")
	if line == null:
		return
	var go := HBoxContainer.new()
	# (named for its place, so a harness can read the right one of two suns'
	# lines: Way_3, Way_m1 star A, Way_m4 star B)
	go.name = way_name(i)
	go.add_child(_spacer())
	go.add_child(line)
	_box.add_child(go)


## The place the list is narrowed to: its picture, its name and kind, its facts,
## and the way there. Where the world pages used to be.
func _place_head(i: int) -> void:
	var v = screen.view
	var L: SystemLayout = v.layout
	var b: SystemLayout.Body = null if i < 0 else L.bodies[i]
	var top := HBoxContainer.new()
	top.add_child(UITheme.body("STAR" if b == null else ("WORLD" if b.world != &"" else String(b.kind).to_upper()), UITheme.COLD, UITheme.FS_SMALL))
	top.add_child(_spacer())
	top.add_child(_link("SHOW ALL ×", func() -> void: screen.panel_back()))
	_box.add_child(top)
	if b != null and b.world != &"":
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(TEXT_W, 84)
		_box.add_child(holder)
		var pv: WorldView = Worlds.view_for(b.world)
		var bv: Node2D = v._views.get(b.index)
		var ringed: bool = bv != null and (bv.get("spec") as Dictionary).get("ring", false)
		pv.set_world(b.world, b.seed, 22.0 if ringed else 34.0)
		# IN 2x2 BLOCKS, as the world is on the map (Jon: "this should be 2x2 yeah?")
		pv.set_cell(2)
		pv.position = Vector2(TEXT_W / 2, 42)
		holder.add_child(pv)
		_portrait = pv
	elif b == null and v.kind in ["ORDINARY", "RED", "BLUE"]:
		# THE STAR'S OWN PICTURE (Jon: "the star should show some info when it's
		# the focus of the right panel"): the sector map's sun, at the panel's size
		var holder2 := Control.new()
		holder2.custom_minimum_size = Vector2(TEXT_W, 84)
		holder2.clip_contents = true
		_box.add_child(holder2)
		var sv: Node2D = SunViewS.new()
		sv.position = Vector2(TEXT_W / 2, 42)
		holder2.add_child(sv)
		sv.call("setup", v.kind, v.node.index, 22.0)
		sv.call("set_fade", 22.0 + LIGHT_HELD, SUN_LIGHT)
		_portrait = sv
	_name(_place_name(i))
	_class(_place_kind(i))
	if b != null:
		for f in v.facts(b):
			var key := String(f[0])
			if key == "TYPE" or key == "BEACONS":
				continue
			# Takes the FAUNA row's place, as an extra row put the way-there line 13 px lower.
			if key == "FAUNA" and b.gm_frac > 0.0 and String(f[1]) == "NONE":
				continue
			_row(f[0], f[1])
			if key == "GRAVITY" and b.gm_frac > 0.0:
				_row("MASS", mass_line(b.gm_frac, L.twin))
	else:
		var sf: Dictionary = SystemViewS.star_facts_of(null, v.kind, -1, v.node.index)
		_row("CLASS", sf.cls)
		_row("SURFACE", sf.temp)
		_row("MASS", sf.mass)
		_row("RADIUS", sf.radius)
	_way_there(i)
	_rule()


## The comet's page (`CometPath`): its picture, name, what it is, and where it is in its pass.
func _comet_head() -> void:
	var c: CometPath = screen.view.layout.comet
	var top := HBoxContainer.new()
	top.add_child(UITheme.body("COMET", UITheme.COLD, UITheme.FS_SMALL))
	top.add_child(_spacer())
	top.add_child(_link("SHOW ALL ×", func() -> void: screen.panel_back()))
	_box.add_child(top)
	if c == null:
		return
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(TEXT_W, 84)
	holder.clip_contents = true
	holder.name = "CometPicture"
	_box.add_child(holder)
	var pv: Node2D = SkyWeatherS.CometPortrait.new()
	pv.position = Vector2(TEXT_W / 2, 42)
	holder.add_child(pv)
	_portrait = pv
	_name(c.name)
	_class(CometPath.KIND)
	_row("ORBIT", "ONE PASS, THEN GONE")
	var row := HBoxContainer.new()
	row.name = "CometNow"
	row.add_child(UITheme.body("NOW", UITheme.COLD, UITheme.FS_SMALL))
	row.add_child(_spacer())
	_comet_now = UITheme.body(c.status(float(screen.view.t)), UITheme.QUOTE, UITheme.FS_SMALL)
	row.add_child(_comet_now)
	_box.add_child(row)
	_rule()


## The comet page's NOW, kept up to the second as the pass goes on.
var _comet_now: Label = null
## THE THREE SPOTS for a comet's reading, in place of GO (`CometCatch`): each a race shown as
## IT and YOU, greyed TOO LATE once it cannot be made. Why: docs/why/SystemPanel.md#comet-spots
var _spot_btns: Array[Button] = []
var _spot_opt := -1
const SPOT_COL: Array[Color] = [UITheme.ICE, UITheme.FLARE, UITheme.BAD]
const SPOT_SHORT: Array[String] = ["FAR", "NEAR", "STAR"]
## What each spot costs, in red on its row (`CometPath.SPOT_HULL`, `SPOT_HEAT`).
const SPOT_COST: Array[String] = ["", "HULL", "HULL HEAT"]
## The room a row keeps after its name for its pips and cost (`SpotArt`), the cost's words aside.
const SPOT_ART_W := 30.0


func _spots(i: int) -> void:
	_spot_btns = []
	_spot_opt = i
	_eyebrow("PICK A SPOT ON ITS PATH", UITheme.HOT)
	for k in 3:
		var b := Button.new()
		b.name = "Spot%d" % k
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(TEXT_W, GO_H)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
		b.add_theme_color_override("font_color", SPOT_COL[k])
		b.add_theme_color_override("font_disabled_color", DIM)
		var kk := k
		b.pressed.connect(func() -> void: screen.comet_catch().go_spot(kk, i))
		b.clip_text = true
		var art := SpotArt.new()
		art.name = "Pay"
		art.cost = SPOT_COST[k]
		art.top = ScienceHaul.spot_ceiling(MapGen.tier(screen.view.node.danger), k)
		b.add_child(art)
		_box.add_child(b)
		_spot_btns.append(b)
	_spot_words()


## Each spot's words this frame: "2 NEAR 2X · HULL   IT 0:13  YOU 0:05", or TOO LATE.
func _spot_words() -> void:
	if _spot_btns.is_empty() or not is_instance_valid(_spot_btns[0]):
		return
	var cc = screen.comet_catch()
	for k in 3:
		var b := _spot_btns[k]
		var head := "%d %s" % [k + 1, SPOT_SHORT[k]]
		var art := b.get_node_or_null(^"Pay") as SpotArt
		if art != null:
			art.visible = false
		if int(cc.waiting) == k or int(cc.going) == k:
			b.text = "%d %s · %s  IT %s" % [k + 1, SPOT_SHORT[k], "WAITING" if int(cc.waiting) == k else "ON YOUR WAY", CometPath.clock(cc.it_in(k))]
			b.disabled = true
			continue
		if cc.too_late(k):
			b.text = "%d %s · TOO LATE" % [k + 1, SPOT_SHORT[k]]
			b.disabled = true
			continue
		var yt: String = "--" if float(cc.you[k]) == INF else CometPath.clock(float(cc.you[k]))
		b.text = "%s%s IT %s YOU %s" % [head, _room_for_art(b, SPOT_COST[k]), CometPath.clock(cc.it_in(k)), yt]
		if art != null:
			var f := b.get_theme_font(&"font")
			art.position = Vector2(8.0 + f.get_string_size(head + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x, 0.0)
			art.size = Vector2(SPOT_ART_W + f.get_string_size(SPOT_COST[k], HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x, b.size.y)
			art.visible = true
		b.disabled = not _can_go() or int(cc.going) >= 0 or int(cc.waiting) >= 0


## Spaces enough after a row's name for its pay and its cost (`SpotArt`) to stand in.
static func _room_for_art(b: Button, cost: String) -> String:
	var f := b.get_theme_font(&"font")
	var sp := maxf(1.0, f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x)
	var w := SPOT_ART_W + f.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x
	return " ".repeat(int(ceilf(w / sp)) + 1)


## A comet spot's pay and cost on its row (Jon, Nov 28, A2): the ceiling in tier pips, what it
## costs in red. Why: docs/why/SystemPanel.md#comet-spots
class SpotArt extends Control:
	var top := 2
	var cost := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var f := (get_parent() as Control).get_theme_font(&"font")
		# (on the button's own baseline, as Button centres its line)
		var base := roundf((size.y - f.get_height(UITheme.FS_SMALL)) * 0.5 + f.get_ascent(UITheme.FS_SMALL))
		MaterialArt.draw_pips(self, Vector2(0, base - float(MaterialArt.PIP_H)), top)
		if cost != "":
			draw_string(f, Vector2(MaterialArt.pips_w() + 5.0, base), cost,
				HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL, UITheme.BAD)


func _process(_d: float) -> void:
	_spot_words()
	if _comet_now != null and is_instance_valid(_comet_now) and screen.view.layout != null and screen.view.layout.comet != null:
		var st: String = screen.view.layout.comet.status(float(screen.view.t))
		if _comet_now.text != st:
			_comet_now.text = st
	if _portrait != null and is_instance_valid(_portrait):
		if _portrait.has_method("set_world"):
			_portrait.call("step", screen.view.t, Vector3(-0.83, -0.31, 0.47))
		else:
			_portrait.call("step", screen.view.t)
	for p in _portraits:
		if is_instance_valid(p):
			p.call("step", screen.view.t)


# ---------------------------------------------------------------- a card
func _card(body: int, bc) -> Control:
	var v = screen.view
	var n: MapGen.MapNode = v.node
	var key: Variant = _key(bc)
	var card := EventCard.new()
	card.hover_cb = func(on: bool) -> void: _on_card_hover(key, body, bc, on)
	var where := _place_name(body)
	if bc == null or bc.dock or bc.core or bc.hellbender:
		# THE ACTIONS ARE CARDS WITH THEIR BUTTON ON THEM. They each had a page
		# of their own holding one sentence and that button.
		var words: Array
		if bc == null:
			words = ["HARVEST THE BEAM", "NEUTRON STAR", "You can take fuel from this beam once. It adds heat and damages your hull.", "HARVESTED" if n.cleared else "HARVEST", UITheme.TRACTOR, n.cleared]
		elif bc.dock:
			# Only at the station (Jon, Oct 18): elsewhere the card says where to go, DOCK greyed.
			var there := _ship_at(body) or Router.docked
			words = ["DOCK", "STATION", "" if there else Router.DOCK_AWAY, "DOCK", UITheme.ICE, not there]
		elif bc.hellbender:
			var alive := Run.hellbender_alive() and Run.hellbender_at == n.index
			words = ["THE HELLBENDER", "CONTACT", "It blocks the rest of this system while it's here." if alive else "", "ENGAGE" if alive else "BROKEN", UITheme.BAD, not alive]
		else:
			words = ["THE CUSTODIAN", "CONTACT", "You have to get past it to reach the core.", "ENGAGE", UITheme.BAD, n.cleared or n.fled]
		var btn := _small(words[3], func() -> void: screen.take_action(bc), words[5])
		if bc != null and bc.dock and btn.disabled:
			btn.tooltip_text = Widgets.tip("DOCK

" + Router.DOCK_AWAY)
		card.build(words[0], UITheme.ICE, btn, _c(words[1], words[4]), where, _ship_at(body), _c(words[2], UITheme.CHILL) if words[2] != "" else "", words[4])
		_cards[key] = card
		return card
	var i: int = bc.opt
	var o: Dictionary = screen.overlay.option_of(bc)
	var st := _state(i)
	var done: bool = st.kind != &"open" and st.kind != &"left"
	var right: Control = _badge(st) if st.kind != &"open" else null
	card.build(String(o.get("title", "")).to_upper(), DIM if done else UITheme.ICE, right, _tags_bb(o), where,
		_ship_at(body) and not done, _card_line(i, st, o), SPENT if done else EncounterDrawer.tag_colour(o))
	card.finished = done
	card.press = func() -> void: screen.open_beacon(body, bc)
	Widgets.wear_pointer(card)
	card.dress()
	_cards[key] = card
	return card


## A card pointed at: its rivals grey and say what taking it would do, and its
## beacon lights on the map.
func _on_card_hover(key: Variant, body: int, bc, on: bool) -> void:
	_doom_rivals(key, on)
	screen.card_hover(body, bc, on)


func _doom_rivals(key: Variant, on: bool) -> void:
	if typeof(key) != TYPE_INT or not _is_open(int(key)):
		return
	for j in _rivals(int(key)):
		var c: EventCard = _cards.get(j)
		if c != null:
			c.set_doomed(on)


## The map pointing at a beacon lights its card the same way.
func light(bc, on: bool) -> void:
	if mode != &"list":
		return
	var key: Variant = _key(bc)
	var c: EventCard = _cards.get(key)
	if c != null:
		c.set_hot(on)
	_doom_rivals(key, on)


# ---------------------------------------------------------------- EVENT
func show_beacon(body: int, bc) -> void:
	if bc == null or bc.dock or bc.core or bc.hellbender:
		# an action's card is its page: the list, narrowed to where it is
		show_body(body)
		return
	open_opt = bc.opt
	_event_page({})


## < and > and the arrow keys: the next encounter round the list.
func step(d: int) -> void:
	var encs := _encounters()
	if encs.is_empty():
		return
	var at := encs.find(open_opt) if mode != &"list" else (-1 if d > 0 else 0)
	screen.open_option(int(encs[posmod(at + d, encs.size())]))


func _event_page(out: Dictionary) -> void:
	_clear()
	mode = &"event"
	var v = screen.view
	var n: MapGen.MapNode = v.node
	var i := open_opt
	var o := OptionTable.by_id(n.options[i])
	var body := _body_of_opt(i)
	var encs := _encounters()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 2)
	top.add_child(_link("< ALL EVENTS", func() -> void: screen.panel_back()))
	top.add_child(_spacer())
	top.add_child(UITheme.body("%d OF %d" % [encs.find(i) + 1, encs.size()], UITheme.COLD, UITheme.FS_SMALL))
	top.add_child(_link("<", func() -> void: step(-1), "Previous event (%s)" % Keys.describe(&"event_prev")))
	top.add_child(_link(">", func() -> void: step(1), "Next event (%s)" % Keys.describe(&"event_next")))
	_box.add_child(top)
	_box.add_child(_rich(_tags_bb(o)))
	_name(String(o.get("title", "")).to_upper(), EncounterDrawer.tag_colour(o).lerp(UITheme.ICE, 0.5))
	_class("%s  ·  %s" % [_place_name(body), _place_kind(body)])
	var st := _state(i)
	if st.kind == &"open" or st.kind == &"left":
		# THE TRIP COMES WITH THE CHOICE, and says so before you make it
		if _ship_at(body):
			_eyebrow("YOU ARE " + _there_word(body), UITheme.FLARE)
		elif not _can_go() and not Router.docked:
			# only why GO can't fly you yet; when it can, GO says so itself
			# (Jon, Nov 5: "You can remove that here too"); docked, the foot says it
			_blurb(_locked_line(body), UITheme.COLD)
		_rule()
		# ONE SENTENCE: the event itself, and its choices, are on LOCAL
		_blurb(EncounterText.first_sentence(String(o.get("body", ""))), UITheme.CHILL)
		_rule()
		_conseq = _rich("")
		_conseq.custom_minimum_size = Vector2(TEXT_W, 11)
		_box.add_child(_conseq)
	else:
		var row := HBoxContainer.new()
		row.add_child(_badge(st))
		_box.add_child(row)
		_box.add_child(_rich(_card_line(i, st, o)))
		_rule()
		_blurb(String(o.get("body", "")), DIM)
	# GO, the page's one action, the foot's full width. No ALL EVENTS beside it:
	# "< ALL EVENTS" up top and a click on the map go back (Jon, Nov 9, stripped-down UI 2).
	var has_go: bool = st.kind == &"open" or st.kind == &"left"
	# (a comet's reading: its spots in place of GO, `_spots`)
	if has_go and body == SystemLayout.COMET:
		_spots(i)
		has_go = false
	if has_go and Router.docked:
		var ul := _undock_line()
		ul.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ul.custom_minimum_size = Vector2(0, 24)
		ul.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_foot.add_child(ul)
	elif has_go:
		var go := _act("GO", func() -> void: screen.go_event(i))
		go.disabled = not (_ship_at(body) or _can_go())
		_dress_go(go, i)


## The line under the choices: "WILL MAKE THE QUEUE UNAVAILABLE", or nothing.
func hover_choice(names: String) -> void:
	if _conseq == null:
		return
	_conseq.text = "" if names == "" else _c("WILL MAKE ", UITheme.WARN) + _c(names, DIM) + _c(" UNAVAILABLE", UITheme.WARN)


# ---------------------------------------------------------------- the card itself
# One event on the list: stripe, title, stamp and tags; its rivals grey when it is pointed at.
class EventCard extends PanelContainer:
	var press: Callable = Callable()
	var hover_cb: Callable = Callable()
	var finished := false
	var doomed := false
	var hot := false
	var stripe_col := UITheme.LINE
	var _stripe: ColorRect
	var _fade: Array[Control] = []
	var _right: Control = null
	var _doom: Label

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func build(title: String, title_c: Color, right: Control, tags_bb: String, where: String,
			here: bool, line_bb: String, stripe: Color) -> void:
		stripe_col = stripe
		var lane := HBoxContainer.new()
		lane.add_theme_constant_override("separation", 0)
		lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(lane)
		_stripe = ColorRect.new()
		_stripe.custom_minimum_size = Vector2(2, 0)
		_stripe.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lane.add_child(_stripe)
		var pad := Widgets.pad(null, 6, 4)
		pad.add_theme_constant_override("margin_left", 7)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lane.add_child(pad)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_child(col)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 4)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(top)
		var t := UITheme.body(title, title_c, UITheme.FS_SMALL)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		top.add_child(t)
		_fade.append(t)
		if right != null:
			_right = right
			top.add_child(right)
		_doom = UITheme.body("WILL BE MADE UNAVAILABLE", UITheme.WARN, UITheme.FS_SMALL)
		_doom.visible = false
		top.add_child(_doom)
		# Tags and place go on one line where they fit, else two: 231 px of 226 widened the panel.
		# Why: docs/why/SystemPanel.md#card-tags
		var mid := HFlowContainer.new()
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid.add_theme_constant_override("h_separation", 4)
		mid.add_theme_constant_override("v_separation", 2)
		col.add_child(mid)
		var tags := _mk_rich(tags_bb)
		tags.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tags.custom_minimum_size = Vector2(0, 0)
		tags.autowrap_mode = TextServer.AUTOWRAP_OFF
		mid.add_child(tags)
		var at := HBoxContainer.new()
		at.name = "Where"
		at.mouse_filter = Control.MOUSE_FILTER_IGNORE
		at.alignment = BoxContainer.ALIGNMENT_END
		at.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.add_child(at)
		if here:
			at.add_child(UITheme.body("YOU · ", UITheme.FLARE, UITheme.FS_SMALL))
		at.add_child(UITheme.body(where, UITheme.COLD, UITheme.FS_SMALL))
		_fade.append(mid)
		# (no line at all when it says nothing: an empty one still takes a row)
		if line_bb != "":
			var line := _mk_rich(line_bb)
			line.custom_minimum_size = Vector2(210, 0)
			col.add_child(line)
			_fade.append(line)
		dress()

	static func _mk_rich(bb: String) -> RichTextLabel:
		var r := RichTextLabel.new()
		r.bbcode_enabled = true
		r.fit_content = true
		r.scroll_active = false
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_theme_font_override("normal_font", UITheme.pixel_font())
		r.add_theme_font_size_override("normal_font_size", UITheme.FS_SMALL)
		r.text = bb
		return r

	func dress() -> void:
		var bg := UITheme.PANEL2
		var edge := UITheme.LINE
		if finished:
			bg = DONE_BG
			edge = DONE_EDGE
		if doomed:
			bg = UITheme.PANEL
			edge = Color("#1a2230")
		elif hot:
			# The one outline, not a lighter fill (C1).
			edge = UITheme.MARK
		var sb := UITheme.flat(bg, edge, 0, 0, 0)
		if hot and not doomed:
			sb.set_border_width_all(UITheme.MARK_PX)
		add_theme_stylebox_override("panel", sb)
		if _stripe != null:
			_stripe.color = SPENT if doomed else stripe_col
		for c in _fade:
			c.modulate.a = 0.4 if doomed else (0.5 if finished else 1.0)
		if _right != null:
			_right.visible = not doomed
		if _doom != null:
			_doom.visible = doomed

	func set_doomed(on: bool) -> void:
		doomed = on
		dress()

	func set_hot(on: bool) -> void:
		hot = on
		dress()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_ENTER:
			set_hot(true)
			if hover_cb.is_valid():
				hover_cb.call(true)
		elif what == NOTIFICATION_MOUSE_EXIT:
			set_hot(false)
			if hover_cb.is_valid():
				hover_cb.call(false)

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if press.is_valid():
			press.call()
			accept_event()
