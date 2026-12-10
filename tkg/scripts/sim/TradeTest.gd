extends Node

## Co-op gives (PROTOCOL 21, Jon, Dec 1): a part, a scrap tote and credits across a real loopback party,
## every refusal, and a ship leaving with a give in the air. Then the ship side on the real Run.
## Why: docs/why/TradeTest.md#trade-test

const PORT_BASE := 34410

var h := Harness.new()
var _tree: SceneTree
var _branches: Array[Node] = []
var _serial := 0
## Every `Sig.party_give_done` heard, as [to, why].
var _done: Array = []


## One ship's purse: the sessions here share one Run, so a give between them needs its own ledger.
class Purse extends PartyGive:
	var credits := 100
	var parts: Array[HoldItem] = []
	## Parts the hold has room for in all.
	var cap := 3
	var at := 3
	var dead := false
	var fighting := false
	var saves := 0
	var _sent: Dictionary = {}
	var _kept: Dictionary = {}

	func can_give(kind: int, item: HoldItem, amount: int) -> String:
		if dead:
			return LOST
		if fighting:
			return IN_FIGHT
		if kind == Kind.PART:
			return "" if parts.has(item) else CANT
		if kind != Kind.CREDITS:
			return CANT
		return "" if amount > 0 and credits >= amount else NOT_ENOUGH

	func take_out(serial: int, kind: int, item: HoldItem, amount: int) -> Dictionary[String, Variant]:
		var row: Dictionary[String, Variant] = {}
		if kind == Kind.PART:
			parts.erase(item)
			row = SaveGame.item_wire(item)
		else:
			_add(kind, -amount)
			row["amount"] = amount
		_sent[serial] = [kind, item, amount]
		saves += 1
		return row

	func gave(serial: int) -> void:
		_sent.erase(serial)

	func put_back(serial: int) -> void:
		if not _sent.has(serial):
			return
		var g: Array = _sent[serial]
		_sent.erase(serial)
		if int(g[0]) == Kind.PART:
			parts.append(g[1])
		else:
			_add(int(g[0]), int(g[2]))
		saves += 1

	func forget_out() -> void:
		_sent.clear()

	func sending() -> int:
		return _sent.size()

	func accept(gid: int, _from: int, kind: int, row: Dictionary, where: int) -> String:
		if dead:
			return LOST
		if where != at:
			return NOT_HERE
		if fighting:
			return IN_FIGHT
		var item: HoldItem = null
		if kind == Kind.PART:
			item = SaveGame.item_of(row)
			if item == null:
				return CANT
			var coming := 0
			for k: Array in _kept.values():
				if k[1] != null:
					coming += 1
			if parts.size() + coming >= cap:
				return FULL
		_kept[gid] = [kind, item, int(row.get("amount", 0))]
		return ""

	func take_in(gid: int) -> String:
		if not _kept.has(gid):
			return ""
		var k: Array = _kept[gid]
		_kept.erase(gid)
		saves += 1
		if int(k[0]) == Kind.PART:
			parts.append(k[1])
			return (k[1] as HoldItem).name
		_add(int(k[0]), int(k[2]))
		return "%d" % int(k[2])

	func let_go(gid: int) -> void:
		_kept.erase(gid)

	func let_go_all() -> void:
		_kept.clear()

	func held() -> int:
		return _kept.size()

	func _add(_kind: int, n: int) -> void:
		credits += n

	## Scrap in this purse's hold: what its totes hold.
	func scrap() -> int:
		var n := 0
		for m in parts:
			if m is ScrapPile:
				n += (m as ScrapPile).amount
		return n


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await Harness.frames(_tree, 2)
	if Run.map.is_empty():
		Run.start_new_run(&"korvan", int(HullData.Weight.MEDIUM))
	Sig.party_give_done.connect(func(to: int, why: String) -> void: _done.append([to, why]))
	print("\n=== what a give may carry ===")
	_row_tests()
	print("\n=== gives across the party ===")
	await _party_tests()
	print("\n=== a ship leaves with a give in the air ===")
	await _leave_tests()
	print("\n=== a partner's fuel, credits and hold on the wire (PROTOCOL 22) ===")
	_kit_rules()
	await _kit_wire()
	print("\n=== the ship's own end, on the real Run ===")
	_ship_tests()
	h.verdict("tradetest")
	_tree.quit(h.code())


# --- the wire ---------------------------------------------------------------

func _row_tests() -> void:
	var m := _part()
	var crate := MaterialData.by_id(&"coil_stock")
	_ok("a part as a save writes it is a row the host reads", NetSession.give_row_ok(PartyGive.Kind.PART, SaveGame.item_wire(m)))
	_ok("so is a crate", NetSession.give_row_ok(PartyGive.Kind.PART, SaveGame.item_wire(crate)))
	# SCRAP TOTES (PROTOCOL 24): a tote is a part give, its row a save's
	_ok("so is a small scrap tote, and a big one",
		NetSession.give_row_ok(PartyGive.Kind.PART, SaveGame.item_wire(ScrapPile.of(7)))
		and NetSession.give_row_ok(PartyGive.Kind.PART, SaveGame.item_wire(ScrapPile.of(40, true))))
	var empty := SaveGame.item_wire(ScrapPile.of(5))
	empty["amount"] = 0
	var over := SaveGame.item_wire(ScrapPile.of(10))
	over["amount"] = ScrapPile.SMALL_CAP + 1
	var big_over := SaveGame.item_wire(ScrapPile.of(50, true))
	big_over["amount"] = ScrapPile.BIG_CAP + 1
	var junk := SaveGame.item_wire(ScrapPile.of(5))
	junk["price"] = 1
	_ok("not an empty tote, one past its cap, or one with a field a save never writes",
		not NetSession.give_row_ok(PartyGive.Kind.PART, empty)
		and not NetSession.give_row_ok(PartyGive.Kind.PART, over)
		and not NetSession.give_row_ok(PartyGive.Kind.PART, big_over)
		and not NetSession.give_row_ok(PartyGive.Kind.PART, junk))
	_ok("and scrap by amount is no give now (it was kind 2)", not NetSession.give_row_ok(2, {"amount": 5}))
	_ok("an amount is a row", NetSession.give_row_ok(PartyGive.Kind.CREDITS, {"amount": 50}))
	_ok("nothing, less than nothing, or too much is not",
		not NetSession.give_row_ok(PartyGive.Kind.CREDITS, {"amount": 0})
		and not NetSession.give_row_ok(PartyGive.Kind.CREDITS, {"amount": -5})
		and not NetSession.give_row_ok(PartyGive.Kind.CREDITS, {"amount": NetSession.GIVE_AMOUNT_MAX + 1})
		and not NetSession.give_row_ok(PartyGive.Kind.CREDITS, {"amount": "50"})
		and not NetSession.give_row_ok(PartyGive.Kind.CREDITS, {"amount": 5, "extra": 1}))
	var odd := SaveGame.item_wire(m)
	odd["price"] = 9999
	_ok("a part with a field a save never writes is not", not NetSession.give_row_ok(PartyGive.Kind.PART, odd))
	var long := SaveGame.item_wire(m)
	long["id"] = "x".repeat(NetSession.WORD_MAX + 1)
	_ok("nor one with an id past the cap", not NetSession.give_row_ok(PartyGive.Kind.PART, long))
	var fx := SaveGame.item_wire(m)
	var many: Array = []
	for i in NetSession.GIVE_AFFIXES_MAX + 1:
		many.append("Hot")
	fx["affixes"] = many
	_ok("nor one with too many affixes", not NetSession.give_row_ok(PartyGive.Kind.PART, fx))
	var cell := SaveGame.item_wire(m)
	cell["hold_at"] = ["a", {}]
	_ok("nor one whose cell is not two numbers", not NetSession.give_row_ok(PartyGive.Kind.PART, cell))
	_ok("nor a credit chit passed off as a part",
		not NetSession.give_row_ok(PartyGive.Kind.PART, SaveGame.item_wire(CreditChit.of(40))))
	_ok("nor a kind that is not one", not NetSession.give_row_ok(7, {"amount": 5}))


# --- the party --------------------------------------------------------------

## Host H, guests A and B, all in system 3 of the dive, each with its own purse.
func _party_of_three(port: int) -> Array:
	var host := _peer("host")
	var t := DirectTransport.new()
	t.port = port
	t.advertise = "127.0.0.1"
	var code := host.host_party("Vela", &"redline", t)
	var a := _peer("a")
	a.join_party(code, "Ash", &"korvan", DirectTransport.new())
	var b := _peer("b")
	b.join_party(code, "Bo", &"thalpyr", DirectTransport.new())
	var seated := await _wait_until(func() -> bool:
		return host.party_size() == 3 and a.party_size() == 3 and b.party_size() == 3, 5.0)
	if not _ok("three ships in the party", seated):
		return []
	for s: NetSession in [host, a, b]:
		s.give_side = Purse.new()
		s.dive_seed = Run.galaxy_seed
		s._set_state(NetSession.State.DIVING)
	await _place(host, {1: 3, a.local_id(): 3, b.local_id(): 3})
	return [host, a, b]


## Where each ship is, as the host's roster says and every guest hears it; each purse agrees.
func _place(host: NetSession, at: Dictionary, dead_id: int = 0) -> void:
	var wire := ShipBuild.local().to_wire()
	for id: int in at:
		var w := wire.duplicate()
		w["dead"] = id == dead_id
		host.roster[id].build = w
		host.roster[id].at = int(at[id])
	host._push_roster()
	await _wait_until(func() -> bool:
		for br in _branches:
			var s := br.get_node_or_null("Net") as NetSession
			if s == null or s.state != NetSession.State.DIVING:
				continue
			for id: int in at:
				if s.where_is(id) != int(at[id]) or hash(s.roster[id].build) != hash(host.roster[id].build):
					return false
		return true, 3.0)
	for br in _branches:
		var s := br.get_node_or_null("Net") as NetSession
		if s != null and s.give_side is Purse:
			(s.give_side as Purse).at = int(at.get(s.local_id(), -1))


func _party_tests() -> void:
	var three := await _party_of_three(PORT_BASE)
	if three.is_empty():
		await _teardown()
		return
	var host: NetSession = three[0]
	var a: NetSession = three[1]
	var b: NetSession = three[2]
	var ph := host.give_side as Purse
	var pa := a.give_side as Purse
	var pb := b.give_side as Purse
	var aid := a.local_id()
	var bid := b.local_id()

	# CREDITS, guest to guest
	_done.clear()
	_ok("A gives B 50 credits: it leaves at once", a.give(bid, PartyGive.Kind.CREDITS, null, 50) == "" and pa.credits == 50)
	var landed := await _wait_until(func() -> bool: return pb.credits == 150 and pa.sending() == 0, 3.0)
	_ok("and lands: A %d, B %d" % [pa.credits, pb.credits], landed)
	_ok("both runs saved (A %d, B %d)" % [pa.saves, pb.saves], pa.saves == 1 and pb.saves == 1)
	_ok("A heard it landed", _done.size() == 1 and _done[0] == [bid, ""])

	# A SCRAP TOTE, host to guest, given as a part is (Dec 2): the host's own give takes the same path
	var tote := ScrapPile.of(5)
	ph.parts.append(tote)
	_ok("the host gives A a tote of 5 scrap", host.give(aid, PartyGive.Kind.PART, tote) == "" and ph.scrap() == 0)
	_ok("and it lands: host %d, A %d" % [ph.scrap(), pa.scrap()],
		await _wait_until(func() -> bool: return pa.scrap() == 5 and ph.scrap() == 0, 3.0))

	# A PART, guest to host
	var m := _part()
	pb.parts.append(m)
	_ok("B gives the host a part", b.give(1, PartyGive.Kind.PART, m) == "" and pb.parts.is_empty())
	var got := await _wait_until(func() -> bool: return ph.parts.size() == 1, 3.0)
	_ok("the host has it, as the same part: %s" % (ph.parts[0].name if got else "nothing"),
		got and (ph.parts[0] as ModuleData).id == m.id and ph.parts[0] != m)

	# FULL HOLD: their ship flashes (the done says HOLD FULL) and nothing moves
	ph.cap = 1
	var m2 := _part()
	pa.parts.append(m2)
	_done.clear()
	_ok("A gives the full host a part: off A's ship while it travels",
		a.give(1, PartyGive.Kind.PART, m2) == "" and not pa.parts.has(m2))
	var back := await _wait_until(func() -> bool: return pa.parts.has(m2), 3.0)
	_ok("refused HOLD FULL and back in A's hold", back and _done.size() == 1 and _done[0] == [1, PartyGive.FULL])
	_ok("and the host still holds one", ph.parts.size() == 1 and ph.held() == 0)
	ph.cap = 3

	# NOT HERE: said before anything moves
	await _place(host, {1: 3, aid: 3, bid: 4})
	_ok("A cannot give B in another system: NOT HERE", a.give(bid, PartyGive.Kind.CREDITS, null, 10) == PartyGive.NOT_HERE)
	_ok("and nothing moved", pa.credits == 50 and pb.credits == 150 and pa.sending() == 0)
	# the receiver moved and the host has not heard yet: the receiver says so, the giver takes it back
	await _place(host, {1: 3, aid: 3, bid: 3})
	pb.at = 9
	_done.clear()
	_ok("A gives B, who has just jumped", a.give(bid, PartyGive.Kind.CREDITS, null, 10) == "")
	_ok("B says NOT HERE and A has its 10 back",
		await _wait_until(func() -> bool: return _done.size() == 1, 3.0)
		and _done[0] == [bid, PartyGive.NOT_HERE] and pa.credits == 50 and pb.credits == 150)
	pb.at = 3

	# IN A FIGHT: a fight with B in its crew
	var ids := PackedStringArray([String(DB.enemies.keys()[0])])
	host._open_or_join(3, ids, PackedInt32Array([50]), PackedInt32Array([0]), PackedInt32Array([50]), -1, bid, 3)
	await _wait_until(func() -> bool: return a.fight_open_at(3), 3.0)
	_ok("no give to a ship in a fight: IN A FIGHT", a.give(bid, PartyGive.Kind.CREDITS, null, 10) == PartyGive.IN_FIGHT)
	_ok("nor from one", b.give(aid, PartyGive.Kind.CREDITS, null, 10) == PartyGive.IN_FIGHT)
	for s: NetSession in three:
		s.fights.erase(3)

	# NOT ENOUGH, LOST, and yourself
	_ok("not more than you have: NOT ENOUGH", a.give(bid, PartyGive.Kind.CREDITS, null, 51) == PartyGive.NOT_ENOUGH)
	_ok("nor scrap by amount: there is no such give", a.give(bid, 2, null, 5) == PartyGive.CANT)
	_ok("nor a part not in your hold", a.give(bid, PartyGive.Kind.PART, _part()) == PartyGive.CANT)
	_ok("nor to yourself", a.give(aid, PartyGive.Kind.CREDITS, null, 5) == PartyGive.GONE)
	await _place(host, {1: 3, aid: 3, bid: 3}, bid)
	_ok("nor to a lost ship: LOST", a.give(bid, PartyGive.Kind.CREDITS, null, 5) == PartyGive.LOST)
	await _place(host, {1: 3, aid: 3, bid: 3})
	_ok("and nothing moved through any of it", pa.credits == 50 and pb.credits == 150 and pa.scrap() == 5)

	# THE HOST CHECKS TOO: a guest that skips its own checks is held to them
	var serial := a._give_serial
	host._open_give(aid, serial, bid, PartyGive.Kind.CREDITS, {"amount": 10})
	host._open_give(aid, serial + 1, aid, PartyGive.Kind.CREDITS, {"amount": 10})
	host._open_give(aid, serial + 2, bid, PartyGive.Kind.CREDITS, {"amount": -10})
	host._open_give(aid, serial + 3, 99999, PartyGive.Kind.CREDITS, {"amount": 10})
	await Harness.frames(_tree, 10)
	_ok("a repeated serial, a give to itself, a bad amount and a stranger: none offered",
		host._gives_open.is_empty() and pb.credits == 150)
	# (the serials those used are spent: A's next give counts on from them)
	a._give_serial = serial + 3
	host._give_at_host(5000, bid, PartyGive.Kind.CREDITS, {"amount": 10})
	_ok("a give from a peer not on the roster is dropped", host._gives_open.is_empty())
	print("  credits %d/%d/%d, scrap %d/%d/%d after every case" % [ph.credits, pa.credits, pb.credits,
		ph.scrap(), pa.scrap(), pb.scrap()])
	_ok("credits are neither made nor lost: %d" % (ph.credits + pa.credits + pb.credits),
		ph.credits + pa.credits + pb.credits == 300)
	_ok("nor scrap: the tote is in one hold only (%d)" % (ph.scrap() + pa.scrap() + pb.scrap()),
		ph.scrap() + pa.scrap() + pb.scrap() == 5)
	await _wrong_answer(host, a, b)
	await _teardown()


## Only the ship offered a give may answer it: A cannot say yes for B.
func _wrong_answer(host: NetSession, a: NetSession, b: NetSession) -> void:
	var pb := b.give_side as Purse
	b.hold_offers = true
	a.give(b.local_id(), PartyGive.Kind.CREDITS, null, 10)
	await _wait_until(func() -> bool: return b._held_offers.size() == 1, 3.0)
	var gid: int = host._gives_open.keys()[0] if not host._gives_open.is_empty() else -1
	host._answered(a.local_id(), gid, "")
	await Harness.frames(_tree, 5)
	_ok("a yes from a ship that was not offered it changes nothing", host._gives_open.has(gid) and pb.credits == 150)
	b.release_offers()
	_ok("the real yes still lands", await _wait_until(func() -> bool: return pb.credits == 160, 3.0))


## Every case the host can see is exact; the one it cannot loses a give, never doubles it.
func _leave_tests() -> void:
	# THE RECEIVER LEAVES before it answers: the giver takes it back, the receiver has nothing
	var three := await _party_of_three(PORT_BASE + 1)
	if three.is_empty():
		await _teardown()
		return
	var a: NetSession = three[1]
	var b: NetSession = three[2]
	var pa := a.give_side as Purse
	var pb := b.give_side as Purse
	b.hold_offers = true
	_done.clear()
	a.give(b.local_id(), PartyGive.Kind.CREDITS, null, 30)
	await _wait_until(func() -> bool: return b._held_offers.size() == 1, 3.0)
	b.leave_party()
	var gone := await _wait_until(func() -> bool: return _done.size() == 1, 5.0)
	_ok("B leaves holding the offer: A is told GONE and has its 30 back (A %d, B %d)" % [pa.credits, pb.credits],
		gone and _done[0][1] == PartyGive.GONE and pa.credits == 100 and pb.credits == 100)
	await _teardown()

	# THE GIVER LEAVES after sending: the host finishes it; nothing comes back to the giver
	three = await _party_of_three(PORT_BASE + 2)
	if three.is_empty():
		await _teardown()
		return
	var host: NetSession = three[0]
	a = three[1]
	b = three[2]
	pa = a.give_side as Purse
	pb = b.give_side as Purse
	b.hold_offers = true
	a.give(b.local_id(), PartyGive.Kind.CREDITS, null, 30)
	await _wait_until(func() -> bool: return b._held_offers.size() == 1, 3.0)
	a.leave_party()
	await _wait_until(func() -> bool: return host.party_size() == 2, 5.0)
	b.release_offers()
	var done := await _wait_until(func() -> bool: return pb.credits == 130, 3.0)
	_ok("A leaves after sending 30: B still gets it (A %d, B %d)" % [pa.credits, pb.credits],
		done and pa.credits == 70)
	await _teardown()

	# THE HOST LEAVES with a give between two guests in the air: lost, never doubled
	three = await _party_of_three(PORT_BASE + 3)
	if three.is_empty():
		await _teardown()
		return
	host = three[0]
	a = three[1]
	b = three[2]
	pa = a.give_side as Purse
	pb = b.give_side as Purse
	b.hold_offers = true
	a.give(b.local_id(), PartyGive.Kind.CREDITS, null, 30)
	await _wait_until(func() -> bool: return b._held_offers.size() == 1, 3.0)
	host.leave_party()
	await _wait_until(func() -> bool: return a.state == NetSession.State.FAILED and b.state == NetSession.State.FAILED, 5.0)
	b.release_offers()
	await Harness.frames(_tree, 5)
	_ok("the host leaves mid-give: A %d + B %d is never more than the 200 there were" % [pa.credits, pb.credits],
		pa.credits + pb.credits <= 200 and pb.held() == 0 and pa.sending() == 0)
	await _teardown()


# --- the kit ----------------------------------------------------------------

func _kit_rules() -> void:
	var k := PartyKit.read(PackedInt32Array([30, 45, 210, 4, 2, 0, 0, 2, 1, 3, 1, 1, 1]))
	_ok("a kit reads: fuel, tank, credits, a 4x2 hold, two things", k != null and k.fuel == 30 and k.tank == 45
		and k.credits == 210 and k.cols == 4 and k.rows == 2 and k.items.size() == 2)
	_ok("its room is the cells left: %d" % (k.room() if k != null else -1), k != null and k.room() == 5)
	_ok("a 2x1 would land at (2, 0)", k != null and k.landing(Vector2i(2, 1)) == Vector2i(2, 0))
	_ok("a 3x2 would not land at all", k != null and k.landing(Vector2i(3, 2)) == -Vector2i.ONE)
	_ok("too short, a ragged tail, no hold or a hold past 8 is no kit",
		PartyKit.read(PackedInt32Array([1, 2, 3])) == null
		and PartyKit.read(PackedInt32Array([1, 45, 3, 4, 2, 0, 0])) == null
		and PartyKit.read(PackedInt32Array([1, 45, 3, 0, 2])) == null
		and PartyKit.read(PackedInt32Array([1, 45, 3, 9, 2])) == null)
	var many := PackedInt32Array([1, 45, 3, 6, 6])
	for i in PartyKit.ITEMS_MAX + 1:
		many.append_array([0, 0, 1, 1])
	_ok("more things than a hold can hold is no kit", PartyKit.read(many) == null)
	var odd := PartyKit.read(PackedInt32Array([-5, 0, 99999999, 4, 2, 3, 1, 2, 1, 0, 0, 1, 1]))
	_ok("a thing off the grid is dropped, and the numbers are held in range",
		odd != null and odd.items.size() == 1 and odd.fuel == 0 and odd.tank == 1 and odd.credits == PartyKit.NUM_MAX)
	var twice := PartyKit.read(PackedInt32Array([1, 45, 3, 4, 2, 0, 0, 2, 2, 0, 0, 2, 2]))
	_ok("two things said on one cell count it once", twice != null and twice.room() == 4)


## A guest's presence carries its kit to the host, and the host's roster to the other guest.
func _kit_wire() -> void:
	var three := await _party_of_three(PORT_BASE + 4)
	if three.is_empty():
		await _teardown()
		return
	var host: NetSession = three[0]
	var a: NetSession = three[1]
	var b: NetSession = three[2]
	var aid := a.local_id()
	var credits := Run.credits
	a._presence_sent = 0
	a._send_presence()
	var got := await _wait_until(func() -> bool: return host.kit_of(aid) != null and b.kit_of(aid) != null, 3.0)
	var hk := host.kit_of(aid)
	_ok("A's kit reaches the host and B: hold %s" % (Vector2i(hk.cols, hk.rows) if hk != null else Vector2i.ZERO),
		got and hk.cols == Run.hold_grid().x and hk.rows == Run.hold_grid().y and hk.credits == credits)
	var sent := a._presence_sent
	a._send_presence()
	_ok("nothing changed, nothing is sent again", a._presence_sent == sent)
	Run.credits = credits + 7
	a._send_presence()
	_ok("credits change: the kit says so", await _wait_until(func() -> bool:
		var kk := host.kit_of(aid)
		return kk != null and kk.credits == credits + 7, 3.0))
	Run.credits = credits
	host._apply_presence(aid, {}, host.where_is(aid), 3, false, PackedInt32Array([1, 2, 3]))
	_ok("a bad kit is kept as none", host.kit_of(aid) == null)
	await _teardown()


# --- the ship side, on the real Run ------------------------------------------

func _ship_tests() -> void:
	var side := PartyGive.new()
	var keep_cargo := Run.cargo.duplicate()
	var keep_pad := Run.pad.duplicate()
	var keep_credits := Run.credits
	var keep_at := Run.at
	Run.cargo.clear()
	Run.pad.clear()
	# A hold full but for one cell.
	var g := Run.hold_grid()
	for i in g.x * g.y - 1:
		Run.place_in_hold(MaterialData.by_id(&"coil_stock"))
	_ok("one cell free in a %dx%d hold" % [g.x, g.y], Run.cargo.size() == g.x * g.y - 1)
	var one := _part(true)
	var row := SaveGame.item_wire(one)
	_ok("a 1x1 part is taken into the last cell", side.accept(1, 2, PartyGive.Kind.PART, row, Run.at) == "")
	_ok("a second, in flight at once, is told HOLD FULL: the cell is held",
		side.accept(2, 2, PartyGive.Kind.PART, row, Run.at) == PartyGive.FULL)
	_ok("a give in another system is NOT HERE", side.accept(3, 2, PartyGive.Kind.CREDITS, {"amount": 5}, Run.at + 1) == PartyGive.NOT_HERE)
	_ok("a part this build does not know is refused",
		side.accept(4, 2, PartyGive.Kind.PART, {"id": "no_such_part"}, Run.at) == PartyGive.CANT)
	var name := side.take_in(1)
	_ok("made final, it is in the hold: %s" % name, Run.cargo.size() == g.x * g.y and Run.pad.is_empty())
	_ok("and a final nobody was told yes to is nothing", side.take_in(2) == "")

	# The hold filled between the yes and the final: the pad, never the floor.
	Run.take_from_hold(Run.cargo[0])
	_ok("a cell is free again", side.accept(5, 2, PartyGive.Kind.PART, row, Run.at) == "")
	Run.place_in_hold(MaterialData.by_id(&"coil_stock"))
	side.take_in(5)
	_ok("filled in the moment between: it waits on the pad", Run.pad.size() == 1)

	# The giver's side: off the ship at once, back exactly where it was on a refusal.
	var mine := Run.cargo[3]
	var was := mine.hold_at
	side.take_out(7, PartyGive.Kind.PART, mine, 0)
	_ok("a part given leaves the hold at once", not Run.cargo.has(mine))
	side.put_back(7)
	_ok("refused, it is back in its own cell", Run.cargo.has(mine) and mine.hold_at == was)
	Run.credits = 100
	_ok("40 credits can be given out of 100", side.can_give(PartyGive.Kind.CREDITS, null, 40) == "")
	_ok("101 cannot", side.can_give(PartyGive.Kind.CREDITS, null, 101) == PartyGive.NOT_ENOUGH)
	side.take_out(8, PartyGive.Kind.CREDITS, null, 40)
	_ok("they leave at once", Run.credits == 60)
	side.put_back(8)
	_ok("and come back on a refusal", Run.credits == 100)
	side.take_out(9, PartyGive.Kind.CREDITS, null, 40)
	side.forget_out()
	side.put_back(9)
	_ok("a give in the air when the link goes counts as given", Run.credits == 60)
	_tote_tests(side)

	Run.cargo.clear()
	Run.cargo.append_array(keep_cargo)
	Run.pad.clear()
	Run.pad.append_array(keep_pad)
	Run.credits = keep_credits
	Run.at = keep_at


## Scrap totes on the real Run (Dec 2): poured into a pile with room, placed whole, refused on a
## full hold, and two in flight that the piles can hold only one of.
func _tote_tests(side: PartyGive) -> void:
	Run.cargo.clear()
	Run.pad.clear()
	Run.place_in_hold(ScrapPile.of(3))
	_ok("a hold with one small pile of 3", Run.scrap_total() == 3 and Run.piles().size() == 1)
	_ok("a small tote of 6 is taken", side.accept(20, 2, PartyGive.Kind.PART, SaveGame.item_wire(ScrapPile.of(6)), Run.at) == "")
	side.take_in(20)
	_ok("and pours into the pile: one pile of 9 (%d piles, %d scrap)" % [Run.piles().size(), Run.scrap_total()],
		Run.piles().size() == 1 and Run.scrap_total() == 9)
	_ok("a big tote of 40 is taken", side.accept(21, 2, PartyGive.Kind.PART, SaveGame.item_wire(ScrapPile.of(40, true)), Run.at) == "")
	side.take_in(21)
	var big := 0
	for p in Run.piles():
		if p.is_big() and p.amount == 40:
			big += 1
	_ok("and goes into the hold whole: a big tote of 40 beside the 9 (%d scrap)" % Run.scrap_total(),
		big == 1 and Run.scrap_total() == 49)
	# two in flight: the piles have room for 11 more (1 small, 10 big); a tote of 10 is promised
	# that room, so a tote of 2 after it needs a cell of its own, and the hold has none
	_ok("a tote of 10 is said yes to, pouring", side.accept(22, 2, PartyGive.Kind.PART, SaveGame.item_wire(ScrapPile.of(10)), Run.at) == "")
	var g := Run.hold_grid()
	while Run.place_in_hold(MaterialData.by_id(&"coil_stock")):
		pass
	_ok("the hold now packed with crates (%dx%d)" % [g.x, g.y], Run.hold_full())
	_ok("a tote of 2 behind it, the piles' room promised: HOLD FULL",
		side.accept(23, 2, PartyGive.Kind.PART, SaveGame.item_wire(ScrapPile.of(2)), Run.at) == PartyGive.FULL)
	side.take_in(22)
	_ok("the first lands in the piles: 59 (%d)" % Run.scrap_total(), Run.scrap_total() == 59)
	_ok("a tote onto a full hold with full piles: HOLD FULL, nothing moves",
		side.accept(24, 2, PartyGive.Kind.PART, SaveGame.item_wire(ScrapPile.of(10)), Run.at) == PartyGive.FULL
		and Run.scrap_total() == 59)
	var give := Run.piles()[0]
	var was := give.hold_at
	var had := give.amount
	side.take_out(25, PartyGive.Kind.PART, give, 0)
	_ok("a tote given leaves the hold at once", Run.scrap_total() == 59 - had)
	side.put_back(25)
	_ok("refused, it is back in its own cell", Run.scrap_total() == 59 and give.hold_at == was)


# --- plumbing ---------------------------------------------------------------

## A real part from the catalogue, as a wreck would hold it; `one_cell` for a 1x1.
func _part(one_cell := false) -> ModuleData:
	var ids := DB.modules.keys()
	ids.sort()
	for id: StringName in ids:
		var m := DB.modules[id] as ModuleData
		if not one_cell or m.cells() == 1:
			return m.duplicate(true) as ModuleData
	return null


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
