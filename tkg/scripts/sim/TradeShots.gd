extends Node

## The PARTY screen's six panels, photographed at 2x (Jon, Dec 2): 1, 2, 5 and 6 partners,
## a part held over a partner who can take it and one who cannot, the picker, a full hold's flash,
## and holds from 4 x 2 to 6 x 6. Windowed: `render.sh --path tkg -- sheet=TradeShots out=<dir>`.
## Why: docs/why/TradeTest.md#trade-shots

var _out := ""
var _screen: PartyScreen
## name, manufacturer, weight, state (here / fight / away / lost), hull share, heat share, hold
const CREW: Array = [
	["MERCER", &"solari", HullData.Weight.HEAVY, &"here", 1.0, 0.27, Vector2i(5, 3)],
	["VELA", &"probate", HullData.Weight.LIGHT, &"away", 0.9, 0.2, Vector2i(4, 2)],
	["OKONKWO", &"korvan", HullData.Weight.LIGHT, &"fight", 0.6, 0.5, Vector2i(4, 2)],
	["REYES", &"probate", HullData.Weight.MEDIUM, &"lost", 0.0, 0.0, Vector2i(5, 4)],
	["NAKATA", &"korvan", HullData.Weight.HEAVY, &"here", 0.8, 0.1, Vector2i(6, 4)],
	["DIALLO", &"solari", HullData.Weight.LIGHT, &"away", 0.5, 0.6, Vector2i(4, 2)],
	["BRENNAN", &"probate", HullData.Weight.HEAVY, &"here", 0.95, 0.3, Vector2i(6, 6)],
]
const SETS := {1: [0], 2: [0, 1], 5: [0, 1, 2, 3, 4], 6: [0, 1, 2, 3, 4, 6]}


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
	_own_hold(Vector2i(5, 3))
	for n in [1, 2, 5, 6]:
		await _show(n)
		_shot("party_%d" % n)
		if n == 5:
			await _held_over(2)
			_shot("party_5_part_over_mercer")
			await _held_over(3)
			_shot("party_5_part_over_vela_not_here")
			_screen.card_of(3).set_lit(0)
			_screen._drop(Vector2(60, 60), {money = PartyGive.Kind.CREDITS}, 2)
			await _secs(0.3)
			_shot("party_5_credits_picker")
			_screen._picker.close()
			_screen._on_give_done(2, PartyGive.FULL)
			await _flash_on(2)
			_shot("party_5_full_hold_flash")
	# Your own hold at its largest, a Probate 6 x 6, with six partners
	Run.start_new_run(&"probate", int(HullData.Weight.HEAVY))
	_own_hold(Vector2i(6, 6))
	await _show(6)
	_shot("party_6_own_probate_6x6")
	# and at its smallest, 4 x 2
	Run.start_new_run(&"korvan", int(HullData.Weight.LIGHT))
	_own_hold(Vector2i(4, 2))
	await _show(2)
	_shot("party_2_own_4x2")
	# the star chart, for its plates' see-through beside the party's (Jon, Dec 3)
	Net.state = NetSession.State.OFFLINE
	Router.show_starchart()
	await _secs(1.0)
	_shot("starchart")
	print("tradeshots: done, %s" % ProjectSettings.globalize_path(_out))
	tree.quit(0)


func _show(n: int) -> void:
	_party(n)
	Router.show_party()
	_screen = Router.current as PartyScreen
	await _secs(0.8)


## A hold of this shape (sizes are not settled, Dec 2), with parts and crates in it.
func _own_hold(g: Vector2i) -> void:
	Run.hull.hold_grid = g
	Run.cargo.clear()
	var ids := DB.modules.keys()
	ids.sort()
	var n := 0
	for id: StringName in ids:
		var m := (DB.modules[id] as ModuleData).duplicate(true) as ModuleData
		if m.manufacturer == Run.hull.manufacturer and Run.place_in_hold(m):
			n += 1
		if n >= 2:
			break
	Run.place_in_hold(MaterialData.by_id(&"coil_stock"))
	Run.place_in_hold(MaterialData.by_id(&"deck_plate"))
	Run.credits = 340
	if Run.scrap_total() == 0:
		Run.add_scrap(12)


## A party of `n` partners (peer ids 2 and up) around this ship, in the dive.
func _party(n: int) -> void:
	Net.roster.clear()
	Net.fights.clear()
	var here := Run.at
	var away := here
	for raw in Run.map:
		if (raw as MapGen.MapNode).index != here:
			away = (raw as MapGen.MapNode).index
			break
	Net.roster[1] = {"id": 1, "name": "YOU", "hull": &"", "ready": true, "order": 0,
		"build": ShipBuild.local().to_wire(), "at": here, "kit": PartyKit.local()}
	for i: int in SETS[n]:
		var c: Array = CREW[i]
		var id := 2 + i
		var b := ShipBuild.showroom(DB.hull_for(c[1], c[2]))
		b.pilot = c[0]
		# the weapons that chassis launches with, on their mounts
		for m in YardMounts.kit_for(c[1], c[2], 0):
			b.parts.append(ShipBuild.part_entry(m))
		b.hp = int(b.max_hp * float(c[4]))
		b.heat = int(b.heat_cap * float(c[5]))
		b.dead = c[3] == &"lost"
		Net.roster[id] = {"id": id, "name": c[0], "hull": c[1], "ready": true, "order": 1 + i,
			"build": b.to_wire(), "at": away if c[3] == &"away" else here, "kit": _kit(c[6], i)}
		if c[3] == &"fight":
			var foe := PackedStringArray([String(DB.enemies.keys()[0])])
			Net.fights[here] = SharedFight.open(here, foe, PackedInt32Array([60]), PackedInt32Array([0]),
				PackedInt32Array([60]), id, -1, 2)
	Net.state = NetSession.State.DIVING
	Sig.party_changed.emit()


## A partner's fuel, credits and a hold part full, as `PartyKit.local` would pack it.
static func _kit(g: Vector2i, seed_i: int) -> PackedInt32Array:
	var k := PackedInt32Array([20 + 3 * seed_i, 45, 60 + 50 * seed_i, g.x, g.y])
	k.append_array([0, 0, 2, 1])
	k.append_array([0, 1, 1, 1])
	if g.x >= 5:
		k.append_array([2, 0, 2, 2])
	if g.y >= 4:
		k.append_array([0, 2, 2, 2])
	return k


## A part held over one card, its own drop check lighting it (a hidden desktop's viewport
## never asks a control under a mouse it did not see enter).
func _held_over(id: int) -> void:
	var part: HoldItem = Run.cargo[0]
	var c := _screen.card_of(id)
	if c == null:
		print("  [tradeshots] no card for %d" % id)
		return
	for other: int in [2, 3]:
		if _screen.card_of(other) != null:
			_screen.card_of(other).set_lit(0)
	_screen._can_drop(c.size * 0.5, {module = part, origin = &"cargo"}, id)
	await _secs(0.25)


func _flash_on(id: int) -> void:
	_screen.card_of(id).set_lit(0)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		await RenderingServer.frame_post_draw
		var c := _screen.card_of(id)
		if c != null and c._art.modulate == PartyCard.FLASH_TINT:
			return


func _secs(t: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(t * 1000.0):
		await RenderingServer.frame_post_draw


func _shot(name: String) -> void:
	var img := get_tree().root.get_texture().get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/%s.png" % [_out, name])
	print("  tradeshots: %s.png %dx%d" % [name, img.get_width(), img.get_height()])
