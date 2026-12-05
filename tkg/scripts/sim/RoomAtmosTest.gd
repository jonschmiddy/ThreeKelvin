extends Node

## The rooms' air (`RoomAtmos`, `RoomAtmosDials`): Jon's dial values held; every layer where the draw order makes
## it right and none of it clickable; the work's sparks born only on frames the room's own work burns; the Old
## hangar's beam out with its lamp; the stands' silhouettes as the shadow casters, following a launched hull;
## `atmos=off` and GRAPHICS LOW building what they say. Counts work, never times it.
## Why: docs/why/RoomAtmos.md#one-kit

const JON := {
	&"korvan": [50, 50, 100, 0], &"solari": [35, 50, 100, 100], &"probate": [20, 0, 100, 100], &"old": [35, 0, 100, 0],
}

var h := Harness.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await Harness.frames(get_tree(), 2)
	_dials()
	_overrides()
	for id: StringName in _rooms():
		_room_alone(id)
	_low()
	await _on_the_screen()
	h.verdict("roomatmostest")
	get_tree().quit(h.code())


## The rooms the ship select can show (`ShipRoom.id_for`), each its own class.
func _rooms() -> Array[StringName]:
	var out: Array[StringName] = [&"korvan", &"solari", &"old"]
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
		h._ok("%s has all nine dials in range" % id, all)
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
	var lit_frames := 0
	var dark_frames := 0
	var dark_ok := true
	for f in 360:
		r.t = f / 30.0
		r._tick(0.0)
		var before := a.births.born if a.births != null else 0
		a.tick()
		var now := a.births.born if a.births != null else 0
		var work := not r.atmos_work(f / 30.0).is_empty()
		lit_frames += 1 if work else 0
		if now > before:
			born += now - before
			odd += 0 if work else 1
		if id == &"old":
			var lv := r.atmos_levels()[0]
			dark_frames += 1 if lv <= 0.0 else 0
			dark_ok = dark_ok and (lv > 0.0 or a._lc[0].w <= 0.0)
	if id == &"old":
		h._ok("old: its lamp's beam is out on every one of its %d dark frames" % dark_frames, dark_frames > 0 and dark_ok)
		h._ok("old: no work, no sparks (%d)" % born, born == 0)
	else:
		h._ok("%s: the work burns on %d of 360 frames and throws %d sparks or embers" % [id, lit_frames, born],
			lit_frames > 0 and born > 0)
		h._ok("%s: nothing thrown on a frame the work is idle (%d)" % [id, odd], odd == 0)
	_free(r)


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
		elif not c is BackBufferCopy and not a.nodes.has(c):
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
	h._ok("the brushed deck mirrors each set's posts (%d)" % a._mirrors.size(), a._mirrors.size() == 3)
	h._ok("each post's base has a vent (%d)" % a._vents.size(), a._vents.size() == 6)
	var s0 := a._sets[0]
	var p0 := s0.position
	s0.position = p0 + Vector2(0, -40)
	a.tick()
	h._ok("a hull lifted 40 rows takes its caster with it", is_equal_approx(a._cr[0].y, p0.y - 40.0))
	s0.position = p0
	a.tick()
