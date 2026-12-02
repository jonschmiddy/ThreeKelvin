class_name PartyScreen
extends Control

## The whole party at once: your ship and hold down the left, one card per partner filling
## the rest, sized by what matters now (Jon, Dec 2, "1A + HOLD"). Nothing scrolls.
## Why: docs/why/PartyScreen.md#party-page

## Remembers where it came from, so LEAVE goes back there, not to a fixed screen.
var _back: Callable = Callable()

## Card size follows what you can do with them: here or fighting big, away smaller, lost least.
## Why: docs/why/PartyScreen.md#card-weights
const WEIGHT_HERE := 3.0
const WEIGHT_AWAY := 1.5
const WEIGHT_LOST := 0.6
const GAP := 6.0
## The strip lost ships share along the bottom: a name and a small ship.
const LOST_H := 64.0
## Your column: a 6 x 6 hold at 40 px a cell, and its frame.
const COLUMN_W := 256

## Your hold, CREDITS and SCRAP: what you can give (Jon, Dec 1).
## Why: docs/why/PartyScreen.md#giving
var _area: Control
var _alone: Label
var _hold: HoldGrid
var _credits: Label
var _scrap: Control
var _scrap_value: Label
var _me_name: Label
var _me_line: Label
var _me_box: Control
var _me_art: ShipView
var _me_nat := Vector2.ZERO
var _me_facts: Control
var _fitted: HFlowContainer
var _picker: GivePicker
var _pick_to := 0
var _pick_kind := 0
## One card per partner, by peer id: made when they join, freed when they leave, else reused.
var _cards: Dictionary = {}


func setup(back: Callable = Callable()) -> void:
	_back = back
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	# Presence is one message, so `party_changed` covers join, leave, jump, damage and vent.
	Sig.party_changed.connect(_refresh)
	Sig.party_fight_changed.connect(func(_at: int) -> void: _refresh())
	Sig.map_changed.connect(_refresh)
	Sig.ship_changed.connect(_refresh_hold)
	Sig.resources_changed.connect(_refresh_hold)
	Sig.party_give_done.connect(_on_give_done)
	_refresh()


func _build() -> void:
	var pad := Widgets.pad(null, 8, 6)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(GAP))
	pad.add_child(row)
	row.add_child(_build_mine())
	_area = Control.new()
	_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_area.mouse_filter = Control.MOUSE_FILTER_PASS
	_area.resized.connect(_layout_cards)
	row.add_child(_area)
	_alone = UITheme.body("", UITheme.QUOTE, UITheme.FS_SMALL)
	_area.add_child(_alone)
	# Its own layer, built per drop: a card redrawn under it must not eat its click.
	_picker = GivePicker.new()
	_picker.chose.connect(_give_money)
	add_child(_picker)


## Your column: name, hold, purses, your ship filling what is left, your gauges, LEAVE.
func _build_mine() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	_me_name = UITheme.body("", UITheme.ICE, UITheme.FS_SMALL)
	col.add_child(_me_name)
	_me_line = UITheme.body("", UITheme.COLD, UITheme.FS_SMALL)
	col.add_child(_me_line)
	_hold = HoldGrid.new()
	_hold.dropped.connect(_on_hold_move)
	_hold.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_hold)
	var purses := HBoxContainer.new()
	purses.add_theme_constant_override("separation", 6)
	var credits := _figure("CREDITS", PartyGive.Kind.CREDITS)
	_credits = credits.get_child(0).get_node("Value") as Label
	purses.add_child(credits)
	_scrap = _figure("SCRAP", PartyGive.Kind.SCRAP)
	_scrap_value = _scrap.get_child(0).get_node("Value") as Label
	purses.add_child(_scrap)
	col.add_child(purses)
	col.add_child(UITheme.body("Drag onto a ship to give.", UITheme.QUOTE, UITheme.FS_SMALL))
	# What you fly, small: it fills the column a small hold leaves, as the cards fill theirs.
	_fitted = HFlowContainer.new()
	_fitted.add_theme_constant_override("h_separation", 4)
	_fitted.add_theme_constant_override("v_separation", 4)
	_fitted.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_fitted)
	# Your ship takes whatever height the hold leaves, so a small hold leaves no gap.
	_me_box = Control.new()
	_me_box.clip_contents = true
	_me_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_me_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_me_art = ShipView.new()
	_me_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_me_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_me_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_me_art.bob(1, 0.19)
	_me_box.add_child(_me_art)
	_me_box.resized.connect(_fit_me)
	col.add_child(_me_box)
	_me_facts = Control.new()
	_me_facts.custom_minimum_size = Vector2(COLUMN_W - 16, PartyCard.LINE_H * 3.0)
	_me_facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_me_facts.draw.connect(func() -> void:
		if Run.hull != null:
			PartyCard.draw_facts(_me_facts, UITheme.pixel_font(), Vector2.ZERO, _me_facts.size.x,
				Run.hp, Run.max_hp(), Run.heat, Run.heat_cap(), Run.fuel, Run.fuel_cap(), -1))
	col.add_child(_me_facts)
	col.add_child(Widgets.button("LEAVE", func() -> void:
		if _back.is_valid():
			_back.call()
		else:
			Router.show_sector()))
	var panel := Widgets.panel_with(Widgets.pad(col, 8, 8))
	panel.custom_minimum_size = Vector2(COLUMN_W, 0)
	return panel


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


# --- the party ---------------------------------------------------------------

func _refresh() -> void:
	var partners: Array[int] = []
	if Net.is_networked():
		for s: Dictionary in Net.partners():
			if Net.build_of(int(s.id)) != null:
				partners.append(int(s.id))
	_alone.visible = partners.is_empty()
	_alone.text = "Nobody else has a ship yet." if Net.is_networked() \
		else "Flying alone. FLY TOGETHER on the title screen opens a party."
	for id: int in _cards.keys():
		if not partners.has(id):
			(_cards[id] as Node).queue_free()
			_cards.erase(id)
	for id in partners:
		if not _cards.has(id):
			var c := PartyCard.new()
			_area.add_child(c)
			c.setup(id, _can_drop, _drop)
			_cards[id] = c
		else:
			(_cards[id] as PartyCard).refresh()
	_layout_cards()
	_refresh_hold()


## Partners in the order they are laid out: the ones you can give to first, the lost last.
func _order() -> Array[int]:
	var keyed: Array = []
	var i := 0
	for s: Dictionary in Net.partners():
		var id := int(s.id)
		if _cards.has(id):
			keyed.append([-weight_of(PartyCard.state_of(id)), i, id])
			i += 1
	keyed.sort()
	var out: Array[int] = []
	for k: Array in keyed:
		out.append(int(k[2]))
	return out


static func weight_of(st: StringName) -> float:
	match st:
		&"here", &"fight":
			return WEIGHT_HERE
		&"away":
			return WEIGHT_AWAY
	return WEIGHT_LOST


func _layout_cards() -> void:
	var ids := _order()
	var weights: Array[float] = []
	for id in ids:
		weights.append(weight_of(PartyCard.state_of(id)))
	var rects := card_rects(Rect2(Vector2.ZERO, _area.size), weights)
	for i in ids.size():
		var c: PartyCard = _cards[ids[i]]
		c.position = rects[i].position
		c.size = rects[i].size


## Lost ships share a strip along the bottom, the rest split what is left by weight.
## `weights` in layout order, lost last. Public and static for `-- sheet=PartyLayoutTest`.
static func card_rects(area: Rect2, weights: Array[float]) -> Array[Rect2]:
	var live: Array[float] = []
	var lost := 0
	for w in weights:
		if w <= WEIGHT_LOST:
			lost += 1
		else:
			live.append(w)
	if lost == 0 or live.is_empty():
		return tiles(area, weights)
	var top := Rect2(area.position, Vector2(area.size.x, area.size.y - LOST_H - GAP))
	var out := tiles(top, live)
	var w := (area.size.x - GAP * (lost - 1)) / lost
	for i in lost:
		out.append(Rect2(Vector2(area.position.x + i * (w + GAP), area.end.y - LOST_H), Vector2(w, LOST_H)))
	return out


## The area split among cards by weight, each split along the longer side, so they fill it.
## Public and static for `-- sheet=PartyLayoutTest`.
## Why: docs/why/PartyScreen.md#card-weights
static func tiles(area: Rect2, weights: Array[float]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if weights.is_empty():
		return out
	if weights.size() == 1:
		out.append(area)
		return out
	var total := 0.0
	for w in weights:
		total += w
	var acc := 0.0
	var cut := 1
	for i in weights.size() - 1:
		acc += weights[i]
		cut = i + 1
		if acc >= total * 0.5:
			break
	var first: Array[float] = weights.slice(0, cut)
	var rest: Array[float] = weights.slice(cut)
	var f := 0.0
	for w in first:
		f += w
	f /= total
	var a: Rect2
	var b: Rect2
	if area.size.x >= area.size.y:
		var m := roundf(area.size.x * f)
		a = Rect2(area.position, Vector2(m - GAP * 0.5, area.size.y))
		b = Rect2(area.position + Vector2(m + GAP * 0.5, 0), Vector2(area.size.x - m - GAP * 0.5, area.size.y))
	else:
		var m := roundf(area.size.y * f)
		a = Rect2(area.position, Vector2(area.size.x, m - GAP * 0.5))
		b = Rect2(area.position + Vector2(0, m + GAP * 0.5), Vector2(area.size.x, area.size.y - m - GAP * 0.5))
	out.append_array(tiles(a.abs(), first))
	out.append_array(tiles(b.abs(), rest))
	return out


func _refresh_hold() -> void:
	var live := Run.hull != null and not Run.map.is_empty()
	_hold.visible = live
	if not live:
		return
	_hold.refresh()
	_credits.text = str(Run.credits)
	_scrap.visible = Run.scrap_shown()
	_scrap_value.text = str(Run.scrap)
	_me_name.text = "YOU"
	_me_line.text = "%s · %s · %s" % [DB.short_name(DB.manufacturer_name(Run.hull.manufacturer)).to_upper(),
		Run.hull.name.to_upper(), Run.hull.tier_letter()]
	_me_facts.queue_redraw()
	_fill_fitted()
	_fit_me()


func _fill_fitted() -> void:
	Widgets.clear(_fitted)
	for m in Run.installed:
		var tex := DB.module_sprite(m.id)
		if tex == null:
			continue
		var t := TextureRect.new()
		t.texture = tex
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fitted.add_child(t)


func _fit_me() -> void:
	if Run.hull == null or _me_box.size == Vector2.ZERO:
		return
	if _me_nat == Vector2.ZERO:
		_me_art.use_half(false)
		_me_art.zoom(1)
		_me_nat = Vector2(_me_art.ink_rect().size)
	var k := maxf(PartyCard.ship_scale(_me_nat, _me_box.size), 0.5)
	if k != _me_art.art_scale():
		_me_art.use_half(k < 1.0)
		_me_art.zoom(maxi(1, int(k)))


# --- giving ---------------------------------------------------------------

## Why this card will not take `data`, "" when it will. Asked while the thing is still in your hand.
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
	var ok := _refusal(id, data) == ""
	var gift := Vector2i.ZERO
	if typeof(data) == TYPE_DICTIONARY and (data as Dictionary).get("module") is HoldItem:
		gift = ((data as Dictionary).module as HoldItem).footprint()
	var c: PartyCard = _cards.get(id, null)
	if c != null:
		c.set_lit(1 if ok else -1, gift)
	return ok


func _drop(at: Vector2, data: Variant, id: int) -> void:
	var c: PartyCard = _cards.get(id, null)
	if c != null:
		c.set_lit(0)
	if _refusal(id, data) != "":
		return
	var d: Dictionary = data
	if d.has("money"):
		_pick_to = id
		_pick_kind = int(d.money)
		var spot := at + (c.global_position - _picker.global_position if c != null else Vector2.ZERO)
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
	var c: PartyCard = _cards.get(id, null)
	if c != null:
		c.flash()


## The card for a partner, or null. For the shot and test sheets.
func card_of(id: int) -> PartyCard:
	return _cards.get(id, null)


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
