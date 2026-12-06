extends Node

## THE HALLS' LAMP SOUNDS (Jon, Dec 6): only the picked halls have them; nothing sounds while no lamp flickers;
## the tired lamp and a forced E4 start the cue on the tick the lamp drops; the tube is heard while lit and let go
## after; the relay clacks on each change alone. Headless, on the real station screen. Row in docs/tests.md.
## Why: docs/why/StationSound.md#lamps

const LEVELS := {
	MapGen.Development.UNCLAIMED: "unclaimed", MapGen.Development.OUTPOST: "outpost",
	MapGen.Development.SETTLEMENT: "settlement", MapGen.Development.CITY: "city", MapGen.Development.CAPITAL: "capital",
}
const PICK := {"unclaimed": &"lamp_tube", "outpost": &"lamp_tube", "settlement": &"lamp_tube", "city": &"lamp_relay",
	"capital": &""}
const CUES: Array[StringName] = [&"lamp_tube", &"lamp_relay"]

var h := Harness.new()
var _tree: SceneTree
## Each lamp's last tick under LAMP_HOLD, while it has not held TUBE_TAIL s since (across one hall's watches).
var _low_at: Dictionary[int, float] = {}


func _ready() -> void:
	_tree = get_tree()
	_run.call_deferred()


func _run() -> void:
	await Harness.frames(_tree, 2)
	StationSound.record = true
	_plans()
	for dev: int in LEVELS:
		await _hall(dev)
	StationSound.record = false
	h.verdict("yardlampsoundtest")
	_tree.quit(h.code())


## Only the picked halls' yards have a lamp cue, each its own one; no other deck at any tier has one.
func _plans() -> void:
	var bad: Array[String] = []
	for dk: StringName in [&"prom", &"yard", &"exch", &"board", &"lab"]:
		for tr in StationSound.TIERS:
			var m: Dictionary = StationSound.plan_of(dk, tr).get("map", {})
			for c in CUES:
				var want: bool = dk == &"yard" and PICK[tr] == c
				if m.has(String(c)) != want:
					bad.append("%s:%s %s %s" % [dk, tr, c, "missing" if want else "there"])
				for f: Variant in (m.get(String(c), {}) as Dictionary).get("files", []):
					if not ResourceLoader.exists(StationSound.DIR % str(f)):
						bad.append("%s missing on disk" % f)
	h._ok("the lamp cues are in the picked halls' yards alone (tube: unclaimed, outpost, settlement; relay: city) %s" % [
		bad], bad.is_empty())


func _yard(dev: int) -> YardScene:
	Rng.forced = 4242 + dev
	Run.start_new_run(&"korvan", 1)
	await Harness.frames(_tree, 2)
	var here: MapGen.MapNode = Run.node_at()
	here.type = MapGen.NodeType.STATION
	here.development = dev as MapGen.Development
	here.security = 4
	here.berths.clear()
	here.manufacturer = &""
	Router.park_at_station(here)
	Router.show_station()
	await Harness.frames(_tree, 2)
	var scr := Router.current as StationScreen
	if scr == null:
		return null
	scr._show_tab(&"services")
	while scr.deck_changing():
		await _tree.process_frame
	await Harness.frames(_tree, 10)
	return scr.deck_room(&"services") as YardScene


func _hall(dev: int) -> void:
	var lv: String = LEVELS[dev]
	var y := await _yard(dev)
	if not h._ok("%s: the Shipyard is up" % lv, y != null and y.light != null):
		return
	# (no rare event but the one forced here)
	y._next_ev = 1e9
	var cue: StringName = PICK[lv]
	var L := y.light
	_low_at.clear()
	if L.tired >= 0:
		await _watch(lv, y, cue, 16.0, "the tired lamp")
	else:
		await _watch(lv, y, cue, 12.0, "no lamp flickering")
	if L.flickable().is_empty():
		h._ok("%s: no lamp can flicker, so no E4" % lv, not y.fire("E4", y._t))
		return
	y.fire("E4", y._t)
	await _watch(lv, y, cue, 4.0, "E4 forced")


## `secs` of the yard's clock, each tick's lamp levels against what the deck started on it.
func _watch(lv: String, y: YardScene, cue: StringName, secs: float, what: String) -> void:
	var ss := StationSound.shared()
	var L := y.light
	var n0 := ss.starts.size()
	var t0 := y._t
	var last := -1.0
	var drops: Array[Vector2] = []
	var flips: Array[Vector2] = []
	var lit: Dictionary[int, bool] = {}
	var gate_ok := true
	var low_at := _low_at
	var released := 0
	var gone := true
	while y._t - t0 < secs:
		await _tree.process_frame
		if y._t == last:
			continue
		last = y._t
		for i in L.ceil_idx.size():
			var w := L.flick_w(i, y._t)
			var was := lit.get(i, true) as bool
			var now := w > 0.5 if absf(w - 0.5) > 0.2 else was
			if now != was:
				flips.append(Vector2(y._t, i))
			lit[i] = now
			# (a dropout: the lamp under LAMP_HOLD after it held TUBE_TAIL s or more since it was last under)
			var v: StationSound.Voice = ss._loops.get(StringName("lamp%d" % i))
			if w < StationSound.LAMP_HOLD:
				if not low_at.has(i):
					drops.append(Vector2(y._t, i))
				low_at[i] = y._t
				if cue == &"lamp_tube":
					gate_ok = gate_ok and v != null and v.level == (1.0 if w > StationSound.LAMP_LIT else 0.0)
			elif low_at.has(i) and y._t - float(low_at[i]) >= StationSound.TUBE_TAIL:
				low_at.erase(i)
				released += 1
				gone = gone and v == null
	var got: Array[Dictionary] = []
	for s: Dictionary in ss.starts.slice(n0):
		if StringName(s["id"]) in CUES:
			got.append(s)
	var other := got.filter(func(s: Dictionary) -> bool: return StringName(s["id"]) != cue)
	var times: Array = got.map(func(s: Dictionary) -> String: return "%.3f" % float(s.get("yt", -1.0)))
	print("  %s, %s: %d lamp drops %s, %d changes, cues %s at %s" % [lv, what, drops.size(), drops, flips.size(),
		got.map(func(s: Dictionary) -> String: return String(s["id"])), times])
	if cue == &"":
		h._ok("%s, %s: no lamp cue (%d)" % [lv, what, got.size()], got.is_empty())
		return
	h._ok("%s, %s: no other hall's cue %s" % [lv, what, other], other.is_empty())
	if drops.is_empty():
		h._ok("%s, %s: nothing flickers, nothing sounds (%d cues)" % [lv, what, got.size()], got.is_empty())
		return
	if cue == &"lamp_tube":
		# one buzz a dropout, started on the tick the lamp first drops, full while it is lit, silent while dark
		var at_drop := got.size() == drops.size()
		for k in mini(got.size(), drops.size()):
			at_drop = at_drop and is_equal_approx(float(got[k]["yt"]), drops[k].x) and int(got[k]["lamp"]) == int(drops[k].y)
		h._ok("%s, %s: the tube starts on each dropout's first dark tick (%d of %d)" % [lv, what, got.size(), drops.size()],
			at_drop)
		h._ok("%s, %s: the tube is heard while the lamp is lit and not while it is dark" % [lv, what], gate_ok)
		h._ok("%s, %s: once the lamp holds, the tube is let go (%d times)" % [lv, what, released], gone and released > 0)
	else:
		# a clack on each change of the lamp (lit to dark, dark to lit), on that tick, RELAY_GAP s apart at least
		var want: Array[String] = []
		var prev := -INF
		for f in flips:
			if f.x - prev >= StationSound.RELAY_GAP:
				want.append("%.3f:%d" % [f.x, int(f.y)])
				prev = f.x
		var heard: Array = got.map(func(s: Dictionary) -> String: return "%.3f:%d" % [float(s["yt"]), int(s["lamp"])])
		h._ok("%s, %s: the relay clacks on the lamp's changes alone (%d clacks, %d changes)" % [lv, what, got.size(),
			flips.size()], not want.is_empty() and heard == want)
