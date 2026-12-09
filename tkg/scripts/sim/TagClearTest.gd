extends Node

## YOUR SHIP'S TAGS STAND CLEAR OF YOUR SHIP (Jon, Dec 8): every flyable hull idle on LOCAL, no tag
## within `ShipChoices.LEAD` of the ship as drawn, turrets and flame too, on any frame of the bob.
##   tools/dev/godot.sh --headless --fixed-fps 60 --path tkg -- sheet=TagClearTest [shots=<dir>]
## Why: docs/why/TagClearTest.md#test-purpose

var h := Harness.new()
var _tree: SceneTree
## Frames each ship is watched, tags up: two of the bob's swings at its slowest.
const WATCH := 150


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await Harness.frames(_tree, 2)
	Router.animate_in_harness = true
	var out := Harness.arg("shots")
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	var ships := 0
	for m in Unlocks.CHAIN:
		if not DB.has_own_hulls(m):
			continue
		for wt in [HullData.Weight.LIGHT, HullData.Weight.MEDIUM, HullData.Weight.HEAVY]:
			ships += 1
			await _ship(m, wt, out)
	_ok("%d ships flown (every flyable manufacturer's three weights)" % ships, ships >= 9)
	Router.animate_in_harness = false
	h.verdict("tagcleartest")
	_tree.quit(h.code())


func _ship(m: StringName, wt: HullData.Weight, out: String) -> void:
	var name := "%s %s" % [m, HullData.weight_name(wt).to_lower()]
	Rng.forced = 4242
	Run.start_new_run(m, int(wt))
	Router.show_local()
	var ov: ShipChoices = null
	var f := 0
	while f < 600:
		await _tree.process_frame
		f += 1
		var sc := Router.current as SectorScreen
		var d: LocalEventDrawer = sc.get("_events") if sc != null else null
		ov = d.get("_ship") as ShipChoices if d != null else null
		if ov != null and float(ov.get("_on_ship")) >= 1.0 and not _tags(ov).is_empty():
			break
	if not _ok("%s: LOCAL up with its tags faded in (%d frames)" % [name, f], ov != null and not _tags(ov).is_empty()):
		return
	var sv := (Router.current as SectorScreen)._view.ship_view()
	var worst := INF
	var worst_what := ""
	var moved := false
	var first: Array[Rect2] = []
	for t in _tags(ov):
		first.append(t.get_global_rect())
	for i in WATCH:
		await _tree.process_frame
		# (the ship as drawn this frame, bob and all: the hull's ink and every part on it, and the flame)
		var ship := _drawn_now(sv)
		var k := 0
		for t in _tags(ov):
			var r := t.get_global_rect()
			moved = moved or (k < first.size() and not r.is_equal_approx(first[k]))
			k += 1
			var gap := _gap(r, ship)
			if gap < worst:
				worst = gap
				worst_what = "%s %s vs ship %s" % [t.verb, r, ship]
	_ok("%s: every tag stands %.0f px or more off the ship as drawn, turrets and flame too (closest %.1f: %s)" % [
		name, ShipChoices.LEAD, worst, worst_what], worst >= ShipChoices.LEAD)
	_ok("%s: and no tag moves with the bob" % name, not moved)
	# the tutorial's cue on a tag lights its own box, no bigger: it clears the ship as the tag does
	var t0: ShipChoices.Tag = _tags(ov)[0]
	var size0 := t0.size
	t0.cue = 1.0
	t0.queue_redraw()
	await _tree.process_frame
	_ok("%s: a lit tag (the cue) keeps its box (%s)" % [name, t0.size], t0.size == size0)
	if out != "":
		await RenderingServer.frame_post_draw
		_tree.root.get_texture().get_image().save_png("%s/%s_%s_lit.png" % [out, m, HullData.weight_name(wt).to_lower()])
	t0.cue = 0.0
	t0.queue_redraw()
	if out != "":
		await _tree.process_frame
		await RenderingServer.frame_post_draw
		_tree.root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, m, HullData.weight_name(wt).to_lower()])


## The labels on your ship's parts (not the reward stack), shown.
static func _tags(ov: ShipChoices) -> Array[ShipChoices.Tag]:
	var out: Array[ShipChoices.Tag] = []
	for mk in ov._marks:
		if mk.part != &"" and mk.tag.is_visible_in_tree() and mk.tag.modulate.a > 0.5:
			out.append(mk.tag)
	return out


## The ship as drawn now, global px: `fitted_rect_global` (the hull's ink and its parts, where the bob
## has them this frame) and each engine's cruise flame box.
static func _drawn_now(sv: ShipView) -> Rect2:
	var r := sv.fitted_rect_global()
	var xf := sv.get_global_transform()
	var px := float(sv._k) * (0.5 if sv._half else 1.0)
	for b: Rect2 in sv.flame_reach():
		var a := xf * sv.canvas_to_local(b.position)
		r = r.merge(Rect2(a, Vector2.ZERO).expand(xf * (sv.canvas_to_local(b.position) + b.size * px)))
	return r


## How far apart two boxes are (0 touching, negative overlapping, by the shallower axis).
static func _gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(b.position.x - a.end.x, a.position.x - b.end.x)
	var dy := maxf(b.position.y - a.end.y, a.position.y - b.end.y)
	return maxf(dx, dy)
