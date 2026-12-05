extends Node

## The co-op tow, photographed at 2x (Jon, Dec 2): the PARTY screen with a DISABLED partner, the
## map with the wreck and HITCH, the tower's chart with the 2x fuel, the wreck's own chart, and the
## wreck towed into a station at 1/4 hull. Stand-in partners, no second machine.
## Windowed: `render.sh --path tkg --resolution 1920x1080 -- sheet=ReviveShots out=<dir>`.
## Why: docs/why/ReviveTest.md#revive-shots

var _out := ""
const WRECK := 5
const TOWER := 2
## More partners for the PARTY shot: name, manufacturer, weight.
const EXTRA: Array = [
	["OKONKWO", &"korvan", HullData.Weight.LIGHT],
	["NAKATA", &"korvan", HullData.Weight.HEAVY],
	["DIALLO", &"solari", HullData.Weight.LIGHT],
	["BRENNAN", &"probate", HullData.Weight.HEAVY],
]


func _ready() -> void:
	_out = Harness.arg("out", "user://reviveshots")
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
	Net.dive_seed = Run.galaxy_seed
	_party(Run.at)

	# 1. PARTY: REYES is a wreck, among `crew=N` partners (2 to 6)
	var crew := clampi(int(Harness.arg("crew", "2")), 2, EXTRA.size() + 2)
	for i in crew - 2:
		var e: Array = EXTRA[i]
		_partner(10 + i, e[0], e[1], e[2], false, Run.at, 3 + i)
	Sig.party_changed.emit()
	Router.show_party()
	await _secs(0.8)
	_shot("1_party_disabled_partner")
	_party(Run.at)

	# 2. THE MAP: REYES's wreck beside you, and HITCH REYES on the row
	Router.show_system()
	await _secs(1.5)
	var map := Router.current as SystemMapScreen
	if map != null and map.flight != null:
		var p: Vector2 = map.flight.f.p
		Net.spots[WRECK] = {"at": Run.at, "body": -9, "x": p.x + 26.0, "z": p.y + 18.0, "ang": 2.2}
	Sig.party_changed.emit()
	await _secs(1.0)
	_shot("2_map_wreck_hitch")

	# 3. TOWING: the press made, the chart's row and the picked star's fuel at 2x
	Net.hitch(WRECK)
	await _secs(0.3)
	print("  reviveshots: towing %d (Run.towing %d)" % [Net.towing_of(1), Run.towing])
	Router.show_system()
	await _secs(1.0)
	_shot("3a_map_towing")
	Router.show_starchart()
	await _secs(1.2)
	var chart := Router.current as StarchartScreen
	var pick := _a_jump()
	if chart != null and pick >= 0:
		chart._chart.node_picked.emit(pick)
	await _secs(0.8)
	_shot("3b_chart_towing_fuel_x2")

	# 4. THE WRECK'S OWN SIDE: you are the one disabled, MERCER tows you
	Net.unhitch()
	await _secs(0.2)
	_party(Run.at)
	Net.roster.erase(WRECK)
	Run.hp = 0
	Run.disable("Shot to pieces by a Rustjaw Cutter.")
	Net.roster[1].build = ShipBuild.local().to_wire()
	Net.tows = {1: TOWER}
	Sig.party_changed.emit()
	Router.show_game_over()
	await _secs(1.2)
	_shot("4_wreck_own_chart_in_tow")

	# 5. TOWED INTO A STATION: back at 1/4 hull, free, on the station's map
	var st := _a_station()
	Net.tows = {}
	Net.tow_side.repaired(st)
	for id: int in Net.roster:
		Net.roster[id].at = st
	Sig.party_changed.emit()
	await _secs(1.8)
	_shot("5_station_arrival_quarter_hull")
	print("  reviveshots: hull %d/%d at %d (station %d)" % [Run.hp, Run.max_hp(), Run.at, st])
	print("reviveshots: done, %s" % ProjectSettings.globalize_path(_out))
	tree.quit(0)


## You, MERCER flying with you, and REYES's wreck, all at `here`.
func _party(here: int) -> void:
	Net.roster.clear()
	Net.fights.clear()
	Net.spots.clear()
	Net.tows = {}
	Net.roster[1] = {"id": 1, "name": "YOU", "hull": &"", "ready": true, "order": 0,
		"build": ShipBuild.local().to_wire(), "at": here, "kit": PartyKit.local()}
	_partner(TOWER, "MERCER", &"solari", HullData.Weight.HEAVY, false, here, 1)
	_partner(WRECK, "REYES", &"probate", HullData.Weight.MEDIUM, true, here, 2)
	Net.state = NetSession.State.DIVING
	Sig.party_changed.emit()


func _partner(id: int, who: String, mk: StringName, w: int, dead: bool, at: int, order: int) -> void:
	var b := ShipBuild.showroom(DB.hull_for(mk, w))
	b.pilot = who
	for m in YardMounts.kit_for(mk, w, 0):
		b.parts.append(ShipBuild.part_entry(m))
	b.hp = 0 if dead else int(b.max_hp * 0.8)
	b.heat = 0 if dead else int(b.heat_cap * 0.3)
	b.dead = dead
	var kit := PackedInt32Array([24, 45, 180, 5, 4, 0, 0, 2, 1, 0, 1, 1, 1, 2, 0, 2, 2])
	Net.roster[id] = {"id": id, "name": who, "hull": mk, "ready": true, "order": order,
		"build": b.to_wire(), "at": at, "kit": kit}


## A star a jump away that a tow can still pay for.
func _a_jump() -> int:
	for raw in Run.in_range():
		var n: MapGen.MapNode = raw
		if n.sensed and n.index != Run.at and Run.can_jump_to(n, false):
			return n.index
	return -1


func _a_station() -> int:
	for raw in Run.map:
		var n: MapGen.MapNode = raw
		if n.type == MapGen.NodeType.STATION:
			return n.index
	return Run.at


func _secs(t: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(t * 1000.0):
		await RenderingServer.frame_post_draw


func _shot(name: String) -> void:
	var img := get_tree().root.get_texture().get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/%s.png" % [_out, name])
	print("  reviveshots: %s.png %dx%d" % [name, img.get_width(), img.get_height()])
