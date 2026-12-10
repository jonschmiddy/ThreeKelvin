class_name HangarCues
extends RefCounted

## WHEN EACH HANGAR SOUND STARTS: every cue of the sound3 cue map tied to the life event it belongs to, read
## off the room's own life functions (the frame the action shows), never off the cue map's times. Levels,
## lanes and priorities are the cue map's (`tk-scratch/shipselect/sound3/out/cues.json`, Jon's A mixes).
## Why: docs/why/HangarSound.md#cues

enum Kind { SHOT, SPAN }
enum Sync { ONSET, HIT }

const KF := preload("res://scripts/ui/ShipRoomKorvanFilm.gd")
const SC := preload("res://scripts/ui/ShipRoomThalpyrCycle.gd")
## The mixer's hero lift per room (concept A's 4 dB, Old A's extra 5.5).
const HERO_DB := {&"korvan": 4.0, &"thalpyr": 4.0, &"old": 9.5, &"probate": 4.0}
## The flicker as Jon set it: the cue map's gains + flick_1.wav's 12.2 dB over them + his 10 dB.
## Why: docs/why/HangarSound.md#flicker-and-buzz
const FLICK_DB := 12.2 + 10.0
const FLICK_GAIN := {&"dip": -10.0, &"out": -4.0, &"back": -12.0}
## The buzz: -9.8 dB vs the bed (the lamp's lane) + Jon's 10 dB.
const BUZZ_DB := -9.8 + 10.0
## The rooms' air sounds (Jon, Dec 5: "SOLARI B", "OLD B"): Thalpyr's quench, Old's drips and brownout, dB vs the bed,
## each set by capture to the level the air3 audition gave it. Why: docs/why/HangarSound.md#air
const AIR_GAIN := {&"quench": 6.7, &"drip": -5.2, &"dip": 7.3}
## Their darkness: the audition's low-pass (quench 3.5 kHz with its depth, dip 6 kHz, drips 4.6 kHz) at crispness B2.
const AIR_DARK := {&"quench": 0.546, &"drip": 0.543, &"dip": 0.0}


## One sound a room's life starts: `at` is when its action first shows on the room's clock (s into the loop).
class Cue:
	var id: StringName
	var kind := Kind.SHOT
	var at := 0.0
	## A span's end (may pass the loop's end: it wraps).
	var end := 0.0
	var x := 480.0
	var y := 300.0
	var files: Array[StringName] = []
	## dB vs the bed, the hero lift in.
	var gain := 0.0
	var hero := false
	var prio := 0
	var dark := 0.0
	var sync := Sync.ONSET
	## A pour is cut `cut` s in, faded over 0.6 s after it (the mixer's).
	var cut := 0.0
	## How long a crew shot counts against the two at once.
	var dur := 1.4
	## -1 every lap; 0 or 1 on even or odd laps only (Thalpyr's big pour alternates).
	var lap := -1
	## Its place among the cues of its id in a lap, and how many there are (the variation's occurrence).
	var n := 0
	var per := 1
	## Extra variation key: the flicker's place in the lamp's schedule.
	var k := -1
	## Its own period, s (0: the plan's loop): Probate's welders and tired lamp run on clocks the line's loop does
	## not divide. `at` is then its place in that period.
	var every := 0.0
	## Its pitch before the variation (Probate's welders: each his own).
	var pitch := 1.0
	## A span's fade in and out, s.
	var fin := 0.05
	var fout := 0.25
	## The air dial it belongs to (`RoomAtmos.amount`): it sounds only while the room's air draws it.
	var air: StringName = &""
	## Its level follows the room's `sound_level(follow)` each frame (Old's brownout: how deep the lamp sags).
	var follow: StringName = &""


## A steady layer: a loop under the room (bed layer, hum, buzz, a moving source).
class Layer:
	var id: StringName
	var file: StringName
	var gain := 0.0
	var dark := 0.0
	var wet := 0.0
	var x := 480.0
	var pan_k := 0.0
	## Its level 0..1 and x each frame, from the room (null: 1 and `x`).
	var level: Callable = Callable()
	var at_x: Callable = Callable()
	## Played at the room clock's place in it (the buzz, three lamp cycles long).
	var synced := false
	var crew := false


## A room's whole plan.
class Plan:
	var room: StringName
	var loop := 30.0
	var beds: Array[StringName] = []
	var seg := 15.0
	var air: StringName
	var cues: Array[Cue] = []
	var layers: Array[Layer] = []
	var hero_db := 4.0
	## The beds' slow drift, s a cycle (0: twice the loop, three times a short one).
	var drift := 0.0
	## The drips' sound (Old's): one shot a landing, started by the air's own drops (`HangarSound._drips`), not baked.
	var drip: Cue = null


## Each room's cues, worked out offline by `-- sheet=HangarCuesBake` (90 to 165 ms a room, a hitch at first show).
## HangarSoundTest fails when a life changes and BAKED was not rebaked. Why: docs/why/HangarSound.md#baked-cues
const BAKED := "res://assets/audio/hangar/cues.json"
const REBAKE := "python tools/dev/hangar_sound.py plans"
## A cue's fields as BAKED stores them.
const FIELDS: Array[String] = ["id", "kind", "at", "end", "x", "y", "files", "gain", "hero", "prio", "dark", "sync",
	"cut", "dur", "lap", "n", "per", "k", "every", "pitch", "fin", "fout", "air", "follow"]
## BAKED read once a run: each room's cues.
static var _baked: Dictionary[StringName, Array] = {}


## The rooms with a sound plan: all four (Probate's since Jon's Dec 2 pick, mix B with welders W1).
const SOUNDED: Array[StringName] = [&"korvan", &"thalpyr", &"old", &"probate"]


static func has_plan(id: StringName) -> bool:
	return id in SOUNDED


## The room's plan: its layers built on its life, its cues the baked ones.
static func plan_for(r: ShipRoom) -> Plan:
	var p := _plan(r, false)
	p.cues.assign(baked(r.id))
	return p


## The room's plan with its cues worked out from its life (the baker and the test; slow).
static func compute(r: ShipRoom) -> Plan:
	var p := _plan(r, true)
	_count(p)
	return p


static func _plan(r: ShipRoom, cues: bool) -> Plan:
	var p := Plan.new()
	p.room = r.id
	p.hero_db = float(HERO_DB.get(r.id, 4.0))
	match r.id:
		&"korvan":
			_korvan(p, r as ShipRoomKorvan, cues)
		&"thalpyr":
			_thalpyr(p, r as ShipRoomThalpyr, cues)
		&"old":
			_old(p, r as ShipRoomOld, cues)
		&"probate":
			_probate(p, r as ShipRoomProbate, cues)
	return p


## A room's baked cues (none, and an error, when BAKED lacks it).
static func baked(id: StringName) -> Array[Cue]:
	if _baked.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(BAKED))
		if d is Dictionary:
			for room: String in d:
				if d[room] is Array:
					var cs: Array[Cue] = []
					for row: Variant in d[room]:
						cs.append(cue_of(row as Dictionary))
					_baked[StringName(room)] = cs
	if not _baked.has(id):
		push_error("HangarCues: %s has no cues for %s; run %s" % [BAKED, id, REBAKE])
		return []
	var out: Array[Cue] = []
	out.assign(_baked[id])
	return out


## A cue as one row of BAKED.
static func row_of(c: Cue) -> Dictionary[String, Variant]:
	var d: Dictionary[String, Variant] = {}
	for f in FIELDS:
		var v: Variant = c.get(f)
		if f == "files":
			v = Array(c.files).map(func(s: StringName) -> String: return String(s))
		elif v is StringName:
			v = String(v)
		d[f] = v
	return d


static func cue_of(d: Dictionary) -> Cue:
	var c := Cue.new()
	for f in FIELDS:
		if not d.has(f):
			continue
		var v: Variant = d[f]
		match typeof(c.get(f)):
			TYPE_INT:
				c.set(f, int(v))
			TYPE_FLOAT:
				c.set(f, float(v))
			TYPE_BOOL:
				c.set(f, bool(v))
			TYPE_STRING_NAME:
				c.set(f, StringName(str(v)))
			TYPE_ARRAY:
				for s: Variant in v:
					c.files.append(StringName(str(s)))
	return c


## Where two cue lists differ ("" when they are the same: every field, times within a microsecond).
static func diff(want: Array[Cue], got: Array[Cue]) -> String:
	if want.size() != got.size():
		return "%d cues, baked %d" % [want.size(), got.size()]
	for i in want.size():
		var a := row_of(want[i])
		var b := row_of(got[i])
		for f in FIELDS:
			var same: bool = absf(float(a[f]) - float(b[f])) < 1e-6 if a[f] is float else a[f] == b[f]
			if not same:
				return "cue %d (%s) %s: %s, baked %s" % [i, a["id"], f, a[f], b[f]]
	return ""


## The mixer's lanes: 0 at the front lane (row 400), 1 at the wall's foot, up to 1.4 for the decks.
static func depth_of(y: float) -> float:
	return clampf((400.0 - y) / 190.0, 0.0, 1.4)


static func _count(p: Plan) -> void:
	var seen: Dictionary[StringName, int] = {}
	p.cues.sort_custom(func(a: Cue, b: Cue) -> bool: return a.at < b.at)
	for c in p.cues:
		c.n = seen.get(c.id, 0)
		seen[c.id] = c.n + 1
	for c in p.cues:
		c.per = seen[c.id]


static func _cue(p: Plan, id: StringName, at: float, x: float, y: float, files: Array[StringName], gain: float) -> Cue:
	var c := Cue.new()
	c.id = id
	c.at = fposmod(at, p.loop)
	c.x = x
	c.y = y
	c.files = files
	c.gain = gain
	p.cues.append(c)
	return c


static func _hero(p: Plan, c: Cue) -> Cue:
	c.hero = true
	c.gain += p.hero_db
	return c


static func _span(p: Plan, id: StringName, ab: Vector2, x: float, y: float, files: Array[StringName], gain: float,
		prio: int, dark: float) -> Cue:
	var c := _cue(p, id, ab.x, x, y, files, gain)
	c.kind = Kind.SPAN
	c.end = c.at + (ab.y - ab.x)
	c.prio = prio
	c.dark = dark
	return c


# ------------------------------------------------------------------ finding the life's events
## Each instant over [0, loop) that `on` turns true: sampled every `step` (half the shortest life state, a 30 fps
## frame), then halved to a tenth of a ms.
static func edges(on: Callable, loop: float, step: float = 1.0 / 60.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := int(ceilf(loop / step))
	var was := bool(on.call(loop - step))
	for i in n:
		var t := i * step
		var now := bool(on.call(t))
		if now and not was:
			out.append(_refine(on, t - step, t))
		was = now
	return out


static func _refine(on: Callable, a: float, b: float) -> float:
	for i in 14:
		var m := (a + b) * 0.5
		if bool(on.call(m)):
			b = m
		else:
			a = m
	return b


## The runs over [0, loop) where `on` holds, each (start, end); one that runs over the wrap ends past `loop`.
static func spans(on: Callable, loop: float, step: float = 1.0 / 60.0) -> Array[Vector2]:
	var ups := edges(on, loop, step)
	var downs := edges(func(t: float) -> bool: return not bool(on.call(t)), loop, step)
	var out: Array[Vector2] = []
	for a in ups:
		var b := INF
		for d in downs:
			var e := d if d > a else d + loop
			b = minf(b, e)
		out.append(Vector2(a, b))
	return out


# ------------------------------------------------------------------ Korvan's Parts depot (mix18 on a 30 s clock)
## The life draws film frame pyround(t x 30): a state at room time t is the state at that frame.
static func _kf(t: float) -> float:
	return float(KF.pyround(t * 30.0) % KF.NF) / 30.0


static func _korvan(p: Plan, r: ShipRoomKorvan, cues: bool) -> void:
	KF.ensure()
	p.loop = KF.T
	p.beds.assign([&"k_bed_1", &"k_bed_2"])
	p.seg = 15.0
	p.air = &"k_air_1"
	_korvan_moves(p)
	if cues:
		_korvan_shots(p)
		_korvan_crew(p, r)


static func _korvan_shots(p: Plan) -> void:
	var crane: Array[StringName] = [&"k_crane_1", &"k_crane_2"]
	var door: Array[StringName] = [&"k_door_1", &"k_door_2"]
	# the crane brakes mid hall on each 15 s pass: the first frame it is at its slowest (two frames tie)
	var xs: Array = KF.D["crane"]["x"]
	for pass_i in 2:
		var best := -1
		var lo := INF
		for f in range(pass_i * 450 + 60, pass_i * 450 + 390):
			var v := absf(float(xs[(f + 1) % KF.NF]) - float(xs[f]))
			if v < lo - 1e-4:
				lo = v
				best = f
		var c := _hero(p, _cue(p, &"crane.brake", (best - 0.5) / 30.0, float(xs[best]), 120, crane, 0.0 if pass_i == 0 else -3.0))
		c.sync = Sync.HIT
	# the loading door: rolls up, then down (its panel's first and last moving frames)
	var opening := func(t: float) -> float: return KF.opening(KF.win(_kf(t), KF.DOOR_AT))
	for e in edges(func(t: float) -> bool: return float(opening.call(t)) > 0.0, p.loop):
		_hero(p, _cue(p, &"door.open", e, 560, 200, door, 0.0))
	var closing := func(t: float) -> bool:
		var o := float(opening.call(t))
		return o > 0.0 and o < 1.0 and float(opening.call(t - 1.0)) >= 1.0
	for e in edges(closing, p.loop):
		_hero(p, _cue(p, &"door.close", e, 560, 200, door, -5.0))
	# the engine test lights, and the hall's lamps sag under its draw (the first frame they dim and stay dim)
	var burn := func(t: float) -> bool: return KF.burn(KF.win(_kf(t), KF.ENGINE_AT)) > 0.0
	for e in edges(burn, p.loop):
		_cue(p, &"engine.spool", e, KF.PX, KF.PY, [&"engine_1"], -9.0).dark = 0.75
	var sag := func(t: float) -> bool:
		var f := _kf(t)
		return _sagging(f) and _sagging(f + 1.0 / 30.0) and _sagging(f + 2.0 / 30.0) and bool(burn.call(t))
	for e in edges(sag, p.loop):
		_cue(p, &"lamps.sag", e, 480, 60, [&"sag_1"], -12.0).dark = 0.6


static func _sagging(tf: float) -> bool:
	var row: Array = (KF.D["lamps"] as Array)[KF.pyround(tf * 30.0) % KF.NF]
	var s := 0.0
	for v: Variant in row:
		s += float(v)
	return s / 10000.0 / float(row.size()) < 0.99


static func _korvan_crew(p: Plan, r: ShipRoomKorvan) -> void:
	var weld: Array[StringName] = [&"weld_1", &"weld_2"]
	var grind: Array[StringName] = [&"grind_1", &"grind_2"]
	for ab in spans(func(t: float) -> bool: return KF.weld_pose(fposmod(_kf(t), 10.0)).y == 1, p.loop):
		_span(p, &"crew.weld.lift", ab, 465, 342, weld, -6.0, 4, 0.7)
	for sp: Dictionary in KF.K["weld8"]:
		var is_grind: bool = sp["kind"] == "grind"
		var on := func(t: float) -> bool: return KF.weld_state(sp, _kf(t)).y > 0.5
		for ab in spans(on, p.loop):
			if is_grind:
				_span(p, &"crew.grind.ladder", ab, float(sp["tip"][0]), 372, grind, -9.0, 3, 0.75)
			else:
				_span(p, &"crew.weld.ladder", ab, float(sp["tip"][0]), 372, weld, -9.0, 2, 0.7)
	for ab in spans(func(t: float) -> bool: return KF.in_any(_kf(t), KF.GRIND), p.loop):
		_span(p, &"crew.grind.bench", ab, 52, 302, grind, -16.0, 1, 0.8)
	# the courier sets his two crates down (the frame each stops being carried), and the drones the deck's crate
	var crate: Array[StringName] = [&"crate_1", &"crate_2"]
	var gains := [-4.0, -5.0]
	var set_n := 0
	for i in 2:
		var down := func(t: float) -> bool:
			var cs := r.front.crates_at(fposmod(_kf(t), 30.0))
			return cs.size() > i and cs[i].z < 0.5
		for e in edges(down, p.loop, 1.0 / 30.0):
			var cs := r.front.crates_at(fposmod(_kf(e), 30.0))
			if cs.size() <= i or not _was_carried(r, i, e):
				continue
			var c := _cue(p, &"crew.crate.set", e, cs[i].x + 7.0, cs[i].y + 7.0, crate, gains[mini(set_n, 1)])
			set_n += 1
			c.sync = Sync.HIT
			c.prio = 5
			c.dark = 0.4
	var landed := func(t: float) -> bool:
		var tc := KF.win(_kf(t), KF.DOOR_AT)
		return ShipRoomKorvanBack.stack_crate_shown(tc) and not ShipRoomKorvanBack.stack_crate_shown(tc - 0.1)
	for e in edges(landed, p.loop):
		var c := _cue(p, &"crew.crate.set", e, 527, 40, crate, -16.0)
		c.sync = Sync.HIT
		c.prio = 5
		c.dark = 0.4


## Was crate i in the courier's hands just before `t`?
static func _was_carried(r: ShipRoomKorvan, i: int, t: float) -> bool:
	var cs := r.front.crates_at(fposmod(_kf(t - 1.0 / 30.0), 30.0))
	return cs.size() > i and cs[i].z > 0.5


static func _korvan_moves(p: Plan) -> void:
	var vmax := 0.0
	var xs: Array = KF.D["crane"]["x"]
	for f in KF.NF:
		var v := absf(float(xs[(f + 1) % KF.NF]) - float(xs[f]))
		if v < 200.0:
			vmax = maxf(vmax, v)
	var crane := Layer.new()
	crane.id = &"crane.travel"
	crane.file = &"crane_travel_1"
	crane.gain = -8.0 - 7.0 * depth_of(120)
	crane.dark = 0.5 + 0.25
	crane.wet = 0.35 + 0.35
	crane.pan_k = 0.7
	crane.at_x = func(t: float) -> float: return float(xs[KF.pyround(t * 30.0) % KF.NF])
	crane.level = func(t: float) -> float:
		var f := KF.pyround(t * 30.0) % KF.NF
		var v := absf(float(xs[(f + 1) % KF.NF]) - float(xs[f]))
		return (v / vmax if v < 200.0 else 0.0) * _on_screen(float(xs[f]))
	p.layers.append(crane)
	var fork := Layer.new()
	fork.id = &"forklift.cross"
	fork.file = &"fork_1"
	fork.gain = -10.0 - 7.0 * depth_of(KF.FORK_LANE)
	fork.dark = minf(1.0, 0.75 + 0.25 * depth_of(KF.FORK_LANE))
	fork.wet = 0.35 + 0.35 * depth_of(KF.FORK_LANE)
	fork.pan_k = 0.7
	var fork_at := func(t: float) -> float:
		var x := KF.fork_x(_kf(t))
		return x + 40.0 if not is_nan(x) else -200.0
	fork.at_x = fork_at
	fork.level = func(t: float) -> float:
		var u := fposmod(_kf(t), 30.0)
		var on := clampf(minf(u - 1.0 + 0.8, 27.0 + 0.8 - u) / 1.6, 0.0, 1.0)
		return on * _on_screen(float(fork_at.call(t)))
	p.layers.append(fork)


static func _on_screen(x: float) -> float:
	return clampf(1.0 - maxf(0.0, maxf(-x, x - 960.0)) / 160.0, 0.0, 1.0)


# ------------------------------------------------------------------ Thalpyr's casting bed (show18)
static func _thalpyr(p: Plan, r: ShipRoomThalpyr, cues: bool) -> void:
	p.loop = SC.LOOP
	p.beds.assign([&"s_bed_1", &"s_bed_2"])
	p.seg = 15.0
	p.air = &"s_air_1"
	var embers := Layer.new()
	embers.id = &"embers"
	embers.file = &"s_embers_1"
	embers.gain = -9.0
	embers.dark = 0.3
	embers.wet = 0.35
	p.layers.append(embers)
	if cues:
		_thalpyr_shots(p)
		_thalpyr_crew(p)
		_thalpyr_air(p, r)


static func _thalpyr_shots(p: Plan) -> void:
	var roar: Array[StringName] = [&"s_roar_1", &"s_roar_2"]
	var pour: Array[StringName] = [&"s_pour_1", &"s_pour_2"]
	for e in edges(func(t: float) -> bool: return SC.roar_k(t) > 0.0, p.loop):
		_hero(p, _cue(p, &"roar.furnace2", e, SC.TAPS[1], 150, roar, 0.0))
	for j in 6:
		var tap := j + 1
		# the stream reaches the mould FALL after the tap opens: the splash's first frame
		for e in edges(func(t: float) -> bool: return SC.u_of(j, t) >= SC.FALL and SC.u_of(j, t) < SC.P_DUR, p.loop):
			for lap in 2:
				var big := (tap == 4 and lap == 0) or (tap == 3 and lap == 1)
				var c := _cue(p, StringName("pour.tap%d" % tap), e, SC.TAPS[j], 165, pour, -2.0 if big else -8.0)
				if big:
					_hero(p, c)
				c.cut = 2.6
				c.dark = 0.2
				c.lap = lap


## Each mould's quench (Jon, Dec 5, quench B: the steam valve's burst): the frame the air's steam starts off it,
## read off the code that puffs it (`ShipRoomThalpyr.atmos_steam`), at the mould.
static func _thalpyr_air(p: Plan, r: ShipRoomThalpyr) -> void:
	for j in 6:
		var x := float(SC.TAPS[j])
		var on := func(t: float) -> bool:
			return r.atmos_steam(t).any(func(s: Array) -> bool: return absf((s[0] as Vector2).x - x) < 0.5)
		for e in edges(on, p.loop):
			var c := _cue(p, &"air.quench", e, x, SC.MY0 - 1, [&"s_quench_1"], float(AIR_GAIN[&"quench"]))
			c.dark = float(AIR_DARK[&"quench"])
			c.air = &"steam"


static func _thalpyr_crew(p: Plan) -> void:
	var weld: Array[StringName] = [&"weld_1", &"weld_2"]
	var grind: Array[StringName] = [&"grind_1", &"grind_2"]
	for ab in spans(func(t: float) -> bool: return ShipRoomThalpyrCrew.weld_state(t)[1] == 1, p.loop):
		_span(p, &"crew.weld.lift", ab, ShipRoomThalpyrCrew.LIFT_X, 388, weld, -6.0, 4, 0.7)
	for ab in spans(func(t: float) -> bool: return ShipRoomThalpyrCrew.grind_on(t), p.loop):
		_span(p, &"crew.grind.fettler", ab, 294, 302, grind, -12.0, 1, 0.8)
	var plate: Array[StringName] = [&"plate_1", &"plate_2"]
	for j in 6:
		var X := SC.stack_x(j)
		if X < 0:
			continue
		# the plate lands on the stack: the jib's lowering ends (it stops carrying)
		for e in edges(func(t: float) -> bool: return not SC.jib_state(SC.u_of(j, t)).carry, p.loop):
			var c := _cue(p, &"crew.plate.set", e, X, 212, plate, -6.0)
			c.sync = Sync.HIT
			c.prio = 5
			c.dark = 0.4
			c.dur = 1.6
		# its chain runs while the hook goes down, lifts, lowers and comes up (over the mould, then the stack)
		for key: String in ["down", "lift", "lower", "up"]:
			var ab: Vector2 = SC.JIB[key]
			var t0 := SC.pour_t(j) + ab.x
			var xx := float(SC.TAPS[j]) if ab.x < 22.9 else float(X)
			_span(p, &"crew.jib.chain", Vector2(t0, t0 + ab.y - ab.x), xx, 150, [&"chain_1"], -12.0, 3, 0.75)
		# its trolley rolls in to be loaded and is pushed out with the plate
		for ab in _trolley_runs(j):
			var t0 := SC.pour_t(j) + ab.x
			var xm := (ShipRoomThalpyrCrew.trolley_at(j, ab.x + 0.01) + ShipRoomThalpyrCrew.trolley_at(j, ab.y - 0.01)) * 0.5
			_span(p, &"crew.trolley.roll", Vector2(t0, t0 + ab.y - ab.x), xm, 212, [&"trolley_1"], -12.0, 2, 0.6)


## Bay j's trolley's rolls on its handling clock (0 to 60 s): each run of frames it moves, gaps under 0.5 s closed.
static func _trolley_runs(j: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var step := 1.0 / 30.0
	var prev := ShipRoomThalpyrCrew.trolley_at(j, 0.0)
	var a := -1.0
	var last := -1.0
	for i in range(1, int(60.0 / step)):
		var ue := i * step
		var x := ShipRoomThalpyrCrew.trolley_at(j, ue)
		var moving := not is_nan(x) and not is_nan(prev) and x != prev
		if moving:
			if a < 0.0 or ue - last > 0.5:
				if a >= 0.0:
					out.append(Vector2(a, last))
				var x0 := prev
				a = _refine(func(u: float) -> bool: return ShipRoomThalpyrCrew.trolley_at(j, u) != x0, ue - step, ue)
			last = ue
		prev = x
	if a >= 0.0:
		out.append(Vector2(a, last))
	return out


# ------------------------------------------------------------------ the Old hangar's failing lamp (A17)
static func _old(p: Plan, r: ShipRoomOld, cues: bool) -> void:
	p.loop = ShipRoomOld.LAMP
	p.beds.assign([&"o_bed_1", &"o_bed_2"])
	p.seg = 10.0
	# the beds drift over 30 s, as they did on the 10 s loop before the lamp's spread
	p.drift = 30.0
	p.air = &"o_air_1"
	_old_layers(p, r)
	p.drip = Cue.new()
	p.drip.id = &"air.drip"
	p.drip.files.assign([&"o_drip_1", &"o_drip_2", &"o_drip_3"])
	p.drip.gain = float(AIR_GAIN[&"drip"])
	p.drip.dark = float(AIR_DARK[&"drip"])
	p.drip.air = &"drips"
	if cues:
		_old_shots(p)
		_old_dip(p)


static func _old_shots(p: Plan) -> void:
	var lamp: Array[StringName] = [&"o_lamp_1", &"o_lamp_2"]
	var out := func(t: float) -> bool: return ShipRoomOld.lamp_step(t) <= 0.0
	var outs := edges(out, p.loop)
	var backs := PackedFloat32Array()
	for o: Array in ShipRoomOld.OFFS:
		var t_back := ShipRoomOld.spread_at(float(o[0])) + float(o[1])
		backs.append(_refine(func(t: float) -> bool: return ShipRoomOld.lamp_step(t) > 0.5, t_back - 0.05, t_back + 0.02))
	for i in outs.size():
		_hero(p, _cue(p, &"lamp.die.short" if i == 0 else &"lamp.die", outs[i], 483, 60, lamp, -6.0 if i == 0 else 0.0))
	# the flicker (idea 1, filament tick): a fizz and pop on each out, a tick on each dip and as the light comes back
	var dips := edges(func(t: float) -> bool: return ShipRoomOld.lamp_step(t) < 1.0, p.loop)
	var sched: Array[Vector2] = []
	for e in outs:
		sched.append(Vector2(e, 1))
	for e in backs:
		sched.append(Vector2(e, 2))
	for e in dips:
		if not Array(outs).any(func(o: float) -> bool: return absf(o - e) < 0.002):
			sched.append(Vector2(e, 0))
	sched.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var kinds := [&"dip", &"out", &"back"]
	var nfiles := [4, 2, 2]
	for i in sched.size():
		var kind: StringName = kinds[int(sched[i].y)]
		var fs: Array[StringName] = []
		for v in nfiles[int(sched[i].y)]:
			fs.append(StringName("o_flick_%s_%d" % [kind, v + 1]))
		var c := _cue(p, StringName("flick." + kind), sched[i].x, 483, 60, fs, float(FLICK_GAIN[kind]) + FLICK_DB)
		c.k = i


## The sodium lamp's brownout (Jon, Dec 5, dip B: the transformer hum groaning down): from the instant `dip_at`
## first sags, at the lamp, its level following the sag frame by frame (`ShipRoomOld.dip_depth`).
static func _old_dip(p: Plan) -> void:
	for e in edges(func(t: float) -> bool: return ShipRoomOld.dip_at(t) < 1.0, p.loop):
		var c := _cue(p, &"air.dip", e, 483, 60, [&"o_dip_1"], float(AIR_GAIN[&"dip"]))
		c.dark = float(AIR_DARK[&"dip"])
		c.air = &"tired"
		c.follow = &"dip"


static func _old_layers(p: Plan, r: ShipRoomOld) -> void:
	var hum := Layer.new()
	hum.id = &"lamp.hum"
	hum.file = &"o_hum_1"
	hum.gain = -10.0
	hum.dark = 0.3
	hum.wet = 0.3
	hum.x = 483
	hum.pan_k = 0.3
	hum.level = func(_t: float) -> float: return maxf(0.0, r.level())
	p.layers.append(hum)
	var buzz := Layer.new()
	buzz.id = &"lamp.buzz"
	buzz.file = &"o_buzz_1"
	buzz.gain = BUZZ_DB
	buzz.wet = 0.35 + 0.35
	buzz.x = 483
	buzz.pan_k = 0.3
	buzz.synced = true
	buzz.level = func(_t: float) -> float: return 0.0 if r.level() <= 0.0 else 1.0
	p.layers.append(buzz)


# ------------------------------------------------------------------ Probate's Hook line (Jon, Dec 2: mix B, welders W1)
## Mix B, "The breakers": the torch and the heavy drops lead; the line runs and bangs to a stop under them; the belt
## hums; the three belly welders crackle on their own arcs (W1: Korvan's crackle, each welder his own pitch, at
## Korvan's welder's -6 dB). Gains are dB vs the bed. No sorter or signaller now (Jon, Dec 3), so no call.
## Why: docs/why/HangarSound.md#probate
const P_GAIN := {&"travel": -12.0, &"stop": -6.0, &"torch": 0.0, &"heavy": 0.0, &"mid": -4.0, &"small": -8.0,
	&"rebound": -18.0, &"belt": -10.0, &"dip": -16.0, &"back": -22.0, &"buzz": -22.0, &"weld": -6.0,
	&"grind": -9.0}
## The workers on the lifts (light, heavy, medium): the cue's name, its files and its pitch, so each is told apart.
## The light and the heavy weld (Korvan's crackle); the medium grinds (Korvan's ladder grinder: its files, its -9 dB,
## its crew priority and darkness), by `ShipRoomProbateLift.kind`.
const P_WELDERS := [[&"weld.light", [&"weld_1"], 1.10], [&"weld.heavy", [&"weld_2"], 0.88],
	[&"grind.medium", [&"grind_1", &"grind_2"], 1.0]]
## The torch's sound runs this long past its burn before its 0.6 s fade (the page's 0.35 s tail).
const P_TORCH_TAIL := 0.2
## How dark the welders' crackle is (Jon, Dec 2, on the first in-game film: "PERFECT, but it needs to be way less
## sharp... like the korvan/solari ship selection menus"): their treble was 10 dB over Korvan's welders, the room's
## 2.5-7 kHz 8 dB over Korvan's and Thalpyr's. Why: docs/why/HangarSound.md#probate
const P_WELD_DARK := 0.7
## Darkness added to every Probate sound, cues and layers: V1, 0.05, matches Korvan's and Thalpyr's measured tilt
## above 2.5 kHz; V2, one step softer (about 3 and 6 dB less at 2.5-7 and over 7 kHz), is 0.2.
const P_SOFT := 0.05


## The strip's whole loop: every hook round its parts and its bare stop (6 hooks x the line's period x the lcm).
static func probate_loop(ln: ShipRoomProbateLine) -> float:
	var l := 1
	for hk in ln.hooks:
		var n := hk.parts.size() + 1
		var a := l
		var b := n
		while b != 0:
			var m := a % b
			a = b
			b = m
		l = l * n / a
	return ln.period * ShipRoomProbateLine.HOOKS * l


## The frame a part's one rebound comes back down on the belt, from its baked fall (-1: it does not bounce).
static func rebound_of(pt: ShipRoomProbateLine.Part) -> int:
	if pt.impact < 0:
		return -1
	var y0 := pt.frames[pt.impact].y
	var up := false
	for f in range(pt.impact + 1, pt.frames.size()):
		var y := pt.frames[f].y
		if y < y0:
			up = true
		elif up:
			return f
	return -1


## The line's speed 0..1 at t: the slope of its own ease over the move (its peak, 1.5 a move, is 1).
static func probate_speed(ln: ShipRoomProbateLine, t: float) -> float:
	var u := fposmod(t, ln.period) / ShipRoomProbateLine.MOVE
	if u >= 1.0:
		return 0.0
	var e := 0.01
	return (ShipRoomProbateLine.smooth(u + e) - ShipRoomProbateLine.smooth(u - e)) / (2.0 * e) / 1.5


static func _probate(p: Plan, r: ShipRoomProbate, cues: bool) -> void:
	var ln := r.line
	p.loop = probate_loop(ln)
	p.beds.assign([&"p_bed_1", &"p_bed_2"])
	p.seg = 15.0
	p.drift = 60.0
	p.air = &"k_air_1"
	var travel := Layer.new()
	travel.id = &"line.travel"
	travel.file = &"p_travel_1"
	travel.gain = float(P_GAIN[&"travel"])
	travel.dark = 0.45
	travel.wet = 0.35
	travel.level = func(t: float) -> float: return probate_speed(ln, t)
	p.layers.append(travel)
	var belt := Layer.new()
	belt.id = &"belt.run"
	belt.file = &"p_belt_1"
	belt.gain = float(P_GAIN[&"belt"])
	belt.dark = 0.35
	belt.wet = 0.35
	belt.x = 823
	belt.pan_k = 0.75
	p.layers.append(belt)
	var lamps: Array = ln.meta.get("wall_lamps", [[79, 164]])
	var lamp := Vector2(float(lamps[0][0]), float(lamps[0][1]))
	var buzz := Layer.new()
	buzz.id = &"lamp.buzz"
	buzz.file = &"p_buzz_1"
	buzz.gain = float(P_GAIN[&"buzz"])
	buzz.wet = 0.7
	buzz.x = lamp.x
	buzz.pan_k = 0.75
	buzz.synced = true
	p.layers.append(buzz)
	if cues:
		_probate_line(p, ln)
		_probate_welds(p)
		_probate_lamp(p, lamp)
	for c in p.cues:
		c.dark += P_SOFT
	for ly in p.layers:
		ly.dark += P_SOFT


static func _probate_line(p: Plan, ln: ShipRoomProbateLine) -> void:
	var fps := float(ShipRoomProbateLine.FPS)
	# the stop's bang: the first frame the line stands (its own `moving`)
	for e in edges(func(t: float) -> bool: return not ln.line_at(t)[0].moving, p.loop):
		var c := _cue(p, &"line.stop", e, ln.stx, 40, [&"p_stop_1", &"p_stop_2"], float(P_GAIN[&"stop"]))
		c.sync = Sync.HIT
		c.dark = 0.3
	for ev: Array in ln.events(0, int(roundf(p.loop * fps))):
		var at := float(ev[1]) / fps
		if ev[0] == &"torch":
			var c := _hero(p, _cue(p, &"torch.cut", at, float(ev[2]), float(ev[3]), [&"p_torch_1", &"p_torch_2"],
				float(P_GAIN[&"torch"])))
			c.cut = ShipRoomProbateLine.TC - ShipRoomProbateLine.TS + P_TORCH_TAIL
	# the landings, and each light part's one rebound, off every cut's baked fall, each at the instant its frame first
	# shows (`ShipRoomProbateLine.frame_of` rounds, so frame n is on from n - 0.5)
	var top := float(ln.belt.get("top", 186))
	for k in int(roundf(p.loop / ln.period)):
		var sp := ln.stop_part(k)
		if sp.y < 0:
			continue
		var pt := ln.hooks[sp.x].parts[sp.y]
		if pt.impact < 0:
			continue
		var fr := ln.free_frame(k)
		var heavy := pt.heft == 2
		var files: Array[StringName] = [&"p_light_1", &"p_light_2"]
		if heavy:
			files = [&"p_heavy_1", &"p_heavy_2"]
		var g := float(P_GAIN[&"heavy" if heavy else (&"mid" if pt.heft == 1 else &"small")])
		var c := _cue(p, &"drop.heavy" if heavy else &"drop.light", (fr + pt.impact - 0.5) / fps, pt.frames[pt.impact].x, top,
			files, g)
		if heavy:
			_hero(p, c)
		c.sync = Sync.HIT
		c.dark = 0.2
		var rb := rebound_of(pt)
		if not heavy and rb >= 0:
			var b := _cue(p, &"drop.rebound", (fr + rb - 0.5) / fps, pt.frames[rb].x + 2, top, [&"p_light_1", &"p_light_2"],
				float(P_GAIN[&"rebound"]))
			b.sync = Sync.HIT
			b.dark = 0.3


## Each worker under a belly, one span a run on his own loop, at his tool tip (`ShipRoomProbateLift.welder_at`): a
## welder's arc (`weld_windows`) is not crew, so an arc on screen always sounds (Jon, Dec 2: "the welders also don't
## make sound when they weld"); the grinder (`grind_windows`) is crew, as Korvan's is.
static func _probate_welds(p: Plan) -> void:
	for j in P_WELDERS.size():
		var w: Array = ShipRoomProbateLift.WELD[j]
		var period := float(w[0])
		var spot: Array = ShipRoomProbateLift.WSPOTS[j]
		var who: Array = P_WELDERS[j]
		var files: Array[StringName] = []
		files.assign(who[1])
		var grind := ShipRoomProbateLift.kind(j) == &"grind"
		var tip := float(ShipRoomProbateLift.welder_at(j, 0.0).tip.x)
		var runs := ShipRoomProbateLift.grind_windows(j, float(w[1]), float(w[1]) + period) if grind 			else ShipRoomProbateLift.weld_windows(j, float(w[1]), float(w[1]) + period)
		for ab in runs:
			var c: Cue
			if grind:
				c = _span(p, who[0], ab, tip, float(spot[2]), files, float(P_GAIN[&"grind"]), 3, 0.75)
			else:
				c = _span(p, who[0], ab, tip, float(spot[2]), files, float(P_GAIN[&"weld"]), 0, P_WELD_DARK)
				c.fin = 0.02
				c.fout = 0.08
			c.every = period
			c.at = fposmod(ab.x, period)
			c.end = c.at + (ab.y - ab.x)
			c.pitch = float(who[2])


## The tired wall lamp's ticks (Old's filament ticks): one as it drops, a softer one each time it comes back, on
## its own beat (`ShipRoomProbateLife.tired_k`).
static func _probate_lamp(p: Plan, at: Vector2) -> void:
	var fps := float(ShipRoomProbateLine.FPS)
	var per := 2
	while per < 1000:
		var same := true
		for q in per:
			if ShipRoomProbateLife.tired_k(q) != ShipRoomProbateLife.tired_k(q + per):
				same = false
				break
		if same:
			break
		per += 1
	for q in per:
		var a := ShipRoomProbateLife.tired_k(q - 1)
		var b := ShipRoomProbateLife.tired_k(q)
		if a == b:
			continue
		var dip := b < a
		var fs: Array[StringName] = []
		for v in (4 if dip else 2):
			fs.append(StringName("o_flick_%s_%d" % ["dip" if dip else "back", v + 1]))
		var c := _cue(p, &"lamp.dip" if dip else &"lamp.back", q / fps, at.x, at.y, fs,
			float(P_GAIN[&"dip" if dip else &"back"]))
		c.every = per / fps
		c.at = q / fps
