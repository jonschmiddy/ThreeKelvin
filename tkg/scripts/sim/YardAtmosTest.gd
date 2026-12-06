extends Node

## The station Shipyard halls' air (`YardAtmos`, the ship-select rooms' kit): each of the five halls builds its
## air at Korvan's levels (less what it has nothing to draw from), its lamps are its own on its wall, every layer
## sits under the yard's signs, names, deal TV and drones and none is clickable, nothing that can be clicked
## moves, its lamps follow the yard's own flicker, and GRAPHICS LOW does what it does in the rooms.
## Counts work, never times it. Why: docs/why/RoomAtmos.md#shipyards

const LEVELS := {
	MapGen.Development.UNCLAIMED: "unclaimed", MapGen.Development.OUTPOST: "outpost",
	MapGen.Development.SETTLEMENT: "settlement", MapGen.Development.CITY: "city", MapGen.Development.CAPITAL: "capital",
}
## Korvan's dials a hall has nothing to draw from: no ship is picked in the yard, nothing heavy lands, and the
## city's and the capital's clean floors hold no water. Mist is off there too (Jon, Dec 6).
const OFF := {
	"unclaimed": [&"pick", &"shake"], "outpost": [&"pick", &"shake"], "settlement": [&"pick", &"shake"],
	"city": [&"pick", &"shake", &"wet", &"drips", &"mist"], "capital": [&"pick", &"shake", &"wet", &"drips", &"mist"],
}
## Levels Jon set by eye off Korvan's (Dec 6, the Shipyard Air page).
const JON := {"capital": {&"haze": 25.0}}
const SPARKS: Array[int] = [RoomAtmos.Kind.SPARK, RoomAtmos.Kind.EMBER, RoomAtmos.Kind.BOUNCE, RoomAtmos.Kind.HOP,
	RoomAtmos.Kind.SEAM]

var h := Harness.new()
var _tree: SceneTree


func _ready() -> void:
	_tree = get_tree()
	_run.call_deferred()


func _run() -> void:
	await Harness.frames(_tree, 2)
	for dev: int in LEVELS:
		_dials(LEVELS[dev])
	for dev: int in LEVELS:
		await _hall(dev)
	_low()
	_off()
	h.verdict("yardatmostest")
	_tree.quit(h.code())


## Korvan's levels, less the ones a hall cannot draw; its lamps the yard's own, on its wall; its puddles on its
## deck, clear of the deal TV, each drip falling into one.
func _dials(lv: String) -> void:
	var id := StringName("yard_" + lv)
	var d := RoomAtmosDials.dials(id)
	var k := RoomAtmosDials.dials(&"korvan")
	var off: Array = OFF[lv]
	var same := not d.is_empty()
	var bad: Array[StringName] = []
	for key in RoomAtmosDials.KEYS:
		var want := 0.0 if key in off else float(JON.get(lv, {}).get(key, k[key]))
		if not d.has(key) or d[key] != want:
			same = false
			bad.append(key)
	h._ok("%s: Korvan's dials, %s at 0, Jon's %s (off: %s)" % [lv, off, JON.get(lv, {}), bad], same)
	var s := RoomAtmosDials.scene(id)
	var yl: Array = ((YardScene.doc().get("levels", {}) as Dictionary).get(lv, {}) as Dictionary).get("lamps", [])
	var lamps: Array = s.get("lamps", [])
	var own := not lamps.is_empty() and lamps.size() <= RoomAtmos.MAX_LAMPS
	for l: Dictionary in lamps:
		var i := int(l.get("yard", -1))
		var p: Vector2 = l["p"]
		own = own and i >= 0 and i < yl.size() and Rect2(0, 0, YardScene.W, int(s["foot"])).has_point(p)
		if i >= 0 and i < yl.size():
			var q: Dictionary = yl[i]
			own = own and absf(p.x - float(q["x"])) <= 2.0 and absf(p.y - float(q["y"])) <= 2.0
	h._ok("%s: %d lamps, each the yard's own lamp on its wall" % [lv, lamps.size()], own)
	h._ok("%s: its wall's foot is the yard's (%s)" % [lv, s.get("foot")],
		int(s.get("foot", 0)) == int(YardScene.doc().get("wallrow", 207)))
	var deck := true
	for p: Vector4 in s.get("puddles", []):
		deck = deck and p.y > float(s["foot"]) + 20.0 and p.y + p.w < YardScene.H and p.x - p.z >= 0.0 and p.x + p.z < YardScene.W
	var fed := true
	for dr: Vector3 in s.get("drips", []):
		var into := false
		for p: Vector4 in s.get("puddles", []):
			into = into or (is_equal_approx(dr.z, p.y) and absf(dr.x - p.x) <= p.z)
		fed = fed and into and dr.y < 0.0
	h._ok("%s: %d puddles on the deck, %d drips from the roof each into one" % [lv, s.get("puddles", []).size(),
		s.get("drips", []).size()], deck and fed and (s.get("puddles", []).is_empty() == (d[&"wet"] <= 0.0)))


## The station at a level, its Shipyard on show.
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
	var air := y.air
	if not h._ok("%s: the hall builds its air" % lv, air != null and air.atmos != null):
		return
	var a := air.atmos
	_order(lv, y, air)
	var tv := Rect2(y.deal_tv.X, y.deal_tv.Y, y.deal_tv.IW, y.deal_tv.IH)
	var clear := true
	for p: Vector4 in a.scene.get("puddles", []):
		clear = clear and not tv.intersects(Rect2(p.x - p.z, p.y - p.w, 2.0 * p.z, 2.0 * p.w).grow(2.0))
	h._ok("%s: no puddle under the deal TV %s" % [lv, tv], clear)
	var casters := y.casters()
	var cast_ok := casters.size() == a._casters.size() and not casters.is_empty()
	for i in mini(3, a._casters.size()):
		var c := a._casters[i]
		cast_ok = cast_ok and a._cr[i] == Vector4(c.at().x, c.at().y, c.size.x, c.size.y) and not c.image.is_invisible()
	h._ok("%s: each ship on its stands casts, drawn, at its place (%d)" % [lv, a._casters.size()], cast_ok)
	h._ok("%s: the shade leaves what burns on its own alone (its lamps' glass, its windows)" % lv,
		bool(a._light.get_shader_parameter(&"has_own")) and a._light.get_shader_parameter(&"own_map") != null)
	await _run_clock(lv, y, air)


## Twelve seconds of the yard's own clock: nothing clickable moves, the lamps follow the yard's weights (an E4
## flicker forced), the work's heat while it burns and no kit sparks (the yard throws its own), drips where wet.
func _run_clock(lv: String, y: YardScene, air: YardAtmos) -> void:
	var a := air.atmos
	var views: Array[Vector2] = []
	for P: Dictionary in y.placed:
		views.append((P["view"] as Control).position if P.has("view") else Vector2.ZERO)
	var can := y.light.flickable()
	if not can.is_empty():
		y.light.flk_lamp = can[0]
		y.light.flk_t0 = y.now() + 0.2
	var follow := true
	var dipped := false
	var welds := 0
	var walkers := 0
	var t0 := y.now()
	while y.now() - t0 < 12.0:
		await _tree.process_frame
		var lvs := air.atmos_levels()
		for i in lvs.size():
			var n := int(y.light.ceil_idx[int(air._lamp_of[i])])
			follow = follow and is_equal_approx(lvs[i], clampf(y.light.nw[n], 0.0, 1.5))
			dipped = dipped or lvs[i] < 0.5
		welds += 0 if air.atmos_work(y.now()).is_empty() else 1
		walkers = maxi(walkers, air.atmos_walkers(y.now()).size())
	h._ok("%s: each lamp's air follows the yard's own lamp, its flicker too (dipped %s)" % [lv, dipped],
		follow and (dipped or can.is_empty()))
	var still := true
	for i in y.placed.size():
		var P: Dictionary = y.placed[i]
		still = still and (not P.has("view") or (P["view"] as Control).position == views[i])
	h._ok("%s: no ship moved in 12 s of air" % lv, still)
	var thrown := 0
	if a.births != null:
		for k in SPARKS:
			thrown += int(a.births.by_kind.get(k, 0))
	h._ok("%s: the welder or the grinder burned on %d ticks; the kit threw %d sparks (the yard draws its own)" % [
		lv, welds, thrown], welds > 0 and thrown == 0)
	h._ok("%s: up to %d of the floor's crew stir the air" % [lv, walkers], walkers > 0)
	var drops := int(a.births.by_kind.get(RoomAtmos.Kind.DRIP, 0)) if a.births != null else 0
	h._ok("%s: %d drops in 12 s (wet %s)" % [lv, drops, a.amount(&"wet")], (drops > 0) == (a.amount(&"drips") > 0.0))


## The air's three layers in the yard's draw order, everything in them unclickable and under the yard's signs,
## names, deal TV and drones (`_over`), all inside the clipped yard, none on the station's own UI.
func _order(lv: String, y: YardScene, air: YardAtmos) -> void:
	var a := air.atmos
	var e := air.early.get_index()
	var u := air.under.get_index()
	var ab := air.above.get_index()
	h._ok("%s: early (%d) after the hall's picture, before the wall's life (%d)" % [lv, e, y._wall.get_index()],
		e > y._hall_rect.get_index() and e < y._wall.get_index())
	h._ok("%s: the light pass's layer (%d) after the floor's back (%d), before the stands and ships (%d)" % [lv, u,
		y._back.get_index(), y._shipl.get_index()], u > y._back.get_index() and u < y._shipl.get_index())
	h._ok("%s: what the work throws (%d) after the floor's front (%d), under the signs and drones (%d)" % [lv, ab,
		y._foot.get_index(), y._over.get_index()], ab > y._foot.get_index() and ab < y._over.get_index())
	var clicks := 0
	var outside := 0
	for n in a.nodes:
		if n is Control and (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			clicks += 1
		var p := n.get_parent()
		if p != air.early and p != air.under and p != air.above:
			outside += 1 if n != a.ghost_lit and n != a.ghost_wake else 0
	for c: Control in [air.early, air.under, air.above]:
		clicks += 0 if c.mouse_filter == Control.MOUSE_FILTER_IGNORE else 1
	h._ok("%s: none of the air's %d layers can be clicked, and all sit in the yard's three (%d elsewhere)" % [lv,
		a.nodes.size(), outside], clicks == 0 and outside == 0 and y.clip_contents)
	var rect_ok := true
	for n in a.nodes:
		if n is ColorRect:
			rect_ok = rect_ok and (n as ColorRect).size == Vector2(YardScene.W, YardScene.H)
	h._ok("%s: its passes cover the hall's 766x482 and no more" % lv, rect_ok and a.size == Vector2(YardScene.W, YardScene.H))


## GRAPHICS LOW: no early pass, three steps a march, as in the rooms.
func _low() -> void:
	var was := DisplaySettings.graphics_low
	DisplaySettings.graphics_low = true
	var y := YardScene.new()
	y.dev = MapGen.Development.OUTPOST
	add_child(y)
	y.setup()
	h._ok("GRAPHICS LOW: the hall's air builds no early pass and marches 3 steps", y.air != null
		and y.air.atmos._early == null and int(y.air.atmos._light.get_shader_parameter(&"march")) == 3)
	y.free()
	DisplaySettings.graphics_low = was


## `atmos=off` builds no air in a hall, for a before.
func _off() -> void:
	RoomAtmosDials.set_override(PackedStringArray(["atmos=off"]))
	var y := YardScene.new()
	y.dev = MapGen.Development.CITY
	add_child(y)
	y.setup()
	h._ok("atmos=off: the hall builds no air and none of its layers", y.air == null
		and y.find_child("AirUnder", false, false) == null)
	y.free()
	RoomAtmosDials.set_override(PackedStringArray())
