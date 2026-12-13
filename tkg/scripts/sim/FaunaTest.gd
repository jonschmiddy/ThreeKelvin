extends Node

## Headless checks of the cut, wind-up, settle and kill hand-off; pixels belong to `FaunaSheet`.
## Why: docs/why/FaunaTest.md#fauna-motion

const SkyWeatherS := preload("res://scripts/ui/sysmap/SkyWeather.gd")
const IDS := ["custodian", "whale", "leviathan"]

var _tree: SceneTree
var harness := Harness.new()


func _ok(what: String, c: bool) -> bool:
	return harness._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await _tree.process_frame
	print("faunatest: the cut")
	for id in IDS:
		for half in [false, true]:
			_cut_one(id, half)
	print("faunatest: the real fight")
	Router.animate_in_harness = true
	for id in IDS:
		await _fight(id)
	DisplaySettings.reduced_motion = true
	await _reduced()
	_ok("reduced motion: a creature's shot waits for nothing",
		Router.current is SectorScreen and not (Router.current as SectorScreen)._fauna_winds_up(0))
	DisplaySettings.reduced_motion = false
	Router.animate_in_harness = false
	harness.verdict("faunatest")
	_tree.quit(harness.code())


func _enemy(id: String) -> Combat.EnemyState:
	var e := Combat.EnemyState.new()
	e.template = DB.enemies[StringName(id)]
	e.max_hp = e.template.max_hull
	e.hp = e.max_hp
	e.look = 0
	return e


## The picture at half, the way the half sheets are made: the top-left pixel of
## every 2x2 block, centred on the canvas.
static func _halve(img: Image) -> Image:
	var r := img.get_used_rect()
	var w := (r.size.x + 1) / 2
	var h := (r.size.y + 1) / 2
	var out := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	var at := Vector2i((img.get_width() - w) / 2, (img.get_height() - h) / 2)
	for y in h:
		for x in w:
			out.set_pixel(at.x + x, at.y + y, img.get_pixel(r.position.x + x * 2, r.position.y + y * 2))
	return out


func _cut_one(id: String, half: bool) -> void:
	var e := _enemy(id)
	var img := FaunaMotion.still_canvas(e, e.hp, 1.0)
	if half:
		img = _halve(img)
	var fm := FaunaMotion.new()
	fm.auto = false
	var k := FaunaMotion.kind_of(StringName(id))
	fm.cut(img, k, 0.5 if half else 1.0, FaunaMotion.picture_name(e))
	add_child(fm)
	fm.attach()
	var tag := "%s%s" % [id, " (half)" if half else ""]
	var st := fm.state()
	_ok("%s: cut into %d parts and %d lights in %.0f ms" % [tag, st.parts, st.lights, fm.setup_ms],
		int(st.parts) >= (3 if k == FaunaMotion.Kind.CUSTODIAN else 20) and int(st.lights) > 0)
	var moved := 0
	for f in 180:
		fm.advance(1.0 / 30.0)
		var s2 := fm.state()
		moved = maxi(moved, int(s2.off) + int(s2.lit))
	_ok("%s: idle moves (up to %d parts and lights off rest)" % [tag, moved], moved > 0)
	if k == FaunaMotion.Kind.CUSTODIAN:
		fm.windup(true)
	else:
		fm.strike()
	var deep := 0
	var pool := 0.0
	var wind := 0.0
	for f in 30:
		fm.advance(1.0 / 30.0)
		var s3 := fm.state()
		deep = maxi(deep, int(s3.swell))
		pool = maxf(pool, float(s3.pool))
		wind = maxf(wind, float(s3.wind))
	if k == FaunaMotion.Kind.CUSTODIAN:
		_ok("%s: the charge winds it up (pool %.2f)" % [tag, pool], pool >= 1.0 and wind >= 1.0)
	else:
		_ok("%s: the strike winds it up (swell %d px)" % [tag, deep], wind > 0.5 and deep >= (2 if half else 3))
	fm.settle()
	var n := 0
	while not fm.rested and n < 10:
		fm.advance(1.0 / 30.0)
		n += 1
	var s4 := fm.state()
	_ok("%s: settles in %d frames (at most 4), every part and light at rest" % [tag, n],
		fm.rested and n <= 4 and int(s4.off) == 0 and int(s4.lit) == 0 and float(s4.pool) == 0.0)
	_ok("%s: at rest it draws the picture it was cut from" % tag,
		fm.rest_image().get_data() == img.get_data() and fm.material == null)
	fm.queue_free()


func _open(id: String) -> SectorScreen:
	Rng.forced = 4242
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	Run.hand_size_override = 5
	for n: MapGen.MapNode in Run.map:
		if n.type != MapGen.NodeType.STATION and n.type != MapGen.NodeType.START \
				and String(SkyWeatherS.sky_of_node(n)) == "calm":
			Run.at = n.index
			break
	SectorScreen._approached_at = Run.at
	Router.start_combat(DB.enemies[StringName(id)], [], false, false)
	for i in 10:
		await _tree.process_frame
	return Router.current as SectorScreen


func _wait_s(s: float) -> void:
	var end := GameClock.now_ms() + int(s * 1000.0)
	while GameClock.now_ms() < end:
		await _tree.process_frame


func _fight(id: String) -> void:
	var sc := await _open(id)
	if not _ok("%s: the fight opens" % id, sc != null and sc._view != null and sc._view.slot(0) != null):
		return
	var slot: EnemySlot = sc._view.slot(0)
	var fm: FaunaMotion = null
	var end := GameClock.now_ms() + 3000
	while GameClock.now_ms() < end:
		fm = slot.fauna_motion()
		if fm != null and fm.ready_to_draw:
			break
		await _tree.process_frame
	if not _ok("%s: the slot's art hands its picture to the motion" % id,
			fm != null and fm.get_parent() == slot.art and slot.art.texture == null):
		return
	var e0: Combat.EnemyState = Router.combat.enemies[0]
	_ok("%s: what it settles to is the art's own picture" % id,
		e0.intent == null or e0.intent.telegraph or
		FaunaMotion.still_canvas(e0, e0.hp, 1.0, slot.art.marks).get_data() == slot.art.snapshot().get_data())
	await _wait_s(0.6)
	# Read fresh from here on: a new picture is a new cut, and the old motion is freed.
	# Why: docs/why/FaunaTest.md#a-stale-motion
	fm = slot.fauna_motion()
	_ok("%s: the bob is the motion's (%.0f px)" % [id, slot.art.position.y - slot._art_base.y],
		fm != null and is_equal_approx(slot.art.position.y - slot._art_base.y, fm.bob_px()))
	var cb: Combat = Router.combat
	var e: Combat.EnemyState = cb.enemies[0]
	if id == "custodian":
		var tele: IntentData = null
		var other: IntentData = null
		for it in e.template.loop:
			if it.telegraph:
				tele = it
			elif other == null:
				other = it
		e.intent = tele
		Sig.enemy_changed.emit()
		await _wait_s(0.8)
		fm = slot.fauna_motion()
		_ok("custodian: Charging winds it up (charge %.2f)" % (float(fm.state().pool) if fm != null else -1.0),
			fm != null and fm._wind_on and float(fm.state().pool) >= 1.0)
		e.intent = other
		Sig.enemy_changed.emit()
		await _wait_s(0.8)
		fm = slot.fauna_motion()
		_ok("custodian: another intent lets go (charge %.2f)" % (float(fm.state().pool) if fm != null else -1.0),
			fm != null and not fm._wind_on and float(fm.state().pool) == 0.0)
	else:
		# its turn, through END TURN, until it has attacked: the wind-up starts,
		# and the shot leaves after it, wound up
		# Stamped in game time (`GameClock`), which the shot's timer counts too: a long
		# frame on a busy machine then moves both stamps, not one.
		var struck := false
		var t_strike := -1.0
		var t_fire := -1.0
		var wind_at_fire := 0.0
		for turn in 4:
			if t_fire >= 0.0:
				break
			Run.hp = Run.max_hp()
			sc._on_end_turn()
			var t_end := GameClock.now_ms() + 4000
			while GameClock.now_ms() < t_end:
				fm = slot.fauna_motion()
				if fm != null and fm._strike_left > 0.0 and t_strike < 0.0:
					struck = true
					# when the strike began: its age is what it has counted down
					t_strike = GameClock.now() - (FaunaMotion.STRIKE_S - fm._strike_left)
				if t_fire < 0.0:
					for q in sc._volleys.values():
						if q.to_player:
							t_fire = GameClock.now()
							wind_at_fire = fm._wind if fm != null else 0.0
				if not sc._playing and not sc._hold and GameClock.now_ms() > t_end - 3000:
					break
				await _tree.process_frame
		_ok("%s: before it fires it winds up (%d ms before the shot, wound %.2f)" % [id, int((t_fire - t_strike) * 1000.0), wind_at_fire],
			struck and t_fire >= 0.0 and t_fire - t_strike >= 0.3 and wind_at_fire >= 0.9)
	# a hit that leaves it alive: its mark is in the motion's picture
	await _settle_turn(sc)
	if slot.art.marks != null:
		e.hp = e.max_hp
		e.block = 0
		var v0: int = slot.art.marks.version
		var hp0: int = e.hp
		for i in cb.hand.size():
			if cb.can_play(cb.hand[i]) and cb.hand[i].damage > 0:
				cb.play(i, 0)
				break
		await _wait_s(2.0)
		var v1: int = slot.art.marks.version
		# (a hit that takes no hull, as on the custodian and leviathan, leaves no mark)
		_ok("%s: its hit marks are in the motion's picture (marks %d -> %d, hull %d -> %d)" % [id, v0, v1, hp0, e.hp],
			(e.hp < hp0 and v1 > v0 and slot._fauna_key.ends_with("|marks %d" % v1)) or (e.hp >= hp0 and v1 == v0))
	# the kill
	await _settle_turn(sc)
	var rested_at_cut := false
	var cut_seen := false
	var tries := 0
	while not cb.finished and tries < 20:
		tries += 1
		Run.hp = Run.max_hp()
		e.hp = mini(e.hp, 1)
		e.block = 0
		for i in cb.hand.size():
			if cb.can_play(cb.hand[i]):
				cb.play(i, 0)
				break
		var t2 := GameClock.now_ms() + 1500
		while GameClock.now_ms() < t2:
			if not cut_seen and slot.art.self_modulate.a <= 0.0:
				cut_seen = true
				fm = slot.fauna_motion()
				rested_at_cut = fm == null or fm.rested
			if e.hp <= 0 and cut_seen:
				break
			await _tree.process_frame
		if e.hp <= 0:
			break
		if not cb.finished:
			sc._on_end_turn()
			await _settle_turn(sc)
	_ok("%s: killed (%s, %d tries)" % [id, cb.result, tries], e.hp <= 0)
	_ok("%s: at rest on the frame the breakup is cut" % id, cut_seen and rested_at_cut)
	await _wait_s(2.5)
	_ok("%s: the dead slot is the art's own wreck again" % id,
		slot.fauna_motion() == null and slot.art.texture != null)


func _settle_turn(sc: SectorScreen) -> void:
	var t := GameClock.now_ms() + 6000
	while GameClock.now_ms() < t and (sc._playing or sc._hold):
		await _tree.process_frame


func _reduced() -> void:
	var sc := await _open("whale")
	await _wait_s(0.5)
	var slot: EnemySlot = sc._view.slot(0) if sc != null and sc._view != null else null
	_ok("reduced motion: no motion, the art draws its own picture",
		slot != null and slot.fauna_motion() == null and slot.art.texture != null)
