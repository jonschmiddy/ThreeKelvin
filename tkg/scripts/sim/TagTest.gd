extends Node

## Tooltips are one sentence at the thing (stripped-down UI T1), a card's keywords are their
## own hover targets (T2), and the chart's JUMP is the biggest thing on its screen (C3).
##   tools/dev/godot.sh --headless --path tkg -- sheet=TagTest
## Why: docs/why/TagTest.md#test-purpose

var _tree: SceneTree
var h := Harness.new()


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await _tree.process_frame


func _secs(s: float) -> void:
	await _tree.create_timer(s).timeout


func _screen() -> SectorScreen:
	return Router.current as SectorScreen


## A motion pushed as a real pointer's would arrive (BadgeTest's `_move_to`).
func _hover(at: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	get_viewport().push_input(mm, true)
	await _frames(2)


func _run() -> void:
	_tree = get_tree()
	await _frames(2)
	_pure()
	_markup()
	_glitch_rules()
	await _box()
	await _readout()
	await _readout_words()
	await _local_tags()
	await _chart()
	await _gallery_words()
	await _words()
	h.verdict("tagtest")
	_tree.quit(h.code())


## THE TAG'S RULES, with no screen: the title goes, the tag sits above and clear.
func _pure() -> void:
	print("\n--- the tag's rules")
	_ok("the layer is up under Main's overlay", TagLayer.instance != null and TagLayer.instance.is_inside_tree())
	_ok("Godot's own tooltips are off (delay %s)" % str(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec")),
		float(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec")) > 1000.0)
	_ok("a CAPS title line goes: \"%s\"" % TagLayer.plain("ENERGY\n\nWhat you have left to spend."),
		TagLayer.plain("ENERGY\n\nWhat you have left to spend.") == "What you have left to spend.")
	_ok("a first line that is not a title stays",
		TagLayer.plain("Graevor Heavy Works\nIt fires. Every time.") == "Graevor Heavy Works It fires. Every time.")
	_ok("wrapped lines read as one run of words",
		TagLayer.plain("DRAW\n\nWhat is left to draw;\nclick to look.") == "What is left to draw; click to look.")
	var bound := Rect2(0, 0, 960, 540)
	var thing := Rect2(400, 300, 60, 20)
	var sz := Vector2(120, 25)
	var p := HoloTag.place(sz, thing, bound)
	_ok("above the thing, centred, clear of it (%s)" % str(p), p.y + sz.y <= thing.position.y
		and not Rect2(p, sz).intersects(thing) and absf(p.x + sz.x * 0.5 - thing.get_center().x) < 1.0)
	var top := Rect2(400, 4, 60, 20)
	var p2 := HoloTag.place(sz, top, bound)
	_ok("no room above: below it, clear of it (%s)" % str(p2), p2.y >= top.end.y and not Rect2(p2, sz).intersects(top))
	var edge := Rect2(930, 300, 20, 20)
	var p3 := HoloTag.place(sz, edge, bound)
	_ok("at the screen's edge: slid inside (%s)" % str(p3), bound.encloses(Rect2(p3, sz)))
	var ls := HoloTag.sentence("At zero the ship is lost; a station repairs it for credits.")
	var widest := 0
	for l in ls:
		widest = maxi(widest, String((l as Array)[0]).length())
	_ok("a sentence wraps at %d letters (%d lines, widest %d)" % [UITheme.TOOLTIP_WRAP, ls.size(), widest],
		ls.size() >= 2 and widest <= UITheme.TOOLTIP_WRAP)
	var m := HoloTag.measure(ls)
	_ok("and measures to its lines (%s)" % str(m), m.y == ls.size() * HoloTag.LINE_H + HoloTag.PAD_V * 2 - 2)


## WEARS THIN (C-D, Jon, Nov 11), with no screen: G2 by default; steady for D_AFTER; a burst keeps
## the level it began on; 3-4 s of clean words between bursts at every level; reduced motion stills it.
func _glitch_rules() -> void:
	print("
--- the glitch's rules")
	var was_anim := Router.animate_in_harness
	Router.animate_in_harness = true
	DisplaySettings.reduced_motion = false
	var dial := HoloTag.glitch
	HoloTag.glitch = 0
	_ok("by default every tag follows the hull: G%d with it fine, G3 worn, G4 with the red, G5b dire" % HoloTag.level_now(),
		HoloTag.hull_level(0.0, 0.0, 0.0) == 2 and HoloTag.hull_level(0.6, 0.0, 0.0) == 3
		and HoloTag.hull_level(1.0, 0.6, 0.0) == 4 and HoloTag.hull_level(1.0, 1.0, 0.6) == HoloTag.G5B
		and HoloTag.hull_level(0.4, 0.0, 0.0) == 2)
	_ok("steady for its first D_AFTER s", HoloTag.glitch_at(HoloTag.D_AFTER - 0.05, 9001) == null)
	# a burst keeps its level: G2's first burst starts at D_AFTER; G4 asked for inside it
	HoloTag.glitch = 2
	HoloTag._sched.erase(9002)
	var g0 := HoloTag.glitch_at(HoloTag.D_AFTER + 0.001, 9002)
	HoloTag.glitch = 4
	var g1 := HoloTag.glitch_at(HoloTag.D_AFTER + 1.0 / HoloTag.G_HZ + 0.001, 9002)
	var later: HoloTag.Glitch = null
	for i in 200:
		later = HoloTag.glitch_at(HoloTag.D_AFTER + 2.0 + i / HoloTag.G_HZ, 9002)
		if later != null:
			break
	var l0 := g0.lvl if g0 != null else 0
	var l1 := g1.lvl if g1 != null else 0
	var l2 := later.lvl if later != null else 0
	_ok("a burst keeps the level it began on (G%d, G%d mid-burst), the next takes the new one (G%d)" % [l0, l1, l2],
		l0 == 2 and l1 == 2 and l2 == 4)
	# every level over 2 minutes open: the same 3-4 s of clean words between bursts; only the
	# bursts grow (Jon, Nov 11)
	for lv in [2, 3, 4, HoloTag.G5B]:
		HoloTag.glitch = lv
		HoloTag._sched.erase(9003 + lv)
		var runs: Array = []
		var start := -1.0
		var torn := 0
		for i in int(120.0 * HoloTag.G_HZ):
			var t := HoloTag.D_AFTER + (i + 0.5) / HoloTag.G_HZ
			var g := HoloTag.glitch_at(t, 9003 + lv)
			var on := g != null
			if on and g.tears.size() > 0 and g.chroma == HoloTag.G_CHROMA[lv - 1]:
				torn += 1
			if on and start < 0.0:
				start = t
			elif not on and start >= 0.0:
				runs.append([start, t])
				start = -1.0
		var longest := 0.0
		var lo := INF
		var hi := 0.0
		for j in runs.size():
			longest = maxf(longest, runs[j][1] - runs[j][0])
			if j > 0:
				var still: float = runs[j][0] - runs[j - 1][1]
				lo = minf(lo, still)
				hi = maxf(hi, still)
		var name := "G5b" if lv == HoloTag.G5B else "G%d" % lv
		_ok("%s: %d bursts in 2 min, each %.2f s at most, torn (%d frames); clean, untorn, unsplit %.2f-%.2f s between" % [
			name, runs.size(), longest, torn, lo, hi],
			runs.size() >= 28 and longest <= 0.51 and torn > 0 and lo >= 2.95 and hi <= 4.1)
	DisplaySettings.reduced_motion = true
	HoloTag.glitch = 5
	var calm_rm := true
	for i in 120:
		if HoloTag.glitch_at(HoloTag.D_AFTER + i / HoloTag.G_HZ, 9004) != null:
			calm_rm = false
	_ok("reduced motion: no glitch at any level (G5 for 4 s)", calm_rm)
	DisplaySettings.reduced_motion = false
	HoloTag.glitch = dial
	Router.animate_in_harness = was_anim


## THE BOX (Jon's pick of twenty, Nov 9): the plate is the same box, and the open watched frame
## by frame: the tag never moves or changes size and is whole by `OPEN`; then steady (C-D, Nov 11).
func _box() -> void:
	print("
--- the tag's box")
	var ls := HoloTag.sentence("At zero the ship is lost; a station repairs it for credits.")
	var m := HoloTag.measure(ls)
	var sb := HoloTag.plate()
	_ok("the plate is the same box: an 8 px slice tiled, the tag's margins (%s)" % str(m),
		UITheme.tag_plate() == sb and sb.texture.get_width() == 8 and sb.get_content_margin(SIDE_LEFT) == HoloTag.PAD_H
		and sb.get_content_margin(SIDE_TOP) == HoloTag.PAD_V and m.y == ls.size() * HoloTag.LINE_H + HoloTag.PAD_V * 2 - 2)
	var tag := HoloTag.new()
	tag.set_lines(ls)
	_tree.root.add_child(tag)
	var pos := tag.position
	var steady := true
	var frames := 0
	while tag.age() < HoloTag.OPEN:
		await _tree.process_frame
		frames += 1
		steady = steady and tag.size == m and tag.position == pos
	var age := tag.age()
	var idle := age - HoloTag.OPEN
	_ok("opens over %.2f s (%d frames), the box fixed at %s, %s" % [HoloTag.OPEN, frames, str(pos), str(m)],
		frames >= 2 and steady and tag.size == m and HoloTag.OPEN <= 0.25)
	_ok("opens steady: no glitch in its first %.1f s (at %.2f s)" % [HoloTag.D_AFTER, idle],
		tag.is_processing() and HoloTag.glitch_at(idle, tag.get_instance_id()) == null
		and HoloTag.glitch_at(HoloTag.D_AFTER - 0.1, tag.get_instance_id()) == null)
	tag.queue_free()
	await _frames(2)


## A PART'S READOUT (Jon, Nov 9; its line back Nov 20): its one flavour line under the manufacturer, and the cards in
## the hover readout bob a pixel each on its own beat while the plate and the words stay put.
## THE PART'S BOX WEARS THE TAG'S LOOK AND SAYS WHAT ITS WORDS DO (Jon, Nov 28, 7): the GLITCH
## plate and its wear, and each keyword its cards print with the card's own sentence, once.
func _readout_words() -> void:
	print("
--- a part's readout: its look and its words")
	var m: ModuleData = null
	for id in DB.modules:
		var cand := DB.modules[id] as ModuleData
		for pair: Array in ModuleIcon.keyword_lines(cand):
			if String(pair[0]) == "Emergency repair" and m == null:
				m = cand
	if not _ok("a part whose card prints EMERGENCY REPAIR", m != null):
		return
	var tip := ModuleIcon.tip_for(m)
	# Measured before any layout, as the tag layer sizes its plate (Nov 28: one letter wide, 626 tall)
	var cold := tip.get_combined_minimum_size()
	_ok("measured before layout, the readout is as wide as its box and short (%s)" % cold,
		cold.x >= ModuleIcon.READOUT_W and cold.y <= 300.0)
	_tree.root.add_child(tip)
	await _frames(2)
	var ro := tip.get_child(0) as PanelContainer
	_ok("its box is on the tag's plate and wears as the tag does",
		ro.get_theme_stylebox(&"panel") is StyleBoxTexture
		and ro.get_children().any(func(n: Node) -> bool: return n is HoloTag.Wear))
	var terms: Array[String] = []
	var means: Array[String] = []
	for l in ro.find_children("Term*", "Label", true, false):
		terms.append((l as Label).text)
	for l in ro.find_children("Means*", "Label", true, false):
		means.append((l as Label).text)
	var want := ModuleIcon.keyword_lines(m)
	var ok := terms.size() == want.size() and means.size() == want.size()
	for i in mini(terms.size(), want.size()):
		ok = ok and terms[i] == String(want[i][0]).to_upper() and means[i] == String(want[i][1])
	_ok("it names each word its cards print, with what it does, once (%s)" % ", ".join(terms),
		ok and terms.has("EMERGENCY REPAIR"))
	# (Jon, Dec 17, the Exchange's part box: "Exchange box too")
	_ok("its box is as tall as its lines, not its cards (%.0f, lines %.0f, row %.0f)" % [ro.size.y,
		ro.get_combined_minimum_size().y, tip.size.y], ro.size.y <= ro.get_combined_minimum_size().y + 1.0)
	var win := Rect2(0, 0, 960, 540)
	_ok("and the whole readout still fits the window (%s)" % tip.get_combined_minimum_size(),
		tip.get_combined_minimum_size().y <= win.size.y and tip.get_combined_minimum_size().x <= win.size.x)
	var stops := tip.find_children("*", "Control", true, false).filter(
		func(n: Node) -> bool: return (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE)
	_ok("and nothing in it takes the mouse (%s)" % [stops.map(func(n: Node) -> String: return n.get_class())],
		stops.is_empty() and tip.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	tip.queue_free()


func _readout() -> void:
	print("\n--- a part's readout")
	var m: ModuleData = null
	for id in DB.modules:
		var cand := DB.modules[id] as ModuleData
		if cand.flavour != "" and cand.resolved_cards().size() >= 2:
			m = cand
			break
	if not _ok("a part with flavour on its data and two cards", m != null):
		return
	var tip := ModuleIcon.tip_for(m)
	_tree.root.add_child(tip)
	await _frames(2)
	var texts: Array[String] = []
	for l in tip.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	_ok("the readout says its name and its flavour line, once", texts.count(m.flavour) == 1
		and (texts.has(m.name.to_upper()) or texts.has(m.name)))
	var bobs := tip.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is ModuleIcon.BobCard)
	if not _ok("each card sits in its own bob holder (%d)" % bobs.size(), bobs.size() == m.resolved_cards().size()):
		tip.queue_free()
		return
	var holders: Array[Vector2] = []
	for b in bobs:
		holders.append((b as Control).position)
	var seen: Dictionary[float, bool] = {}
	var steady := true
	var within := true
	var smooth := true
	var last := INF
	var t0 := GameClock.now()
	while GameClock.now() - t0 < 1.0:
		await _tree.process_frame
		for k in bobs.size():
			var b := bobs[k] as ModuleIcon.BobCard
			steady = steady and b.position == holders[k] and tip.position == Vector2.ZERO
			var y := b.card.position.y
			within = within and absf(y) <= ModuleIcon.BobCard.SWING + 0.001
			if k == 0:
				# smooth: no frame moves the card more than a sliver (a step of a pixel would)
				smooth = smooth and (last == INF or absf(y - last) < 0.5)
				last = y
				seen[snappedf(y, 0.001)] = true
	var b0 := bobs[0] as ModuleIcon.BobCard
	var b1 := bobs[1] as ModuleIcon.BobCard
	_ok("the cards move smoothly, sub-pixel (%d distinct offsets in a second, within %.0f px); the holders never" % [
		seen.size(), ModuleIcon.BobCard.SWING], seen.size() >= 12 and smooth and within and steady)
	_ok("each on its own beat: periods %.1f and %.1f s, phases %.1f and %.1f" % [b0.period, b1.period, b0.phase, b1.phase],
		b0.period != b1.period and b0.phase != b1.phase and b0.period >= 1.6 and b1.period <= 2.4)
	_ok("none of it takes the mouse, and the cards are drawn bright, not dimmed (alpha %.2f)" % b0.card.modulate.a,
		b0.mouse_filter == Control.MOUSE_FILTER_IGNORE and b0.card.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and b0.card.modulate.a == 1.0 and (b0.card as CardView).playable)
	_ok("the row draws its pieces' shadows and sits them %d px apart" % tip.get_theme_constant("separation"),
		tip is ModuleIcon.ReadoutRow and tip.get_theme_constant("separation") >= 4)
	var icon := ModuleIcon.new()
	icon.setup(m, &"test")
	icon.position = Vector2(600, 300)
	_tree.root.add_child(icon)
	await _frames(2)
	await _hover(icon.get_global_rect().get_center())
	await _secs(TagLayer.DELAY + 0.15)
	var plate := TagLayer.instance.shown() as PanelContainer
	_ok("pointed at a part, its readout floats: no plate round it, no arrow, the row alone",
		plate != null and plate.get_theme_stylebox("panel") is StyleBoxEmpty and plate.get_child_count() == 1
		and plate.get_child(0) is ModuleIcon.ReadoutRow)
	await _hover(Vector2(480, 300))
	await _frames(3)
	icon.queue_free()
	var shelf := Widgets.module_readout(m)
	var shelf_texts: Array[String] = []
	for l in shelf.find_children("*", "Label", true, false):
		shelf_texts.append((l as Label).text)
	_ok("the module readout alone carries the line too, right under the manufacturer",
		shelf_texts.count(m.flavour) == 1
		and shelf_texts.find(m.flavour) == shelf_texts.find(DB.manufacturer_name(m.manufacturer)) + 1)
	var every := true
	for id in DB.modules:
		every = every and (DB.modules[id] as ModuleData).flavour != ""
	_ok("every part has a line", every)
	shelf.free()
	tip.queue_free()
	await _frames(2)


## THE HUD'S HULL GAUGE pointed at on LOCAL: the tag above it, clear, one sentence, no title;
## gone when the pointer leaves. Then a rich tooltip (the hull's perks) on the torn plate.
func _local_tags() -> void:
	print("\n--- a tag at the thing")
	Router.animate_in_harness = true
	h.seed_run(4242)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	for n: MapGen.MapNode in Run.map:
		if n.index > 0 and n.type == MapGen.NodeType.SYSTEM and not n.cleared \
				and n.region != MapGen.Region.FAUNA:
			Run.at = n.index
			break
	Run.map[Run.at].visited = true
	SectorScreen._approached_at = Run.at
	Router.show_local()
	await _frames(120)
	var layer := TagLayer.instance
	var gauge: Control = Router.hud._hull
	var gr := gauge.get_global_rect()
	await _hover(gr.get_center())
	await _frames(3)
	_ok("resting on the hull gauge: no tag before the delay", layer.shown() == null)
	await _secs(TagLayer.DELAY + 0.15)
	var tag := layer.shown() as HoloTag
	if not _ok("after the delay, the torn tag is up", tag != null):
		return
	var tr := Rect2(tag.global_position, tag.size)
	var screen := Rect2(Vector2.ZERO, Vector2(960, 540))
	_ok("above the gauge or below it, never on it (%s vs %s)" % [str(tr), str(gr)], not tr.intersects(gr)
		and (tr.end.y <= gr.position.y + 0.5 or tr.position.y >= gr.end.y - 0.5))
	_ok("inside the screen", screen.encloses(tr))
	_ok("the arrow points at the gauge (point %d: the tag is %s it)" % [tag.point, "above" if tag.point > 0 else "below"],
		tag.point == (1 if tr.end.y <= gr.position.y + 0.5 else -1))
	var words := ""
	for l in tag.lines:
		words += String((l as Array)[0]) + " "
	words = words.strip_edges()
	_ok("one sentence, no title: \"%s\"" % words, words == TagLayer.plain(gauge.tooltip_text) and words.count(".") == 1
		and words.to_upper() != words)
	_ok("the HUD's heat and fuel say one sentence each too",
		TagLayer.plain(Router.hud._heat.tooltip_text).count(".") == 1
		and TagLayer.plain(Router.hud._fuel.tooltip_text).count(".") == 1)
	await _hover(Vector2(480, 300))
	await _frames(3)
	_ok("pointed away, the tag is gone", layer.shown() == null)
	# a rich tooltip keeps its body, on the torn plate
	var sc := _screen()
	var box := PerkBox.new()
	box.tooltip_text = "PERKS"
	box.custom_minimum_size = Vector2(40, 20)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.position = Vector2(600, 400)
	sc.add_child(box)
	await _frames(2)
	await _hover(box.get_global_rect().get_center())
	await _secs(TagLayer.DELAY + 0.15)
	var plate := layer.shown() as PanelContainer
	_ok("a rich tooltip (the hull's perks) comes up on the plate, above the thing",
		plate != null and plate.get_child_count() >= 1 and plate.get_child(0) is Control and not plate.get_child(0) is TagLayer.PlateArrow
		and plate.get_theme_stylebox("panel") is StyleBoxTexture
		and plate.global_position.y + plate.size.y <= box.get_global_rect().position.y + 0.5)
	var sbp := plate.get_theme_stylebox("panel") as StyleBoxTexture if plate != null else null
	_ok("the plate wears the box: its slice, its margins, and the arrow pointing down at the thing",
		sbp == HoloTag.plate() and sbp.get_content_margin(SIDE_LEFT) == HoloTag.PAD_H
		and plate.get_child_count() == 2 and plate.get_child(1) is TagLayer.PlateArrow
		and (plate.get_child(1) as TagLayer.PlateArrow).point == 1)
	await _hover(Vector2(480, 300))
	await _frames(3)
	box.queue_free()
	await _frames(2)


## THE CHART (C3): JUMP a big plate with the star's name, the panel down to what decides the
## jump, the survey on the star's tag.
func _chart() -> void:
	print("\n--- the chart")
	Router.show_starchart()
	for i in 600:
		await _tree.process_frame
		if Router.current is StarchartScreen and not ZoomLadder.busy() and i > 30:
			break
	await _frames(10)
	var ch := Router.current as StarchartScreen
	if not _ok("the chart is up", ch != null):
		return
	_ok("nothing picked: the galaxy's blurb shows", ch._dest_blurb.visible and ch._dest_blurb.text != "")
	_ok("JUMP is %d px tall (at least %d), where it was 24" % [int(ch._jump.size.y), StarchartScreen.JUMP_H],
		ch._jump.size.y >= StarchartScreen.JUMP_H)
	var here: MapGen.MapNode = Run.node_at()
	var go: MapGen.MapNode = null
	var far: MapGen.MapNode = null
	for n: MapGen.MapNode in Run.map:
		# (one on a lane from here: the tag prices only a lane's jump, `MapChart.tip_lines`;
		# G2's seed put a jumpable star off the lanes first, Nov 10)
		if n.index != here.index and n.sensed and Run.can_jump_to(n) and here.links.has(n.index) and go == null:
			go = n
		if n.index != here.index and not Run.can_jump_to(n) and n.type == MapGen.NodeType.SYSTEM and far == null:
			far = n
	if not _ok("a star to jump to and one out of reach", go != null and far != null):
		return
	ch._on_node_picked(go.index)
	await _frames(3)
	var nb := ch._jump.get_theme_stylebox("normal") as StyleBoxFlat
	_ok("picked: JUMP on the ember plate, the star's name on it (\"%s\" / \"%s\")" % [ch._jump.text, ch._jump_to.text],
		ch._jump.text == "JUMP" and not ch._jump.disabled and ch._jump_to.text == MapGen.star_name(go)
		and nb != null and nb.bg_color == UITheme.EMBER)
	_ok("the name sits inside the plate", ch._jump.get_global_rect().encloses(ch._jump_to.get_global_rect()))
	_ok("the blurb is gone with a star picked", not ch._dest_blurb.visible)
	var hz := MapGen.hazards(go).size()
	# and, in sensor range, the star's own rows over them (Jon, Nov 22-23): STAR, RADIUS, MASS, TEMP,
	# LUMINOSITY, a pair's
	# BINARY, and a pulsar's beam line under its WARNING
	var star_rows := 0
	if StarchartScreen.orbits_shown(go, here):
		star_rows = 5 + (1 if ch._orbits.twin else 0) + (1 if go.type == MapGen.NodeType.PULSAR else 0)
	_ok("the panel keeps danger, fuel and warnings: %d rows for %d hazards and %d star rows" % [
		ch._rows.get_child_count(), hz, star_rows], ch._rows.get_child_count() == 2 + hz + star_rows)
	var tip := ch._chart.tip_lines(go, here)
	_ok("the star's tag is a few lines (Q1): the name, what is there, the place, danger and fuel: %s" % " / ".join(tip),
		tip.size() == 4 and tip[0] == MapGen.star_name(go) and tip[3].begins_with("DANGER") and tip[3].contains("FUEL"))
	ch._on_node_picked(far.index)
	await _frames(3)
	var db := ch._jump.get_theme_stylebox("disabled") as StyleBoxFlat
	_ok("out of reach: the refusal word on the dark plate, no name (\"%s\")" % ch._jump.text,
		ch._jump.disabled and ch._jump.text != "JUMP" and ch._jump_to.text == "" and db != null
		and db.bg_color == UITheme.VOID)
	_ok("the plate is the same size either way", ch._jump.size.y >= StarchartScreen.JUMP_H)
	# A JOB'S STAR (Jon, Nov 28, 1A): known only by its contract, the plate was grey with
	# JUMP on it and no reason.
	var job_at := -1
	for n: MapGen.MapNode in Run.map:
		for c in Contracts.board(n):
			var job: ContractData = c
			if job_at < 0 and job.at >= 0 and not Run.can_jump_to(Run.map[job.at]) \
					and not Run.holds_contract(job):
				Run.take_contract(job)
				if Run.known_only_by_contract(job.at):
					job_at = job.at
	if _ok("a signed job's star out of reach, known only by its contract", job_at >= 0):
		ch._on_node_picked(job_at)
		await _frames(3)
		var want := StarchartScreen.jump_word(Run.map[job_at], here)
		_ok("its plate is off and says why (\"%s\")" % ch._jump.text,
			ch._jump.disabled and ch._jump.text == want and want != "JUMP" and ch._jump_to.text == "")


## POINT AT A WORD (T2): in a fight, a keyword pointed at lights and its sentence sits on the
## card's picture at once; the whole-card readout is gone from the hand.
func _words() -> void:
	print("\n--- a word on a card")
	Router.show_local()
	await _frames(90)
	Router.start_combat(DB.enemies[&"cutter"], [], false, true)
	var sc: SectorScreen = null
	for i in 600:
		await _tree.process_frame
		sc = _screen()
		if sc != null and sc.fighting() and not sc._hold and not sc._opening and i > 90 \
				and sc._hand._views.size() > 0:
			break
	await _frames(60)
	sc = _screen()
	if not _ok("a fight is up with a hand", sc != null and sc.fighting() and sc._hand._views.size() > 0):
		return
	var v: CardView = null
	for cv: CardView in sc._hand._views:
		if not cv.card.keywords().is_empty():
			v = cv
			break
	if not _ok("a card with a keyword in hand", v != null):
		return
	var term := String((v.card.keywords()[0] as Array)[0])
	var meaning := String((v.card.keywords()[0] as Array)[1])
	_ok("the word is a hover target on the card ([url=%s]), the card hears it, the text takes no mouse" % term,
		v._body.text.contains("[url=%s]" % term) and v._body.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and v.mouse_filter != Control.MOUSE_FILTER_IGNORE)
	var at_word := Vector2(4.0, 4.0)
	_ok("the word is found under the pointer by measure (%s -> \"%s\"), nothing off the text" % [str(at_word), v.word_at(at_word)],
		v.word_at(at_word) == term and v.word_at(Vector2(v._body.size.x - 2.0, 36.0)) == "")
	var mm := InputEventMouseMotion.new()
	mm.position = v._body.position + at_word
	v.gui_input.emit(mm)
	await _frames(2)
	_ok("a motion over the word lights it", v.lit_word == term and sc.word_tag() != null)
	var off := InputEventMouseMotion.new()
	off.position = CardView.Z_ART.get_center()
	v.gui_input.emit(off)
	await _frames(2)
	_ok("leaving the text for the picture puts it out", v.lit_word == "" and sc.word_tag() == null)
	sc._on_card_hovered(v, true)
	await _secs(1.2)
	_ok("resting on the card opens no whole-card readout", sc.word_tag() == null
		and sc._readout_layer().get_child_count() == 0)
	v._on_word(term, true)
	await _frames(2)
	var tag := sc.word_tag() as HoloTag
	_ok("pointed at %s: its tag is up at once" % term, tag != null and v.lit_word == term)
	_ok("the word lights in the highlight colour", v._body.text.contains(UITheme.MARK.to_html(false)))
	if tag != null:
		var words := ""
		for l in tag.lines:
			words += String((l as Array)[0]) + " "
		_ok("the tag says the keyword's one sentence", words.strip_edges() == meaning)
		var art := Rect2(v.global_position + CardView.Z_ART.position, CardView.Z_ART.size)
		var tr := Rect2(tag.global_position, tag.size)
		_ok("sitting on the card's picture (%s on %s), the arrow pointing down at the words" % [str(tr), str(art)],
			tr.intersects(art) and absf(tr.end.y - art.end.y) <= 1.0 and Rect2(Vector2.ZERO, Vector2(960, 540)).encloses(tr)
			and tag.point == 1)
	v._on_word(term, false)
	await _frames(2)
	_ok("pointed off the word: the tag goes, the word is plain", sc.word_tag() == null and v.lit_word == ""
		and not v._body.text.contains(UITheme.MARK.to_html(false)))
	v._on_word(term, true)
	await _frames(1)
	v._on_hover_out()
	await _frames(2)
	_ok("leaving the card takes the tag with it", sc.word_tag() == null and v.lit_word == "")
	await _held_hand_word(sc, v)


## EVERY CARD'S MARKUP (Bank the Fire, Nov 24, "BRACE FROM HEAT]BRACE FROM HEAT[/URL]"): under the
## tags the words are `describe()`, each [url] wraps its own word once. Why: docs/why/TagTest.md#markup
func _markup() -> void:
	print("\n--- every card's keyword markup")
	var cards: Array[CardData] = []
	for k in DB.modules:
		for c in (DB.modules[k] as ModuleData).cards:
			cards.append(c)
	for row in DB.MALFUNCTIONS:
		var mc := DB.malfunction(row[0])
		if mc != null:
			cards.append(mc)
	var marks := 0
	var forms := 0
	var bad: PackedStringArray = []
	var digit := RegEx.create_from_string("[0-9\\x{1}\\x{2}]")
	for c in cards:
		var terms := PackedStringArray()
		for raw in c.keywords():
			var t := String((raw as Array)[0])
			terms.append(t)
			if digit.search(t) != null:
				marks += 1
		# Plain, every clause paying, a live number, and each word lit with its clause paying.
		var tries: Array = [[-1, PackedStringArray(), ""], [-1, terms, ""]]
		if c.damage > 0:
			tries.append([c.damage + 2, terms, ""])
		for t in terms:
			tries.append([-1, PackedStringArray([t]), t])
		for one in tries:
			forms += 1
			var why := _markup_fault(c, int(one[0]), one[1], String(one[2]))
			if why != "" and bad.size() < 6:
				bad.append("%s %s: %s" % [c.name, str(one), why])
	for b in bad:
		print("    " + b)
	_ok("no keyword holds a digit or a token's mark (%d)" % marks, marks == 0)
	# ONE DEFINITION A WORD (Jon, Nov 29): every card's sentence for a word is the same, with no number
	var said := {}
	var split: PackedStringArray = []
	for c in cards:
		for raw in c.keywords():
			var t := String((raw as Array)[0])
			var d := String((raw as Array)[1])
			if digit.search(d) != null or (said.has(t) and said[t] != d):
				split.append("%s: %s" % [t, d])
			said[t] = d
	_ok("each word has one definition across %d words, none with a number %s" % [said.size(), split],
		split.is_empty() and said.size() >= 10)
	_ok("%d cards, %d forms: every [url] closed round its own word, no token left, the words are describe()"
		% [cards.size(), forms], bad.is_empty() and cards.size() > 100)
	for nm: String in ["Bank the Fire", "Shroud", "Corona"]:
		var c := _card_named(cards, nm)
		if not _ok("%s is in the game" % nm, c != null):
			continue
		var rich := c.describe_rich()
		var fault := _markup_fault(c, -1, PackedStringArray(), "")
		print("    %s: %s" % [nm, rich])
		_ok("%s: \"%s\" whole, one [url=Brace from heat] (%s)" % [nm, c.describe(), fault],
			fault == "" and rich.count("[url=Brace from heat]") == 1)
	var bank := _card_named(cards, "Bank the Fire")
	if bank != null:
		var paid := bank.describe_rich(-1, PackedStringArray(["Brace"]))
		_ok("a paying Brace still finds its tag after the tokens: its 6 goes green",
			paid.contains(CardData.keyword_markup("Brace", true, false) + " [color=#7fb89a]6[/color]")
			and paid.count("[url=Brace]") == 1)
	_scrap_words(cards)


## CUT AND SCRAP (Dec 3): each is a hover target on the faces that print it, its one sentence with no
## number (Jon, Nov 29), and the word inside "Cuts" lights too.
func _scrap_words(cards: Array[CardData]) -> void:
	for row in [["Tear Down", "Cut", 1], ["Strip Mine", "Cut", 1], ["Smelt", "scrap", 1],
			["Slag Plate", "scrap", 1], ["Pour Slag", "scrap", 1]]:
		var c := _card_named(cards, row[0])
		if not _ok("%s is in the game" % row[0], c != null):
			continue
		var rich := c.describe_rich()
		_ok("%s: \"%s\" carries %d [url=%s] and is whole (%s)" % [row[0], c.describe(), row[2], row[1],
			_markup_fault(c, -1, PackedStringArray(), "")], rich.count("[url=%s]" % row[1]) == row[2]
			and _markup_fault(c, -1, PackedStringArray(), "") == "")
	var seams := CardData.new()
	seams.name = "Mark the Seams"
	seams.cut_more = 1
	seams.draw = 1
	var rich2 := seams.describe_rich()
	_ok("\"Your Cuts pay 1 more\" lights Cut inside Cuts (%s)" % rich2, rich2.contains(
		CardData.keyword_markup("Cut", false, false) + "s pay") and _markup_fault(seams, -1, PackedStringArray(), "") == "")
	_ok("Cut and scrap: one sentence each, no number (\"%s\" / \"%s\")" % [CardData.DEFS["Cut"], CardData.DEFS["scrap"]],
		not RegEx.create_from_string("[0-9]").search(String(CardData.DEFS["Cut"]) + String(CardData.DEFS["scrap"])))


static func _card_named(cards: Array[CardData], nm: String) -> CardData:
	for c in cards:
		if c.name == nm:
			return c
	return null


## What is wrong with one form of a card's markup, or "".
func _markup_fault(c: CardData, live: int, hot: PackedStringArray, lit: String) -> String:
	var rich := c.describe_rich(live, hot, lit)
	if rich.contains("\u0001") or rich.contains("\u0002"):
		return "a token left"
	var opens := rich.count("[url=")
	if opens != rich.count("[/url]"):
		return "%d [url= for %d [/url]" % [opens, rich.count("[/url]")]
	var whole := RegEx.create_from_string(
		"\\[url=([^\\]]*)\\]\\[u\\]\\[color=#[0-9a-f]{6}\\]([^\\[]*)\\[/color\\]\\[/u\\]\\[/url\\]")
	var wrapped := 0
	for m in whole.search_all(rich):
		if m.get_string(1) != m.get_string(2):
			return "[url=%s] round \"%s\"" % [m.get_string(1), m.get_string(2)]
		wrapped += 1
	if wrapped != opens:
		return "%d of %d [url] round a plain word" % [wrapped, opens]
	var words := RegEx.create_from_string("\\[[^\\]]*\\]").sub(rich, "", true)
	if words != c.describe(live):
		return "the words read \"%s\"" % words
	return ""


# ------------------------------------------------------------------ the GUI's hover, by hand

## The hover chain the GUI would hold now, leaf first.
var _chain: Array[Control] = []


## Headless keeps no GUI hover, so the GUI's part is done here for a pointer at `p` (global) over
## `root`: hit, chain to the first STOP, exits, enters, the motion. Why: docs/why/TagTest.md#gui-by-hand
func _gui_point(root: Control, p: Vector2) -> void:
	var chain: Array[Control] = []
	var c := _hit(root, p)
	while c != null:
		var f := _filter_of(c)
		if f != Control.MOUSE_FILTER_IGNORE:
			chain.append(c)
		if f == Control.MOUSE_FILTER_STOP or c.top_level:
			break
		c = c.get_parent_control()
	var was: Array[Control] = []
	for o in _chain:
		if is_instance_valid(o) and o.is_inside_tree():
			was.append(o)
	_chain = chain
	for o in was:
		if not chain.has(o):
			o.notification(Control.NOTIFICATION_MOUSE_EXIT)
			o.mouse_exited.emit()
	for i in range(chain.size() - 1, -1, -1):
		if is_instance_valid(chain[i]) and chain[i].is_inside_tree() and not was.has(chain[i]):
			# The notification is the control's own hover state; the GUI sends the signal itself.
			chain[i].notification(Control.NOTIFICATION_MOUSE_ENTER)
			chain[i].mouse_entered.emit()
	for h in chain:
		if not is_instance_valid(h) or not h.is_inside_tree():
			break
		var mm := InputEventMouseMotion.new()
		mm.position = h.get_global_transform().affine_inverse() * p
		mm.global_position = p
		h.gui_input.emit(mm)


## The control the GUI would hit at `p`: later children first, a clip hides, IGNORE passes through.
static func _hit(n: Node, p: Vector2) -> Control:
	if n is Window:
		return null
	if n is CanvasItem and not (n as CanvasItem).visible:
		return null
	var c := n as Control
	if c != null and c.clip_contents and not _inside(c, p):
		return null
	for i in range(n.get_child_count() - 1, -1, -1):
		var hit := _hit(n.get_child(i), p)
		if hit != null:
			return hit
	if c != null and _filter_of(c) != Control.MOUSE_FILTER_IGNORE and _inside(c, p):
		return c
	return null


static func _inside(c: Control, p: Vector2) -> bool:
	return Rect2(Vector2.ZERO, c.size).has_point(c.get_global_transform().affine_inverse() * p)


## The filter the GUI reads: IGNORE under a DISABLED `mouse_behavior_recursive`, the engine's own sum.
static func _filter_of(c: Control) -> int:
	return c.get_mouse_filter_with_override()


## A point (global) in the middle of the first keyword on the card's text, or INF.
static func _word_spot(cv: CardView) -> Vector2:
	var body := cv._body
	var hits: Array[Vector2] = []
	var term := ""
	for y in range(1, int(body.size.y), 2):
		for x in range(1, int(body.size.x), 2):
			var t := cv.word_at(Vector2(x, y))
			if t != "" and (term == "" or t == term):
				term = t
				hits.append(Vector2(x, y))
	if hits.is_empty():
		return Vector2.INF
	return body.get_global_transform() * hits[hits.size() >> 1]


## Every CardView under `n`, in tree order.
static func _views_under(n: Node, out: Array[CardView]) -> void:
	for ch in n.get_children():
		if ch is CardView:
			out.append(ch as CardView)
		_views_under(ch, out)


## The pointer held on `at` for 60 frames, a motion each frame: what moved, what went dark, what
## left. `seen` should keep the hover; `shown` gives the card the eye is on.
func _hold(root: Control, at: Vector2, seen: CardView, shown: Callable) -> Dictionary:
	var rec := {exits = 0, enters = 0, swaps = 0, moved = 0, dark = 0}
	var on_exit := func() -> void: rec.exits += 1
	var on_enter := func() -> void: rec.enters += 1
	seen.mouse_exited.connect(on_exit)
	seen.mouse_entered.connect(on_enter)
	var first := shown.call() as CardView
	var term: String = first.lit_word if first != null else ""
	var rect: Rect2 = first.get_global_rect() if first != null else Rect2()
	var body: Rect2 = first._body.get_global_rect() if first != null else Rect2()
	var was := ""
	for i in 60:
		_gui_point(root, at)
		await _tree.process_frame
		var now := shown.call() as CardView
		var line: String = "no card up"
		if now != null:
			line = "card %s body %s lit \"%s\"" % [str(now.get_global_rect()), str(now._body.get_global_rect()),
				now.lit_word]
		if line != was:
			print("    frame %d: %s (exits %d, enters %d)" % [i, line, rec.exits, rec.enters])
			was = line
		if now == null or now != first:
			rec.swaps += 1
		elif not now.get_global_rect().is_equal_approx(rect) or not now._body.get_global_rect().is_equal_approx(body):
			rec.moved += 1
		if now == null or now.lit_word != term or term == "":
			rec.dark += 1
	seen.mouse_exited.disconnect(on_exit)
	seen.mouse_entered.disconnect(on_enter)
	rec.term = term
	return rec


## A WORD HELD ON THE GALLERY'S RISEN CARD (Nov 24, "hovering over the underlined words makes
## the card vibrate"): one copy, still, its word lit. Why: docs/why/TagTest.md#held-word
func _gallery_words() -> void:
	print("\n--- a word held on the card gallery")
	Router.show_cards()
	await _frames(10)
	var g := Router.current as CardGalleryScreen
	if not _ok("the card gallery is up", g != null):
		return
	var views: Array[CardView] = []
	_views_under(g, views)
	var v: CardView = null
	for cv in views:
		var box := cv.get_parent_control()
		while box != null and not (box is ScrollContainer):
			box = box.get_parent_control()
		if not cv.card.keywords().is_empty() and box != null \
				and box.get_global_rect().encloses(cv.get_global_rect().grow(-1.0)):
			v = cv
			break
	if not _ok("a card with a keyword in the gallery's view", v != null):
		return
	_chain.clear()
	_gui_point(g, v.get_global_rect().get_center())
	await _secs(0.4)
	var pop := g.risen()
	var hit := _hit(g, v.get_global_rect().get_center())
	if not _ok("pointing at %s raises its copy (the pointer hit %s, its chain %s)" % [v.card.name,
			str(g.get_path_to(hit)) if hit != null else "nothing", str(_chain.map(func(x: Control) -> String: return x.get_class()))],
			pop != null):
		return
	var at := _word_spot(pop)
	if not _ok("a keyword found on the copy (%s)" % str(at), at != Vector2.INF and v.get_global_rect().has_point(at)):
		return
	_gui_point(g, at)
	await _frames(2)
	var rec := await _hold(g, at, v, func() -> CardView: return g.risen())
	_ok("held 60 frames on \"%s\" of %s: one copy (%d swaps), still (%d frames moved), lit every frame (%d dark), the card kept (%d exits, %d enters)"
		% [rec.term, v.card.name, rec.swaps, rec.moved, rec.dark, rec.exits, rec.enters],
		rec.swaps == 0 and rec.moved == 0 and rec.dark == 0 and rec.exits == 0 and rec.enters == 0)
	# The page's top corner, by its heading: no card there.
	_gui_point(g, g.get_global_rect().position + Vector2(2.0, 2.0))
	await _frames(2)
	_ok("pointed away, the copy goes", g.risen() == null)
	_chain.clear()


## The same hold on a card in the hand, after its lift: the lift stays, the word stays lit, its
## tag stays up, and the card never hears the pointer leave.
func _held_hand_word(sc: SectorScreen, v: CardView) -> void:
	print("\n--- a word held on a card in the hand")
	_chain.clear()
	# The card's left edge: a neighbour to its right may lie over its middle until it is raised.
	var r := v.get_global_rect()
	var heard := [0]
	var on_hover := func(_v: CardView, e: bool) -> void: heard[0] += 1 if e else 0
	v.hovered.connect(on_hover)
	_gui_point(sc, Vector2(r.position.x + 4.0, r.get_center().y))
	await _secs(0.4)
	v.hovered.disconnect(on_hover)
	_ok("the card hears the pointer arrive (%d), lifted if playable (%s -> %s)" % [heard[0], str(r.position), str(v.get_global_rect().position)],
		heard[0] == 1 and (not v.playable or v.get_global_rect().position.y < r.position.y))
	var at := _word_spot(v)
	if not _ok("a keyword found on the lifted card (%s)" % str(at), at != Vector2.INF):
		return
	_gui_point(sc, at)
	await _frames(2)
	var tag := sc.word_tag()
	var rec := await _hold(sc, at, v, func() -> CardView: return v)
	_ok("held 60 frames on \"%s\" of %s: still (%d frames moved), lit every frame (%d dark), the card kept (%d exits, %d enters)"
		% [rec.term, v.card.name, rec.moved, rec.dark, rec.exits, rec.enters],
		rec.moved == 0 and rec.dark == 0 and rec.exits == 0 and rec.enters == 0)
	_ok("its tag up the whole time, the same one", tag != null and sc.word_tag() == tag)
	_gui_point(sc, Vector2(2.0, 2.0))
	await _frames(2)
	_chain.clear()
