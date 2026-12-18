extends Node

## Covers starting and leaving a shared fight through the game's own doors (Nov 5 review).
## Slice 2: a late JOIN is STUNNED until the enemy's turn (PROTOCOL 18), in a dive of two.
## Why: docs/why/MidJoinTest.md#mid-join-test

const PORT_HOSTING := DirectTransport.DEFAULT_PORT + 29
const PORT_GUEST := DirectTransport.DEFAULT_PORT + 31

var _tree: SceneTree
var h := Harness.new()
var _said: PackedStringArray = PackedStringArray()
var _systems: Array[int] = []
var _branch: Node = null
var _killed := false
var _kill_at := -1
var _host: NetSession = null
var _errs := ErrCount.new()


## Errors, not warnings: a fight left listening on the signal bus ran a turn
## with no hull, which is a script error and nothing else shows it.
class ErrCount extends Logger:
	var n := 0
	## Of those, the game's own scripts' (`res://`): an RPC to a partner that is
	## a roster row only is the engine's error, and expected on the host.
	var scripts := 0
	var first: Array[String] = []
	var lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		lock.lock()
		n += 1
		if file.begins_with("res://"):
			scripts += 1
		if first.size() < 6:
			first.append("%s  (%s:%d %s)" % [rationale if rationale != "" else code, file, line, function])
		lock.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await Harness.frames(_tree, 2)
	Sig.log_line.connect(func(t: String, _k: StringName) -> void: _said.append(t))
	OS.add_logger(_errs)
	await _host_side()
	await _guest_side()
	_finish()


# --- Meltdown as you die (Jon, Dec 15) ----------------------------------------

## A Pyrath ship's lethal overheat in a shared fight: the burn kills it, its Meltdown is sent to the host
## once a foe and before its leave, and it never wins. `perk_id` stands in for a Pyrath hull.
func _dying_meltdown(cb: Combat) -> StringName:
	var was := Run.hull.perk_id
	Run.hull.perk_id = &"meltdown"
	Run.hp = 3
	Run.heat = Run.heat_cap() + 6
	cb._overheat()
	Run.hull.perk_id = was
	return cb.result


## As a guest: the hits reach the host and count, once each, and VELA can win the fight it softened.
func _meltdown_as_it_dies() -> void:
	print("\n--- (guest) a Pyrath ship's Meltdown as its overheat kills it")
	var at := _systems[18]
	await _go(at)
	var me := Net.local_id()
	var w := _plan(&"cutter", [&"cutter"])
	await _host.open_fight(at, w.foe_ids(), w.foe_hp(), w.foe_brace(), w.foe_hp_now(), w.grown)
	if not _ok("(melt) JOIN FIGHT is offered", await _until(func() -> bool: return Router.can_join_fight(), 4.0)):
		return
	Router.join_fight()
	if not _ok("(melt) joined", await _until(func() -> bool:
			return Router.combat != null and Router.combat.is_shared() and _host.fight_at(at).crew.has(me), 5.0)):
		return
	var f := _host.fight_at(at)
	for e in f.foes:
		e.block = 0
		e.brace = 0
	f.foes[0].hp = 4
	f.foes[1].hp = 30
	_host._push_fight(f)
	var cb: Combat = Router.combat
	await _until(func() -> bool: return cb.enemies[1].hp == 30, 3.0)
	var serial := f.hit_serial
	var kills := Run.kills
	var res := _dying_meltdown(cb)
	var left := await _until(func() -> bool: return not _host.fight_at(at).crew.has(me), 3.0)
	f = _host.fight_at(at)
	_ok("(melt) this ship is dead (%s, disabled %s) and out of the fight" % [res, Run.disabled],
		res == &"dead" and Run.dead and left and Run.kills == kills)
	_ok("(melt) the host took each hit once, from this ship, before its leave (foes %d, %d; %d hits; by %d)" % [
		f.foes[0].hp, f.foes[1].hp, f.hit_serial - serial, f.last_hit[0] if f.last_hit.size() > 0 else 0],
		f.foes[0].hp == 0 and f.foes[1].hp == 24 and f.hit_serial - serial == 2
		and f.last_hit.size() > 0 and f.last_hit[0] == me and not f.over)
	_host.hurt_foe(at, 1, 9999, 1)
	_ok("(melt) VELA finishes the softened fight: over and paid (%s, %d)" % [f.over, f.paid], f.over and f.paid > 0)
	await _settle()


## As the host: its own Meltdown takes the last foes, so the push of the kill reaches its own dying fight
## first. VELA is paid; the host stays dead, with one end, not a win.
func _host_meltdown_as_it_dies() -> void:
	print("\n--- (host) a Pyrath host's Meltdown takes the last foes as its overheat kills it")
	# (SAVE & EXIT left the title up and no run)
	_new_run()
	var at := _systems[19]
	await _go(at)
	Router.start_combat(DB.enemies[&"cutter"], [DB.enemies[&"cutter"]], false, true)
	await Harness.frames(_tree, 3)
	var cb: Combat = Router.combat
	if not _ok("(host-melt) the host's fight is open, and shared", cb != null and cb.is_shared() and Net.fight_at(at) != null):
		return
	var v := _plan(&"cutter", [&"cutter"])
	Net._open_or_join(at, v.foe_ids(), v.foe_hp(), v.foe_brace(), v.foe_hp_now(), v.grown, 777)
	var f := Net.fight_at(at)
	for e in f.foes:
		e.hp = 4
		e.block = 0
		e.brace = 0
	Net._push_fight(f)
	var ends: Array[StringName] = []
	var count := func(r: StringName, _t: String) -> void: ends.append(r)
	Sig.combat_ended.connect(count)
	var kills := Run.kills
	var res := _dying_meltdown(cb)
	Sig.combat_ended.disconnect(count)
	f = Net.fight_at(at)
	_ok("(host-melt) VELA is still in it and the fight is over and paid: the host decided the kill (%s, %s, %d)" % [
		str(f.crew), f.over, f.paid], f.over and f.paid > 0 and f.crew.has(777) and not f.crew.has(Net.local_id()))
	_ok("(host-melt) the host is dead, once, never won (%s, ends %s, kills %d to %d, won %s)" % [res, str(ends),
		kills, Run.kills, Run.won], res == &"dead" and ends == [&"dead"] and Run.dead and not Run.won and Run.kills == kills)
	cb.release()
	Router.combat = null
	await Harness.frames(_tree, 3)


# --- on the host --------------------------------------------------------------

func _host_side() -> void:
	print("\n=== on the host: a partner's fight here that this ship's check missed ===")
	_new_run()
	var at := _systems[0]
	await _go(at)
	var t := DirectTransport.new()
	t.port = PORT_HOSTING
	t.advertise = "127.0.0.1"
	if not _ok("(host) the game's session hosts a party", Net.host_party("Kevin", &"graevor", t) != ""):
		return
	# VELA: a roster row only, nobody on the wire (CoreWinTest's way); her ask
	# for a Vex Marauder landed first
	Net.roster[777] = Net._slot(777, "Vela", &"graevor", 1)
	var y := _plan(&"marauder", [])
	Net._open_or_join(at, y.foe_ids(), y.foe_hp(), y.foe_brace(), y.foe_hp_now(), y.grown, 777)
	_said.clear()
	Router.forced_race = true
	Router.start_combat(DB.enemies[&"cutter"], [DB.enemies[&"hulk"]], true, true)
	await Harness.frames(_tree, 3)
	var cb: Combat = Router.combat
	var f := Net.fight_at(at)
	if _ok("(host) the fight started, and it is the party's", cb != null and cb.is_shared() and f != null):
		_takes(cb, f, "(host)", PackedStringArray(["marauder"]))
		_ok("(host) the fight its SAVE & EXIT restarts is VELA's (%s), joined as a contact (clears %s)" % [
			str(Router.current_fight.get("ids", [])), str(Router.current_fight.get("clears", "?"))],
			Router.current_fight.get("ids", []) == ["marauder"] and Router.current_fight.get("clears", true) == false
			and cb.clears_node == false)
		_said_once("(host)", "VELA got here first. You join their fight.")
		_ok("(host) and no second line about fighting alongside her",
			not Array(_said).any(func(s: String) -> bool: return s.begins_with("Fighting alongside")))
	if cb != null:
		cb.release()
	Router.combat = null
	await _host_save_exit_closes_the_barrier()
	await _host_meltdown_as_it_dies()
	Net.leave_party()
	await Harness.frames(_tree, 2)


## A host's leave closes the barrier at once, so `abandon` lets go of the signal bus first.
## Why: docs/why/MidJoinTest.md#host-save-and-exit
func _host_save_exit_closes_the_barrier() -> void:
	print("\n--- (host) SAVE & EXIT on a turn VELA has ended")
	var at := _systems[1]
	await _go(at)
	SaveGame.save()
	Router.start_combat(DB.enemies[&"cutter"], [], false, true)
	await Harness.frames(_tree, 3)
	var cb: Combat = Router.combat
	if not _ok("(host-exit) the host's own fight is open, and shared",
			cb != null and cb.is_shared() and Net.fight_at(at) != null):
		return
	var v := _plan(&"cutter", [])
	Net._open_or_join(at, v.foe_ids(), v.foe_hp(), v.foe_brace(), v.foe_hp_now(), v.grown, 777)
	Net._apply_end_turn(at, 777)
	await Harness.frames(_tree, 2)
	_ok("(host-exit) VELA is in it and has ended her turn",
		Net.fight_at(at).crew.has(777) and Net.fight_at(at).ended.has(777) and Net.fight_at(at).turn == 1)
	var errs := _errs.scripts
	await _menu(&"save")
	await Harness.frames(_tree, 5)
	var f := Net.fight_at(at)
	_ok("(host-exit) the leave closes the barrier: the host is out, the turn moves (crew %s, turn %d)" % [
		str(f.crew), f.turn], not f.crew.has(Net.local_id()) and f.turn == 2)
	_ok("(host-exit) and the fight left was not listening when it did (%d script errors%s)" % [
		_errs.scripts - errs, (": " + " | ".join(_errs.first)) if _errs.scripts > errs else ""],
		_errs.scripts == errs)


# --- as a guest ---------------------------------------------------------------

func _guest_side() -> void:
	print("\n=== as a guest of a host in this process ===")
	_new_run()
	_host = _host_peer()
	var t := DirectTransport.new()
	t.port = PORT_GUEST
	t.advertise = "127.0.0.1"
	var code := _host.host_party("Vela", &"rasken", t)
	Net.join_party(code, "Kevin", &"graevor", DirectTransport.new())
	var seated := await _until(func() -> bool:
		return Net.state == NetSession.State.IN_PARTY and _host.party_size() == 2, 6.0)
	if not _ok("(guest) the game's session joins a host in this process", seated):
		await _guest_done()
		return
	# IN THE DIVE, on this galaxy: every fight is built for the two of them
	# (`PartyScale`), and the wrecks pay for two
	for s: NetSession in [_host, Net]:
		s.dive_seed = Run.galaxy_seed
		s._set_state(NetSession.State.DIVING)
	_ok("(guest) in the dive both count two players (%d, %d)" % [Net.party_count(), _host.party_count()],
		Net.party_count() == 2 and _host.party_count() == 2)
	await _race_unstaged()
	await _save_exit_and_continue()
	await _join_on_the_kill()
	await _ambush_at_their_fight()
	await _slow_answer()
	await _left_while_asking()
	await _continue_after_the_kill()
	await _pressed_while_asking()
	await _join_answered_with_another()
	print("\n=== slice 2: joining late, stunned ===")
	await _stunned_join()
	await _paid_while_stunned()
	await _turn_one_acts()
	await _hit_as_it_arrives()
	await _join_after_the_kill()
	await _party_lost_while_stunned()
	# (last: the ship it leaves is a wreck)
	await _meltdown_as_it_dies()
	await _guest_done()


## THE RACE, UNSTAGED: this ship's check finds nothing, it asks for its own
## two-hull pack, and in that same frame the host opens a one-hull fight here.
func _race_unstaged() -> void:
	print("\n--- the race: this ship asks for two hulls, the host opens one in the same frame")
	var at := _systems[1]
	await _go(at)
	_said.clear()
	var kills := Run.kills
	Router.start_combat(DB.enemies[&"lancer"], [DB.enemies[&"hulk"]], false, true)
	var x := _plan(&"cutter", [])
	await _host.open_fight(at, x.foe_ids(), x.foe_hp(), x.foe_brace(), x.foe_hp_now(), x.grown)
	var shared := await _until(func() -> bool: return Router.combat != null and Router.combat.is_shared(), 5.0)
	var cb: Combat = Router.combat
	if not _ok("(race) the answer came and the fight is the party's", shared):
		return
	_takes(cb, _host.fight_at(at), "(race)", PackedStringArray(["cutter"]))
	_ok("(race) SAVE & EXIT would restart the host's fight (%s)" % str(Router.current_fight.get("ids", [])),
		Router.current_fight.get("ids", []) == ["cutter"])
	_said_once("(race)", "VELA got here first. You join their fight.")
	# The kill, by the host. A hull that lived only on this machine kept
	# `alive()` from ever emptying, so the win never came.
	for i in _host.fight_at(at).foes.size():
		_host.hurt_foe(at, i, 9999, 1)
	var won := await _until(func() -> bool: return cb.finished, 5.0)
	_ok("(race) the host's kill ends the fight here: %s, paid as one of %d" % [cb.result, cb.wreck_hands],
		won and cb.result == &"victory" and cb.wreck_hands == 2 and Run.kills == kills + 1)
	if not cb.finished:
		# stuck, as it was: let go of it so the cases below start clean
		Net.leave_fight(at)
		cb.release()
		Router.combat = null
	await _settle()


## SAVE & EXIT while waiting on the barrier, then CONTINUE; then ABANDON mid-turn.
func _save_exit_and_continue() -> void:
	print("\n--- SAVE & EXIT while waiting, CONTINUE, then ABANDON")
	var at := _systems[2]
	await _go(at)
	SaveGame.save()
	var me := Net.local_id()
	var z := _plan(&"cutter", [])
	await _host.open_fight(at, z.foe_ids(), z.foe_hp(), z.foe_brace(), z.foe_hp_now(), z.grown)
	if not _ok("(save) JOIN FIGHT is offered at the host's fight", await _until(func() -> bool:
			return Router.can_join_fight(), 4.0)):
		return
	Router.join_fight()
	var joined := await _until(func() -> bool:
		return Router.combat != null and Router.combat.is_shared() and _host.fight_at(at).crew.has(me), 5.0)
	if not _ok("(save) joined", joined):
		return
	var cb: Combat = Router.combat
	cb.end_turn()
	await _until(func() -> bool: return _host.fight_at(at).ended.has(me), 3.0)
	_ok("(save) this ship ended its turn and is waiting on VELA", cb.waiting)
	var errs := _errs.n
	await _menu(&"save")
	await Harness.frames(_tree, 3)
	_ok("(save) SAVE & EXIT leaves the fight: the host's crew drops this ship", await _until(func() -> bool:
		return not _host.fight_at(at).crew.has(me), 3.0))
	_host.report_end_turn(at)
	_ok("(save) VELA's END TURN moves the turn", await _until(func() -> bool:
		return _host.fight_at(at).turn == 2, 3.0))
	await Harness.frames(_tree, 10)
	_ok("(save) and nothing here breaks when it does (%d errors%s)" % [_errs.n - errs,
		(": " + " | ".join(_errs.first)) if _errs.n > errs else ""], _errs.n == errs)

	# CONTINUE: the fight starts again from the save, and it is a JOIN, on
	# turn 2, so stunned; nothing grows (Jon, Nov 5)
	var before := _host.fight_at(at).foes[0].max_hp
	Router.continue_run()
	var back := await _until(func() -> bool:
		return Router.combat != null and Router.combat.is_shared(), 5.0)
	_ok("(save) CONTINUE comes back into the party's fight", back)
	await Harness.frames(_tree, 10)
	_ok("(save) as a join: the enemy grows by nothing (%d -> %d)" % [before,
		_host.fight_at(at).foes[0].max_hp], _host.fight_at(at).foes[0].max_hp == before)
	_ok("(save) seated once, on the party's turn (%d, the fight's %d)" % [
		Router.combat.turn if Router.combat != null else -1, _host.fight_at(at).turn],
		Array(_host.fight_at(at).crew).count(me) == 1 and Router.combat != null
		and Router.combat.turn == _host.fight_at(at).turn)
	_ok("(save) and stunned, as any join past turn 1 (here %s, the host's %s)" % [
		str(Router.combat != null and Router.combat.stunned), str(_host.fight_at(at).stunned.has(me))],
		Router.combat != null and Router.combat.stunned and _host.fight_at(at).stunned.has(me))
	# SAVE & EXIT WHILE STUNNED leaves too: out of the crew, the ended and the
	# stunned, and nothing breaks; CONTINUE joins again
	errs = _errs.n
	await _menu(&"save")
	_ok("(save-stunned) SAVE & EXIT while stunned leaves the crew, the ended and the stunned", await _until(func() -> bool:
		var f := _host.fight_at(at)
		return not f.crew.has(me) and not f.ended.has(me) and not f.stunned.has(me), 3.0))
	await Harness.frames(_tree, 5)
	_ok("(save-stunned) and nothing breaks (%d errors)" % (_errs.n - errs), _errs.n == errs)
	Router.continue_run()
	_ok("(save-stunned) CONTINUE joins again, stunned", await _until(func() -> bool:
		return Router.combat != null and Router.combat.is_shared() and Router.combat.stunned, 5.0))

	# ABANDON, mid-turn (stunned, not waiting): VELA must not be left on "WAIT KEVIN"
	errs = _errs.n
	var turn := _host.fight_at(at).turn
	await _menu(&"abandon")
	await Harness.frames(_tree, 3)
	_ok("(abandon) ABANDON leaves the fight: the host's crew drops this ship", await _until(func() -> bool:
		return not _host.fight_at(at).crew.has(me), 3.0))
	_host.report_end_turn(at)
	_ok("(abandon) VELA's END TURN moves the turn, with nobody to wait on", await _until(func() -> bool:
		return _host.fight_at(at).turn == turn + 1, 3.0))
	await Harness.frames(_tree, 10)
	_ok("(abandon) and nothing here breaks (%d errors%s)" % [_errs.n - errs,
		(": " + " | ".join(_errs.first)) if _errs.n > errs else ""], _errs.n == errs)
	# a ship again, for what follows
	_new_run()
	await Harness.frames(_tree, 2)


## JOIN, answered on the kill: the host seats this ship and the last hull dies
## in the same host frame, so the answer comes back already over.
func _join_on_the_kill() -> void:
	print("\n--- a join the host answers in the same frame as the kill")
	var at := _systems[3]
	await _go(at)
	var me := Net.local_id()
	var w := _plan(&"cutter", [])
	await _host.open_fight(at, w.foe_ids(), w.foe_hp(), w.foe_brace(), w.foe_hp_now(), w.grown)
	if not _ok("(kill) JOIN FIGHT is offered", await _until(func() -> bool: return Router.can_join_fight(), 4.0)):
		return
	_killed = false
	_kill_at = at
	Sig.party_fight_changed.connect(_kill_on_seat)
	var kills := Run.kills
	Router.join_fight()
	# (set before the ask goes out, so it is here now)
	var cb: Combat = Router.combat
	var ended := await _until(func() -> bool: return cb != null and cb.finished, 5.0)
	Sig.party_fight_changed.disconnect(_kill_on_seat)
	_ok("(kill) the host seated this ship and killed the last hull in one frame", _killed)
	_ok("(kill) the answer, already over, goes to the win: %s, paid as one of %d" % [
		cb.result if cb != null else &"none", cb.wreck_hands if cb != null else 0],
		ended and cb.result == &"victory" and cb.wreck_hands == 2 and Run.kills == kills + 1)
	if cb != null and not cb.finished:
		cb.release()
		Router.combat = null
	await _settle()


## On the host's push that seats this ship, the kill, in the same frame.
func _kill_on_seat(at: int) -> void:
	if _killed or at != _kill_at or _host == null:
		return
	var f := _host.fight_at(at)
	if f == null or f.over or not f.crew.has(Net.local_id()):
		return
	_killed = true
	for i in f.foes.size():
		_host.hurt_foe(at, i, 9999, 1)


## An arrival ambush at a system where VELA is fighting: her fight, said so.
func _ambush_at_their_fight() -> void:
	print("\n--- an arrival ambush where a partner is already fighting")
	var at := _systems[4]
	await _go(at)
	var v := _plan(&"cutter", [])
	await _host.open_fight(at, v.foe_ids(), v.foe_hp(), v.foe_brace(), v.foe_hp_now(), v.grown)
	await _until(func() -> bool: return not Router.party_fight_here().is_empty(), 4.0)
	Run.map[at].ambush_rolled = true
	Run.map[at].ambush_pending = true
	_said.clear()
	Router.resolve_current_node()
	var joined := await _until(func() -> bool:
		return Router.combat != null and Router.combat.is_shared(), 5.0)
	_ok("(ambush) the ambush joins VELA's fight", joined and Router.combat.foe_ids() == PackedStringArray(["cutter"]))
	_said_once("(ambush)", "VELA is already fighting here. You join their fight.")
	_ok("(ambush) not \"Contact.\", and no second line about fighting alongside her",
		not Array(_said).any(func(s: String) -> bool:
			return s.begins_with("Contact.") or s.begins_with("Fighting alongside")))
	for i in _host.fight_at(at).foes.size():
		_host.hurt_foe(at, i, 9999, 1)
	await _until(func() -> bool: return Router.combat == null or Router.combat.finished, 5.0)
	await _settle()


## A HOST SLOW TO ANSWER: still asking past three seconds, not fighting alone.
func _slow_answer() -> void:
	print("\n--- a host slow to answer")
	var at := _systems[5]
	await _go(at)
	_host.hold_asks = true
	_said.clear()
	Router.start_combat(DB.enemies[&"cutter"], [], false, true)
	await _until(func() -> bool: return false, NetSession.TAKE_TIMEOUT + 0.6)
	var cb: Combat = Router.combat
	_ok("(slow) past %.0f s the ship is still asking, not fighting a private copy (shared %s, hand %d)" % [
		NetSession.TAKE_TIMEOUT, str(cb != null and cb.is_shared()), cb.hand.size() if cb != null else -1],
		cb != null and not cb.is_shared() and cb.hand.is_empty() and not _host.fight_open_at(at))
	_said_once("(slow)", "Waiting for the host.")
	_host.release_asks()
	_host.hold_asks = false
	var took := await _until(func() -> bool: return cb != null and cb.is_shared(), 5.0)
	_ok("(slow) the late answer is taken: one fight, this ship in the host's crew",
		took and _host.fight_at(at) != null and _host.fight_at(at).crew.has(Net.local_id()))
	if cb != null:
		Net.leave_fight(at)
		cb.release()
	Router.combat = null
	await Harness.frames(_tree, 2)


## SAVE & EXIT while the host is still answering: the answer, when it comes,
## seats a ship that is not there any more, so it is left again.
func _left_while_asking() -> void:
	print("
--- SAVE & EXIT while the host is still answering")
	var at := _systems[6]
	await _go(at)
	SaveGame.save()
	var me := Net.local_id()
	_host.hold_asks = true
	Router.start_combat(DB.enemies[&"cutter"], [], false, true)
	await Harness.frames(_tree, 5)
	var errs := _errs.n
	await _menu(&"save")
	await Harness.frames(_tree, 3)
	_host.release_asks()
	_host.hold_asks = false
	var answered := await _until(func() -> bool: return _host.fight_at(at) != null, 3.0)
	_ok("(asking) the answer that comes after SAVE & EXIT is left again: the host's crew lets the ship go",
		answered and await _until(func() -> bool: return not _host.fight_at(at).crew.has(me), 3.0))
	await Harness.frames(_tree, 5)
	_ok("(asking) and nothing here breaks (%d errors%s)" % [_errs.n - errs,
		(": " + " | ".join(_errs.first)) if _errs.n > errs else ""], _errs.n == errs)


## CONTINUE after the party's kill restarted the saved fight and spawned a fresh enemy.
## Why: docs/why/MidJoinTest.md#continue-after-kill
func _continue_after_the_kill() -> void:
	print("\n--- CONTINUE after the party killed the fight this ship saved out of")
	_new_run()
	await Harness.frames(_tree, 2)
	var at := _systems[7]
	await _go(at)
	SaveGame.save()
	var me := Net.local_id()
	var z := _plan(&"cutter", [])
	await _host.open_fight(at, z.foe_ids(), z.foe_hp(), z.foe_brace(), z.foe_hp_now(), z.grown)
	if not _ok("(after-kill) JOIN FIGHT is offered", await _until(func() -> bool: return Router.can_join_fight(), 4.0)):
		return
	Router.join_fight()
	if not _ok("(after-kill) joined", await _until(func() -> bool:
			return Router.combat != null and Router.combat.is_shared() and _host.fight_at(at).crew.has(me), 5.0)):
		return
	await _menu(&"save")
	await _until(func() -> bool: return not _host.fight_at(at).crew.has(me), 3.0)
	var killed := _host.fight_at(at)
	for i in killed.foes.size():
		_host.hurt_foe(at, i, 9999, 1)
	_ok("(after-kill) VELA kills it while this ship is away (paid %d)" % killed.paid, await _until(func() -> bool:
		return Net.fight_at(at) != null and Net.fight_at(at).over, 3.0) and killed.over and killed.paid == 1)
	_said.clear()
	Router.continue_run()
	await Harness.frames(_tree, 20)
	_ok("(after-kill) CONTINUE opens no fight here: none on screen, the host's still the one she won (%s)" % [
		"none" if Router.combat == null else ("shared" if Router.combat.is_shared() else "own")],
		not Router.in_combat() and _host.fight_at(at) == killed and killed.over)
	_said_once("(after-kill)", "The fight ended while you were away.")
	if Router.combat != null:
		Router.drop_combat()

	# A FIGHT EVERYONE SIMPLY LEFT is not finished: CONTINUE starts it again,
	# as SAVE & EXIT always has.
	at = _systems[8]
	await _go(at)
	SaveGame.save()
	Router.start_combat(DB.enemies[&"cutter"], [], false, true)
	if not _ok("(left-alone) this ship opens a fight alone", await _until(func() -> bool:
			return Router.combat != null and Router.combat.is_shared(), 5.0)):
		return
	await _menu(&"save")
	var gone := await _until(func() -> bool:
		return _host.fight_at(at) != null and _host.fight_at(at).over, 3.0)
	_ok("(left-alone) SAVE & EXIT leaves it empty and unpaid (paid %d)" % _host.fight_at(at).paid,
		gone and _host.fight_at(at).paid == 0)
	Router.continue_run()
	_ok("(left-alone) and CONTINUE starts it again, the party's", await _until(func() -> bool:
		return (Router.combat != null and Router.combat.is_shared() and _host.fight_open_at(at)
			and _host.fight_at(at).crew.has(me)), 5.0))
	if Router.combat != null:
		Router.drop_combat()
	await Harness.frames(_tree, 3)


## While the host holds the ask, END TURN ran a private turn; FLEE and HAIL were open.
## Why: docs/why/MidJoinTest.md#host-holds-the-ask
func _pressed_while_asking() -> void:
	print("\n--- END TURN, FLEE and HAIL while the host holds the ask")
	_new_run()
	await Harness.frames(_tree, 2)
	var at := _systems[9]
	await _go(at)
	var me := Net.local_id()
	_host.hold_asks = true
	Router.start_combat(DB.enemies[&"cutter"], [], false, true)
	await Harness.frames(_tree, 5)
	var cb: Combat = Router.combat
	if not _ok("(press) asking", cb != null and not cb.is_shared()):
		_host.release_asks()
		_host.hold_asks = false
		return
	var hp := Run.hp
	cb.end_turn()
	await Harness.frames(_tree, 3)
	_ok("(press) END TURN does nothing yet: turn %d, hand %d, hull %d -> %d" % [cb.turn, cb.hand.size(), hp, Run.hp],
		cb.turn == 1 and cb.hand.is_empty() and Run.hp == hp and not cb.waiting)
	_ok("(press) FLEE and HAIL are shut (flee %s, hail %s)" % [str(cb.can_flee()), str(cb.can_hail())],
		not cb.can_flee() and not cb.can_hail())
	var card: CardData = cb.deck[0] if not cb.deck.is_empty() else null
	_ok("(press) and no card can be played", card != null and not cb.can_play(card))
	_host.release_asks()
	_host.hold_asks = false
	_ok("(press) the answer begins it: the party's, turn 1, a hand dealt", await _until(func() -> bool:
		return cb.is_shared() and cb.turn == 1 and not cb.hand.is_empty(), 5.0))
	Router.drop_combat()
	await Harness.frames(_tree, 3)

	# ENDED UNBEGUN: the late answer must not attach it
	at = _systems[10]
	await _go(at)
	_host.hold_asks = true
	Router.start_combat(DB.enemies[&"cutter"], [], false, true)
	await Harness.frames(_tree, 5)
	cb = Router.combat
	if cb == null:
		_fail("(press) no fight to end while asking")
		_host.release_asks()
		_host.hold_asks = false
		return
	cb._finish(&"fled", "Gone.")
	_host.release_asks()
	_host.hold_asks = false
	await _until(func() -> bool: return _host.fight_at(at) != null, 3.0)
	var let_go := await _until(func() -> bool:
		return _host.fight_at(at) != null and not _host.fight_at(at).crew.has(me), 3.0)
	_ok("(press) a fight that ended while asking is never attached: the seat is left (shared %s)" % str(cb.is_shared()),
		let_go and not cb.is_shared())
	await _settle()


## A join answered with a newer fight must write down that one for SAVE & EXIT.
## Why: docs/why/MidJoinTest.md#join-answered-otherwise
func _join_answered_with_another() -> void:
	print("\n--- a JOIN the host answers with a newer fight here")
	var at := _systems[11]
	await _go(at)
	var x := _plan(&"cutter", [])
	await _host.open_fight(at, x.foe_ids(), x.foe_hp(), x.foe_brace(), x.foe_hp_now(), x.grown)
	if not _ok("(newer) JOIN FIGHT is offered", await _until(func() -> bool: return Router.can_join_fight(), 4.0)):
		return
	_host.hold_asks = true
	Router.join_fight()
	await Harness.frames(_tree, 5)
	for i in _host.fight_at(at).foes.size():
		_host.hurt_foe(at, i, 9999, 1)
	var y := _plan(&"lancer", [&"hulk"])
	await _host.open_fight(at, y.foe_ids(), y.foe_hp(), y.foe_brace(), y.foe_hp_now(), y.grown)
	_host.release_asks()
	_host.hold_asks = false
	var cb: Combat = Router.combat
	if not _ok("(newer) seated in the newer fight", await _until(func() -> bool:
			return cb != null and cb.is_shared(), 5.0)):
		return
	var want := PackedStringArray(["lancer", "hulk"])
	_ok("(newer) the enemy is the newer fight's (%s)" % str(cb.foe_ids()), cb.foe_ids() == want)
	_ok("(newer) and SAVE & EXIT would restart it (%s)" % str(Router.current_fight.get("ids", [])),
		Router.current_fight.get("ids", []) == ["lancer", "hulk"])
	for i in _host.fight_at(at).foes.size():
		_host.hurt_foe(at, i, 9999, 1)
	await _until(func() -> bool: return cb.finished, 5.0)
	await _settle()


# --- slice 2: joining late, stunned -----------------------------------------

## VELA's fight at `at`, opened on the host and moved to turn 2 by her END
## TURN (the swing forced to a roster-only pilot nobody is, so nothing here is
## shot by it). The fight, on the host.
func _vela_on_turn_two(at: int) -> SharedFight:
	var v := _plan(&"cutter", [])
	await _host.open_fight(at, v.foe_ids(), v.foe_hp(), v.foe_brace(), v.foe_hp_now(), v.grown)
	_host.forced_target = 1
	_host.report_end_turn(at)
	_host.forced_target = 0
	await _until(func() -> bool: return Net.fight_at(at) != null and Net.fight_at(at).turn == 2, 3.0)
	return _host.fight_at(at)


## The fight screen on top, or null.
func _screen() -> SectorScreen:
	return Router.current as SectorScreen if Router.current is SectorScreen else null


## A JOIN ON TURN 2: stunned, everything shut, then shot, then its turn.
func _stunned_join() -> void:
	print("\n--- a JOIN on turn 2: stunned until the enemy's turn is over")
	var at := _systems[12]
	await _go(at)
	var me := Net.local_id()
	var hf := await _vela_on_turn_two(at)
	if not _ok("(stun) VELA's fight is on turn 2 and JOIN FIGHT is offered", hf != null and hf.turn == 2
			and await _until(func() -> bool: return Router.can_join_fight(), 4.0)):
		return
	_said.clear()
	Router.join_fight()
	var cb: Combat = null
	var joined := await _until(func() -> bool: return Router.combat != null and Router.combat.is_shared(), 5.0)
	cb = Router.combat
	if not _ok("(stun) joined", joined):
		return
	await Harness.frames(_tree, 4)
	_ok("(stun) stunned: no hand, no energy (hand %d, energy %d)" % [cb.hand.size(), cb.energy],
		cb.stunned and cb.hand.is_empty() and cb.energy == 0)
	var card: CardData = cb.deck[0] if not cb.deck.is_empty() else null
	_ok("(stun) no card can be played", card != null and not cb.can_play(card))
	_ok("(stun) FLEE and HAIL are shut, for the stun (%s, %s)" % [cb.flee_cause(), cb.hail_cause()],
		not cb.can_flee() and not cb.can_hail() and cb.flee_cause() == &"stunned" and cb.hail_cause() == &"stunned")
	var turn := cb.turn
	cb.end_turn()
	await Harness.frames(_tree, 3)
	_ok("(stun) END TURN does nothing (turn %d, waiting %s)" % [cb.turn, str(cb.waiting)],
		cb.turn == turn and not cb.waiting and cb.stunned)
	var sc := _screen()
	if _ok("(stun) the fight screen is up", sc != null):
		_ok("(stun) END TURN reads STUNNED and is greyed (\"%s\", %s)" % [sc._end_button.text, str(sc._end_button.disabled)],
			sc._end_button.text == "STUNNED" and sc._end_button.disabled)
		_ok("(stun) its tooltip says what it means", sc._end_button.tooltip_text.replace("\n", " ").contains("You act after the enemy's turn, and it can still shoot you."))
		_ok("(stun) the drawer says why it is empty (\"%s\")" % sc._stun_note.text,
			sc._stun_note.visible and sc._stun_note.text == "You are stunned until the enemy's turn ends.")
		_ok("(stun) HAIL and FLEE are greyed, under their names, and say why",
			sc._hail_button.disabled and sc._flee_button.disabled and sc._hail_button.text == "HAIL"
			and sc._flee_button.text == "FLEE" and sc._flee_button.tooltip_text.contains("You are stunned."))
	_ok("(stun) the log says \"Fighting alongside VELA.\" then \"You are stunned until the enemy's turn ends.\" (%s)" % str(_said),
		_said.find("Fighting alongside VELA.") >= 0
		and _said.find("You are stunned until the enemy's turn ends.") > _said.find("Fighting alongside VELA."))
	_ok("(stun) the host counts it ended and stunned, and waits only on VELA (%s)" % str(hf.waiting_on()),
		hf.stunned.has(me) and hf.ended.has(me) and hf.waiting_on() == PackedInt32Array([1]))
	# VELA ends; the swing is forced to this ship; the turn moves
	var hits: Array = []
	var on_hit := func(on_you: bool, _w: int, _t: int, _a: int, _m: int, _h: int) -> void:
		if on_you:
			hits.append(1)
	Sig.combat_hit.connect(on_hit)
	Run.heat = Run.heat_cap() + 3
	var hp0 := Run.hp
	_said.clear()
	_host.forced_target = me
	_host.report_end_turn(at)
	_host.forced_target = 0
	var moved := await _until(func() -> bool: return not cb.stunned and cb.turn == 3, 4.0)
	await Harness.frames(_tree, 3)
	Sig.combat_hit.disconnect(on_hit)
	_ok("(stun) it can be shot: the enemy's swing landed on it (%d)" % hits.size(), hits.size() >= 1)
	_ok("(stun) the turn moves, the stun clears, and the hand comes (turn %d, hand %d)" % [cb.turn, cb.hand.size()],
		moved and not cb.hand.is_empty() and cb.energy > 0)
	_said_once("(stun)", "Your turn.")
	_ok("(stun) the overheat check ran once for the turn sat out (hull %d -> %d)" % [hp0, Run.hp],
		Array(_said).filter(func(s: String) -> bool: return s.contains("OVERHEAT")).size() == 1 and Run.hp <= hp0 - 3)
	Run.heat = 0
	# (as Run's own heat changes do: END TURN shows the burn past the cap, Dec 8)
	Sig.resources_changed.emit()
	if sc != null:
		await Harness.frames(_tree, 2)
		_ok("(stun) END TURN reads END TURN again, live", sc._end_button.text == "END TURN" and not sc._end_button.disabled
			and not sc._stun_note.visible)
	# A THIRD PILOT walks in now (turn 3, after this ship's turn began): said
	# here, stunned
	_host.roster[888] = _host._slot(888, "Mercer", &"graevor", 5)
	_host._push_roster()
	await _until(func() -> bool: return Net.name_of(888) != "", 3.0)
	_said.clear()
	_host._open_or_join(at, hf.foe_ids, PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), -1, 888, 2)
	_ok("(stun) a partner's late join is said: \"MERCER joins the fight, stunned until the enemy's turn is over.\"",
		await _until(func() -> bool: return _said.has("MERCER joins the fight, stunned until the enemy's turn is over."), 3.0))
	_host._apply_leave(at, 888)
	_host.roster.erase(888)
	_host._push_roster()
	for i in hf.foes.size():
		_host.hurt_foe(at, i, 9999, 1)
	await _until(func() -> bool: return cb.finished, 5.0)
	await _settle()


## THE KILL WHILE STUNNED IS PAID: crew at the kill, stunned or not.
func _paid_while_stunned() -> void:
	print("\n--- the kill while stunned")
	var at := _systems[13]
	await _go(at)
	var hf := await _vela_on_turn_two(at)
	await _until(func() -> bool: return Router.can_join_fight(), 4.0)
	Router.join_fight()
	var cb: Combat = null
	await _until(func() -> bool: return Router.combat != null and Router.combat.is_shared() and Router.combat.stunned, 5.0)
	cb = Router.combat
	if not _ok("(paid) joined stunned", cb != null and cb.stunned):
		return
	var kills := Run.kills
	for i in hf.foes.size():
		_host.hurt_foe(at, i, 9999, 1)
	var won := await _until(func() -> bool: return cb.finished, 5.0)
	_ok("(paid) VELA's kill pays this stunned ship: %s, the wrecks for %d players" % [cb.result, cb.wreck_hands],
		won and cb.result == &"victory" and cb.wreck_hands == 2 and Run.kills == kills + 1)
	await _settle()


## TURN 1 NEVER STUNS: a JOIN after VELA has fired acts at once.
func _turn_one_acts() -> void:
	print("\n--- a JOIN on turn 1, after VELA has fired")
	var at := _systems[14]
	await _go(at)
	var v := _plan(&"cutter", [])
	await _host.open_fight(at, v.foe_ids(), v.foe_hp(), v.foe_brace(), v.foe_hp_now(), v.grown)
	_host.hurt_foe(at, 0, 3, 1)
	await _until(func() -> bool: return Router.can_join_fight(), 4.0)
	Router.join_fight()
	var cb: Combat = null
	await _until(func() -> bool: return Router.combat != null and Router.combat.is_shared(), 5.0)
	cb = Router.combat
	await Harness.frames(_tree, 3)
	_ok("(turn1) not stunned: a hand, energy, END TURN live (hand %d)" % (cb.hand.size() if cb != null else -1),
		cb != null and not cb.stunned and not cb.hand.is_empty() and cb.energy > 0
		and not _host.fight_at(at).stunned.has(Net.local_id()))
	for i in _host.fight_at(at).foes.size():
		_host.hurt_foe(at, i, 9999, 1)
	await _until(func() -> bool: return cb == null or cb.finished, 5.0)
	await _settle()


## THE ASK AND VELA'S END TURN IN ONE HOST FRAME, the swing forced to this
## ship: a stunned joiner counts as ended, so the barrier closes and the swing
## comes while this ship is still asking. It is held and played as the fight
## begins.
func _hit_as_it_arrives() -> void:
	print("\n--- the ask and VELA's END TURN in one host frame")
	var at := _systems[15]
	await _go(at)
	var me := Net.local_id()
	await _vela_on_turn_two(at)
	await _until(func() -> bool: return Router.can_join_fight(), 4.0)
	_host.hold_asks = true
	Router.join_fight()
	await Harness.frames(_tree, 6)
	var hits: Array = []
	var on_hit := func(on_you: bool, _w: int, _t: int, _a: int, _m: int, _h: int) -> void:
		if on_you:
			hits.append(1)
	Sig.combat_hit.connect(on_hit)
	_said.clear()
	_host.forced_target = me
	_host.release_asks()
	_host.report_end_turn(at)
	_host.forced_target = 0
	_host.hold_asks = false
	var cb: Combat = null
	var began := await _until(func() -> bool: return Router.combat != null and Router.combat.is_shared() and not Router.combat.hand.is_empty(), 5.0)
	cb = Router.combat
	Sig.combat_hit.disconnect(on_hit)
	_ok("(arrive) the swing that came while it was asking landed on it (%d), and was said (%s)" % [
		hits.size(), str(Array(_said).filter(func(s: String) -> bool: return s.ends_with("hit you as you arrived.")))],
		hits.size() == 1 and Array(_said).any(func(s: String) -> bool: return s.ends_with("hit you as you arrived.")))
	_ok("(arrive) and the turn had moved: not stunned, a hand, turn %d" % (cb.turn if cb != null else -1),
		began and not cb.stunned and cb.turn == 3)
	for i in _host.fight_at(at).foes.size():
		_host.hurt_foe(at, i, 9999, 1)
	await _until(func() -> bool: return cb == null or cb.finished, 5.0)
	await _settle()


## A JOIN THAT LANDS AFTER THE KILL: nothing opened, nothing spent, back.
func _join_after_the_kill() -> void:
	print("\n--- a JOIN that lands after the kill")
	var at := _systems[16]
	await _go(at)
	var me := Net.local_id()
	var v := _plan(&"cutter", [])
	await _host.open_fight(at, v.foe_ids(), v.foe_hp(), v.foe_brace(), v.foe_hp_now(), v.grown)
	await _until(func() -> bool: return Router.can_join_fight(), 4.0)
	var dead_one := _host.fight_at(at)
	_host.hold_asks = true
	_said.clear()
	Router.join_fight()
	await Harness.frames(_tree, 6)
	for i in dead_one.foes.size():
		_host.hurt_foe(at, i, 9999, 1)
	await Harness.frames(_tree, 3)
	_host.release_asks()
	_host.hold_asks = false
	var back := await _until(func() -> bool: return Router.combat == null, 5.0)
	await Harness.frames(_tree, 4)
	_ok("(late) no fight here: back where it was", back and not Router.in_combat())
	_said_once("(late)", "The fight ended before you got there.")
	_ok("(late) and the host opened nothing: the fight there is the one that ended, without this ship",
		_host.fight_at(at) == dead_one and dead_one.over and not dead_one.crew.has(me))


## THE PARTY DROPS WHILE STUNNED: the enemy's turn it was sitting out is taken
## here, then the hand.
func _party_lost_while_stunned() -> void:
	print("\n--- the party drops while this ship is stunned")
	var at := _systems[17]
	await _go(at)
	await _vela_on_turn_two(at)
	await _until(func() -> bool: return Router.can_join_fight(), 4.0)
	Router.join_fight()
	var cb: Combat = null
	await _until(func() -> bool: return Router.combat != null and Router.combat.is_shared() and Router.combat.stunned, 5.0)
	cb = Router.combat
	if not _ok("(lost) joined stunned", cb != null and cb.stunned):
		return
	var turn := cb.turn
	cb._on_party_lost("gone")
	await Harness.frames(_tree, 3)
	_ok("(lost) the enemy's turn is taken here and the hand comes (turn %d -> %d, hand %d, shared %s)" % [
		turn, cb.turn, cb.hand.size(), str(cb.is_shared())],
		not cb.stunned and cb.turn == turn + 1 and not cb.hand.is_empty() and not cb.is_shared())
	Router.drop_combat()
	await Harness.frames(_tree, 3)


func _guest_done() -> void:
	Net.leave_party()
	if _host != null:
		_host.leave_party()
	if _branch != null:
		_tree.root.remove_child(_branch)
		_branch.queue_free()
		_branch = null
	await Harness.frames(_tree, 2)


# --- checks -------------------------------------------------------------------

## The fight on this machine is the party's: hull for hull, with the host's
## intents under each name.
func _takes(cb: Combat, f: SharedFight, tag: String, want: PackedStringArray) -> void:
	var got := PackedStringArray()
	for e in cb.enemies:
		got.append(String(e.template.id))
	_ok("%s the enemy here is the party's, hull for hull (%s, want %s)" % [tag, str(got), str(want)],
		got == want and cb.foe_ids() == want and f.foe_ids == want)
	var names := PackedStringArray()
	var host_names := PackedStringArray()
	for i in f.foes.size():
		host_names.append(_picked_name(f, i))
		names.append(cb.enemies[i].intent.name if i < cb.enemies.size() and cb.enemies[i].intent != null else "?")
	_ok("%s each hull shows the intent the host picked (%s, host %s)" % [tag, str(names), str(host_names)],
		names == host_names)


func _said_once(tag: String, line: String) -> void:
	_ok("%s the log says \"%s\" once" % [tag, line], Array(_said).count(line) == 1)


func _picked_name(f: SharedFight, i: int) -> String:
	var e := f.foes[i]
	if e.kind == SharedFight.Pick.ESCAPE:
		return Combat.escape_intent().name
	var tpl: EnemyTemplate = DB.enemies.get(StringName(f.foe_ids[i]))
	if tpl == null:
		return "?"
	var list: Array[IntentData] = tpl.pool if e.kind == SharedFight.Pick.POOL else tpl.loop
	return list[e.pick].name if e.pick >= 0 and e.pick < list.size() else "?"


# --- plumbing -----------------------------------------------------------------

## A fresh run on a fixed galaxy, and the plain systems to fight at.
func _new_run() -> void:
	Rng.forced = 4242
	print("  [seed] 4242")
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	_systems.clear()
	for n: MapGen.MapNode in Run.map:
		if n.index > 0 and n.type == MapGen.NodeType.SYSTEM and not n.cleared \
				and n.region != MapGen.Region.FAUNA:
			_systems.append(n.index)


## Parked at system `at`, on LOCAL.
func _go(at: int) -> void:
	Run.at = at
	Run.map[at].visited = true
	SectorScreen._approached_at = at
	Router.show_local()
	await Harness.frames(_tree, 3)


## Numbers for a fight, as a ship plans it here.
func _plan(lead: StringName, extras: Array) -> Combat:
	var more: Array = []
	for id in extras:
		more.append(DB.enemies[id])
	var cb := Combat.new()
	cb.plan(DB.enemies[lead], maxi(1, Run.node_at().danger), more)
	return cb


## The host in this process, on its own branch with its own multiplayer API.
func _host_peer() -> NetSession:
	_branch = Node.new()
	_branch.name = "midjoin_host"
	_tree.root.add_child(_branch)
	var api := SceneMultiplayer.new()
	api.root_path = _branch.get_path()
	_tree.set_multiplayer(api, _branch.get_path())
	var s := NetSession.new()
	s.name = "Net"
	s.handshake_timeout = 4.0
	_branch.add_child(s)
	return s


## The escape menu's SAVE & EXIT or ABANDON, as a player reaches them.
func _menu(which: StringName) -> void:
	var main := get_parent()
	if main == null or not main.has_method(&"toggle_menu"):
		_fail("no Main to open the escape menu on")
		return
	main.call(&"toggle_menu", false)
	await Harness.frames(_tree, 1)
	var pm := Harness.first(_tree.root, func(n: Node) -> bool: return n is PauseMenu) as PauseMenu
	if pm == null:
		_fail("the escape menu did not open")
		return
	# Every chart's turn tick lands in the exit's own frame: the draw that came
	# after `Run.hull = null` only under the gate's load, now every time.
	# Why: docs/why/MidJoinTest.md#exit-frame-draw
	_redraw_charts(_tree.root)
	if which == &"save":
		pm.save_and_quit_requested.emit()
	else:
		pm.quit_requested.emit()


func _redraw_charts(n: Node) -> void:
	if n is MapChart:
		(n as MapChart).queue_redraw()
	for c in n.get_children():
		_redraw_charts(c)


## Whatever the fight's end handed over to, played out.
func _settle() -> void:
	await Harness.frames(_tree, 6)
	if Router.combat != null and Router.combat.finished:
		Router.after_combat(Router.combat)
		await Harness.frames(_tree, 3)


func _until(condition: Callable, timeout: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await _tree.process_frame
	return condition.call()


func _fail(why: String) -> void:
	h._fail(why)


func _finish() -> void:
	h.verdict("midjointest")
	_tree.quit(h.code())
