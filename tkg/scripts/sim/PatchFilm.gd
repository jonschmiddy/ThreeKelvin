extends Node

## The patch as a player sees it, for the windowed check (run with `--fixed-fps 30`, so a frame is
## 1/30 s): LOCAL's still with the spots, then the cutaway, pointing at a hole and two welds.
## `-- sheet=PatchFilm out=<dir> [weight=1] [still=1]`. Why: docs/why/PatchLayer.md#the-layer


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	var dir := Harness.arg("out")
	DirAccess.make_dir_recursive_absolute(dir)
	Router.animate_in_harness = true
	CutawayView.fixed_step = 1.0 / 30.0
	ShipView.shot_clock = 0.0
	Rng.forced = 4747
	Run.start_new_run(&"probate", int(Harness.arg("weight", "1")))
	# 2/5 of the hull: five holes, over the low-hull line, three patches to 3/4
	Run.hp = int(ceil(Run.max_hp() * 0.4))
	# the start's small pile (10) and a big one (30): a patch spends the small one first
	Run.pile_purse(30)
	DevMode.enabled = false
	Sig.dev_mode_changed.emit()
	# parked in an empty system, as CutawayShot does, so LOCAL shows the ship at once
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM and not n.cleared:
			Run.at = n.index
			n.visited = true
			SectorScreen._approached_at = n.index
			break
	Router.show_local()
	await _frames(tree, 60)
	await _shot(tree, "%s/local.png" % dir)
	var sec := Router.current as SectorScreen
	for c in sec._view.ship_view().get_children():
		if c is PatchLayer:
			_say("local", c)
	var cut := sec.open_cutaway() if sec != null else null
	if cut == null:
		print("patchfilm: the cutaway did not open")
		tree.quit()
		return
	await _frames(tree, 30)
	cut._patches.visible = false
	await _frames(tree, 2)
	await _shot(tree, "%s/cutaway_off.png" % dir)
	cut._patches.visible = true
	await _frames(tree, 2)
	await _shot(tree, "%s/cutaway.png" % dir)
	var layer: PatchLayer = cut._patches
	_say("cutaway", layer)
	var holes := Run.open_spots()
	# `still=1`: one plate welded and cooled, the rest still holes, then one picture
	if Harness.arg("still") == "1" and not holes.is_empty():
		var q := _in_mounts(cut, layer, holes[0])
		cut._mounts.gui_input.emit(_press(q))
		cut._mounts.gui_input.emit(_motion(q + Vector2(400, 300)))
		await _frames(tree, 100)
		await _shot(tree, "%s/cutaway_weld.png" % dir)
		print("patchfilm: still, hull %d/%d, scrap %d" % [Run.hp, Run.max_hp(), Run.scrap_total()])
		tree.quit()
		return
	var f := 0
	var plan := {10: 0, 40: 1}
	var points := {0: 0}
	for n in 120:
		if points.has(n) and holes.size() > int(points[n]):
			cut._mounts.gui_input.emit(_motion(_in_mounts(cut, layer, holes[int(points[n])])))
		if plan.has(n) and holes.size() > int(plan[n]):
			var p := _in_mounts(cut, layer, holes[int(plan[n])])
			cut._mounts.gui_input.emit(_motion(p))
			cut._mounts.gui_input.emit(_press(p))
		await _frames(tree, 1)
		get_viewport().get_texture().get_image().save_png("%s/f_%04d.png" % [dir, f])
		f += 1
	print("patchfilm: %d frames, hull %d/%d, scrap %d" % [f, Run.hp, Run.max_hp(), Run.scrap_total()])
	ShipView.shot_clock = -1.0
	CutawayView.fixed_step = 0.0
	tree.quit()


## What the layer holds, for a film that shows nothing.
func _say(where: String, l: PatchLayer) -> void:
	var tex: Vector2i = l._over.get_size() if l._over != null else Vector2i.ZERO
	print("patchfilm: %s: %d spots, %d open, overlay %s, layer %s at %s, zoom %d, half %s, own %s" % [where,
		Run.spots().size(), Run.open_spots().size(), tex, l.size, l.get_global_rect().position,
		l.view.zoom_level(), l.view.is_half(), l.view.showing_own()])


## Frames on the shot clocks, so a slow window films at true speed.
func _frames(tree: SceneTree, n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw
		ShipView.shot_clock += CutawayView.fixed_step


func _shot(tree: SceneTree, path: String) -> void:
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(path)


func _in_mounts(cut: CutawayView, layer: PatchLayer, s: PatchSpot) -> Vector2:
	return cut._mounts.get_global_transform().affine_inverse() * (layer.get_global_transform() * layer.at(s))


func _press(p: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = p
	return e


func _motion(p: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = p
	return e
