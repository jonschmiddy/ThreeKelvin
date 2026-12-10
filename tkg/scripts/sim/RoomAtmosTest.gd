extends Node

## The rooms' air (`RoomAtmos`, `RoomAtmosDials`): Jon's dials held; every layer where the draw order makes it
## right and none clickable; sparks only while the room's work burns; the Old hangar's beam out with its lamp, its
## lamp and drips a third as busy; the stands as shadow casters; `atmos=off`, GRAPHICS LOW and Jon's Dec 5 picks
## doing what they say. Counts work, never times it.
## Why: docs/why/RoomAtmos.md#one-kit

## Haze, metal, dust, steam: Dec 4's values with Dec 5's picks (and Thalpyr's levels page) (Korvan's metal swapped for the wet deck and its
## steam moved to the crane and then set to 0 on his levels page, Thalpyr's dust cut, Probate's metal kept on, the Old hangar's steam to its pipe).
const JON := {
	&"korvan": [50, 0, 100, 0], &"thalpyr": [50, 100, 0, 100], &"probate": [50, 100, 100, 100], &"old": [50, 0, 100, 0],
}
## Dec 5's cuts: these dials at 0.
const CUT := {&"korvan": [&"embers", &"sparks"], &"thalpyr": [&"dust"], &"old": [&"metal", &"sparks", &"embers"],
	&"probate": [&"embers"]}
const SPARKS: Array[int] = [RoomAtmos.Kind.SPARK, RoomAtmos.Kind.EMBER, RoomAtmos.Kind.BOUNCE, RoomAtmos.Kind.HOP,
	RoomAtmos.Kind.SEAM]

var h := Harness.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await Harness.frames(get_tree(), 2)
	_dials()
	_overrides()
	for id: StringName in _rooms():
		_room_alone(id)
	_old_sparser()
	_low()
	await _on_the_screen()
	h.verdict("roomatmostest")
	get_tree().quit(h.code())


## The rooms the ship select can show (`ShipRoom.id_for`), each its own class.
func _rooms() -> Array[StringName]:
	var out: Array[StringName] = [&"korvan", &"thalpyr", &"old"]
	var p := ShipRoom.make(&"probate")
	if not p is ShipRoomKorvan:
		out.append(&"probate")
	return out


func _dials() -> void:
	for id: StringName in JON:
		var d := RoomAtmosDials.dials(id)
		var want: Array = JON[id]
		var got := [d.get(&"haze"), d.get(&"metal"), d.get(&"dust"), d.get(&"steam")]
		h._ok("%s holds Jon's haze, metal, dust, steam %s (got %s)" % [id, want, got],
			got == [float(want[0]), float(want[1]), float(want[2]), float(want[3])])
		var all := true
		for k in RoomAtmosDials.KEYS:
			all = all and d.has(k) and d[k] >= 0.0 and d[k] <= (200.0 if k == &"dust" else 100.0)
		h._ok("%s has all %d dials in range" % [id, RoomAtmosDials.KEYS.size()], all)
		var cut := true
		for k: StringName in CUT.get(id, []):
			cut = cut and d[k] == 0.0
		h._ok("%s: Jon's Dec 5 cuts at 0 %s" % [id, CUT.get(id, [])], cut)
		var s := RoomAtmosDials.scene(id)
		var lamps: Array = s.get("lamps", [])
		var inside := not lamps.is_empty() and lamps.size() <= RoomAtmos.MAX_LAMPS
		for l: Dictionary in lamps:
			var p: Vector2 = l.get("p", Vector2(-1, -1))
			inside = inside and Rect2(0, 0, ShipRoom.W, ShipRoom.WALL_FOOT).has_point(p) and l.has("half") and l.has("air")
		h._ok("%s: %d lamps, each on the wall or over the deck with its cone and beam" % [id, lamps.size()], inside)
		h._ok("%s: the wall's foot row %s is the room's" % [id, s.get("foot")], absi(int(s.get("foot", 0)) - ShipRoom.WALL_FOOT) <= 6)
	h._ok("Korvan's dead bar lamp throws nothing", _dead_lamps(&"korvan") == 1)


func _dead_lamps(id: StringName) -> int:
	var n := 0
	for l: Dictionary in RoomAtmosDials.scene(id).get("lamps", []):
		n += 1 if bool(l.get("dead", false)) else 0
	return n


func _overrides() -> void:
	RoomAtmosDials.set_override(PackedStringArray(["atmos=haze:0,metal:150,bogus:5,dust:250"]))
	var d := RoomAtmosDials.dials(&"korvan")
	h._ok("atmos= sets a dial, clamps one past 200 and ignores an unknown one (haze %s metal %s dust %s)" % [
		d[&"haze"], d[&"metal"], d[&"dust"]], d[&"haze"] == 0.0 and d[&"metal"] == 150.0 and d[&"dust"] == 200.0
		and not d.has(&"bogus"))
	RoomAtmosDials.set_override(PackedStringArray(["atmos=off"]))
	var r := ShipRoom.make(&"korvan")
	r.build()
	h._ok("atmos=off builds no air", r.atmos == null and RoomAtmos.make(r) == null)
	_free(r)
	RoomAtmosDials.set_override(PackedStringArray())


func _free(r: ShipRoom) -> void:
	r.under.free()
	r.above.free()


## A room on its own, stepped frame by frame through 12 s of its clock.
func _room_alone(id: StringName) -> void:
	var r := ShipRoom.make(id)
	r.build()
	add_child(r.under)
	add_child(r.above)
	var a := r.atmos
	if not h._ok("%s builds its air" % id, a != null):
		_free(r)
		return
	_order(id, r)
	var born := 0
	var odd := 0
	var other := 0
	var lit_frames := 0
	var dark_frames := 0
	var dark_ok := true
	for f in 360:
		r.t = f / 30.0
		r._tick(0.0)
		var before := _sparks(a)
		a.tick()
		var now := _sparks(a)
		var work := not r.atmos_work(f / 30.0).is_empty()
		lit_frames += 1 if work else 0
		if now > before:
			born += now - before
			odd += 0 if work else 1
		if id == &"old":
			var lv := r.atmos_levels()[0]
			dark_frames += 1 if lv <= 0.0 else 0
			dark_ok = dark_ok and (lv > 0.0 or a._lc[0].w <= 0.0)
	_steam_sources(id, r)
	_round2(id, r)
	if id == &"thalpyr":
		_thalpyr_tip(r as ShipRoomThalpyr)
	if id == &"old":
		h._ok("old: its lamp's beam is out on every one of its %d dark frames" % dark_frames, dark_frames > 0 and dark_ok)
		h._ok("old: no work, no sparks (%d)" % born, born == 0)
		h._ok("old: its roof sheds rust only on its dial and its pipes drip (%d flakes, %d drops)" % [
			a.births.by_kind.get(RoomAtmos.Kind.FLAKE, 0), a.births.by_kind.get(RoomAtmos.Kind.DRIP, 0)],
			(a.births.by_kind.get(RoomAtmos.Kind.FLAKE, 0) > 0) == (a.amount(&"rust") > 0.0)
			and a.births.by_kind.get(RoomAtmos.Kind.DRIP, 0) > 0)
		var piped := 0
		for n in a.nodes:
			piped += 1 if n is RoomAtmosFx.Pipe else 0
		h._ok("old: its wall pipe is drawn only while it leaks (%d, steam %s)" % [piped, a.amount(&"steam")],
			(piped > 0) == (a.amount(&"steam") > 0.0))
	else:
		# (a room whose spark, bounce, cool and weld-ember dials are all 0 leaves its sparks to its own drawing)
		var throws := 0.0
		for k: StringName in [&"sparks", &"bounce", &"cool"]:
			throws += a.amount(k)
		throws += a.amount(&"embers") if a.scene.get("embers", &"") == &"weld" else 0.0
		h._ok("%s: the work burns on %d of 360 frames and throws %d sparks or embers" % [id, lit_frames, born],
			lit_frames > 0 and (born > 0) == (throws > 0.0))
		h._ok("%s: nothing thrown on a frame the work is idle (%d)" % [id, odd], odd == 0)
	_free(r)


## Jon, Dec 5: "Can we have the light flashing and the water drips a bit slower for the OLD? ... Maybe 1/3 as
## much." Over 90 s the lamp drops (its flickers and outages) and its brownouts come a third as often as on the
## film's 10 s schedule, every frame of each bout as the film drew it; the drips land a third as often.
func _old_sparser() -> void:
	var r := ShipRoom.make(&"old") as ShipRoomOld
	r.build()
	add_child(r.under)
	add_child(r.above)
	var flashes := Vector2i.ZERO
	var dips := Vector2i.ZERO
	var was := [false, false, false, false]
	# (a quarter into each frame: the schedule's steps fall on whole and half frames)
	for f in 90 * 30:
		var u := (f + 0.25) / 30.0
		var now := [ShipRoomOld.lamp_step(fmod(u, ShipRoomOld.LOOP), 1.0) < 1.0,
			ShipRoomOld.lamp_step(fmod(u, ShipRoomOld.LAMP)) < 1.0,
			ShipRoomOld.dip_at(fmod(u, ShipRoomOld.LOOP), 1.0) < 1.0, ShipRoomOld.dip_at(fmod(u, ShipRoomOld.LAMP)) < 1.0]
		flashes += Vector2i(1 if now[0] and not was[0] else 0, 1 if now[1] and not was[1] else 0)
		dips += Vector2i(1 if now[2] and not was[2] else 0, 1 if now[3] and not was[3] else 0)
		was = now
	var same := 0
	for f in int(ShipRoomOld.LOOP * 30):
		var u := (f + 0.25) / 30.0
		same += 1 if is_equal_approx(ShipRoomOld.lamp_step(u, 1.0), ShipRoomOld.lamp_step(ShipRoomOld.spread_at(u))) else 0
	h._ok("old: the lamp drops %d times in 90 s (it was %d) and browns out %d times (it was %d)" % [flashes.y, flashes.x,
		dips.y, dips.x], flashes.x > 0 and flashes.y * 3 == flashes.x and dips.x == 9 and dips.y == 3)
	h._ok("old: every frame of each bout is the film's (%d of %d)" % [same, int(ShipRoomOld.LOOP * 30)],
		same == int(ShipRoomOld.LOOP * 30))
	var a := r.atmos
	var drops := Vector2i.ZERO
	for k in 2:
		a.scene["drip_spread"] = 1.0 if k == 0 else 3.0
		for ff in 300 * 30:
			drops[k] += a.drops_on(ff).size()
	h._ok("old: %d drops in 300 s (it was %d: %.2f as many)" % [drops.y, drops.x, float(drops.y) / maxf(1.0, drops.x)],
		drops.x > 0 and float(drops.y) / drops.x > 0.3 and float(drops.y) / drops.x < 0.37)
	_free(r)


## Round 2 (Jon, Dec 5): each room's back door belongs to its wall and opens and shuts, its light only while
## open; an arc flashes only while a weld burns; Korvan's crane shakes dust down when it checks.
func _round2(id: StringName, r: ShipRoom) -> void:
	var a := r.atmos
	var d: Dictionary = a.scene.get("door", {})
	if a.amount(&"door") > 0.0 and not d.is_empty():
		var own := bool(d.get("own", false))
		var rect: Rect2i = r.atmos_door(0.0).rect if own else d["rect"]
		var opens := false
		var shuts := false
		var dark_ok := true
		for f in 30 * 30:
			var st := r.atmos_door(f / 30.0) if own else RoomAtmos.door_cycle(d, f / 30.0)
			opens = opens or st.open >= 1.0
			shuts = shuts or (opens and st.open <= 0.0)
		r.t = 0.0
		for f in 60:
			r.t = f / 30.0 + 100.0
			a.tick()
			var st := r.atmos_door(r.t) if own else RoomAtmos.door_cycle(d, r.t)
			dark_ok = dark_ok and (st.open > 0.0 or a._lc[a.door_lamp].w <= 0.0)
		h._ok("%s: its back door %s stands on its wall, opens, shuts, and lights the deck only while open" % [id, rect],
			rect.end.y <= ShipRoom.WALL_FOOT + 6 and rect.position.y > 0 and a.door_lamp >= 0 and opens and shuts
			and dark_ok)
	if a.amount(&"flash") > 0.0:
		var odd := 0
		for f in 120:
			r.t = f / 30.0
			a.tick()
			var welds := 0
			for w: Array in r.atmos_work(r.t):
				welds += 1 if int(w[1]) == 0 else 0
			odd += 1 if a._arcs.size() > welds else 0
		h._ok("%s: an arc flashes only while its weld burns (%d frames otherwise)" % [id, odd], odd == 0)
	if id == &"korvan":
		_crane_behind(r)
		h._ok("korvan: the crane checking shakes dust off the rafters (%d motes in 12 s)" %
			a.births.by_kind.get(RoomAtmos.Kind.SIFT, 0), a.births.by_kind.get(RoomAtmos.Kind.SIFT, 0) > 0)


## Korvan's crane hangs behind the ships (Jon, Dec 5): its shadow is only in the light pass, which is drawn in
## `under` before every stand and hull, and nothing the air draws over the hulls carries it.
func _crane_behind(r: ShipRoom) -> void:
	var a := r.atmos
	r.t = 7.0
	a.tick()
	# Jon set the crane's dial to 0 (Dec 5), so its shadow is drawn only while the dial is up
	var c: Variant = a._light.get_shader_parameter(&"crane")
	var on := c is Vector4 and (c as Vector4).z > 0.0
	var over := 0
	for n in a.nodes:
		var m := n.material as ShaderMaterial
		if n.get_parent() == r.above and m != null and m.shader != null and "uniform vec4 crane" in m.shader.code:
			over += 1
	h._ok("korvan: the crane's shadow falls in the light pass behind the stands (%s) and on no hull or stand pixel (%d layers over them carry it)" % [on, over],
		on == (a.amount(&"crane") > 0.0) and over == 0 and _in_under(r, a._light))
	# and the room's own hull light (the film's rule darkened every hull column under the crane's and the drones'
	# loads): in its hull branch the crane's shadow is only the debug switch's old rule
	var code: String = (preload("res://shaders/ship_room_korvan.gdshader") as Shader).code
	var a0 := code.find("} else if (mode == 2) {")
	var hull := code.substr(a0, code.find("} else {", a0) - a0)
	var bare := 0
	for line in hull.split("
"):
		if "crane_cm" in line:
			var at := hull.find(line)
			bare += 0 if "dbg == 3" in hull.substr(maxi(0, at - 60), 60) else 1
	h._ok("korvan: no crane or drone shadow reaches a hull in the room's own hull light (%d unguarded)" % bare,
		a0 >= 0 and bare == 0)


func _in_under(r: ShipRoom, m: ShaderMaterial) -> bool:
	for c in r.under.get_children():
		if c is CanvasItem and (c as CanvasItem).material == m:
			return true
	return false


func _sparks(a: RoomAtmos) -> int:
	var n := 0
	if a.births != null:
		for k in SPARKS:
			n += int(a.births.by_kind.get(k, 0))
	return n


## Steam comes from a thing in the room (Jon, Dec 5: a puff from a stand's post "makes no sense"): Korvan's from
## the crane trolley's valve, Thalpyr's off a mould at its quench, the Old hangar's from its pipe's crack,
## Probate's smoke off a torch cut.
func _steam_sources(id: StringName, r: ShipRoom) -> void:
	var a := r.atmos
	if a.steam == null:
		h._ok("%s: no steam (its dial is 0)" % id, a.amount(&"steam") <= 0.0)
		return
	var ok := not a.puffs_at.is_empty()
	var bad: Array[Vector2] = []
	for p in a.puffs_at:
		var on := false
		match id:
			&"korvan":
				var K := ShipRoomKorvanFilm.K
				on = p.y >= float(K["trolley_y"]) and p.y <= float(K["trolley_y"]) + float(K["trolley_h"])
			&"thalpyr":
				on = int(p.x) in ShipRoomThalpyrCycle.TAPS and int(p.y) == ShipRoomThalpyrCycle.MY0 - 1
			&"old":
				var pipe: Rect2i = RoomAtmosDials.SCENES[&"old"]["pipe"]
				on = Rect2(pipe).grow(4).has_point(p)
			&"probate":
				for f in 360:
					for c: Array in r.atmos_cuts(f / 30.0):
						on = on or (c[0] as Vector2).distance_to(p + Vector2(0, 2)) < 1.5
			_:
				on = true
		if not on:
			bad.append(p)
	h._ok("%s: %d puffs, every one born on its source (off: %s)" % [id, a.puffs_at.size(), bad.slice(0, 3)],
		ok and bad.is_empty())


## Thalpyr's grinder throws from his wheel, frame by frame (Jon, Dec 5: the sparks came from his head): the tip
## is his frame's own hot pixels at his chest, and it moves with the frames.
func _thalpyr_tip(r: ShipRoomThalpyr) -> void:
	var tips := {}
	var right := true
	for f in 300:
		var tl := f / 30.0
		if not ShipRoomThalpyrCrew.grind_on(tl):
			continue
		var c := r.crew.chest_tip(ShipRoomThalpyrCrew.grind_frame(tl))
		var want := Vector2(ShipRoomThalpyrCrew.GRIND_X - 16 + c.x, ShipRoomThalpyrCrew.GRIND_FEET - 38 + c.y)
		right = right and c.y >= 18
		for w: Array in r.atmos_work(tl):
			if int(w[1]) == 1:
				right = right and w[0] == want
				tips[w[0]] = true
	h._ok("thalpyr: the grinder's sparks leave his wheel's tip on each frame (%d places)" % tips.size(),
		right and tips.size() >= 2 and not tips.has(Vector2(ShipRoomThalpyrCrew.GRIND_X + 4, ShipRoomThalpyrCrew.GRIND_FEET - 27)))


## The early pass before the contact shadows (it reads the bare room), the light pass after all the room's own
## layers in `under`, what the work throws in `above`, and nothing of it clickable.
func _order(id: StringName, r: ShipRoom) -> void:
	var a := r.atmos
	var clicks := 0
	for n in a.nodes:
		if n is Control and (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			clicks += 1
	h._ok("%s: none of the air's %d layers can be clicked" % [id, a.nodes.size()], clicks == 0)
	var shadows := r._shadows.get_index()
	var light := -1
	var last_room := -1
	for c in r.under.get_children():
		if c is ColorRect and (c as ColorRect).material == a._light:
			light = c.get_index()
		elif not c is BackBufferCopy and not (c is CanvasItem and a.nodes.has(c as CanvasItem)):
			last_room = c.get_index()
	h._ok("%s: the light pass (%d) after every layer of the room's own (%d)" % [id, light, last_room], light > last_room)
	if a._early != null:
		var early := -1
		for c in r.under.get_children():
			if c is ColorRect and (c as ColorRect).material == a._early:
				early = c.get_index()
		h._ok("%s: the early pass (%d) before the contact shadows (%d)" % [id, early, shadows], early >= 0 and early < shadows)
	if a.births != null:
		h._ok("%s: the work's sparks are drawn over the hulls (in above)" % id, a.births.get_parent() == r.above)


## GRAPHICS LOW: no shimmer, no brushed deck (the passes that read the screen a second time).
func _low() -> void:
	var was := DisplaySettings.graphics_low
	DisplaySettings.graphics_low = true
	var r := ShipRoom.make(&"korvan")
	r.build()
	h._ok("GRAPHICS LOW: no early pass, and the light pass marches 3 steps",
		r.atmos != null and r.atmos._early == null and int(r.atmos._light.get_shader_parameter(&"march")) == 3)
	_free(r)
	DisplaySettings.graphics_low = was


## The real hull pick: the stands become the shadow casters and the brushed deck's mirrors, and a launched
## hull's caster follows it.
func _on_the_screen() -> void:
	Router.new_run(4242)
	var cs: ChassisSelect = null
	for i in 600:
		cs = Router.current as ChassisSelect
		if cs != null and cs._yard != null and cs._yard.room != null:
			break
		await get_tree().process_frame
	if not h._ok("the hull pick came up", cs != null and cs._yard != null and cs._yard.room != null):
		return
	var y := cs._yard
	await Harness.frames(get_tree(), 3)
	var a := y.room.atmos
	if not h._ok("%s's room has its air on the hull pick" % y.room.id, a != null):
		return
	var ok := a._sets.size() == 3
	var ink := 0
	for i in a._sets.size():
		var s := a._sets[i]
		ok = ok and a._cr[i] == Vector4(s.position.x, s.position.y, s.size.x, s.size.y)
		var img := s.caster_image()
		ink += 0 if img.is_invisible() else 1
	h._ok("three stand sets cast, each at its own place (%s)" % a._cr, ok)
	h._ok("each set's caster holds its hull and posts (%d of 3 drawn)" % ink, ink == 3)
	var want := 3 if a.amount(&"metal") > 0.0 else 0
	h._ok("the brushed deck mirrors each set's posts where it is on (%d, want %d)" % [a._mirrors.size(), want],
		a._mirrors.size() == want)
	await _pick_light(y)
	var s0 := a._sets[0]
	var p0 := s0.position
	s0.position = p0 + Vector2(0, -40)
	a.tick()
	h._ok("a hull lifted 40 rows takes its caster with it", is_equal_approx(a._cr[0].y, p0.y - 40.0))
	s0.position = p0
	a.tick()


## Light on your pick: pointing at a ship lights it and dims the others, and never moves a stand (nothing that
## can be clicked moves).
func _pick_light(y: YardFront) -> void:
	var a := y.room.atmos
	var at: Array[Vector2] = []
	for s: YardStandSet in y.sets.values():
		at.append(s.position)
	y._on_hover(HullData.Weight.HEAVY, true)
	await Harness.frames(get_tree(), 20)
	var lit := 0
	var dim := 0
	for n in a._pick_nodes:
		if n.k > 0.0:
			lit += 1 if n.set_node == y.sets[HullData.Weight.HEAVY] else 0
			dim += 0 if n.set_node == y.sets[HullData.Weight.HEAVY] else 1
	h._ok("pointing at the heavy lights it and dims the other two (%d lit, %d dimmed, over the sharp copy %s)" % [lit, dim,
		a.ghost_lit.k > 0.0], lit == 1 and dim == 2 and a.ghost_lit.k > 0.0 and a.ghost_lit.get_index() == y._ghost.get_index() + 1)
	var still := true
	var i := 0
	for s: YardStandSet in y.sets.values():
		still = still and s.position == at[i]
		i += 1
	h._ok("the pick light moves no stand", still)
	# wake is 0 in every room (Jon, Dec 5): nothing is built; with it up, it lights over the sharp copy
	h._ok("your pick wakes up only with its dial up (%s nozzles), lit over the sharp copy" %
		(str(a.wake.nozzles.size()) if a.wake != null else "off"),
		(a.wake == null) == (a.amount(&"wake") <= 0.0) and
		(a.wake == null or (a.wake.k > 0.0 and a.ghost_wake.get_index() == y._ghost.get_index() + 2)))
	y._on_hover(HullData.Weight.HEAVY, false)
	await Harness.frames(get_tree(), 20)
