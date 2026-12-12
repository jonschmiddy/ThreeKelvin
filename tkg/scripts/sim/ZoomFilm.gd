extends Node

## A film of the camera into a ship, to lay its sound over (Jon, Dec 6: the zoom's own two sounds, `Audio.ship_zoom`).
## `mode=local` your ship on LOCAL, `mode=mine` your ship in the unclaimed Shipyard, `mode=sale` the ship for sale
## there: two settled seconds, a click, the push-in, two seconds held, Esc, the camera back out, a second held.
## `out=<json>` gets when each zoom sound fired, in seconds from `start`. Windowed, with `--fixed-fps 30 --write-movie`.
## `still=<png>` saves the opened view, held, before it backs out.

const FPS := 30.0
const StationShotScript := preload("res://scripts/sim/StationShot.gd")

var _tree: SceneTree


func _ready() -> void:
	_tree = get_tree()
	_run.call_deferred()


func _run() -> void:
	Router.animate_in_harness = true
	var mode := Harness.arg("mode", "sale")
	Rng.forced = 7777
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	await Harness.frames(_tree, 2)
	var cut_of: Callable
	var at := Vector2.ZERO
	var opener: Callable
	if mode == "local":
		var sc := await _local()
		if sc == null:
			_quit("no LOCAL")
			return
		var v: ShipView = sc._view.ship_view()
		at = (v.get_global_transform() * v.ship_rect().get_center()).round()
		cut_of = func() -> CutawayView: return sc._cutaway
		opener = func() -> void: sc.open_cutaway()
	else:
		var st := await _yard()
		if st == null:
			_quit("no Shipyard")
			return
		var v2: ShipView = st._scene_ship if mode == "sale" else st._mine_view
		at = StationShotScript.sale_hull_at(st) if mode == "sale" else (v2.get_global_transform() * v2.ship_rect().get_center()).round()
		cut_of = (func() -> CutawayView: return st._sale) if mode == "sale" else (func() -> CutawayView: return st._cutaway)
		opener = (func() -> void: st.open_sale()) if mode == "sale" else (func() -> void: st.open_cutaway())
	var p := StationShotScript.sale_pointer(_tree)
	await p.move(_tree, at, 1)
	var start := Engine.get_process_frames()
	Audio.taping = true
	Audio.tape.clear()
	await Harness.frames(_tree, int(2.0 * FPS))
	await p.click(_tree, at)
	if cut_of.call() == null:
		opener.call()
	var opened := Engine.get_process_frames()
	while cut_of.call() != null and (cut_of.call() as CutawayView).t < 1.0:
		await _tree.process_frame
	var push := Engine.get_process_frames() - opened
	await Harness.frames(_tree, int(2.0 * FPS))
	# `still=<png>`: the opened view as it stands, held, before Esc
	if Harness.arg("still") != "":
		_tree.root.get_texture().get_image().save_png(Harness.arg("still"))
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	GameShell.input_target(_tree).push_input(esc)
	var closing := Engine.get_process_frames()
	while cut_of.call() != null:
		await _tree.process_frame
	var back := Engine.get_process_frames() - closing
	await Harness.frames(_tree, int(1.0 * FPS))
	var fired := {}
	for row: Array in Audio.tape:
		var nm := str(row[6])
		if nm.begins_with("ship_zoom") and not fired.has(nm):
			fired[nm] = (int(row[5]) - start) / FPS
	var out := {"mode": mode, "fps": FPS, "start_frame": start, "start_s": start / FPS,
		"zoom_in_s": fired.get("ship_zoom_in", -1.0), "zoom_out_s": fired.get("ship_zoom_out", -1.0),
		"push_in_s": push / FPS, "back_out_s": back / FPS, "end_s": (Engine.get_process_frames() - start) / FPS}
	print("  zoomfilm: %s" % JSON.stringify(out))
	var path := Harness.arg("out")
	if path != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "  "))
		f.close()
	_quit("")


func _quit(why: String) -> void:
	if why != "":
		print("  zoomfilm: %s" % why)
	_tree.quit(0 if why == "" else 1)


## LOCAL at a plain system, settled.
func _local() -> SectorScreen:
	var idx := -1
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM and not n.cleared:
			idx = n.index
			break
	if idx < 0:
		return null
	Run.at = idx
	Run.map[idx].visited = true
	SectorScreen._approached_at = idx
	Router.show_local()
	await Harness.frames(_tree, 90)
	return Router.current as SectorScreen


## The unclaimed Shipyard, a Graevor medium on the blocks, settled.
func _yard() -> StationScreen:
	var here: MapGen.MapNode = Run.node_at()
	here.type = MapGen.NodeType.STATION
	here.development = MapGen.Development.UNCLAIMED
	here.security = 4
	here.berths.clear()
	here.manufacturer = &""
	here.shop_hull = DB.at_tier(DB.hull_for(&"graevor", HullData.Weight.MEDIUM), 2)
	here.taken.clear()
	here.stocked = true
	Run.add_credits(900 - Run.credits)
	Router.park_at_station(here)
	Router.show_station()
	await Harness.frames(_tree, 2)
	var st := Router.current as StationScreen
	if st == null:
		return null
	st._show_tab(&"services")
	while st.deck_changing() or ZoomLadder.busy() or st._rail_slide != null or st._scene == null \
			or st._scene.powered_for() < 6.0:
		await _tree.process_frame
	return st
