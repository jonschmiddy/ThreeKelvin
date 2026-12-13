extends Node

## Stills of the choices on your own ship (`ShipChoices`), at the size you play at:
## `-- sheet=ShipChoicesShot out=<dir> [hulls] [ids=a,b] [short=<json>] [custodian] [chart] [scan] [flash] [sides]` (needs a window,
## `--resolution 1920x1080`). `short=` swaps in proposed text for the run only, from a file outside the repo.
## Why: docs/why/ShipChoices.md#on-your-ship

## The most a frame's mean light may jump while an event starts (a black frame was 0.045).
const FLASH := 0.02
## A ship, a wreck and a rock.
const EVENTS: Array[StringName] = [&"one_number_between_two", &"dead_hull", &"long_claim"]

var _out := ""
var _tree: SceneTree


func _ready() -> void:
	_run.call_deferred()


func _secs(t: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(t * 1000.0):
		await RenderingServer.frame_post_draw


func _shot(nm: String) -> void:
	# at the size you play at: the game's 960x540 frame, each pixel two
	var im := GameShell.input_target(_tree).get_texture().get_image()
	im.resize(im.get_width() * 2, im.get_height() * 2, Image.INTERPOLATE_NEAREST)
	im.save_png("%s/%s.png" % [_out, nm])
	print("  shipchoicesshot: %s" % nm)


func _drawer() -> LocalEventDrawer:
	var sc := Router.current as SectorScreen
	return sc.get("_events") if sc != null else null


## The pointer on `c`, through the window and the game's frame, as a hand moves it.
func _point(c: Control) -> void:
	var at := UiRect.of(c).get_center()
	var fr := GameShell.instance.get("_frame") as SubViewportContainer if GameShell.instance != null else null
	var mv := InputEventMouseMotion.new()
	mv.position = fr.get_global_transform() * (at * float(fr.stretch_shrink)) if fr != null else at
	mv.global_position = mv.position
	_tree.root.push_input(mv)


func _run() -> void:
	_tree = get_tree()
	_out = Harness.arg("out", "user://shipchoices")
	DirAccess.make_dir_recursive_absolute(_out)
	# (the doors and the station's side as a player has them: a harness otherwise takes the old flow)
	ZoomLadder.force = 1
	Router.animate_in_harness = true
	SkillCheck.forced = int(SkillCheck.Band.MET)
	await _tree.process_frame
	Rng.forced = Harness.seed_arg(1)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var n := _node(int(Harness.arg("node", "11")))
	var ids: Array[StringName] = EVENTS.duplicate()
	if Harness.arg("ids") != "":
		ids.assign(Array(Harness.arg("ids").split(",")).map(func(x: String) -> StringName: return StringName(x)))
	n.options.assign(ids)
	if Harness.arg("short") != "":
		_shorten(Harness.arg("short"))
	n.options.append(&"dropped_load")
	Router.show_local()
	await _secs(3.0)
	if "hulls" in OS.get_cmdline_user_args():
		await _hulls(n)
	elif "custodian" in OS.get_cmdline_user_args():
		await _custodian()
	elif "chart" in OS.get_cmdline_user_args():
		await _chart()
	elif "scan" in OS.get_cmdline_user_args():
		await _scan()
	elif "flash" in OS.get_cmdline_user_args():
		await _flash(n)
	elif "sides" in OS.get_cmdline_user_args():
		await _sides()
	else:
		for k in ids.size():
			await _steps(k, String(ids[k]))
		await _secs(0.6)
		_shot("4_system_tag")
		await _station()
	SkillCheck.forced = -1
	_tree.quit()


func _node(idx: int) -> MapGen.MapNode:
	var n: MapGen.MapNode = Run.map[idx]
	Run.at = idx
	n.visited = true
	OptionTable.ensure(n)
	SectorScreen._approached_at = idx
	return n


## Steps 1, 2 (the mouse on the first choice's part) and 3 of event k.
func _steps(k: int, id: String) -> void:
	var d := _drawer()
	d.open(k)
	await _secs(1.2)
	_shot("%s_1_tag_arriving" % id)
	d.text.skip()
	await _secs(0.3)
	_shot("%s_1_tag" % id)
	await _secs(1.6)
	var ov := d.get("_ship") as ShipChoices
	var hit := ov.find_child("Choice0Part", false, false) as Control
	if hit != null:
		_point(hit)
		# (a hidden desktop's window never has the pointer, so the hover is told, not felt)
		hit.mouse_entered.emit()
	await _secs(0.4)
	_shot("%s_2_choices_hover" % id)
	d.choose(0)
	await _secs(0.4)
	if d.text != null:
		d.text.skip()
	await _secs(0.5)
	_shot("%s_3_result" % id)
	d.continue_on()
	await _secs(0.8)


## A station's quiet tag, parked at it.
func _station() -> void:
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type == MapGen.NodeType.STATION:
			_node(m.index)
			Router.park_at_station(m)
			Router.show_local()
			await _secs(4.0)
			_shot("5_station_tag")
			return


## Every station side alongside, on a light, a medium and a heavy hull: a still each, and the boxes
## (the plate's art against the view's edges, the tag, the bridge's word, the hull, the HUD) printed.
func _sides() -> void:
	var st: MapGen.MapNode = null
	for raw in Run.map:
		if (raw as MapGen.MapNode).type == MapGen.NodeType.STATION:
			st = raw
			break
	_node(st.index)
	Router.park_at_station(st)
	for w in [HullData.Weight.LIGHT, HullData.Weight.MEDIUM, HullData.Weight.HEAVY]:
		Run.fit_chassis(&"graevor", w, 0)
		for id: StringName in StationSides.IDS:
			StationSides.force_side = id
			Router.show_local()
			await _secs(3.0)
			_shot("side_%s_%d" % [id, int(w)])
			print("  sides %s %d: %s" % [id, int(w), "; ".join(docked_boxes(Router.current as SectorScreen))])
	StationSides.force_side = &""


## LOCAL alongside a station, as boxes in the game's frame: what of the plate's art shows past the
## view's edges, and the words, the hull and the HUD, each pair that meets named.
static func docked_boxes(sc: SectorScreen) -> Array[String]:
	var out: Array[String] = []
	if sc == null:
		return ["no LOCAL"]
	var face := sc.get("_face") as StationFace
	var view := sc.get("_view") as EncounterView
	if face == null or view == null:
		return ["no station face"]
	var shown := UiRect.of(view).intersection(UiRect.of(sc))
	var ink := Rect2(Vector2.ZERO, face.side.solid.get_size())
	var used := Rect2i(face.side.ink)
	var art := face.get_global_transform() * Rect2(face.origin() + Vector2(used.position), Vector2(used.size))
	out.append("lift %d view %s plate ink %s (top %d %s, bottom %d)" % [int(view.foot), shown, art, int(art.position.y - shown.position.y),
		"cut" if used.position.y == 0 else "drawn", int(shown.end.y - art.end.y)])
	if used.position.y == 0 and art.position.y > shown.position.y:
		out.append("BAD: the plate's cut top shows %d px under the view's top" % int(art.position.y - shown.position.y))
	if used.position.y > 0 and art.position.y < shown.position.y:
		out.append("BAD: the plate's drawn top runs off the view by %d px" % int(shown.position.y - art.position.y))
	# (a drawn foot shows, unless the side is taller than the view less its air: then it runs off there)
	var fits := used.size.y + SectorScreen.FACE_AIR * 2.0 <= shown.size.y
	if used.end.y < int(face.side.solid.get_height()) and art.end.y > shown.end.y:
		out.append("%s: the plate's drawn foot runs off the view by %d px" % ["BAD" if fits else "too tall to fit", int(art.end.y - shown.end.y)])
	var boxes := {}
	for c in sc.get_children():
		if c is LocalTag and (c as Control).is_visible_in_tree():
			boxes["tag"] = UiRect.of(c)
	var ev := sc.get("_events") as LocalEventDrawer
	var ov := ev.get("_ship") as ShipChoices if ev != null else null
	if ov != null and ov.is_visible_in_tree():
		for c in ov.get_children():
			if c is ShipChoices.Tag and (c as Control).is_visible_in_tree() and not (c as ShipChoices.Tag).bare:
				boxes[String(c.name)] = UiRect.of(c)
		var hull: Rect2 = ov.get("_hull")
		if hull.has_area():
			boxes["hull"] = ov.get_global_transform() * hull
	if Router.hud != null and Router.hud.is_visible_in_tree():
		boxes["HUD"] = UiRect.of(Router.hud)
		if Router.hud.goal != null and Router.hud.goal.is_visible_in_tree():
			boxes["goal"] = UiRect.of(Router.hud.goal)
	var keys := boxes.keys()
	for a in keys.size():
		out.append("%s %s" % [keys[a], boxes[keys[a]]])
		if keys[a] != "HUD" and not UiRect.of(sc).encloses(boxes[keys[a]]):
			out.append("BAD: %s off the screen" % keys[a])
		for b in range(a + 1, keys.size()):
			if (boxes[keys[a]] as Rect2).intersects(boxes[keys[b]]):
				out.append("BAD: %s on %s" % [keys[a], keys[b]])
	return out


## Step 2 of the most crowded of the four on every hull.
func _hulls(n: MapGen.MapNode) -> void:
	var i := n.options.size() - 1
	for fr: HullData in DB.hull_frames:
		Run.hull = DB.at_tier(fr, 0)
		Sig.ship_changed.emit()
		await _secs(0.5)
		var d := _drawer()
		d.open(i)
		await _secs(0.2)
		d.text.skip()
		await _secs(1.6)
		_shot("hull_%s_%s" % [fr.manufacturer if fr.manufacturer != &"" else &"salvage", fr.display_name().to_lower().replace(" ", "_")])
		d.not_now()
		await _secs(0.4)


## The Custodian dead, its body waiting on LOCAL to be stripped.
func _custodian() -> void:
	for raw in Run.map:
		var m: MapGen.MapNode = raw
		if m.type != MapGen.NodeType.CORE:
			continue
		_node(m.index)
		m.cleared = true
		var h := MapGen.Jetsam.new()
		h.art = &"custodian"
		h.label = "THE CUSTODIAN"
		h.site = MapGen.SITE_ANY
		h.slot = m.jetsam.size()
		h.items.append(LootGen.roll_module(9))
		m.jetsam.append(h)
		Router.await_core_body()
		await _secs(4.0)
		_shot("6_custodian_body")
		return


## Proposed text for these encounters, this run only: {id: {source, body, labels{j}, outs{j}{band}}}.
func _shorten(path: String) -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		print("  shipchoicesshot: no short text at %s" % path)
		return
	for id: String in d:
		var o := OptionTable.by_id(StringName(id))
		var e: Dictionary = d[id]
		if o.is_empty():
			continue
		if e.has("source"):
			o.source = e.source
		if e.has("body"):
			o.body = e.body
		var cs: Array = o.get("choices", [])
		for j in cs.size():
			var c: Dictionary = cs[j]
			var k := str(j)
			if (e.get("labels", {}) as Dictionary).has(k):
				c.label = e.labels[k]
			var outs: Dictionary = (e.get("outs", {}) as Dictionary).get(k, {})
			for band: String in outs:
				if c.has(band) and c[band] is Callable:
					var was: Callable = c[band]
					var said: String = outs[band]
					c[band] = func() -> Dictionary:
						var r: Dictionary = was.call()
						r.text = said
						return r
		print("  shipchoicesshot: short text for %s" % id)


## The star chart with the pointer on a nearby star, then on your own system.
func _chart() -> void:
	Router.show_starchart()
	await _secs(2.5)
	var sc := Router.current as StarchartScreen
	var ch := sc.get("_chart") as MapChart if sc != null else null
	if ch == null:
		print("  shipchoicesshot: no chart")
		return
	var here := Run.node_at()
	var near := here.links[0] if not here.links.is_empty() else here.index
	for pair: Array in [[near, "7_chart_hover_star"], [here.index, "8_chart_hover_own"]]:
		var at: Vector2 = ch.get_global_transform() * ch.screen_pos(Run.map[int(pair[0])])
		var fr := GameShell.instance.get("_frame") as SubViewportContainer
		var mv := InputEventMouseMotion.new()
		mv.position = fr.get_global_transform() * (at * float(fr.stretch_shrink))
		mv.global_position = mv.position
		_tree.root.push_input(mv)
		await _secs(0.8)
		print("  shipchoicesshot: chart hovered %d (wanted %d)" % [ch.hovered, int(pair[0])])
		_shot(String(pair[1]))


## After a result: SCAN SECTOR on the bridge (pointed at), then the sector map it zooms out to.
func _scan() -> void:
	var d := _drawer()
	d.open(0)
	await _secs(0.4)
	d.text.skip()
	await _secs(1.6)
	d.choose(0)
	await _secs(0.4)
	if d.text != null:
		d.text.skip()
	await _secs(0.6)
	var ov := d.get("_ship") as ShipChoices
	var go := ov.find_child("ScanSector", false, false) as Control
	if go == null:
		print("  shipchoicesshot: no SCAN SECTOR")
		return
	_point(go)
	go.mouse_entered.emit()
	await _secs(0.4)
	_shot("9_scan_sector_before")
	d.scan_sector()
	await _secs(4.0)
	_shot("9_scan_sector_after")
	Router.show_local()
	await _secs(4.0)
	_shot("9_scan_sector_at_rest")
	# the SCAN SECTOR box alone at game scale (each game px two), for the centring by eye
	var d2 := _drawer()
	var ov2 := d2.get("_ship") as ShipChoices if d2 != null else null
	var tag := ov2.find_child("ScanSector", false, false) as Control if ov2 != null else null
	if tag != null:
		tag.mouse_entered.emit()
		await _secs(0.3)
		var im := GameShell.input_target(_tree).get_texture().get_image()
		var r := Rect2i(UiRect.of(tag).grow(4.0))
		var c := im.get_region(r)
		c.resize(c.get_width() * 2, c.get_height() * 2, Image.INTERPOLATE_NEAREST)
		c.save_png("%s/9_scan_sector_box.png" % _out)
		print("  shipchoicesshot: 9_scan_sector_box %s" % r)


## AN EVENT STARTING, filmed frame by frame with each frame's mean light: a first arrival that opens
## its event on its own, then a GO from the map.
func _flash(n: MapGen.MapNode) -> void:
	n.options.assign([&"dropped_load", &"long_claim"])
	SectorScreen._approached_at = -1
	LocalEventDrawer.pending = []
	LocalEventDrawer.forget_auto()
	Router.show_local()
	await _film("arrive", 300)
	Router.show_system()
	await _secs(2.0)
	var map := Router.current as SystemMapScreen
	if map != null:
		map.go_event(1)
		await _film("go", 420)


func _film(what: String, frames: int) -> void:
	DirAccess.make_dir_recursive_absolute("%s/%s" % [_out, what])
	var lums := PackedFloat32Array()
	for i in frames:
		await RenderingServer.frame_post_draw
		var im := GameShell.input_target(_tree).get_texture().get_image()
		im.save_png("%s/%s/f_%04d.png" % [_out, what, i])
		var sm := im.duplicate() as Image
		sm.resize(96, 54, Image.INTERPOLATE_BILINEAR)
		var t := 0.0
		for y in 54:
			for x in 96:
				t += sm.get_pixel(x, y).get_luminance()
		lums.append(t / (96.0 * 54.0))
	var worst := 0.0
	var at := -1
	for i in range(1, lums.size()):
		if absf(lums[i] - lums[i - 1]) > worst:
			worst = absf(lums[i] - lums[i - 1])
			at = i
	print("  shipchoicesshot: %s %d frames, biggest jump %.3f at frame %d" % [what, lums.size(), worst, at])
	# (an event starting may not flash the screen: no frame's mean light jumps by more than FLASH)
	print("  flash %s: %s" % [what, "PASS" if worst <= FLASH else "FAIL (frame %d)" % at])
