extends Node

## Orvaken patching (Jon's mock, Dec 1): the one rule, the 3/4 cap, spots that follow hull points,
## where they land, the save, the pilots, and the clicks: the cutaway patches, LOCAL never does.
## Used runs. Why: docs/why/PatchLayer.md#the-layer

var h := Harness.new()
var _tree: SceneTree


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await Harness.frames(_tree, 2)
	SaveGame.clear()
	h.seed_run(4747)
	_spots_follow_hull()
	_placement()
	_rule()
	_spend_order()
	_new_hull()
	_save()
	_pilot()
	_art()
	await _cutaway_clicks()
	await _local_clicks()
	SaveGame.clear()
	h.verdict("patchtest")
	_tree.quit(h.code())


## A Orvaken medium a few jumps in, hurt to `hp`, with `scrap`.
func _used(hp: int, scrap: int, manufacturer: StringName = &"orvaken") -> void:
	Run.start_new_run(manufacturer, int(HullData.Weight.MEDIUM))
	for i in 3:
		for n in Run.in_range():
			if Run.can_jump_to(n):
				Run.jump_to(n.index)
				break
	Run.hp = hp
	_scrap(scrap)


## The hold's scrap set to `n`: piles cleared, then big piles while a 2x2 fits, then small.
func _scrap(n: int) -> void:
	for p in Run.piles():
		Run.take_from_hold(p)
	Run.pile_purse(n)
	Sig.ship_changed.emit()


func _open() -> int:
	return Run.open_spots().size()


func _plated() -> int:
	return Run.spots().filter(func(p: PatchSpot) -> bool: return p.plated).size()


func _spots_follow_hull() -> void:
	print("spots follow hull points")
	_used(1, 40)
	var mx := Run.max_hp()
	for hp in [mx, mx - 4, mx - 5, mx - 12, mx - 41]:
		Run.hp = hp
		h._ok("%d of %d hull: %d open spots (one a 5 missing)" % [hp, mx, _open()], _open() == (mx - hp) / 5)
	Run.hp = mx - 41
	var before := Run.spots().map(func(p: PatchSpot) -> Vector2i: return p.at)
	Run.hp = mx - 36
	h._ok("a repair by other means closes the newest open spot", _open() == 7
		and str(Run.spots().map(func(p: PatchSpot) -> Vector2i: return p.at)) == str(before.slice(0, 7)))
	Run.hp = mx - 50
	h._ok("new damage keeps the old spots where they were", str(Run.spots().map(
		func(p: PatchSpot) -> Vector2i: return p.at).slice(0, 7)) == str(before.slice(0, 7)) and _open() == 10)
	_used(1, 40, &"graevor")
	Run.hp = Run.max_hp() - 30
	h._ok("a Graevor hull has no spots", Run.spots().is_empty())


func _placement() -> void:
	print("where spots land")
	for w in [HullData.Weight.LIGHT, HullData.Weight.MEDIUM, HullData.Weight.HEAVY]:
		Run.start_new_run(&"orvaken", int(w))
		Run.hp = 6
		var img := Run.hull.sprite.get_image()
		if img.is_compressed():
			img.decompress()
		var good := 0
		var spots := Run.spots()
		for s in spots:
			var solid := true
			for dy in range(-6, 7):
				for dx in range(-6, 7):
					var p := s.at + Vector2i(dx, dy)
					if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height() \
							or img.get_pixel(p.x, p.y).a < 0.99:
						solid = false
			var c := img.get_pixel(s.at.x, s.at.y)
			var glass := c.b > c.r + 0.1 and c.b > 0.43
			var mount := false
			for a in Run.hull.weapon_anchors:
				mount = mount or (absf(a.x - s.at.x) < 36 and absf(a.y - s.at.y) < 14)
			if solid and not glass and not mount:
				good += 1
		h._ok("%s: %d spots, all on solid plate, off glass and guns (%d good)" % [Run.hull.name, spots.size(),
			good], spots.size() >= 5 and good == spots.size())
	# a replay lands them the same
	Rng.forced = 4747
	Run.start_new_run(&"orvaken", int(HullData.Weight.MEDIUM))
	Run.hp = 20
	var a := str(Run.spots().map(func(p: PatchSpot) -> Vector2i: return p.at))
	Rng.forced = 4747
	Run.start_new_run(&"orvaken", int(HullData.Weight.MEDIUM))
	Run.hp = 20
	h._ok("the same seed puts them in the same places", a == str(Run.spots().map(
		func(p: PatchSpot) -> Vector2i: return p.at)))


func _rule() -> void:
	print("the rule")
	_used(1, 40)
	var mx := Run.max_hp()
	var cap := Run.patch_cap()
	h._ok("3/4 of %d is %d" % [mx, cap], cap == int(ceil(mx * 0.75)))
	Run.hp = cap - 20
	var s := Run.open_spots()[0]
	var want := [Run.hp + 5, Run.scrap_total() - 5, _open() - 1, Run.spots().size()]
	h._ok("a patch is allowed", Run.patch_refusal(s) == &"" and Run.patch(s))
	h._ok("it is +5 hull for 5 scrap, the spot plated, no spot lost",
		str([Run.hp, Run.scrap_total(), _open(), Run.spots().size()]) == str(want) and s.plated)
	h._ok("a plated spot cannot be patched again", Run.patch_refusal(s) == &"done" and not Run.patch(s))
	_scrap(4)
	var s2 := Run.open_spots()[0]
	var hp0 := Run.hp
	h._ok("under 5 scrap: refused, NO SCRAP, nothing moves",
		Run.patch_refusal(s2) == &"scrap" and not Run.patch(s2) and Run.hp == hp0 and Run.scrap_total() == 4)
	_scrap(200)
	var n := 0
	while Run.patchable() != null and n < 50:
		Run.patch(Run.patchable())
		n += 1
	h._ok("patching stops at 3/4: %d of %d, cap %d" % [Run.hp, mx, cap], Run.hp <= cap and Run.hp + 5 > cap)
	h._ok("the open spots left read AT A STATION", not Run.open_spots().is_empty()
		and Run.open_spots().all(func(p: PatchSpot) -> bool: return Run.patch_refusal(p) == &"station"))
	Run.hp = cap - 5
	h._ok("exactly 5 under the cap still patches", Run.patch_refusal(Run.open_spots()[0]) == &"")
	Run.hp = cap - 4
	h._ok("4 under the cap does not (always a clean 5)", Run.patch_refusal(Run.open_spots()[0]) == &"station")
	Router.combat = Combat.new()
	Run.hp = 10
	h._ok("in a fight: refused", Run.patch_refusal(Run.open_spots()[0]) == &"fight")
	Router.combat = null
	var plates := _plated()
	Run.heal(Run.max_hp())
	h._ok("a full station repair closes every open spot and keeps %d plates" % plates,
		_open() == 0 and _plated() == plates and plates > 0)
	_used(1, 40, &"graevor")
	Run.hp = 10
	h._ok("a Graevor hull never patches", Run.patchable() == null)


## A patch takes its 5 from the hold's piles, small ones before big (Jon, Dec 2): scrap is piles now.
func _spend_order() -> void:
	print("a patch spends from the piles")
	_used(1, 0)
	Run.place_in_hold(ScrapPile.of(8))
	Run.place_in_hold(ScrapPile.of(30, true))
	Run.place_in_hold(ScrapPile.of(4))
	Run.hp = Run.patch_cap() - 30
	var big: ScrapPile = Run.piles().back()
	h._ok("three piles aboard, 42 scrap, a big one last in spend order",
		Run.piles().size() == 3 and Run.scrap_total() == 42 and big.is_big())
	Run.patch(Run.patchable())
	h._ok("the first patch takes the small 8 down to 3, the 4 and the big untouched",
		Run.piles()[0].amount == 3 and Run.piles()[1].amount == 4 and big.amount == 30)
	Run.patch(Run.patchable())
	h._ok("the second empties the 3 (gone from the hold) and takes 2 of the 4",
		Run.piles().size() == 2 and Run.piles()[0].amount == 2 and big.amount == 30)
	Run.patch(Run.patchable())
	h._ok("the third empties the last small pile and takes 3 from the big",
		Run.piles().size() == 1 and big.amount == 27 and Run.scrap_total() == 27)
	h._ok("an emptied pile frees its cell", Run.cargo.all(func(m: HoldItem) -> bool:
		return not (m is ScrapPile) or (m as ScrapPile).amount > 0))
	# a pile on the pad is not aboard
	_used(1, 0)
	Run.pad.append(ScrapPile.of(10))
	Run.hp = Run.patch_cap() - 10
	h._ok("a pile on the pad pays nothing: NO SCRAP", Run.scrap_total() == 0
		and Run.patch_refusal(Run.open_spots()[0]) == &"scrap")
	Run.pad.clear()


func _new_hull() -> void:
	print("a new hull")
	_used(20, 40)
	Run.patch(Run.patchable())
	var was := Run.spots().size()
	var other := DB.hull_for(&"orvaken", HullData.Weight.LIGHT) as HullData
	Run.transfer_to_hull(other)
	h._ok("a new hull starts clean (its own spots for its own hull points)",
		_plated() == 0 and _open() == (Run.max_hp() - Run.hp) / 5)
	Run.abandon_move()
	h._ok("calling the move off brings the old spots and plates back (%d)" % was,
		Run.spots().size() == was and _plated() == 1)


func _save() -> void:
	print("the save, VERSION %d" % SaveGame.VERSION)
	h._ok("the save holds the spots (VERSION 47 on)", SaveGame.VERSION >= 47)
	_used(14, 40)
	Run.patch(Run.patchable())
	Run.patch(Run.patchable())
	var rows := str(Run.spots().map(func(p: PatchSpot) -> Array[int]: return p.to_row()))
	var serial := Run.patch_serial
	SaveGame.save()
	Run.patch_spots.clear()
	Run.patch_serial = 0
	h._ok("spots, plates and the serial round-trip", SaveGame.load_into_run()
		and str(Run.spots().map(func(p: PatchSpot) -> Array[int]: return p.to_row())) == rows
		and Run.patch_serial == serial and _plated() == 2)
	SaveGame.save()
	var d := SaveGame._read()
	d["version"] = 46
	d.erase("patch_spots")
	d.erase("patch_serial")
	_write(d)
	var hp := Run.hp
	h._ok("a 46 save loads with no plates and opens spots for its missing hull",
		SaveGame.load_into_run() and _plated() == 0 and _open() == (Run.max_hp() - hp) / 5)
	SaveGame.save()
	d = SaveGame._read()
	d["patch_spots"] = "x"
	_write(d)
	h._ok("patch_spots that is not a list is refused whole", not SaveGame.load_into_run())


func _pilot() -> void:
	print("the pilots")
	_used(8, 60)
	var n := Policy.new().patch_hull()
	h._ok("Policy patches up to 3/4 through the rule (%d patches, %d of cap %d)" % [n, Run.hp, Run.patch_cap()],
		n > 0 and Run.hp <= Run.patch_cap() and Run.patchable() == null)


## The rough plates are the spot's own (seeded by it), and nothing is drawn under the minimum size.
func _art() -> void:
	print("the drawing")
	_used(12, 40)
	Run.patch(Run.patchable())
	var canvas := Run.hull.sprite.get_image()
	if canvas.is_compressed():
		canvas.decompress()
	canvas.convert(Image.FORMAT_RGBA8)
	var open: Array[PatchSpot] = Run.open_spots()
	var plated: Array[PatchSpot] = []
	for p in Run.spots():
		if p.plated:
			plated.append(p)
	var a := PatchArt.build(canvas, 0, 1.0, open, plated, null, 3)
	var b := PatchArt.build(canvas, 0, 1.0, open, plated, null, 3)
	h._ok("the same spots draw the same pixels every time (a plate never changes)",
		a.get_data() == b.get_data() and a.get_used_rect().has_area())
	var s := plated[0]
	var greys := 0
	var rc := PatchArt.plate_rect(Vector2i(s.at), PatchArt.radius(s, 1.0, 3))
	for y in range(rc.position.y, rc.end.y):
		for x in range(rc.position.x, rc.end.x):
			var c := a.get_pixel(x, y)
			if c.a > 0.0 and absf(c.r - c.g) < 0.06 and absf(c.g - c.b) < 0.08 and c.v > 0.35:
				greys += 1
	h._ok("a plate is grey scrap (%d grey pixels on it)" % greys, greys > rc.get_area() / 3)
	var big := PatchArt.plate_rect(Vector2i.ZERO, PatchArt.radius(s, 1.0, 6)).size
	h._ok("at 1x a spot is drawn at least 6 px in radius, its plate %dx%d" % [big.x, big.y],
		PatchArt.radius(s, 1.0, 6) >= 6 and big.x >= 21 and big.y >= 18)
	h._ok("at 2x the minimum moves nothing (every spot is 3 or more)",
		Run.spots().all(func(p: PatchSpot) -> bool: return PatchArt.radius(p, 1.0, 3) == p.r))


## The cutaway: a hole click patches and plays; a part takes its own press; a refused click moves nothing.
func _cutaway_clicks() -> void:
	print("the cutaway")
	_used(12, 40)
	var host := Control.new()
	host.size = Vector2(960, 459)
	_tree.root.add_child(host)
	var cut := CutawayView.open_over(host, null)
	await Harness.frames(_tree, 30)
	var layer: PatchLayer = cut._patches
	h._ok("the cutaway has the patch layer, live, under the parts", layer != null and layer.live
		and layer.get_index() < cut._mounts.get_index())
	h._ok("its picture was rebuilt for the zoom it pushed in to (%dx, minimum %d)" % [cut._ship.zoom_level(),
		layer._r_min()], layer._built_r_min == layer._r_min()
		and layer._r_min() == int(ceil(6.0 / cut._ship.zoom_level())))
	var s := Run.open_spots()[0]
	var p := _in_mounts(cut, layer, s)
	cut._mounts.gui_input.emit(_motion(p))
	h._ok("pointing at a hole: hover, and a hand", layer.hover == s and cut._mounts.extra_cursor.call(p))
	var hp := Run.hp
	Audio.taping = true
	Audio.tape.clear()
	cut._mounts.gui_input.emit(_press(p))
	h._ok("a click patches it at once (+5 hull, -5 scrap)", Run.hp == hp + 5 and s.plated and layer.busy())
	h._ok("the HUD's figures start where they were", SectorScreen.shown_hull == hp or Router.hud == null)
	var s2 := Run.open_spots()[0]
	cut._mounts.gui_input.emit(_press(_in_mounts(cut, layer, s2)))
	h._ok("a second click queues", Run.hp == hp + 10 and layer.busy())
	var t := 0
	while layer.busy() and t < 600:
		await _tree.process_frame
		t += 1
	h._ok("the welds finish (%d frames)" % t, not layer.busy() and SectorScreen.shown_hull == -1)
	# each plate's thud and torch, once a patch (Jon, Dec 8). Why: docs/why/Audio.md#orvaken-sounds
	var welds := Audio.tape.filter(func(r: Array) -> bool: return StringName(r[6]) == Audio.PATCH_SFX).size()
	h._ok("each patch plays its weld once (%d for 2)" % welds, welds == 2)
	Audio.taping = false
	Audio.tape.clear()
	# a part: its own press, never a patch
	var part_p := Vector2.INF
	for d in cut._mounts.drawn_rects():
		part_p = (d.rect as Rect2).get_center()
		break
	if part_p != Vector2.INF:
		hp = Run.hp
		h._ok("no spot is found under a drawn part", cut._spot_at(part_p) == null)
		cut._mounts.gui_input.emit(_press(part_p))
		h._ok("a press on a part patches nothing", Run.hp == hp)
	# refused: no scrap
	_scrap(3)
	var s3 := Run.open_spots()[0]
	hp = Run.hp
	cut._mounts.gui_input.emit(_motion(_in_mounts(cut, layer, s3)))
	h._ok("under 5 scrap: no hand", not cut._mounts.extra_cursor.call(_in_mounts(cut, layer, s3)))
	await Harness.frames(_tree, 2)
	var icons := cut._hold.get_children().filter(func(c: Node) -> bool: return c is ScrapIcon)
	cut._mounts.gui_input.emit(_press(_in_mounts(cut, layer, s3)))
	h._ok("and a click moves nothing", Run.hp == hp and Run.scrap_total() == 3 and not s3.plated and not layer.busy())
	h._ok("NO SCRAP blinks the hold's pile red (%d pile)" % icons.size(), icons.size() == 1
		and (icons[0] as ScrapIcon).flashing())
	_scrap(0)
	await Harness.frames(_tree, 30)
	h._ok("the pile's blink ends", not (icons[0] as ScrapIcon).flashing() if is_instance_valid(icons[0]) else true)
	cut._mounts.gui_input.emit(_press(_in_mounts(cut, layer, s3)))
	h._ok("with no pile aboard, the hold's edge blinks red instead", cut._hold.edge_flashing()
		and Run.hp == hp)
	cut.close_now()
	host.queue_free()
	await Harness.frames(_tree, 2)


## LOCAL shows the spots and never patches: a click on a hole opens the cutaway.
func _local_clicks() -> void:
	print("LOCAL")
	_used(12, 40)
	Router.show_local()
	await Harness.frames(_tree, 40)
	var sec := Router.current as SectorScreen
	if not h._ok("LOCAL is up", sec != null):
		return
	var art := sec._view.ship_view()
	var layer: PatchLayer = null
	for c in art.get_children():
		if c is PatchLayer:
			layer = c
	h._ok("LOCAL's ship has the layer, not live", layer != null and not layer.live)
	h._ok("its spots are drawn", layer != null and layer._over != null)
	h._ok("the hull bar shows the 3/4 line on Orvaken", Router.hud._hull.station_mark > 0.7)
	if layer == null:
		return
	var s := Run.open_spots()[0]
	var slot := art.get_parent() as Control
	var p := slot.get_global_transform().affine_inverse() * (art.get_global_transform() * layer.at(s))
	var hp := Run.hp
	slot.gui_input.emit(_press(p))
	await Harness.frames(_tree, 4)
	h._ok("a click on a hole in LOCAL opens the cutaway and patches nothing",
		sec._cutaway != null and Run.hp == hp and not s.plated)
	if sec._cutaway != null:
		sec._cutaway.close_now()
	await Harness.frames(_tree, 4)
	_used(12, 40, &"graevor")
	Router.show_local()
	await Harness.frames(_tree, 20)
	Router.hud.refresh()
	h._ok("a Graevor hull bar has no 3/4 line", Router.hud._hull.station_mark < 0.0)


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


func _write(d: Dictionary) -> void:
	var w := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	if w != null:
		w.store_string(JSON.stringify(d, "", true, true))
		w.close()
