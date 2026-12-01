extends Node

## The PARTY screen's giving, photographed at 2x (Jon, Dec 1): at rest, a part held over a ship
## that takes it and over each that will not, the amount picker, and a full hold's flash.
## Windowed: `render.sh --path tkg --resolution 1920x1080 -- sheet=TradeShots out=<dir>`.
## Why: docs/why/TradeTest.md#trade-shots

var _out := ""
var _screen: PartyScreen
## Peer ids on the fake roster: with you, in another system, in a fight here, lost here.
const WITH := 2
const AWAY := 3
const FIGHT := 4
const LOST := 5


func _ready() -> void:
	_out = Harness.arg("out", "user://tradeshots")
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	DirAccess.make_dir_recursive_absolute(_out)
	await tree.process_frame
	Hints.reset()
	for id in Hints.ORDER:
		Hints.mark_seen(id)
	Rng.forced = 4242
	Run.start_new_run(&"korvan", int(HullData.Weight.MEDIUM))
	_stock()
	_fake_party()
	Router.show_party()
	_screen = Router.current as PartyScreen
	await _secs(1.0)
	_shot("1_rest")

	var part: HoldItem = Run.cargo[0]
	await _hold_over(WITH, {module = part, origin = &"cargo"}, part)
	_shot("2_part_over_partner_takes_it")
	await _hold_over(AWAY, {module = part, origin = &"cargo"}, part)
	_shot("3_part_over_not_here")
	await _hold_over(FIGHT, {module = part, origin = &"cargo"}, part)
	_shot("4_part_over_in_a_fight")
	await _hold_over(LOST, {module = part, origin = &"cargo"}, part)
	_shot("5_part_over_lost")
	await _let_go()

	await _scroll_to(WITH)
	_screen._drop(_centre_in(WITH), {money = PartyGive.Kind.CREDITS}, WITH)
	await _secs(0.3)
	_shot("6_credits_picker")
	_screen._picker.close()
	_screen._drop(_centre_in(WITH), {money = PartyGive.Kind.SCRAP}, WITH)
	await _secs(0.3)
	_shot("7_scrap_picker_12_left")
	_screen._picker.close()

	# What a HOLD FULL answer does: their ship flashes, the part is back in yours.
	await _scroll_to(WITH)
	_screen._on_give_done(WITH, PartyGive.FULL)
	await _flash_on()
	_shot("8_full_hold_flash")
	print("tradeshots: done, %s" % ProjectSettings.globalize_path(_out))
	tree.quit(0)


## A hold with parts and crates in it, credits, and some scrap so SCRAP shows.
func _stock() -> void:
	var ids := DB.modules.keys()
	ids.sort()
	var n := 0
	for id: StringName in ids:
		var m := (DB.modules[id] as ModuleData).duplicate(true) as ModuleData
		if m.manufacturer == &"korvan" and Run.place_in_hold(m):
			n += 1
		if n >= 3:
			break
	Run.place_in_hold(MaterialData.by_id(&"coil_stock"))
	Run.place_in_hold(MaterialData.by_id(&"deck_plate"))
	Run.credits = 340
	Run.add_scrap(12)


func _fake_party() -> void:
	var ct: GDScript = load("res://scripts/sim/ConvoyTest.gd")
	ct.fake_party(4)
	var here := Run.at
	var away := here
	for raw in Run.map:
		var n: MapGen.MapNode = raw
		if n.index != here:
			away = n.index
			break
	Net.roster[1].build = ShipBuild.local().to_wire()
	Net.roster[1].name = "YOU"
	for id in [WITH, AWAY, FIGHT, LOST]:
		var b := ShipBuild.from_wire(Net.roster[id].build)
		b.hp = b.max_hp
		b.heat = int(b.heat_cap * 0.3)
		b.dead = id == LOST
		Net.roster[id].build = b.to_wire()
	Net.roster[AWAY].at = away
	var foe := PackedStringArray([String(DB.enemies.keys()[0])])
	Net.fights[here] = SharedFight.open(here, foe, PackedInt32Array([60]), PackedInt32Array([0]),
		PackedInt32Array([60]), FIGHT, -1, 2)
	Net.state = NetSession.State.DIVING
	Sig.party_changed.emit()


## A real drag held over one row, and the row's own drop check, which lights its edge.
func _hold_over(id: int, data: Dictionary, part: HoldItem) -> void:
	await _scroll_to(id)
	var p: Control = _screen._panels.get(id, null)
	if p == null:
		print("  [tradeshots] no row for %d" % id)
		return
	if not get_viewport().gui_is_dragging():
		var ghost := ItemIcon.make(part, &"cargo")
		ghost.custom_minimum_size = ModuleIcon.footprint_box(part)
		_screen._hold.force_drag(data, ghost)
		# lifted, as the icon's own drag hides it
		for c in _screen._hold.get_children():
			if c is ItemIcon and (c as ItemIcon).held_item() == part:
				(c as Control).visible = false
	_move(p.get_global_rect().get_center())
	# The viewport asks the row itself only for a mouse it saw enter the window, which a
	# hidden desktop's never does: so the row is asked here, with the same drag data.
	_screen._can_drop(p.size * 0.5, data, id)
	await _secs(0.25)


func _let_go() -> void:
	_move(Vector2(4, 4))
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(4, 4)
	_screen.get_viewport().push_input(up, true)
	await _secs(0.2)
	_screen._hold.refresh()


func _move(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	_screen.get_viewport().push_input(ev, true)


func _scroll_to(id: int) -> void:
	var p: Control = _screen._panels.get(id, null)
	var scroll := _scroll_of(p) if p != null else null
	if scroll != null:
		scroll.ensure_control_visible(p)
	await _secs(0.2)


func _centre_in(id: int) -> Vector2:
	var p: Control = _screen._panels.get(id, null)
	return p.size * 0.5 if p != null else Vector2.ZERO


func _scroll_of(c: Node) -> ScrollContainer:
	var n := c.get_parent()
	while n != null and not n is ScrollContainer:
		n = n.get_parent()
	return n as ScrollContainer


func _flash_on() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		await RenderingServer.frame_post_draw
		var art: Control = _screen._arts.get(WITH, null)
		if art != null and art.modulate == PartyScreen.FLASH_TINT:
			return


func _secs(t: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(t * 1000.0):
		await RenderingServer.frame_post_draw


func _shot(name: String) -> void:
	var img := get_tree().root.get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
	print("  tradeshots: %s.png %dx%d" % [name, img.get_width(), img.get_height()])
