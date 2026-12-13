extends Node

## Films a won fight through the real router; the enemy hull is cut to one so the clip is short.
## `manufacturer=` flies another hull; `cuts=N` plays N Cut cards at the whole hull first (their
## pops, Dec 3); `room=N` packs the hold with totes N short of full (Dec 4: the Cuts fill it, then
## HOLD FULL); `holdpeek=1` saves the hold beside each Cut; `open=wreck|loot` photographs the kill's
## wreck opened, or SECTOR LOOT with what it left. Why: docs/why/WinShot.md#win-shot


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	Rng.forced = Harness.seed_arg(4242)
	Run.start_new_run(StringName(Harness.arg("manufacturer", "graevor")), int(HullData.Weight.MEDIUM))
	var idx := -1
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM and not n.cleared:
			idx = n.index
			break
	if idx < 0:
		print("winshot: no system to fight at")
		tree.quit()
		return
	Run.at = idx
	Run.map[idx].visited = true
	SectorScreen._approached_at = idx
	Router.show_local()
	for i in 20:
		await RenderingServer.frame_post_draw
	Run.hand_size_override = 5
	if Harness.arg("room") != "":
		_pack(int(Harness.arg("room")))
	Router.start_combat(DB.enemies[&"cutter"], [], false, false)
	var dir := Harness.arg("clip")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	var every := int(Harness.arg("every", "3"))
	var k := 0
	for i in 60:
		await RenderingServer.frame_post_draw
		if i % every == 0:
			k = _save(dir, k)
	var cb: Combat = Router.combat
	if cb == null:
		print("winshot: no fight opened")
		tree.quit()
		return
	var cuts := int(Harness.arg("cuts", "0"))
	if cuts > 0:
		await _peek(dir, 0)
	for c in cuts:
		var at := _cut_card(cb)
		var said := cb.hand[at].name
		cb.energy = maxi(cb.energy, cb.hand[at].energy)
		cb.play(at, 0)
		print("winshot: Cut %d (%s): the haul %d, %d held, %d over" % [c + 1, said, cb.haul,
			Run.scrap_total(), cb.overflow])
		for f in 45:
			await RenderingServer.frame_post_draw
			k = _save(dir, k) if f % every == 0 else k
		await _peek(dir, c + 1)
	if cuts > 0:
		print("winshot: %d Cut plays, the haul %d, %d over" % [cuts, cb.haul, cb.overflow])
	# THE KILL: the enemy's hull cut to one, then the first playable card at it (a Cut one with `cuts=`)
	for e in cb.enemies:
		e.hp = mini(e.hp, 1)
	var tries := 0
	while not cb.finished and tries < 12:
		tries += 1
		var played := false
		if cuts > 0:
			var ci := _cut_card(cb)
			cb.energy = maxi(cb.energy, cb.hand[ci].energy)
			cb.play(ci, 0)
			played = true
		for i in cb.hand.size():
			if played or cb.finished:
				break
			if cb.can_play(cb.hand[i]):
				cb.play(i, 0)
				played = true
				break
		if not played and not cb.finished:
			cb.end_turn()
		for f in 6:
			await RenderingServer.frame_post_draw
			k = _save(dir, k) if f % every == 0 else k
	print("winshot: fight %s after %d tries, the haul %d" % [cb.result, tries, cb.haul])
	var after := int(Harness.arg("after", "240"))
	for i in after:
		await RenderingServer.frame_post_draw
		if i % every == 0:
			k = _save(dir, k)
	var sc := Router.current
	var wrecks := 0
	for raw in Run.node_at().jetsam:
		if (raw as MapGen.Jetsam).is_wreck():
			wrecks += 1
	print("winshot: on %s, %d wreck(s) in the system" % [sc.get_script().get_global_name() if sc != null else "nothing", wrecks])
	if Harness.arg("open") != "":
		await _open(dir, Harness.arg("open"))
	var outp := Harness.arg("out")
	if outp != "":
		tree.root.get_texture().get_image().save_png(outp)
	tree.quit()


## `room=N`: the hold packed with totes, two big ones of 50 while a 2x2 fits and small ones of 10 in
## every other cell, then the last tote left N short, so a Cut tops it up and the next spills.
func _pack(room: int) -> void:
	for p in Run.piles():
		Run.take_from_hold(p)
	for i in 2:
		if not Run.place_in_hold(ScrapPile.of(ScrapPile.BIG_CAP, true)):
			break
	while Run.place_in_hold(ScrapPile.of(ScrapPile.SMALL_CAP)):
		pass
	var ps := Run.piles()
	if not ps.is_empty() and room > 0:
		Run.spend_scrap(mini(room, ps[0].amount - 1))
	Sig.ship_changed.emit()
	print("winshot: packed the hold, %d aboard, %d room, %d cells free" % [Run.scrap_total(), Run.scrap_room(),
		Run.cargo_slots() - Run.cargo_used()])


## `holdpeek=1`: the hold as it is now, drawn by the game's own grid over the corner for one still and
## cropped to it (`hold_NN.png`). Nothing in the fight shows the hold, so this is the harness's window.
func _peek(dir: String, k: int) -> void:
	if dir == "" or Harness.arg("holdpeek") == "":
		return
	var layer := CanvasLayer.new()
	layer.layer = 120
	var bg := ColorRect.new()
	bg.color = Color("#0b1017")
	var g := HoldGrid.new()
	layer.add_child(bg)
	layer.add_child(g)
	get_tree().root.add_child(layer)
	g.position = Vector2(12, 12)
	g.refresh()
	for f in 3:
		await RenderingServer.frame_post_draw
	bg.position = g.position - Vector2(6, 6)
	bg.size = g.size + Vector2(12, 12)
	for f in 2:
		await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	var sc := Vector2(img.get_size()) / get_tree().root.get_visible_rect().size
	var r := Rect2(bg.position * sc, bg.size * sc)
	img.get_region(Rect2i(r)).save_png("%s/hold_%02d.png" % [dir, k])
	layer.queue_free()
	await RenderingServer.frame_post_draw


## A Cut card in the hand, or the Breaker Cannon's Break Down put there: its index.
func _cut_card(cb: Combat) -> int:
	for i in cb.hand.size():
		if cb.hand[i].cut:
			return i
	cb.hand.insert(0, (DB.modules[&"breaker"] as ModuleData).resolved_cards()[0])
	return 0


## `open=wreck`: the kill's wreck opened, its tote inside. `open=loot`: that wreck looked in (so what
## it holds counts as the system's), then SECTOR LOOT opened. Each saved into the clip folder.
func _open(dir: String, what: String) -> void:
	# (on the LOCAL the win leaves you on: the fight's screen hands over a beat after the kill, and
	# the first stills opened the wreck on the fight's screen, which then went)
	for f in 900:
		var on := Router.current as SectorScreen
		if on != null and on.combat == null:
			break
		await RenderingServer.frame_post_draw
	var sc := Router.current as SectorScreen
	var n: MapGen.MapNode = Run.node_at()
	var wreck: MapGen.Jetsam = null
	for raw in n.jetsam:
		if (raw as MapGen.Jetsam).is_wreck():
			wreck = raw
	if sc == null or wreck == null:
		print("winshot: no wreck to open")
		return
	var box: MapGen.Jetsam = wreck
	if what == "loot":
		wreck.opened = true
		box = Run.sector_loot(n)
	sc.open_jetsam(box, "", Callable())
	# (a wreck's things come in one a second, `SalvageGrid.scan`: the first still caught one mid-reveal)
	# (timed by the clock the reveal runs on: a hidden render window can draw 600 frames in 3 s, and a
	# fourth thing was still dark)
	var until := Time.get_ticks_msec() + 20000
	var seen := 0
	while Time.get_ticks_msec() < until:
		await RenderingServer.frame_post_draw
		seen += 1
		if seen >= 40 and (not is_instance_valid(sc) or sc._transfer == null or not sc._transfer._loose.revealing()):
			break
	for f in 20:
		await RenderingServer.frame_post_draw
	var path := "%s/open_%s.png" % [dir, what]
	get_tree().root.get_texture().get_image().save_png(path)
	var said := PackedStringArray()
	for i in box.items.size():
		var m: HoldItem = box.items[i]
		said.append("%s%s" % ["%s %d" % [m.name, (m as ScrapPile).amount] if m is ScrapPile else m.name,
			" (taken)" if n.taken.has(box.option(i)) else ""])

	print("winshot: opened %s (%d things: %s) -> %s" % [what, box.items.size(), ", ".join(said), path])


func _save(dir: String, k: int) -> int:
	if dir == "":
		return k
	get_tree().root.get_texture().get_image().save_png("%s/f_%04d.png" % [dir, k])
	return k + 1
