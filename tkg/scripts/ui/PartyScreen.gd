class_name PartyScreen
extends Control

## Does what the convoy strip cannot: the whole party, scrolling, from existing wire facts.
## Why: docs/why/PartyScreen.md#party-page

## Remembers where it came from, so LEAVE goes back there, not to a fixed screen.
var _back: Callable = Callable()

var _list: VBoxContainer
var _head: Label

## A fixed cell wide enough for the widest hull (a heavy is 237), the ship centred in it.
const CELL_W := 248
const CELL_H := 104
## Between rows. Wider than the panels inside a row, so the party reads as a
## list of ships rather than as one block of chrome.
const ROW_GAP := 8

## Your hold under the party, CREDITS and SCRAP beside it: what you can give (Jon, Dec 1).
## Why: docs/why/PartyScreen.md#giving
var _give_box: HBoxContainer
var _hold: HoldGrid
var _credits: Label
var _scrap: Control
var _scrap_value: Label
var _picker: GivePicker
## The partner the picker is open for, and which purse.
var _pick_to := 0
var _pick_kind := 0
## Each row's panel and ship, by peer id, rebuilt with the rows.
var _panels: Dictionary = {}
var _arts: Dictionary = {}
## The row a drag is over and whether it would take it; 0 is none.
var _lit_id := 0
var _lit_ok := false
## Ships flashing a refusal: peer id -> when it stops (msec). Flashed, never moved.
var _flash: Dictionary = {}
const FLASH_MS := 700
const FLASH_STEP_MS := 90
const FLASH_TINT := Color(1.0, 0.42, 0.36)
const LOST_TINT := Color(0.45, 0.45, 0.52)

var _row_style: StyleBoxFlat
var _ok_style: StyleBoxFlat
var _no_style: StyleBoxFlat


func setup(back: Callable = Callable()) -> void:
	_back = back
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row_style = UITheme.flat(Color(UITheme.PANEL, UITheme.PANEL_A), UITheme.LINE, 0, 12, 12)
	_ok_style = _edged(UITheme.MARK)
	_no_style = _edged(UITheme.BAD)
	_build()
	# Presence is one message, so `party_changed` covers join, leave, jump, damage and vent.
	Sig.party_changed.connect(_refresh)
	Sig.party_fight_changed.connect(func(_at: int) -> void: _refresh())
	Sig.map_changed.connect(_refresh)
	Sig.ship_changed.connect(_refresh_hold)
	Sig.resources_changed.connect(_refresh_hold)
	Sig.party_give_done.connect(_on_give_done)
	set_process(false)
	_refresh()


## The lit edge a row shows while a give is held over it: two pixels, so it reads at 1x.
static func _edged(c: Color) -> StyleBoxFlat:
	var sb := UITheme.flat(Color(UITheme.PANEL, UITheme.PANEL_A), c, 0, 11, 11)
	sb.set_border_width_all(2)
	return sb


func _build() -> void:
	var pad := Widgets.pad(null, 12, 8)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pad)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	pad.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.add_child(UITheme.header("PARTY"))
	_head = UITheme.body("", UITheme.COLD, UITheme.FS_SMALL)
	_head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_head)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	top.add_child(Widgets.button("LEAVE", func() -> void:
		if _back.is_valid():
			_back.call()
		else:
			Router.show_sector()))
	col.add_child(top)
	col.add_child(UITheme.hsep())

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", ROW_GAP)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# A scrolling list has no opinion on how many ships there are.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	col.add_child(scroll)
	col.add_child(_build_give())

	# Its own layer, built per drop: the rows rebuild on every presence and must not eat its click.
	_picker = GivePicker.new()
	_picker.chose.connect(_give_money)
	add_child(_picker)


## The hold, and the two purses beside it, each something to carry onto a ship.
func _build_give() -> Control:
	_give_box = HBoxContainer.new()
	_give_box.add_theme_constant_override("separation", 14)
	_hold = HoldGrid.new()
	_hold.dropped.connect(_on_hold_move)
	_give_box.add_child(_hold)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	_give_box.add_child(side)
	var credits := _figure("CREDITS", PartyGive.Kind.CREDITS)
	_credits = credits.get_child(0).get_node("Value") as Label
	side.add_child(credits)
	_scrap = _figure("SCRAP", PartyGive.Kind.SCRAP)
	_scrap_value = _scrap.get_child(0).get_node("Value") as Label
	side.add_child(_scrap)
	side.add_child(UITheme.body("Drag onto a ship to give.", UITheme.QUOTE, UITheme.FS_SMALL))
	return _give_box


## A purse you can pick up: framed like a hold cell, with the hand cursor a part has.
func _figure(key: String, kind: int) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UITheme.flat(UITheme.VOID, UITheme.LINE, 0, 4, 8))
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.add_child(Widgets.stat(key, ""))
	box.set_drag_forwarding(func(_at: Vector2) -> Variant:
		var d := _lift_money(box, key, kind)
		return null if d.is_empty() else d, Callable(), Callable())
	return box


func _lift_money(box: Control, key: String, kind: int) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	var have := _purse(kind)
	if have <= 0:
		return out
	box.set_drag_preview(Widgets.panel_with(Widgets.stat(key, str(have))))
	Audio.play(&"hold_lift", 0.08)
	out["money"] = kind
	return out


func _purse(kind: int) -> int:
	return Run.credits if kind == PartyGive.Kind.CREDITS else Run.scrap


func _refresh() -> void:
	Widgets.clear(_list)
	_panels.clear()
	_arts.clear()

	if not Net.is_networked():
		_head.text = ""
		_give_box.visible = false
		_list.add_child(UITheme.body(
			"Flying alone. FLY TOGETHER on the title screen opens a party.",
			UITheme.QUOTE, UITheme.FS_SMALL))
		return

	var slots := Net.slots()
	_head.text = "%d SHIPS" % slots.size()
	for slot in slots:
		_list.add_child(_row(slot))
	_refresh_hold()


func _refresh_hold() -> void:
	# Only in a dive with a ship: before launch there is no hold to give from.
	_give_box.visible = Net.is_networked() and Run.hull != null and not Run.map.is_empty()
	if not _give_box.visible:
		return
	_hold.refresh()
	_credits.text = str(Run.credits)
	_scrap.visible = Run.scrap_shown()
	_scrap_value.text = str(Run.scrap)


## Four numbers only: hull, heat, place, fight. What others hold is theirs; wallets stay apart.
## Why: docs/why/PartyScreen.md#party-rows
func _row(slot: Dictionary) -> Control:
	var id := int(slot.id)
	var b: ShipBuild = Net.build_of(id)
	var me := id == Net.local_id()

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	row.add_child(_portrait(id, b))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	var who := String(slot.get("name", "")).to_upper()
	if id == 1:
		who += "  (HOST)"
	if me:
		who += "  (YOU)"
	name_row.add_child(UITheme.body(who, UITheme.ICE, UITheme.FS_BODY))
	name_row.add_child(_marks(id, b))
	col.add_child(name_row)

	if b == null:
		# Said out loud, not drawn as an empty hull with full gauges, which would be a lie.
		col.add_child(UITheme.body("Still choosing a chassis.",
			UITheme.QUOTE, UITheme.FS_SMALL))
		return _panel(id, row)

	col.add_child(UITheme.body("%s · %s" % [
		DB.manufacturer_name(b.hull.manufacturer).to_upper(),
		HullData.weight_name(b.hull.weight).to_upper()],
		DB.manufacturer_colour(b.hull.manufacturer), UITheme.FS_SMALL))

	col.add_child(_gauge("HULL", BoxGauge.Mode.HULL, b.max_hp, b.hp,
		"%d/%d" % [b.hp, b.max_hp]))
	# Heat as a fraction too, as a count means nothing without the cap it is measured against.
	col.add_child(_gauge("HEAT", BoxGauge.Mode.HEAT, b.heat_cap, b.heat,
		"%d/%d" % [b.heat, b.heat_cap]))
	col.add_child(UITheme.body(_where(id), UITheme.COLD, UITheme.FS_SMALL))

	return _panel(id, row)


## The row's panel is where a give is dropped; everything inside passes the drop up to it.
func _panel(id: int, row: Control) -> Control:
	var p := Widgets.panel_with(Widgets.pad(row))
	_pass_drops(p)
	p.set_drag_forwarding(Callable(), _can_drop.bind(id), _drop.bind(id))
	p.mouse_exited.connect(func() -> void:
		if _lit_id == id:
			_light(0, false))
	_panels[id] = p
	_style(id)
	return p


## A Control that STOPs ends a drop's walk up to the panel; text and boxes only need to pass.
static func _pass_drops(n: Node) -> void:
	for c in n.get_children():
		var ctl := c as Control
		if ctl != null and ctl.mouse_filter == Control.MOUSE_FILTER_STOP:
			ctl.mouse_filter = Control.MOUSE_FILTER_PASS
		_pass_drops(c)


## `follow_peer` for a partner, nothing for yourself: peer id zero already means local.
func _portrait(id: int, b: ShipBuild) -> Control:
	var box := Control.new()
	box.clip_contents = true
	# A ship nobody has picked reserves nothing, or the row keeps a full height for no hull.
	if b == null:
		return box
	box.custom_minimum_size = Vector2(CELL_W, CELL_H)
	var art := ShipView.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if id != Net.local_id():
		art.follow_peer(id)
	art.bob(1, 0.19)
	art.modulate = LOST_TINT if b.dead else Color.WHITE
	box.add_child(art)
	_arts[id] = art
	return box


## LOST, IN A FIGHT, and for a partner WITH YOU or NOT HERE: what decides what you can do next.
func _marks(id: int, b: ShipBuild) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	if b != null and b.dead:
		row.add_child(Widgets.chip("LOST", UITheme.LEAVE))
		return row
	var at := Net.where_is(id)
	var f := Net.fight_at(at) if at >= 0 else null
	if f != null and not f.over and f.crew.has(id):
		row.add_child(Widgets.chip("IN A FIGHT", UITheme.FLARE))
	elif at >= 0 and at == Run.at and id != Net.local_id():
		# Same system as you, which is what decides whether you can join their
		# fight and whether your signatures sum. See coop-design.md §6.
		row.add_child(Widgets.chip("WITH YOU", UITheme.GOOD))
	elif b != null and id != Net.local_id() and Net.state == NetSession.State.DIVING:
		# And whether you can give them anything: same system only (Jon, Dec 1).
		row.add_child(Widgets.chip("NOT HERE", UITheme.COLD))
	return row


# --- giving ---------------------------------------------------------------

## Why this row will not take `data`, "" when it will. Asked while the thing is still in your hand.
func _refusal(id: int, data: Variant) -> String:
	if typeof(data) != TYPE_DICTIONARY:
		return PartyGive.CANT
	var d: Dictionary = data
	if d.has("module"):
		var m := d.module as HoldItem
		if m == null or m is CreditChit or StringName(d.get("origin", &"")) != &"cargo":
			return PartyGive.CANT
	elif not d.has("money"):
		return PartyGive.CANT
	var why := Net.give_rule(Net.local_id(), id)
	if why == "" and d.has("money") and _purse(int(d.money)) <= 0:
		why = PartyGive.NOT_ENOUGH
	return why


func _can_drop(_at: Vector2, data: Variant, id: int) -> bool:
	if id == Net.local_id():
		_light(0, false)
		return false
	var ok := _refusal(id, data) == ""
	_light(id, ok)
	return ok


func _drop(at: Vector2, data: Variant, id: int) -> void:
	_light(0, false)
	if _refusal(id, data) != "":
		return
	var d: Dictionary = data
	if d.has("money"):
		_pick_to = id
		_pick_kind = int(d.money)
		var p: Control = _panels.get(id, null)
		var spot := at + (p.global_position - _picker.global_position if p != null else Vector2.ZERO)
		_picker.open(spot, "CREDITS" if _pick_kind == PartyGive.Kind.CREDITS else "SCRAP",
			_purse(_pick_kind), Net.name_of(id))
		return
	var why := Net.give(id, PartyGive.Kind.PART, d.module as HoldItem)
	if why != "":
		_flash_ship(id)


func _give_money(amount: int) -> void:
	var why := Net.give(_pick_to, _pick_kind, null, amount)
	if why != "":
		_flash_ship(_pick_to)


## The answer to a give this ship sent: a refusal flashes their ship, and the thing is back here.
func _on_give_done(to: int, why: String) -> void:
	if why == "":
		Audio.play(&"hold_stow", 0.06)
	else:
		_flash_ship(to)
	_refresh_hold()


func _flash_ship(id: int) -> void:
	_flash[id] = Time.get_ticks_msec() + FLASH_MS
	set_process(true)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for id: int in _flash.keys():
		var on := now < int(_flash[id])
		if not on:
			_flash.erase(id)
		var art: Control = _arts.get(id, null)
		if art == null or not is_instance_valid(art):
			continue
		var b := Net.build_of(id)
		var rest := LOST_TINT if b != null and b.dead else Color.WHITE
		art.modulate = FLASH_TINT if on and now % (FLASH_STEP_MS * 2) < FLASH_STEP_MS else rest
	if _flash.is_empty():
		set_process(false)


func _light(id: int, ok: bool) -> void:
	if id == _lit_id and ok == _lit_ok:
		return
	var was := _lit_id
	_lit_id = id
	_lit_ok = ok
	_style(was)
	_style(id)


func _style(id: int) -> void:
	var p: PanelContainer = _panels.get(id, null)
	if p == null or not is_instance_valid(p):
		return
	var sb := _row_style
	if id != 0 and id == _lit_id:
		sb = _ok_style if _lit_ok else _no_style
	p.add_theme_stylebox_override("panel", sb)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_light(0, false)


## Moving a part within your own hold, as at the station: a refused move costs nothing.
func _on_hold_move(payload: Dictionary, at: Vector2i) -> void:
	var m: HoldItem = payload.get("module")
	if m == null or not Run.cargo.has(m):
		return
	var was := m.hold_at
	Run.take_from_hold(m)
	if not Run.place_in_hold(m, at) and was.x >= 0:
		Run.place_in_hold(m, was)
	_refresh_hold()


## A name, not an index; -1 from `where_is` is a real answer, not an error.
func _where(id: int) -> String:
	var at := Net.where_is(id)
	if at < 0 or at >= Run.map.size():
		return "Not under way yet."
	var n: MapGen.MapNode = Run.map[at]
	return "%s · layer %d · danger %d" % [MapGen.star_name(n), n.layer, n.danger]


func _gauge(label: String, mode: BoxGauge.Mode, cap: int, value: int,
		text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var key := UITheme.body(label, UITheme.COLD, UITheme.FS_SMALL)
	key.custom_minimum_size = Vector2(34, 0)
	row.add_child(key)
	var g := BoxGauge.new()
	g.setup(mode, cap, value)
	row.add_child(g)
	row.add_child(UITheme.body(text, UITheme.CHILL, UITheme.FS_SMALL))
	return row
