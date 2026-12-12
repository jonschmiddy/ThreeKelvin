extends Node

## The co-op tow (PROTOCOL 25, Jon, Dec 2): a lost ship is a DISABLED wreck, a partner hitches it,
## tows it at 2x fuel, lets go, and a station repairs it to 1/4 free; every ship a wreck ends the run;
## solo is unchanged. Loopback sessions for the host's rules, then the ship side on the real Run.
## Why: docs/why/ReviveTest.md#revive-test

const PORT_BASE := 34470

var h := Harness.new()
var _tree: SceneTree
var _branches: Array[Node] = []
var _serial := 0
## Three plain systems and a station's, on this run's map.
var _s1 := -1
var _s2 := -1
var _s3 := -1
var _st := -1


## One ship's end of a tow: the sessions here share one Run, so each keeps its own record.
class Ship extends PartyTow:
	var towing := 0
	var at := -1
	var wreck := false
	var repaired_at := -1
	var lost := false

	func set_towing(w: int) -> void:
		towing = w

	func towed_to(a: int) -> void:
		at = a

	func repaired(a: int) -> void:
		if wreck:
			wreck = false
			at = a
			repaired_at = a

	func party_lost() -> void:
		if wreck:
			lost = true

	func is_wreck() -> bool:
		return wreck


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await Harness.frames(_tree, 2)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	_pick_places()
	print("\n=== the host's rules, three ships on loopback ===")
	await _tow_tests()
	print("\n=== a ship leaving, and the last one flying ===")
	await _leave_tests()
	print("\n=== 2x fuel on the real Run ===")
	_fuel_tests()
	print("\n=== the wreck on the real Run: towed, repaired to 1/4, given up ===")
	_wreck_tests()
	print("\n=== the loss itself: solo dies, a party disables ===")
	await _die_tests()
	h.verdict("revivetest")
	_tree.quit(h.code())


func _pick_places() -> void:
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.STATION:
			if _st < 0:
				_st = n.index
		elif n.type == MapGen.NodeType.SYSTEM:
			if _s1 < 0:
				_s1 = n.index
			elif _s2 < 0:
				_s2 = n.index
			elif _s3 < 0:
				_s3 = n.index
	_ok("the map has a station and three plain systems (%d %d %d, station %d)" % [_s1, _s2, _s3, _st],
		_st >= 0 and _s3 >= 0)


# --- the host's rules -------------------------------------------------------

## Host H, guests A and B, in the dive, each with its own Ship record, all flying at `_s1`.
func _party_of_three(port: int) -> Array:
	var host := _peer("host")
	var t := DirectTransport.new()
	t.port = port
	t.advertise = "127.0.0.1"
	var code := host.host_party("Vela", &"rasken", t)
	var a := _peer("a")
	a.join_party(code, "Ash", &"graevor", DirectTransport.new())
	var b := _peer("b")
	b.join_party(code, "Bo", &"pyrath", DirectTransport.new())
	var seated := await _wait_until(func() -> bool:
		return host.party_size() == 3 and a.party_size() == 3 and b.party_size() == 3, 5.0)
	if not _ok("three ships in the party", seated):
		return []
	for s: NetSession in [host, a, b]:
		s.tow_side = Ship.new()
		s.dive_seed = Run.galaxy_seed
		s._set_state(NetSession.State.DIVING)
	for s: NetSession in [host, a, b]:
		_say(host, s.local_id(), _s1, false)
	await _settled(host)
	return [host, a, b]


## A presence as the host hears it: ship `id` at `at`, lost or flying.
func _say(host: NetSession, id: int, at: int, dead: bool) -> void:
	var w := ShipBuild.local().to_wire()
	w["dead"] = dead
	w["pilot"] = "p%d" % id
	host._apply_presence(id, w, at, 1)


## Every session agrees with the host on where everyone is, who is lost, and the tows.
func _settled(host: NetSession) -> bool:
	return await _wait_until(func() -> bool:
		for br in _branches:
			var s := br.get_node_or_null("Net") as NetSession
			if s == null or s.state != NetSession.State.DIVING or s == host:
				continue
			if hash(s.tows) != hash(host.tows):
				return false
			for id: int in host.roster:
				if not s.roster.has(id) or s.where_is(id) != host.where_is(id) \
						or hash(s.roster[id].build) != hash(host.roster[id].build):
					return false
		return true, 3.0)


func _ship(s: NetSession) -> Ship:
	return s.tow_side as Ship


## A ship lost: its presence says dead and its record is a wreck.
func _lose(host: NetSession, s: NetSession, at: int) -> void:
	_ship(s).wreck = true
	_say(host, s.local_id(), at, true)


func _tow_tests() -> void:
	var three := await _party_of_three(PORT_BASE)
	if three.is_empty():
		await _teardown()
		return
	var host: NetSession = three[0]
	var a: NetSession = three[1]
	var b: NetSession = three[2]
	var aid := a.local_id()
	var bid := b.local_id()

	# DISABLE: a loss with a partner flying is a wreck
	_ok("with partners flying, a loss is a wreck (revive_open)", a.revive_open() and b.revive_open())
	_lose(host, b, _s1)
	await _settled(host)
	_ok("B lost: its build says dead everywhere", a.build_of(bid).dead and host.build_of(bid).dead)
	_ok("and the run is not over for anyone", not _ship(b).lost and not _ship(a).lost)
	_ok("the PARTY card reads DISABLED", PartyCard.STAMP == "DISABLED" and PartyGive.LOST == "DISABLED")

	# HITCH: one press, same system only
	_ok("A may hitch B here", a.can_hitch(aid, bid) and a.wrecks_here().size() == 1 and a.wrecks_here()[0] == bid)
	_ok("B may not hitch itself, nor a flying ship", not b.can_hitch(bid, bid) and not b.can_hitch(bid, aid)
		and not a.can_hitch(aid, 1))
	a.hitch(bid)
	var hitched := await _wait_until(func() -> bool: return _ship(a).towing == bid, 3.0)
	_ok("A hitched B: the host says so, and A's ship tows", hitched and host.tower_of(bid) == aid)
	await _settled(host)
	_ok("every session sees the tow", b.tower_of(bid) == aid and a.towing_of(aid) == bid)
	_ok("nobody else may hitch it", not host.can_hitch(1, bid))
	host._apply_hitch(1, bid)
	_ok("and the host holds that too", host.tower_of(bid) == aid)

	# TOW: the wreck goes where its tower goes
	_say(host, aid, _s2, false)
	var moved := await _wait_until(func() -> bool: return _ship(b).at == _s2, 3.0)
	_ok("A jumps: B's wreck is told it is at %d" % _s2, moved)
	await _settled(host)
	_ok("and every session draws it there", host.where_is(bid) == _s2 and a.where_is(bid) == _s2)
	_say(host, bid, _s1, true)
	_ok("a late presence from the wreck does not move it back", host.where_is(bid) == _s2)

	# UNHITCH: the wreck stays
	a.unhitch()
	var let_go := await _wait_until(func() -> bool: return _ship(a).towing == 0, 3.0)
	_ok("A lets go", let_go and host.tows.is_empty())
	_say(host, aid, _s3, false)
	await _settled(host)
	_ok("A jumps on; B stays at %d" % _s2, host.where_is(bid) == _s2 and _ship(b).at == _s2)
	_ok("and A cannot hitch it from another system", not a.can_hitch(aid, bid))

	# A STATION REPAIRS IT, free, and lets go
	_say(host, aid, _s2, false)
	await _settled(host)
	a.hitch(bid)
	await _wait_until(func() -> bool: return _ship(a).towing == bid, 3.0)
	_say(host, aid, _st, false)
	var in_port := await _wait_until(func() -> bool: return _ship(b).repaired_at == _st, 3.0)
	_ok("towed into the station at %d: B is repaired there" % _st, in_port and not _ship(b).wreck)
	await _settled(host)
	_ok("and the line is let go", host.tows.is_empty() and _ship(a).towing == 0)
	_say(host, bid, _st, false)
	await _settled(host)
	_ok("B flying again: not a wreck anywhere", not a.build_of(bid).dead)

	# HITCHED AT A STATION: in already
	_ship(b).repaired_at = -1
	_lose(host, b, _st)
	await _settled(host)
	a.hitch(bid)
	_ok("a wreck hitched at a station is repaired at once",
		await _wait_until(func() -> bool: return _ship(b).repaired_at == _st, 3.0))
	_say(host, bid, _st, false)
	await _settled(host)

	# A TOWER LOST LETS GO
	_say(host, aid, _s1, false)
	_lose(host, b, _s1)
	await _settled(host)
	a.hitch(bid)
	await _wait_until(func() -> bool: return _ship(a).towing == bid, 3.0)
	_lose(host, a, _s1)
	await _settled(host)
	_ok("the tower lost: the line goes and the wreck stays", host.tows.is_empty() and host.where_is(bid) == _s1)
	_ok("the host still flies, so nothing is over", not _ship(a).lost and not _ship(b).lost)
	_ok("the host is the last one flying: its loss is no wreck", not host.revive_open() and a.revive_open())

	# ALL DISABLED: the last ship flying dies as a death does, and the run is over for every wreck
	_say(host, 1, _s1, true)
	var over := await _wait_until(func() -> bool: return _ship(a).lost and _ship(b).lost, 3.0)
	_ok("nobody flying: the run is over for both wrecks", over)
	_ok("and the host's plain death is not told twice", not _ship(host).lost)
	await _teardown()


func _leave_tests() -> void:
	var three := await _party_of_three(PORT_BASE + 1)
	if three.is_empty():
		await _teardown()
		return
	var host: NetSession = three[0]
	var a: NetSession = three[1]
	var b: NetSession = three[2]
	var aid := a.local_id()
	var bid := b.local_id()
	_lose(host, b, _s1)
	await _settled(host)
	a.hitch(bid)
	await _wait_until(func() -> bool: return host.tower_of(bid) == aid, 3.0)
	a.leave_party()
	var gone := await _wait_until(func() -> bool: return not host.roster.has(aid), 3.0)
	_ok("the tower leaves: its line goes, the wreck stays at %d" % _s1,
		gone and host.tows.is_empty() and host.where_is(bid) == _s1)
	_ok("and the host still flies, so B waits", not _ship(b).lost)
	await _teardown()
	# THE LAST SHIP FLYING LEAVES: the wrecks left are a party lost
	three = await _party_of_three(PORT_BASE + 3)
	if three.is_empty():
		await _teardown()
		return
	host = three[0]
	a = three[1]
	b = three[2]
	aid = a.local_id()
	_lose(host, b, _s1)
	_lose(host, host, _s1)
	await _settled(host)
	_ok("two wrecks and A flying: nothing is over", not _ship(b).lost and not _ship(host).lost)
	a.leave_party()
	_ok("A leaves: every ship left is a wreck, the run is over for both",
		await _wait_until(func() -> bool: return _ship(b).lost and _ship(host).lost, 3.0))
	await _teardown()


# --- the ship side, on the real Run ------------------------------------------

func _fuel_tests() -> void:
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var t: MapGen.MapNode = null
	for raw in Run.in_range():
		var n: MapGen.MapNode = raw
		if n.sensed and n.index != Run.at and Run.can_jump_to(n):
			t = n
			break
	if not _ok("a jump on offer from the start", t != null):
		return
	var alone := Run.fuel_cost_to(t)
	Run.towing = 99
	_ok("towing, a jump costs 2x: %d, not %d" % [Run.fuel_cost_to(t), alone], Run.fuel_cost_to(t) == alone * 2)
	_ok("and says what it costs alone when asked", Run.fuel_cost_to(t, false) == alone)
	Run.fuel = alone * 2 - 1
	_ok("short of 2x, the jump is not offered", not Run.can_jump_to(t))
	_ok("though alone it would be", Run.can_jump_to(t, false))
	Run.check_stranded()
	_ok("and short of a tow is not adrift", not Run.dead)
	Run.fuel = alone * 2 + 3
	Run.towing = 0
	_ok("let go, it costs what it did", Run.fuel_cost_to(t) == alone)
	Run.towing = 99
	var jumps := Run.jumps
	Run.jump_to(t.index)
	_ok("a towed jump burns 2x: %d left" % Run.fuel, Run.fuel == 3 and Run.at == t.index and Run.jumps == jumps + 1)
	Run.towing = 0


func _wreck_tests() -> void:
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var ended: Array = []
	var on_end := func(won: bool, why: String) -> void: ended.append([won, why])
	Sig.run_ended.connect(on_end)
	Run.place_in_hold(MaterialData.by_id(&"coil_stock"))
	# (scrap is totes in the hold since Dec 2: they ride along too)
	Run.add_scrap(7)
	var scrap := Run.scrap_total()
	var hold := Run.cargo.size()
	var fuel := Run.fuel
	var jumps := Run.jumps
	var credits := Run.credits
	Run.hp = 0
	Run.disable("Shot to pieces.")
	_ok("disabled: lost and a wreck, the run not ended", Run.dead and Run.disabled and ended.is_empty())
	_ok("a wreck is offered no jump", not Run.has_legal_jump())
	Run.die("Again.")
	_ok("a wreck cannot die again", Run.disabled and ended.is_empty() and Run.death_reason == "Shot to pieces.")
	Run.towed_to(_s2)
	_ok("towed: only where it is moves (fuel, jumps, hold kept)",
		Run.at == _s2 and Run.fuel == fuel and Run.jumps == jumps and Run.cargo.size() == hold)
	Run.tow_repaired(_st)
	var quarter := maxi(1, int(Run.max_hp() * Run.TOW_REPAIR))
	_ok("towed into the station: back in the run at 1/4 hull (%d/%d), free" % [Run.hp, Run.max_hp()],
		not Run.dead and not Run.disabled and Run.at == _st and Run.hp == quarter and Run.credits == credits)
	_ok("and the hold rode along (%d things, %d scrap in totes)" % [hold, scrap],
		hold > 0 and Run.cargo.size() == hold and scrap == 7 and Run.scrap_total() == scrap)
	Run.disable("Shot to pieces again.")
	Run.give_up()
	_ok("given up: the run ends as a death", ended.size() == 1 and not bool(ended[0][0])
		and Run.dead and not Run.disabled)
	Sig.run_ended.disconnect(on_end)


## The real decision in `Run.die`: offline it dies as it always has; in a dive with a partner
## flying (the autoload `Net` hosting one loopback guest) it is a wreck.
func _die_tests() -> void:
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	Run.die("Solo.")
	_ok("solo: a loss ends the run, no wreck", Run.dead and not Run.disabled)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var t := DirectTransport.new()
	t.port = PORT_BASE + 2
	t.advertise = "127.0.0.1"
	var code := Net.host_party("Vela", &"rasken", t)
	var g := _peer("guest")
	g.join_party(code, "Ash", &"graevor", DirectTransport.new())
	if not _ok("the game's own session hosts a guest",
			await _wait_until(func() -> bool: return Net.party_size() == 2, 5.0)):
		Net.leave_party()
		await _teardown()
		return
	Net.dive_seed = Run.galaxy_seed
	Net._set_state(NetSession.State.DIVING)
	_say(Net, g.local_id(), Run.at, false)
	Run.die("In a party.")
	_ok("in a dive with a partner flying, a loss is a wreck", Run.dead and Run.disabled)
	Run.give_up()
	Net.leave_party()
	await _teardown()


# --- plumbing ---------------------------------------------------------------

func _peer(peer_name: String) -> NetSession:
	_serial += 1
	var branch := Node.new()
	branch.name = "%s_%d" % [peer_name, _serial]
	_tree.root.add_child(branch)
	_branches.append(branch)
	var api := SceneMultiplayer.new()
	api.root_path = branch.get_path()
	_tree.set_multiplayer(api, branch.get_path())
	var session := NetSession.new()
	session.name = "Net"
	session.handshake_timeout = 2.0
	branch.add_child(session)
	return session


func _teardown() -> void:
	for b in _branches:
		var session := b.get_node_or_null("Net") as NetSession
		if session != null:
			session.leave_party()
	for b in _branches:
		_tree.root.remove_child(b)
		b.queue_free()
	_branches.clear()
	await _tree.process_frame
	await _tree.process_frame


func _wait_until(condition: Callable, timeout: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await _tree.process_frame
	return condition.call()
