extends Node

## The science mini games, headless (`-- sheet=MiniGameTest [seeds=50] [games=a,b]`): per game, 50
## seeds at each depth deal the same puzzle twice, a scripted solve scores about 1, a give-up 0 to
## 0.2; then a solve through the shell's glass pays its tier, with the win then the reward sound,
## and the pull (the ladder, Nov 28); Esc gives up.
## Why: docs/why/MiniGame.md#tests

const STEP := 1.0 / 30.0
## A scripted run gives up after this many steps (Four Kelvin's longest belt takes about 2,000).
const STEPS_MAX := 4000

var _h := Harness.new()
var _score := -1.0
## The last mounted game's canvas size, for the fill rule.
var _size := Vector2i.ZERO


func _ready() -> void:
	_run.call_deferred()


func _games() -> Array[StringName]:
	var out: Array[StringName] = []
	for g: String in Harness.arg("games", ",".join(MiniGames.ORDER)).split(",", false):
		out.append(StringName(g))
	return out


func _run() -> void:
	# (the card checks compare the glass with the ladder's own drawing; `_reveals` checks the rest)
	MiniReveal.style = &"ladder"
	GameTray.memo_on = true
	GameSling.memo_on = true
	var seeds := int(Harness.arg("seeds", "50"))
	if Harness.arg("dump") != "":
		_dump(Harness.arg("dump"))
	_cost()
	_tiers()
	_haul()
	_ladder()
	_reveals()
	_site_deals()
	if _games().has(&"tray"):
		_prefetch()
	if _games().has(&"touchdown"):
		_careless()
	for id in _games():
		var t0 := Time.get_ticks_msec()
		for d in range(1, 6):
			_depth(id, d, seeds)
		print("minigame %s: %d ms" % [id, Time.get_ticks_msec() - t0])
		_shell(id)
		_tell(id)
		_tell_click(id)
	_profiles()
	_profiles_in_play(int(Harness.arg("maps", "24")))
	_h.verdict("minigametest")
	get_tree().quit(_h.code())


func _depth(id: StringName, d: int, seeds: int) -> void:
	var t0 := Time.get_ticks_msec()
	var dealt := 0
	var same := 0
	var solved := 0
	var perfect := 0
	var quits := 0
	var worst := 1.0
	var slow := 0
	var sized := 0
	for s in range(1, seeds + 1):
		var sens := s % 6
		var t1 := Time.get_ticks_msec()
		var a := _deal(id, d, sens, s)
		slow = maxi(slow, Time.get_ticks_msec() - t1)
		var b := _deal(id, d, sens, s)
		if a.is_empty():
			_h._fail("%s depth %d seed %d dealt no puzzle" % [id, d, s])
			continue
		dealt += 1
		if var_to_str(a) == var_to_str(b):
			same += 1
		var sc := _solve(id, d, sens, s)
		if sc >= 0.0:
			solved += 1
			worst = minf(worst, sc)
			if sc >= 0.95:
				perfect += 1
		else:
			print("  %s depth %d seed %d sensors %d: the scripted run never finished" % [id, d, s, sens])
		var q := _quit(id, d, sens, s)
		if q >= 0.0 and q <= 0.2:
			quits += 1
		if _size.y == AREA.y and (_size.x == AREA.x or _size.x == AREA.x + 2):
			sized += 1
		else:
			print("  %s depth %d seed %d draws %dx%d" % [id, d, s, _size.x, _size.y])
	print("minigame %s depth %d: %d dealt, %d same twice, %d solved (worst %.2f), %d scored about 1, %d give-ups at 0 to 0.2 (%d ms, slowest deal %d ms)"
		% [id, d, dealt, same, solved, worst, perfect, quits, Time.get_ticks_msec() - t0, slow])
	_h._ok("%s depth %d: every seed deals a puzzle" % [id, d], dealt == seeds)
	_h._ok("%s depth %d: the same seed deals the same puzzle" % [id, d], same == seeds)
	_h._ok("%s depth %d: the solver solves every puzzle" % [id, d], solved == seeds)
	var near: Dictionary = (NEAR_FULL.get(id, {}) as Dictionary).get(d, {})
	if near.is_empty():
		_h._ok("%s depth %d: a perfect solve scores about 1" % [id, d], perfect == seeds)
	else:
		_h._ok("%s depth %d: a scripted solve scores about 1 on %d of %d deals (at least %d%%), none under %.2f (worst %.2f)"
			% [id, d, perfect, seeds, roundi(float(near.share) * 100.0), float(near.floor), worst],
			perfect >= ceili(float(near.share) * seeds) and worst >= float(near.floor))
	_h._ok("%s depth %d: a give-up scores 0 to 0.2" % [id, d], quits == seeds)
	_h._ok("%s depth %d: every deal fills the glass, exactly 150x140 (152x140 shown 150)" % [id, d], sized == seeds)


## The puzzle as data, for comparing two deals.
func _deal(id: StringName, d: int, sens: int, s: int) -> Dictionary:
	var r := MiniGames.stream(s)
	match id:
		&"coolant":
			return GameCoolant.gen(d, sens, r)
		&"centrifuge":
			return GameCentrifuge.gen(r, d)
		&"icecore":
			return GameIceCore.gen(r, d)
		&"pulsar":
			return GamePulsar.gen(r, d, sens)
		&"tray":
			# a real search, kept: the scripted solve and the give-up mount it without searching again
			var key := "%d:%d:%d" % [d, r.seed, r.state]
			var p := GameTray.gen(d, r)
			GameTray.memo[key] = {P = p.duplicate(true), end = r.state}
			return p
		&"anomaly":
			return GameAnomaly.gen(r, d)
		&"beams":
			return GameBeams.gen(r, d, sens)
		&"spectrum":
			return GameSpectrum.gen(r, d)
		&"fourkelvin":
			return GameFourKelvin.gen(r, d)
		&"torch":
			return TorchSim.gen(d, sens, r)
		&"leak":
			return GameLeak.gen(d, sens, r)
		&"sling":
			# kept, as the tray's: the scripted solve and the give-up mount it without scanning again
			var sk := "%d:%d:%d" % [d, r.seed, r.state]
			var sp := GameSling.gen(d, r)
			GameSling.memo[sk] = {P = sp.duplicate(true), end = r.state}
			return sp
		&"tuning":
			return GameTuning.gen(r, d)
		&"seismic":
			return GameSeismic.gen(r, d, sens)
		&"corescan":
			return GameCoreScan.gen(r, d)
		&"culture":
			return GameCulture.gen(r, d)
		&"dock":
			return GameDock.gen(d, sens, r)
		&"skim":
			return GameSkim.gen(r, d)
		&"flick":
			return GameFlick.gen(r, d, sens)
		&"geyser":
			return GameGeyser.gen(r, d)
		&"touchdown":
			return GameTouchdown.gen(r, d, sens)
	return {}


func _mount(id: StringName, d: int, sens: int, s: int) -> MiniGame:
	var g := MiniGames.make(id)
	_score = -1.0
	_size = Vector2i.ZERO
	g.finished.connect(func(sc: float, _detail: String) -> void: _score = sc)
	g.seed = s
	g.drawing = false
	g.mount(d, sens, MiniGames.stream(s))
	_size = Vector2i(g.px.w, g.px.h) if g.px != null else Vector2i.ZERO
	return g


## One scripted event, straight into the game.
static func send(g: MiniGame, e: Dictionary) -> void:
	match String(e.k):
		"key":
			g.key(e.key, true)
			return
		"keyup":
			g.key(e.key, false)
			return
	var p: Vector2 = e.p
	g.pf = p
	var q := Vector2i(p.floor())
	if int(e.get("b", 0)) == 2:
		g.glass_alt(q, e.k == "down")
		return
	match String(e.k):
		"down":
			g.glass_down(q)
		"move":
			g.move(q)
		"up":
			g.up(q)


## The score a scripted run earns through the game's input, or -1 if it never finished.
func _solve(id: StringName, d: int, sens: int, s: int) -> float:
	var g := _mount(id, d, sens, s)
	var sv := MiniSolver.for_game(g)
	for k in STEPS_MAX:
		if _score >= 0.0:
			break
		for e in sv.act(g, STEP):
			send(g, e)
		g.tick(STEP)
	return _score


func _quit(id: StringName, d: int, sens: int, s: int) -> float:
	var g := _mount(id, d, sens, s)
	g.tick(STEP)
	g.give_up()
	return _score


## `dump=<dir>`: each game at depth 3, sensors 1, seed 5, for `tools/dev/minigame/diff.py`: its deal
## as the page names it, the stream's draws after the deal, its canvas at the start, and after the
## scripted run's moves but the last and the frames the page draws them on.
func _dump(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for id: StringName in _games():
		var g := MiniGames.make(id)
		g.seed = 5
		var r := MiniGames.stream(5)
		g.mount(3, 1, r)
		var after := MiniGames.stream(5)
		_deal_into(id, after)
		var draws: Array[float] = []
		for i in 4000:
			draws.append(after.randf())
		var puz := MiniDump.puzzle(g)
		g.px.img.save_png(dir.path_join("%s_start.png" % id))
		var sv := MiniSolver.for_game(g)
		var evs: Array[Dictionary] = []
		var ticks: Array = DUMP_TICKS.get(id, [])
		if id in STEPPED:
			# the pilot plays each frame, its events sent before the frame they came in (`f`)
			for i in ticks.size():
				for e in sv.act(g, ticks[i]):
					send(g, e)
					e.f = i
					evs.append(e)
				g.tick(ticks[i])
		else:
			if sv.plan.is_empty():
				evs = sv.act(g, 0.0)
			else:
				evs = sv.plan.slice(0, maxi(0, sv.plan.size() - 2))
			for e in evs:
				send(g, e)
			for dt: float in ticks:
				g.tick(dt)
		g.px.img.save_png(dir.path_join("%s_end.png" % id))
		var f := FileAccess.open(dir.path_join("%s_puzzle.json" % id), FileAccess.WRITE)
		# a comet page's whole deal is its draws, so they go in full (the rest as they always have)
		f.store_string(JSON.stringify({puzzle = puz, draws = draws, seed = 5, events = MiniDump.js(evs), raf = DUMP_RAF.get(id, [])}, "", true, id in COMET_PAGES))
		f.close()


## The frames each page draws after a move (its loop draws them, not the move), and the ticks here
## that match them: the first frame of most pages is 0.1 s (`last` starts at 0); Leak and Torch draw
## on their second.
const DUMP_RAF := {&"beams": [1100.0], &"spectrum": [1400.0], &"icecore": [1100.0], &"tray": [1100.0], &"anomaly": [1100.0], &"pulsar": [1100.0],
	&"leak": [1000.0, 1050.0], &"torch": [1000.0, 1050.0], &"fourkelvin": [1000.0], &"tuning": [1100.0], &"sling": [1100.0], &"seismic": [1600.0], &"corescan": [1100.0],
	&"culture": [1100.0], &"dock": [1000.0, 1050.0], &"skim": SKIM_RAF, &"flick": COMET_RAF, &"geyser": COMET_RAF,
	&"touchdown": LONG_RAF}
## The comet games fly frames 1/16 s apart, a step an exact binary fraction so both clocks agree: Skim
## a second of them after its first press, Flick and Geyser two, their pilots playing every frame;
## Touchdown three, its pilot's first second on the start card.
const SKIM_RAF := [1062.5, 1125.0, 1187.5, 1250.0, 1312.5, 1375.0, 1437.5, 1500.0, 1562.5, 1625.0, 1687.5, 1750.0, 1812.5, 1875.0, 1937.5, 2000.0]
const SKIM_TICKS := [0.0625, 0.0625, 0.0625, 0.0625, 0.0625, 0.0625, 0.0625, 0.0625, 0.0625, 0.0625, 0.0625, 0.0625, 0.0625, 0.0625, 0.0625, 0.0625]
const COMET_RAF := SKIM_RAF + [2062.5, 2125.0, 2187.5, 2250.0, 2312.5, 2375.0, 2437.5, 2500.0, 2562.5, 2625.0, 2687.5, 2750.0, 2812.5, 2875.0, 2937.5, 3000.0]
const COMET_TICKS := SKIM_TICKS + SKIM_TICKS
const LONG_RAF := COMET_RAF + [3062.5, 3125.0, 3187.5, 3250.0, 3312.5, 3375.0, 3437.5, 3500.0, 3562.5, 3625.0, 3687.5, 3750.0, 3812.5, 3875.0, 3937.5, 4000.0]
const LONG_TICKS := COMET_TICKS + SKIM_TICKS
const COMET_PAGES: Array[StringName] = [&"skim", &"flick", &"geyser", &"touchdown"]
const STEPPED: Array[StringName] = [&"flick", &"geyser", &"touchdown"]
const DUMP_TICKS := {&"beams": [0.1], &"spectrum": [0.4], &"icecore": [0.1], &"tray": [0.1], &"anomaly": [0.1], &"pulsar": [0.1],
	&"leak": [0.0, 0.05], &"torch": [0.0, 0.05], &"fourkelvin": [0.0], &"tuning": [0.1], &"sling": [0.1], &"seismic": [0.6], &"corescan": [0.1],
	&"culture": [0.1], &"dock": [0.0, 0.05], &"skim": SKIM_TICKS, &"flick": COMET_TICKS, &"geyser": COMET_TICKS,
	&"touchdown": LONG_TICKS}


## Deals into `r`, leaving it where the game's own deal left its stream.
func _deal_into(id: StringName, r: RandomNumberGenerator) -> void:
	match id:
		&"coolant":
			GameCoolant.gen(3, 1, r)
		&"centrifuge":
			GameCentrifuge.gen(r, 3)
		&"icecore":
			GameIceCore.gen(r, 3)
		&"pulsar":
			GamePulsar.gen(r, 3, 1)
		&"tray":
			GameTray.gen(3, r)
		&"anomaly":
			GameAnomaly.gen(r, 3)
		&"beams":
			GameBeams.gen(r, 3, 1)
		&"spectrum":
			GameSpectrum.gen(r, 3)
		&"fourkelvin":
			GameFourKelvin.gen(r, 3)
		&"torch":
			TorchSim.gen(3, 1, r)
		&"leak":
			GameLeak.gen(3, 1, r)
		&"sling":
			GameSling.gen(3, r)
		&"tuning":
			GameTuning.gen(r, 3)
		&"seismic":
			GameSeismic.gen(r, 3, 1)
		&"corescan":
			GameCoreScan.gen(r, 3)
		&"culture":
			GameCulture.gen(r, 3)
		&"dock":
			GameDock.gen(3, 1, r)
		&"skim", &"flick", &"geyser", &"touchdown":
			# the comet pages deal in their own mounts, so their draws start where the stream does
			pass


## What a frame of each game costs at sector 5 (printed, never asserted: it is the machine's).
func _cost() -> void:
	for id in _games():
		var g := MiniGames.make(id)
		g.mount(5, 0, MiniGames.stream(3))
		var sv := MiniSolver.for_game(g)
		var t0 := Time.get_ticks_usec()
		for k in 60:
			for e in sv.act(g, STEP):
				send(g, e)
			g.tick(STEP)
		print("minigame %s: %.2f ms a frame at sector 5, playing" % [id, (Time.get_ticks_usec() - t0) / 60000.0])


## The desk's card starts the tray's search on a worker; the mount takes that deal, the same one
## the search on the spot would have made, and leaves the stream at the same place.
func _prefetch() -> void:
	GameTray.memo_on = false
	GameTray.memo.clear()
	MiniGames.prefetch({id = &"tray", depth = 5, seed = 7})
	var g := MiniGames.make(&"tray") as GameTray
	g.drawing = false
	var r := MiniGames.stream(7)
	g.mount(5, 0, r)
	var r2 := MiniGames.stream(7)
	var want := GameTray.gen(5, r2)
	_h._ok("tray: the card's search on a worker deals what the mount would have", var_to_str(g.P) == var_to_str(want) and r.state == r2.state and GameTray.memo.is_empty())
	GameTray.memo_on = true


func _tiers() -> void:
	var ok := true
	for d in range(1, 6):
		var top := mini(4, 2 + (d - 1) / 2)
		ok = ok and ScienceHaul.tier_of(1.0, d) == top and ScienceHaul.tier_of(0.0, d) == 0 \
			and ScienceHaul.tier_of(0.1, d) == 0 and ScienceHaul.tier_of(0.5, d) <= top
	ok = ok and ScienceHaul.tier_under(1.0, 1) == 1 and ScienceHaul.tier_under(0.7, 3) == 2 and ScienceHaul.tier_under(1.0, 9) == 4
	_h._ok("the tier: depth raises the ceiling (rare, epic, legendary), a place may cap it lower, a failure pays common", ok)


func _haul() -> void:
	# every site group pays a real row of its own source at every tier, at or under the tier
	for site: StringName in [&"barren", &"belt", &"comet", &"star", &"giant", &"derelict", &"life", &"pulsar"]:
		var src := ScienceHaul.source_of(site)
		var ok := true
		for t in 5:
			var row := MaterialTable.pick(src, ScienceHaul.tier_key(t), MiniGames.stream(7 + t))
			ok = ok and not row.is_empty() and StringName(row.get("source", &"")) == src
			ok = ok and not MaterialTable.by_id(StringName(row.get("id", &""))).is_empty() and MaterialTable.TIERS.find(StringName(row.get("tier", &""))) <= t
		_h._ok("a haul at a %s site pays a real %s material at every tier, at or under it" % [site, src], ok)
	var n: MapGen.MapNode = null
	for raw in Run.map:
		if (raw as MapGen.MapNode).type == MapGen.NodeType.SYSTEM:
			n = raw
			break
	if n != null:
		var h := ScienceHaul.pay(3, &"belt", n)
		_h._ok("pay grants one material by its catalogue name and tier (%s)" % str(h), not h.is_empty() and String(h.name) != "" and StringName(h.tier) in MaterialTable.TIERS)


## EVERY PROFILE PAYS AT EVERY GRADE (Dec 17): five grades, each a real row of that grade, one source a
## profile, mining or cosmic; every reading row the list drafted is paid somewhere; every dry world,
## belt make-up and comet reading has its profile. Why: docs/why/MiniGame.md#pays-what-you-read
func _profiles() -> void:
	var bad: Array[String] = []
	var paid := {}
	for p: StringName in ScienceHaul.PROFILES:
		var grades: Array = ScienceHaul.PROFILES[p]
		var srcs := {}
		if grades.size() != ScienceHaul.TOP + 1:
			bad.append("%s has %d grades" % [p, grades.size()])
		for t in grades.size():
			if (grades[t] as Array).is_empty():
				bad.append("%s has no %s" % [p, ScienceHaul.tier_key(t)])
			for id: StringName in grades[t]:
				var row := MaterialTable.by_id(id)
				paid[id] = true
				if row.is_empty() or StringName(row.id) != id or StringName(row.tier) != ScienceHaul.tier_key(t):
					bad.append("%s %s: %s is %s" % [p, ScienceHaul.tier_key(t), id, row.get("tier", "missing")])
				else:
					srcs[row.source] = true
		if srcs.size() != 1 or not (srcs.has(&"mining") or srcs.has(&"cosmic")):
			bad.append("%s pays from %s" % [p, str(srcs.keys())])
	_h._ok("every science profile (%d) has a real row at every grade, of one source%s" % [ScienceHaul.PROFILES.size(),
		"" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 4))], bad.is_empty())
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/fixtures/materials_draft2.json"))
	var unpaid: Array[String] = []
	for r: Array in (doc as Dictionary).get("readings", []):
		if not paid.has(StringName(r[0])):
			unpaid.append(String(r[0]))
	_h._ok("every reading row drafted is paid by some profile (%s unpaid)" % str(unpaid), unpaid.is_empty())
	var unmapped: Array[String] = []
	for zone: Array in SystemLayout.DRY + [SystemLayout.DRY_PULSAR]:
		for w: StringName in zone:
			if not ScienceHaul.WORLD_PROFILE.has(w):
				unmapped.append(String(w))
	for k: String in SystemLayout.BELT_KINDS + ["RUBBLE, GLAZED BY THE BEAM"]:
		if not ScienceHaul.BELT_PROFILE.has(k):
			unmapped.append(k)
	for o in OptionTable.all():
		if StringName(o.get("site", &"")) == &"comet" and not ScienceHaul.COMET_PROFILE.has(StringName(o.id)):
			unmapped.append(String(o.id))
	_h._ok("every dry world, belt make-up and comet reading has a profile (%s unmapped)" % str(unmapped), unmapped.is_empty())


## AND IN PLAY: over `maps` seeded maps every reading finds its body's profile, pays a row of it at
## every grade, the reel lists exactly that grade's rows, and ICE CORE is dealt only on ice.
func _profiles_in_play(maps: int) -> void:
	var seen := {}
	var bad: Array[String] = []
	var ice_deals := {true: 0, false: 0}
	var readings := 0
	for s in maps:
		_h.seed_run(4100 + s)
		Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
		for raw in Run.map:
			var n := raw as MapGen.MapNode
			if n.type != MapGen.NodeType.SYSTEM or not OptionTable.ensure(n):
				continue
			for i in n.options.size():
				var o := OptionTable.by_id(n.options[i])
				if not OptionTable.is_science(o):
					continue
				readings += 1
				var site := StringName(o.get("site", &""))
				var p := ScienceHaul.profile_of(n, i, site)
				seen[p] = int(seen.get(p, 0)) + 1
				if p == &"":
					bad.append("%s at %d has no profile" % [o.id, n.index])
					continue
				for t in ScienceHaul.TOP + 1:
					var row := ScienceHaul.roll(t, site, n, i)
					var ids: Array = ScienceHaul.PROFILES[p][t]
					var names := ScienceHaul.reel(t, site, n, i)
					if not ids.has(StringName(row.get("id", &""))) or names.size() != ids.size() or not names.has(String(row.get("name", ""))):
						bad.append("%s %s at %d: %s" % [p, ScienceHaul.tier_key(t), n.index, row.get("id", "nothing")])
				var icy := ScienceHaul.icy(n, i, site)
				if MiniGames.pool_at(site, MiniGames.OWN, icy).has(&"icecore") != icy:
					bad.append("%s at %d: ICE CORE in the deal is %s" % [p, n.index, not icy])
				if StringName(MiniGames.deal(n, site, i).id) == &"icecore":
					ice_deals[icy] += 1
	print("profiles in play over %d maps: %d readings, %s; ICE CORE dealt %d on ice, %d off it" % [maps, readings, str(seen), ice_deals[true], ice_deals[false]])
	_h._ok("over %d maps every reading (%d) pays its body's profile at every grade, its reel that grade's list%s"
		% [maps, readings, "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 4))], readings > 0 and bad.is_empty())
	_h._ok("ICE CORE is dealt only where there is ice (%d on ice, %d off)" % [ice_deals[true], ice_deals[false]],
		ice_deals[false] == 0 and ice_deals[true] > 0)


## WHICH GAMES EACH SITE DEALS, printed: a comet deals Ice Core or a comet game Jon picked (Nov 21,
## "C"; Skim, Flick, Geyser, Touchdown), every other site `pool(ROCK)`, as before.
## Why: docs/why/MiniGame.md#a-sites-own-deal
func _site_deals() -> void:
	var rock := MiniGames.pool(MiniGames.ROCK)
	var same := true
	for site: StringName in [&"barren", &"belt", &"star", &"giant", &"derelict", &"life", &"pulsar", &"lab"]:
		var ids := MiniGames.pool_at(site)
		print("deal at %s: %s (haul %s)" % [site, ", ".join(ids), ScienceHaul.source_of(site)])
		same = same and ids == rock
	_h._ok("every site but a comet deals the rock and lab games (%s)" % ", ".join(rock), same)
	var comet := MiniGames.pool_at(&"comet")
	print("deal at comet: %s (haul %s)" % [", ".join(comet), ScienceHaul.source_of(&"comet")])
	var dealt := {}
	# (the deal's own first draw: `deal` itself reads the ship's sensors, and this harness has no ship)
	for i in 64:
		var id: StringName = comet[Rng.derive(&"minigame", i).randi() % comet.size()]
		dealt[id] = int(dealt.get(id, 0)) + 1
	var want: Array[StringName] = [&"icecore", &"skim", &"flick", &"geyser", &"touchdown"]
	var each := want.all(func(id: StringName) -> bool: return dealt.has(id))
	_h._ok("a comet deals Ice Core, Skim, Flick, Geyser or Touchdown and nothing else, each over 64 systems (%s; dealt %s)" % [", ".join(comet), str(dealt)],
		comet == want and dealt.size() == want.size() and each)


## The start card at every depth (Jon, Nov 20: "CONTROL [GAME INSTRUCTIONS] / [ESC] TO GIVE UP"): the
## game draws a tell, its line 1 lists no ESC (line 2 has it), and the card on its canvas is exactly the
## kit's, both lines, nothing drawn over it.
func _tell(id: StringName) -> void:
	var ok := true
	var why := ""
	for d in range(1, 6):
		MiniKit.told_px = null
		var g := MiniGames.make(id)
		g.seed = 5
		g.mount(d, 1, MiniGames.stream(5))
		g.tick(STEP)
		var px := MiniKit.told_px
		if px == null:
			ok = false
			why += " d%d no card" % d
			continue
		var b := MiniKit.told_at
		var esc := MiniKit.told_icons.any(func(k: String) -> bool: return k.contains("ESC"))
		var want := MiniPix.new(px.w, px.h)
		var own := id in OWN_CARD
		if own:
			GameTouchdown.card(want, MiniKit.told_t)
		else:
			MiniKit.tell(want, MiniKit.told_text, MiniKit.told_icons, MiniKit.told_t, b.position.y)
		var same := want.img.get_region(b).get_data() == px.img.get_region(b).get_data()
		var quiet := 0
		# the give-up line: the kit's second line, or the last of an own card's
		var gy := b.position.y + (b.size.y - 9 if own else 20)
		for y in range(gy, gy + 5):
			for x in range(b.position.x, b.end.x):
				quiet += 1 if px.img.get_pixel(x, y).is_equal_approx(MiniKit.LABEL) else 0
		if esc or not same or quiet == 0 or (b.size.y != MiniKit.TELL_H and not own):
			ok = false
			why += " d%d%s%s%s" % [d, " ESC on line 1" if esc else "", "" if same else " card not the kit's", "" if quiet > 0 else " no TO GIVE UP"]
	_h._ok("%s: the start card has its ESC TO GIVE UP line under the game's own, line 1 no ESC, at every depth%s" % [id, why], ok)


## The games with their own start card, its last line ESC TO GIVE UP: Touchdown's names two buttons.
## Why: docs/why/MiniGame.md#touchdown
const OWN_CARD: Array[StringName] = [&"touchdown"]


## Where a click on each game's glass hits nothing playable: the header band's top-left corner (glass
## 1,1), a label in every game. Some games already set a flag on any press (their own rule, kept):
## Anomaly and Four Kelvin start their clock; the rest mark themselves started (the centrifuge also
## stops its card's icon clock). That flag may differ.
const EMPTY := Vector2(1.5, 1.5)
const ANY_PRESS := {&"anomaly": ["started"], &"fourkelvin": ["mode"], &"tray": ["started"], &"centrifuge": ["acted", "_icon_t"],
	&"seismic": ["touched"], &"culture": ["touched"], &"skim": ["started", "ax", "ay"], &"flick": ["started", "ptr_x", "ptr_y"],
	&"geyser": ["started", "ptr_x"], &"touchdown": ["started", "aim_x", "aim_y", "aim_in"]}
## The games whose clock that press starts: their twins part from there, so they are held at the click.
## The comet games' press starts their clock (Skim's takes hold of the tether where it lands).
const CLOCK_STARTS: Array[StringName] = [&"anomaly", &"fourkelvin", &"skim", &"flick", &"geyser", &"touchdown"]


## Any click on the glass puts the start card away (Jon, Nov 20: Ice Core's card hid ONE UPSIDE DOWN
## until the first drag). Two shells deal the same game; one gets a click on empty glass. Its next
## drawn frame has no card, the card's box is all that differs on the canvas, and its state is the
## twin's (bar the flag a game already sets on any press, `ANY_PRESS`).
## Why: docs/why/MiniGame.md#the-start-card-goes-on-any-click
func _tell_click(id: StringName) -> void:
	for d in range(1, 6):
		var a := MiniShell.new()
		var b := MiniShell.new()
		a.start(MiniGames.make(id), d, 1, MiniGames.stream(5), 5)
		a.tick(STEP)
		MiniKit.told_px = null
		b.start(MiniGames.make(id), d, 1, MiniGames.stream(5), 5)
		b.tick(STEP)
		var shown := MiniKit.told_px != null
		var card := Rect2i(MiniKit.told_at.position - a.at, MiniKit.told_at.size)
		a.press(EMPTY)
		a.release(EMPTY)
		var allow: Array = ANY_PRESS.get(id, [])
		var why := _state_diff(a.game, b.game, allow)
		MiniKit.told_px = null
		var n := 0
		var drawn := false
		while n < 10 and not drawn:
			drawn = a.tick(STEP)
			n += 1
		var gone := drawn and MiniKit.told_px == null
		for k in n:
			b.tick(STEP)
		var outside := 0
		if not id in CLOCK_STARTS:
			why += _state_diff(a.game, b.game, allow)
			outside = _differs_outside(a.game.px, b.game.px, card)
		_h._ok("%s depth %d: a click on empty glass hides the start card, nothing else (card %s, gone %s, %d px outside it%s)"
			% [id, d, shown, gone, outside, why], shown and gone and outside == 0 and why == "")


## The script variables that differ between two games, minus the card's own, the pointer, the frame.
func _state_diff(a: MiniGame, b: MiniGame, allow: Array) -> String:
	var skip := ["told", "pf", "dirty", "px"] + allow
	var out := ""
	for p: Dictionary in a.get_property_list():
		var n := String(p.name)
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) or n in skip:
			continue
		if _snap(a.get(n), 0) != _snap(b.get(n), 0):
			out += ", %s differs" % n
	return out


## A value as text for comparing twins: objects by their state, not their ids.
static func _snap(v: Variant, depth: int) -> String:
	if v is Dictionary:
		var parts: PackedStringArray = []
		for k: Variant in v:
			parts.append("%s:%s" % [str(k), _snap(v[k], depth + 1)])
		return "{" + ",".join(parts) + "}"
	if v is Array:
		var parts: PackedStringArray = []
		for e: Variant in v:
			parts.append(_snap(e, depth + 1))
		return "[" + ",".join(parts) + "]"
	if v is Callable:
		return "callable:" + String((v as Callable).get_method())
	if v is RandomNumberGenerator:
		return "rng:%d" % (v as RandomNumberGenerator).state
	if v is Object:
		var o := v as Object
		if o is Image or o is MiniPix or depth > 3 or o.get_script() == null:
			return o.get_class()
		var parts: PackedStringArray = []
		for p: Dictionary in o.get_property_list():
			if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				parts.append("%s=%s" % [p.name, _snap(o.get(p.name), depth + 1)])
		return "obj(" + ",".join(parts) + ")"
	return var_to_str(v)


## How many pixels differ between two canvases outside box `r`.
static func _differs_outside(a: MiniPix, b: MiniPix, r: Rect2i) -> int:
	var n := 0
	for y in a.h:
		for x in a.w:
			if not r.has_point(Vector2i(x, y)) and a.img.get_pixel(x, y) != b.img.get_pixel(x, y):
				n += 1
	return n


## The shell round a game (status A, Nov 20): a scripted run through the glass (offset by where the
## game sits) ends it once, at the tier its score earns at sector 5; the win then the reward. While
## it plays the glass is the game's canvas and nothing leaves; 0.6 s after the end the result card
## is up with the game's END word and the paid NAME [TIER], and a click anywhere leaves.
func _shell(id: StringName) -> void:
	Audio.taping = true
	Audio.tape.clear()
	var sh := MiniShell.new()
	var tiers: Array[int] = []
	sh.scored.connect(func(tr: int) -> void:
		tiers.append(tr)
		sh.set_haul("FIRST-POUR KEEL SECTION", &"legendary", &"wreck"))
	var g := MiniGames.make(id)
	sh.start(g, 5, 0, MiniGames.stream(11), 11)
	var sv := MiniSolver.for_game(g)
	var bare := _glass_is_game(sh)
	var no_leave := true
	var early := false
	for k in STEPS_MAX:
		if sh.revealed and sh.card_up():
			break
		for e in sv.act(g, STEP):
			_send_glass(sh, e)
		sh.tick(STEP)
		if sh.playing():
			no_leave = no_leave and not sh.leave_hit(Vector2(75, 70)) and not sh.leave_hit(Vector2(130, 135))
			if k % 10 == 0:
				bare = bare and _glass_is_game(sh)
		elif sh.card_up() and sh.t < sh._done_at + MiniKit.CARD_DELAY - 0.001:
			early = true
	Audio.taping = false
	var names: Array[String] = []
	for e: Array in Audio.tape:
		names.append(String(e[0]))
	_h._ok("%s on the glass: played through it, ended once (tiers %s)" % [id, str(tiers)], tiers.size() == 1 and tiers[0] == ScienceHaul.tier_of(sh.score, 5))
	_h._ok("%s on the glass: a clean run at sector 5 pays legendary (score %.2f)" % [id, sh.score], tiers.size() == 1 and tiers[0] == 4)
	var win := names.find("mg_win")
	var reward := names.find("mg_reward_4")
	_h._ok("%s: the win, then the reward a beat later (%s)" % [id, ", ".join(names.slice(maxi(0, names.size() - 6)))], win >= 0 and reward > win)
	_h._ok("%s: while it plays the glass is the game's canvas, nothing over it (no strip, no GIVE UP)" % id, bare)
	_h._ok("%s: while it plays a click leaves nothing" % id, no_leave)
	_h._ok("%s: the game names its end for the card (say_end: %s)" % [id, g.end_text], g.end_text != "" and sh.end_text == g.end_text)
	_card_checks(id, sh, early, "FIRST-POUR KEEL SECTION", 4)
	_give_up(id)


## The pull over the finished game (`MiniLadder`, Nov 28): up only 0.6 s after the end, landed on the
## won grade's rung with the reel on the paid name, exactly `MiniLadder.draw` of the shell's state;
## rungs past the ceiling dark with where they unlock; and once landed a click anywhere leaves.
func _card_checks(id: StringName, sh: MiniShell, early: bool, name: String, ti: int) -> void:
	_h._ok("%s: the pull waits 0.6 s after the end, then is up and lands" % id, not early and sh.card_up() and sh.revealed)
	var want := MiniPix.new(MiniShell.GW, MiniShell.GH)
	want.clear(MiniShell.BORDER)
	var src := Rect2i(Vector2i(maxi(0, -sh.at.x), maxi(0, -sh.at.y)), sh.game.px.img.get_size())
	src.size -= src.position
	want.img.blit_rect(sh.game.px.img, src, sh.at + src.position)
	var take := MiniLadder.draw(want, sh.pull_state(), sh.pull_u())
	_h._ok("%s: the card is the ladder's, %s, stopped on %s with %s (and TAKE)" % [id, sh.end_text, MiniKit.TIERS[ti], name],
		take.size.x > 0 and sh.haul == name and sh.card_tier() == ti and MiniLadder.rung_at(sh.pull_u(), ti) == ti
		and want.img.get_data() == sh.glass.get_data())
	# the stopped rung is filled in its grade's ink; the reel's name and the grade word in it too
	var r := MiniLadder.rung_rect(ti)
	var ink := MiniKit.tier_ink(ti)
	var filled := sh.glass.get_pixel(r.position.x + 2, r.position.y + 1).is_equal_approx(ink)
	var named := 0
	for y in range(MiniLadder.REEL_Y + 3, MiniLadder.WORD_Y + 5):
		for x in range(MiniLadder.BOX.position.x, MiniLadder.BOX.end.x):
			named += 1 if sh.glass.get_pixel(x, y).is_equal_approx(ink) else 0
	_h._ok("%s: the stopped rung filled, the name and grade in its ink (%d px)" % [id, named], filled and named > 20)
	var dark := true
	for i in range(sh.ceiling() + 1, 5):
		var dr := MiniLadder.rung_rect(i)
		dark = dark and sh.glass.get_pixel(dr.position.x, dr.position.y).is_equal_approx(MiniLadder.DIM_RUNG)
	_h._ok("%s: rungs past the ceiling (%s) dark, saying where they unlock (%s)" % [id, MiniKit.TIERS[sh.ceiling()],
		MiniLadder.dark_word(4, sh.depth) if sh.ceiling() < 4 else "none"], dark)
	# TAKE IS A BUTTON (Jon, Nov 29): on it, it takes; anywhere else, nothing
	var tb := sh.reveal.take_box()
	var elsewhere := true
	for p: Vector2 in [Vector2(0, 0), Vector2(75, 70), Vector2(149.5, 139.5), Vector2(10, 130), Vector2(140, 20)]:
		elsewhere = elsewhere and not sh.leave_hit(p)
	var pressed := sh.take_down(Vector2(tb.get_center())) and sh.reveal.take_look == MiniKit.TAKE_DOWN
	var took := sh.take_up(Vector2(tb.get_center()))
	var slid := sh.take_down(Vector2(tb.get_center())) and not sh.take_up(Vector2(75, 70))
	_h._ok("%s: once landed only TAKE takes (pressed look, let go on it), a click off it does nothing, a press slid off does not take" % id,
		elsewhere and sh.leave_hit(Vector2(tb.get_center())) and pressed and took and slid)


## While the pull runs nothing leaves; it climbs one rung at a time, and a skip lands it at once.
func _skip_checks(id: StringName, sh: MiniShell) -> void:
	var spun := sh.spinning() and not sh.leave_hit(Vector2(75, 70))
	sh.skip()
	_h._ok("%s: while it spins a click leaves nothing; a skip lands it, with TAKE to press (%s)" % [id, sh.haul],
		spun and sh.revealed and sh.leave_hit(Vector2(sh.reveal.take_box().get_center())) and not sh.leave_hit(Vector2(75, 70)))


## THE LADDER'S CLOCK (Nov 28): a rung a tick from COMMON, each wait longer than the last, the stop
## after the top rung, the reel after the stop landing on the won name, all in 1.5 to 2.6 s.
func _ladder() -> void:
	var bad: Array[String] = []
	for ti in 5:
		var lt := MiniLadder.times(ti)
		var steps: Array = lt.steps
		var slows := true
		for k in range(1, steps.size()):
			var a0 := float(steps[k - 1]) - (float(steps[k - 2]) if k >= 2 else MiniLadder.HOLD)
			slows = slows and float(steps[k]) - float(steps[k - 1]) > a0
		var climbs := MiniLadder.rung_at(0.0, ti) == 0 and MiniLadder.rung_at(float(lt.stop), ti) == ti
		var names: Array[String] = ["A", "B", "C"]
		var lands := MiniLadder.reel_name(names, "B", MiniLadder.REEL_TICKS) == "B"
		var long := float(lt.landed)
		if not (slows and climbs and lands and steps.size() == ti and long >= 1.5 and long <= 2.6):
			bad.append("%s (%.2f s)" % [MiniKit.TIERS[ti], long])
	_h._ok("the ladder climbs a rung a tick, slower near the top, stops on its grade, the reel lands on the won name, 1.5-2.6 s (%s)" % ("all five" if bad.is_empty() else "NOT " + ", ".join(bad)), bad.is_empty())
	_h._ok("dark rungs say where they unlock: EPIC in sector 1 SECTOR 3+, LEGENDARY SECTOR 5+, RARE at a far comet spot NOT HERE",
		MiniLadder.dark_word(3, 1) == "SECTOR 3+" and MiniLadder.dark_word(4, 3) == "SECTOR 5+" and MiniLadder.dark_word(2, 1) == "NOT HERE")


## JON'S RANDOM REVEALS (Nov 28): each of REELS, STRIP, PLINKO and NEEDLE, at every grade under
## every ceiling, lands on the won grade, shows nothing to press until it has, then TAKE where the
## footer puts it, in 1.5 to 3.2 s; RANDOM picks only those four. Why: docs/why/MiniGame.md#the-reveal
func _reveals() -> void:
	var bad: Array[String] = []
	var mat := {name = "HELIUM DUST", source = &"mining", held = true, names = ["IRON ORE", "HELIUM DUST", "WATER ICE"]}
	for st: StringName in MiniReveal.RANDOM:
		for top in range(0, 5):
			for ti in top + 1:
				var r := MiniReveal.make(st)
				r.begin(ti, mat, top, {status = "DONE", kind = "good", depth = 1})
				var px := MiniPix.new(MiniShell.GW, MiniShell.GH)
				var early := r.paint(px, r.length() * 0.5)
				var late := r.paint(px, r.length())
				var won := _landed_on(r)
				if early.size.x > 0 or late != MiniReveal.foot_take_rect() or won != ti or r.length() < 1.5 or r.length() > 3.8:
					bad.append("%s %s/%s (landed %d, %.2f s)" % [st, ti, top, won, r.length()])
		# THE LANDING GROWS WITH THE GRADE (Round 2): COMMON a nod, EPIC a moment
		var lo := MiniReveal.make(st)
		lo.begin(0, mat, 3, {})
		var hi := MiniReveal.make(st)
		hi.begin(3, mat, 3, {})
		if not (hi._sparks.size() > lo._sparks.size() and hi.shake_at(hi.land_at() + 0.15) >= 2 and lo.shake_at(lo.land_at() + 0.15) == 0):
			bad.append("%s's landing does not grow from COMMON to EPIC" % st)
	var picks := {}
	for k in 60:
		picks[MiniReveal.make(&"random").get_script().get_global_name()] = true
	_h._ok("the four random reveals land on the won grade under every ceiling, TAKE only once landed, 1.5-3.8 s, more sparks and shake for rarer (%s)" % ("all" if bad.is_empty() else "NOT " + ", ".join(bad.slice(0, 6))), bad.is_empty())
	_h._ok("RANDOM plays REELS, STRIP, PLINKO and NEEDLE, and nothing else (%s)" % ", ".join(picks.keys()),
		picks.size() == 4 and not picks.has(&"MiniLadder"))


## The grade a reveal shows at its end, read off its own state: the reel's target, the strip's
## stopped cell, the plinko ball's slot, the needle's band.
func _landed_on(r: MiniReveal) -> int:
	var u := r.length()
	if r is MiniRevealReels:
		var re := r as MiniRevealReels
		var got := -1
		for k in 3:
			var g := int((re.strips[k] as Array)[re.targets[k]])
			if got >= 0 and g != got:
				return -1
			got = g
		return got if roundi(re.off(0, u) / MiniRevealReels.IH) == re.targets[0] else -1
	if r is MiniRevealStrip:
		var s := r as MiniRevealStrip
		return s.row[clampi(s.cell_at(u), 0, s.row.size() - 1)]
	if r is MiniRevealPlinko:
		return (r as MiniRevealPlinko).slot_at(u)
	if r is MiniRevealNeedle:
		return (r as MiniRevealNeedle).band_at(u)
	return -1


## Esc (the desk calls `give_up`) while it plays: the game ends with GAVE UP, scores 0 to 0.2, the
## glass stays the game's until 0.6 s after, then the card is up.
func _give_up(id: StringName) -> void:
	var sh := MiniShell.new()
	sh.scored.connect(func(_tr: int) -> void: sh.set_haul("DECK PLATE", &"common", &"wreck"))
	sh.start(MiniGames.make(id), 2, 0, MiniGames.stream(13), 13)
	for k in 6:
		sh.tick(STEP)
	sh.give_up()
	var ended := not sh.playing()
	var t0 := sh._done_at
	var bare := true
	while sh.t < t0 + MiniKit.CARD_DELAY - STEP * 1.5:
		sh.tick(STEP)
		bare = bare and not sh.card_up() and _glass_is_game(sh)
	var up := false
	for k in 4:
		sh.tick(STEP)
		up = up or sh.card_up()
	_h._ok("%s: Esc gives up (GAVE UP, score %.2f), the glass the game's until the card 0.6 s on" % [id, sh.score],
		ended and sh.score <= 0.2 and sh.end_text == MiniShell.GAVE_UP and bare and up)
	_skip_checks(id, sh)
	_card_checks(id, sh, false, "DECK PLATE", 0)


## A CARELESS LANDING FAILS: Touchdown's pilot steering as ever but never braking, 50 seeds at each
## depth (sensors 0 to 5 in turn). From depth 2 none lands; at depth 1 a strong sensor's safe speed
## lets a fall land (the page's tuning), but never at the top tier. Why: docs/why/MiniGame.md#touchdown
func _careless() -> void:
	for d in range(1, 6):
		var landed := 0
		var top := 0
		var ends := {}
		var best := 0.0
		for s in range(1, 51):
			var g := _mount(&"touchdown", d, s % 6, s) as GameTouchdown
			for k in STEPS_MAX:
				if _score >= 0.0:
					break
				for e in TouchdownPilot.act(g, true):
					send(g, e)
				g.tick(STEP)
			ends[g.end_text] = int(ends.get(g.end_text, 0)) + 1
			best = maxf(best, _score)
			landed += 1 if _score >= 0.5 else 0
			top += 1 if ScienceHaul.tier_of(_score, d) >= mini(4, 2 + (d - 1) / 2) else 0
		print("touchdown careless depth %d: %s, best %.2f" % [d, str(ends), best])
		if d == 1:
			_h._ok("touchdown depth 1: no brake, never the top tier on 50 seeds (%d landed, best %.2f)" % [landed, best], top == 0)
		else:
			_h._ok("touchdown depth %d: no brake, no landing on 50 seeds (best %.2f)" % [d, best], landed == 0)


## Where a perfect run cannot always fill the bar: Geyser at sector 5, whose jets burn too briefly
## and hop too far for every deal to be filled (the page tunes a clean sector 3 run to about fill it).
## Why: docs/why/MiniGame.md#geyser
const NEAR_FULL := {&"geyser": {5: {share = 0.9, floor = 0.9}}}


## The game area every game fills, the whole glass (Jon, Nov 19: no black bars; A, Nov 20: no strip).
const AREA := Vector2i(150, 140)


## Whether every pixel of the glass is the game's canvas (a 152-wide canvas shown without its outer columns).
static func _glass_is_game(sh: MiniShell) -> bool:
	var src := Rect2i(-sh.at, Vector2i(MiniShell.GW, MiniShell.GH))
	if not Rect2i(Vector2i.ZERO, sh.game.px.img.get_size()).encloses(src):
		return false
	return sh.game.px.img.get_region(src).get_data() == sh.glass.get_data()


static func _send_glass(sh: MiniShell, e: Dictionary) -> void:
	match String(e.k):
		"key":
			sh.key(e.key, true)
		"keyup":
			sh.key(e.key, false)
		"down":
			if int(e.get("b", 0)) == 2:
				sh.press_alt((e.p as Vector2) + Vector2(sh.at), true)
				return
			sh.press((e.p as Vector2) + Vector2(sh.at))
		"move":
			sh.motion((e.p as Vector2) + Vector2(sh.at))
		"up":
			if int(e.get("b", 0)) == 2:
				sh.press_alt((e.p as Vector2) + Vector2(sh.at), false)
				return
			sh.release((e.p as Vector2) + Vector2(sh.at))
