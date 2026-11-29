extends Node

## Stills of a science site and the result box on the real game (Jon's pick A, Nov 28):
## `-- sheet=ScienceShot out=<dir> cometpass [asrelease]` (needs a window, `--resolution 1920x1080`).
## Writes the DESK tag on your ship, the result box with a desk's haul rising and settled, an event's
## result in the same box, the comet's page with its spots' pips and costs, and the top bar alone.
## Why: docs/why/ShipTagArt.md#the-desk-tag-and-the-result-box

const READING := &"comet_coma"
var _out := ""
var _tree: SceneTree


func _ready() -> void:
	_run.call_deferred()


func _secs(t: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(t * 1000.0):
		await RenderingServer.frame_post_draw


func _img() -> Image:
	var im := GameShell.input_target(_tree).get_texture().get_image()
	im.resize(im.get_width() * 2, im.get_height() * 2, Image.INTERPOLATE_NEAREST)
	return im


func _shot(nm: String) -> void:
	_img().save_png("%s/%s.png" % [_out, nm])
	print("  scienceshot: %s" % nm)


func _drawer() -> LocalEventDrawer:
	var sc := Router.current as SectorScreen
	return sc.get("_events") if sc != null else null


func _run() -> void:
	_tree = get_tree()
	_out = Harness.arg("out", "user://scienceshot")
	DirAccess.make_dir_recursive_absolute(_out)
	ZoomLadder.force = 1
	Router.animate_in_harness = true
	SkillCheck.forced = int(SkillCheck.Band.MET)
	CometPath._force = 1
	await _tree.process_frame
	Rng.forced = Harness.seed_arg(4242)
	Run.start_new_run(&"korvan", int(HullData.Weight.MEDIUM))
	var n := _comet_system()
	if n == null:
		print("  scienceshot: FAIL no system with a comet")
		_tree.quit(1)
		return
	n.options.append(&"dead_hull")
	await _comet(n)
	CometPath.set_caught(n, 1)
	Router.show_local()
	await _secs(3.0)
	await _desk(n)
	await _event(n)
	await _hold()
	SkillCheck.forced = -1
	_tree.quit()


## The first plain system with a comet, the ship there, the comet's reading on it.
func _comet_system() -> MapGen.MapNode:
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type != MapGen.NodeType.SYSTEM or m.twin:
			continue
		OptionTable.ensure(m)
		if SystemLayout.of(m).comet == null:
			continue
		m.options.assign([READING])
		Run.at = m.index
		m.visited = true
		SectorScreen._approached_at = m.index
		return m
	return null


## The DESK on your ship, then its result: the haul as the desk's game pays it, rising and settled.
func _desk(n: MapGen.MapNode) -> void:
	var d := _drawer()
	var i := n.options.find(READING)
	d.open(i)
	await _secs(2.4)
	_shot("1_desk_tag")
	var top := _img()
	top.crop(1920, 96)
	top.save_png("%s/6_top_bar.png" % _out)
	# (the take the desk makes at a game's end, its tier the near spot's ceiling)
	var tier := ScienceHaul.spot_ceiling(MapGen.tier(n.danger), 1)
	var r: Dictionary = await OptionResolve.take(n, i, 0, func() -> Dictionary: return ScienceHaul.pay(tier, &"comet", n))
	d.show_taken(r, 0)
	# (timed from the box coming up over the ship, where the haul's flight starts)
	var ship := d.get("_ship") as ShipChoices
	for k in 300:
		if ship.result_box() != null:
			break
		await RenderingServer.frame_post_draw
	await _secs(ShipTagArt.RISE_S * 0.5)
	_shot("2_result_rising")
	await _secs(ShipTagArt.DROP_AT - ShipTagArt.RISE_S * 0.5 + ShipTagArt.DROP_S * 0.4)
	_shot("3_result_dropping")
	await _secs(1.0)
	_shot("3_result_box")
	d.continue_on()
	await _secs(0.8)


## An event's result in the same box: a wreck's first line.
func _event(n: MapGen.MapNode) -> void:
	var d := _drawer()
	d.open(n.options.find(&"dead_hull"))
	await _secs(1.2)
	if d.text != null:
		d.text.skip()
	await _secs(1.8)
	d.choose(0)
	await _secs(0.4)
	if d.text != null:
		d.text.skip()
	await _secs(1.2)
	_shot("4_event_result")
	d.continue_on()
	await _secs(0.6)


## The hold with the cutaway open: a material of every source, at mixed grades and footprints,
## so the containers can be held against the approved set (`grade_up/m/f3_set.png`) at 2x.
func _hold() -> void:
	for raw in Run.cargo.duplicate():
		if raw is MaterialData:
			Run.take_from_hold(raw as HoldItem)
	# (the sheet's three grades, common, rare and legendary, in its two forms, 1x1 and 2x1)
	var want := [[&"wreck", &"common"], [&"mining", &"rare"], [&"fauna", &"legendary"],
		[&"event", &"common"], [&"cosmic", &"rare"], [&"fight", &"legendary"]]
	for w: Array in want:
		for row in MaterialTable.all():
			if row.source == w[0] and row.tier == w[1] and (String(row.cells) == "1x1" or String(row.cells) == "2x1") 					and not row.get("named", false):
				Run.stow(MaterialData.of(row))
				break
	var sc := Router.current as SectorScreen
	if sc == null:
		return
	sc.open_cutaway()
	await _secs(2.5)
	_shot("7_hold_containers")


## The comet's page on the system map, its path and spots drawn, the reading still open.
func _comet(n: MapGen.MapNode) -> void:
	var L := SystemLayout.of(n)
	Run.map_clock[n.index] = L.comet.t_in + 0.5
	Router.show_system()
	await _secs(3.0)
	var m := Router.current as SystemMapScreen
	if m == null:
		print("  scienceshot: FAIL no map")
		return
	var hc: Dictionary = m.overlay.hit(m.overlay.comet_scr())
	if hc.is_empty():
		await _secs(2.0)
		hc = m.overlay.hit(m.overlay.comet_scr())
	m.tap(hc)
	await _secs(3.0)
	_shot("5_comet_page")
	Router.show_local()
	await _secs(1.0)
