extends Node

## HOARD +N in the real top bar on an Orvaken medium in LOCAL, at the game's own 1920x1080 window: `what=bar` at 0, 4
## and 8 Block, `what=fit` the row with long values, `what=stills` both, `what=film` two patches ticking it down in
## the refit view, `what=hover` its tag as it draws, `what=fight` a fight opening on it. Why: docs/why/HoardHud.md#hoard-n

var _out := ""
var _h := Harness.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	DisplayServer.window_set_size(DisplaySettings.HARNESS_WINDOW)
	for i in 4:
		await RenderingServer.frame_post_draw
	Router.animate_in_harness = true
	_out = Harness.arg("out", "user://hoardhud")
	DirAccess.make_dir_recursive_absolute(_out)
	CutawayView.fixed_step = 1.0 / 30.0
	ShipView.shot_clock = 0.0
	Rng.forced = Harness.seed_arg(4242)
	Run.start_new_run(&"orvaken", int(HullData.Weight.MEDIUM))
	DevMode.enabled = Harness.arg("dev", "1") == "1"
	Sig.dev_mode_changed.emit()
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.SYSTEM and not n.cleared:
			Run.at = n.index
			n.visited = true
			SectorScreen._approached_at = n.index
			break
	Router.show_local()
	await _frames(60)
	print("hoardhud: perk %s" % Run.hull.has_perk(&"hoard"))
	match Harness.arg("what", "bar"):
		"bar":
			await _bar()
		"fit":
			await _fit()
		"stills":
			await _bar()
			await _fit()
		"film":
			await _film()
		"hover":
			await _hover()
		"fight":
			await _fight()
	_h.verdict("hoardhudshot")
	print("hoardhud: quit at frame %d" % Engine.get_frames_drawn())
	tree.quit(_h.code())


func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw
		ShipView.shot_clock += 1.0 / 30.0


## Exactly `n` scrap aboard.
func _scrap(n: int) -> void:
	Run.spend_scrap(Run.scrap_total())
	if n > 0:
		Run.store_scrap(n)
	Sig.resources_changed.emit()


## The whole window, and the top bar cut from it (the bar's rect in the window's pixels).
func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	img.save_png("%s/%s_full.png" % [_out, name])
	var k := float(img.get_width()) / get_viewport().get_visible_rect().size.x
	var r := Router.hud.get_global_rect().grow(6.0)
	var px := Rect2i(Vector2i(0, maxi(0, int(r.position.y * k))), Vector2i(img.get_width(), int(r.size.y * k)))
	img.get_region(px).save_png("%s/%s.png" % [_out, name])
	print("hoardhud: %s" % name)


## 0, 4 and 8 Block (0, 20 and 40 scrap), and its hover's words.
func _bar() -> void:
	for n in [0, 4, 8]:
		_scrap(n * Combat.HOARD_PER)
		# (long enough for the readout to finish ticking to it)
		await _frames(30 + int(HoardHud.TICK_S * 30.0 * Combat.HOARD_MAX))
		var hh := HoardHud.live
		_h._ok("scrap %d: the readout up at %s showing +%d, next fight's %d, faint only at 0" % [Run.scrap_total(),
			hh.get_global_rect() if hh != null else Rect2(), hh.shown() if hh != null else -1, HoardHud.next_block()],
			hh != null and hh.is_visible_in_tree() and hh.shown() == n and (hh.modulate.a < 1.0) == (n == 0))
		await _shoot("bar_%d" % n)


## Long values: 9999 credits, a full tank and 8 Block, heat at the cap, 3 over and 11 over, with the dev tabs and
## without, solo and in a party (PARTY, and TOWING, the co-op tow); a case known to overflow (`OVER`) is measured,
## not judged. Why: docs/why/HoardHud.md#hoard-n
func _fit() -> void:
	_scrap(8 * Combat.HOARD_PER)
	Run.credits = 9999
	Run.fuel = Run.fuel_cap()
	for party in [false, true]:
		for dev in [false, true]:
			for over in [0, 3, 11]:
				var what := "%s, %s, %s" % ["party" if party else "solo", "dev tabs" if dev else "no dev tabs",
					"heat %d over" % over if over > 0 else "heat at the cap"]
				DevMode.enabled = dev
				Sig.dev_mode_changed.emit()
				Run.towing = 1 if party else 0
				Run.heat = Run.heat_cap() + over
				Sig.resources_changed.emit()
				await _frames(30 + int(HoardHud.TICK_S * 30.0 * Combat.HOARD_MAX))
				Router.hud._tab_party.visible = party
				await _frames(4)
				await _fit_case(what, not what in OVER)


## The cases the bar overflows with HOARD +8 in it, measured Dec 16 (the last two overflowed without it too).
const OVER: Array[String] = ["party, no dev tabs, heat 11 over", "solo, dev tabs, heat 11 over", "party, dev tabs, heat at the cap",
	"party, dev tabs, heat 3 over", "party, dev tabs, heat 11 over"]


## One case: every piece of the HUD's row inside the bar and none over another, and the row's need against its clip.
func _fit_case(what: String, judged: bool) -> void:
	var hud := Router.hud
	var bar := (hud._row.get_parent() as Control).get_global_rect()
	var pieces: Array[Control] = []
	for c in hud._row.get_children():
		var k := c as Control
		if k != null and k.is_visible_in_tree() and k.size.x > 0.0:
			pieces.append(k)
	var bad: Array[String] = []
	for i in pieces.size():
		var r := pieces[i].get_global_rect()
		if not bar.encloses(r):
			bad.append("%s leaves the bar" % pieces[i].name)
		for j in range(i + 1, pieces.size()):
			if r.intersects(pieces[j].get_global_rect()):
				bad.append("%s over %s" % [pieces[i].name, pieces[j].name])
	var need := hud._row.get_combined_minimum_size().x
	var hh := HoardHud.live
	var line := "%s (heat %s, credits %d, fuel %d/%d, hoard %.0f px): the row needs %.0f of %.0f px, %.0f spare" % [
		what, hud._heat_text.text, Run.credits, Run.fuel, Run.fuel_cap(),
		hh.get_global_rect().size.x if hh != null and hh.is_visible_in_tree() else 0.0, need, bar.size.x, bar.size.x - need]
	if judged:
		for b in bad:
			print("    %s" % b)
		_h._ok(line + ", nothing over anything or off the bar", bad.is_empty() and need <= bar.size.x)
	else:
		print("  measured %s%s" % [line, "" if bad.is_empty() else ": " + ", ".join(bad)])
	await _shoot("fit_" + what.replace(", ", "_").replace(" ", "_"))


## Two patches in the refit view, 20 scrap to 10: next fight 4, 3, 2, the readout ticking to each.
func _film() -> void:
	Run.hp = int(ceil(Run.max_hp() * 0.5))
	_scrap(4 * Combat.HOARD_PER)
	Sig.ship_changed.emit()
	await _frames(20)
	var sc := Router.current as SectorScreen
	var cut := sc.open_cutaway() if sc != null else null
	if cut == null:
		print("hoardhud: the cutaway would not open")
		return
	print("hoardhud: refit view open at frame %d" % Engine.get_frames_drawn())
	await _frames(45)
	for i in 2:
		var holes := Run.open_spots()
		if holes.is_empty():
			print("hoardhud: no hole to patch")
			break
		cut._patches.press(holes[0])
		print("hoardhud: patch %d at frame %d, scrap %d, next fight %d" % [i + 1, Engine.get_frames_drawn(),
			Run.scrap_total(), HoardHud.next_block()])
		await _frames(14)
		_h._ok("patch %d: the readout ticks to +%d (shows +%d)" % [i + 1, 3 - i, HoardHud.live.shown()],
			HoardHud.live.shown() == 3 - i)
		if i == 0:
			await _shoot("film_mid")
		await _frames(40)
	await _frames(30)


## A fight opening with 23 scrap aboard: its Block arrives as 4, and no pop says it.
func _fight() -> void:
	_scrap(23)
	await _frames(20)
	Router.start_combat(DB.enemies[&"cutter"], [], true, false)
	# every pop said as it opens, with or without `-- perkshow=1`: none of them names Block
	var said: Array[String] = []
	for i in int(Harness.arg("wait", "150")):
		await _frames(1)
		for fx: CombatFx in get_tree().root.find_children("*", "CombatFx", true, false):
			for p: CombatFx.Pop in fx._pops:
				if not p.text in said:
					said.append(p.text)
	var cb := Router.combat
	_h._ok("the fight opens on Hoard's 4 Block (block %d)" % (cb.block if cb != null else -1),
		cb != null and cb.turn == 1 and cb.block == 4)
	_h._ok("no words for the Block (said: %s)" % [said], said.all(func(t: String) -> bool: return not "BLOCK" in t))
	await _shoot("fight_open")


## The hover as it draws, the pointer moved onto the readout at 0, 23 and 47 scrap: in LOCAL, then in
## the refit view. Each still is the window and the top of it, the tag's lines printed.
func _hover() -> void:
	for n in [0, 3, 47, 999, 9999]:
		_h._ok("at %d scrap the tag draws the two lines as written" % n, _two_lines(Widgets.tip(HoardHud.how(n)), n))
	for n in [0, 23, 47]:
		_scrap(n)
		await _frames(30 + int(HoardHud.TICK_S * 30.0 * Combat.HOARD_MAX))
		await _point_at_readout("local_%d" % n)
	var sc := Router.current as SectorScreen
	var cut := sc.open_cutaway() if sc != null else null
	if cut == null:
		print("hoardhud: the cutaway would not open")
		return
	await _frames(45)
	for n in [0, 23, 47]:
		_scrap(n)
		await _frames(30 + int(HoardHud.TICK_S * 30.0 * Combat.HOARD_MAX))
		await _point_at_readout("refit_%d" % n)


## The tag draws `text` as exactly `HoardHud.how_lines(scrap)`, no line split by the wrap.
static func _two_lines(text: String, scrap: int) -> bool:
	var drawn := HoloTag.sentence(TagLayer.plain(text)).map(func(l: Array) -> String: return l[0])
	return drawn == Array(HoardHud.how_lines(scrap))


## The pointer onto the readout's middle with a motion event (as `UiHighlightShot` moves it), the tag given time to
## open, two stills, the pointer moved off again.
func _point_at_readout(name: String) -> void:
	var hh := HoardHud.live
	if hh == null or not hh.is_visible_in_tree():
		print("hoardhud: %s: no readout" % name)
		return
	var k := float(get_window().size.x) / get_viewport().get_visible_rect().size.x
	await _move_pointer(hh.get_global_rect().get_center() * k)
	await _frames(int((TagLayer.DELAY + HoloTag.OPEN) * 30.0) + 12)
	var tag := TagLayer.instance._tag if TagLayer.instance != null else null
	var lines := HoloTag.sentence(TagLayer.plain(hh.tooltip_text))
	_h._ok("%s: the tag is up under the readout with the hold's sum" % name, tag != null and UiRect.of(tag).position.y
		>= hh.get_global_rect().end.y and _two_lines(hh.tooltip_text, Run.scrap_total()))
	print("hoardhud: %s: scrap %d, tag %s, %d lines: %s" % [name, Run.scrap_total(),
		UiRect.of(tag) if tag != null else "NOT UP", lines.size(), " / ".join(lines.map(func(l: Array) -> String: return l[0]))])
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	img.save_png("%s/%s_full.png" % [_out, name])
	var bottom := (UiRect.of(tag).end.y if tag != null else 60.0) + 12.0
	img.get_region(Rect2i(0, 0, img.get_width(), mini(img.get_height(), int(bottom * k)))).save_png("%s/%s.png" % [_out, name])
	await _move_pointer(Vector2(get_window().size) * 0.5)
	await _frames(6)


func _move_pointer(at: Vector2) -> void:
	get_tree().root.warp_mouse(at)
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	Input.parse_input_event(mm)
	await _frames(2)
