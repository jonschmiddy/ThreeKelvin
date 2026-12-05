class_name RoomAtmos
extends RefCounted

## THE ROOMS' AIR (Jon's dial page, Dec 4): the Cathedral look's lamps in haze, with his layers on top (the
## brushed deck, dust, steam, embers, sparks, shimmer, shade, mist), as one kit every ship-select room draws
## with and each shipyard can later. Every layer is built from what the room knows of itself (its lamps, its
## stands, its floor line, its work's own clock) and from where it sits in the draw order, never from pixels.
## Why: docs/why/RoomAtmos.md#one-kit

const KD := RoomAtmosDials.KD
const MAX_LAMPS := 12
## How many of each the kit keeps: dust and loose embers on the GPU, births in a ring.
const DUST_N := 3000
const EMBER_N := 900
const BIRTH_N := 384
const STEAM_N := 24

var room: ShipRoom
var dial: Dictionary[StringName, float] = {}
var scene: Dictionary[String, Variant] = {}
var lamps: Array[Dictionary] = []
var foot := 207.0
## GRAPHICS LOW: shorter shadow marches, no shimmer or brushed deck, half the dust.
var low := false
## Everything the kit added, for the tests (none of it is clickable).
var nodes: Array[CanvasItem] = []
var births: RoomAtmosFx.Births = null
var steam: RoomAtmosFx.Births = null
## What the last `tick` cost the CPU, in microseconds (`ShipRoomShot perf=1` prints it).
var last_us := 0

var _lit: Array[ShaderMaterial] = []
var _clocked: Array[ShaderMaterial] = []
var _early: ShaderMaterial
var _light: ShaderMaterial
var _mirror_mat: ShaderMaterial
var _mirrors: Array[RoomAtmosFx.Mirror] = []
var _lc := PackedVector4Array()
var _base_lc := PackedVector4Array()
var _sets: Array[YardStandSet] = []
var _set_at: Array[Vector2] = []
var _cr := PackedVector4Array()
var _vents: Array[Vector3] = []
var _last_f := -1
var _last_t := -1.0
var _heat_static: Array[Rect2i] = []
## Where the posts' mirrors go in `under`: after the early pass, before the contact shadows.
var _mirror_at := 1


## The kit for a room, or null when it has no air (an unknown room, or `atmos=off`).
static func make(r: ShipRoom) -> RoomAtmos:
	if not RoomAtmosDials.on() or RoomAtmosDials.scene(r.id).is_empty():
		return null
	return RoomAtmos.new(r)


func _init(r: ShipRoom) -> void:
	room = r
	dial = RoomAtmosDials.dials(r.id)
	scene = RoomAtmosDials.scene(r.id)
	foot = float(scene.get("foot", ShipRoom.WALL_FOOT))
	lamps.assign(scene.get("lamps", []))
	low = DisplaySettings.graphics_low
	for h: Rect2i in scene.get("heat", []):
		_heat_static.append(h)


## A dial in its layer's units: Jon's 0-100 (dust to 200) times what 100 means.
func amount(k: StringName) -> float:
	return float(dial.get(k, 0.0)) / 100.0 * float(RoomAtmosDials.GAIN.get(k, 1.0))


func _mat(sh: Shader, lit: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter(&"foot", foot)
	if lit:
		_lit.append(m)
	_clocked.append(m)
	return m


func _add(parent: Control, c: CanvasItem, at: int = -1) -> void:
	parent.add_child(c)
	if at >= 0:
		parent.move_child(c, at)
	nodes.append(c)


func _rect(mat: Material) -> ColorRect:
	var r := ColorRect.new()
	RoomAtmosFx.ignore(r)
	r.material = mat
	return r


## The kit's layers, each where the draw order makes it right: the early pass straight after the room's
## picture (it reads the bare room), the light pass at the end of `under` (behind the stands), what the work
## throws at the end of `above` (in front of the hulls, under the banners).
## Why: docs/why/RoomAtmos.md#where-each-layer-sits
func build() -> void:
	var at := 1
	if not low and (amount(&"shimmer") > 0.0 or amount(&"metal") > 0.0):
		var bb := BackBufferCopy.new()
		bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		room.under.add_child(bb)
		room.under.move_child(bb, at)
		at += 1
		_early = _mat(preload("res://shaders/room_atmos_early.gdshader"), false)
		_early.set_shader_parameter(&"metal", 0.0 if low else amount(&"metal"))
		_early.set_shader_parameter(&"tint", _v3(scene.get("tint", Color.GRAY)))
		_early.set_shader_parameter(&"shimmer", 0.0 if low else amount(&"shimmer"))
		_add(room.under, _rect(_early), at)
		at += 1
	if bool(scene.get("fixtures", false)):
		_add(room.under, RoomAtmosFx.Fixtures.new(lamps), at)
		at += 1
	_mirror_at = at
	_build_light()
	_build_motes()
	_build_front()
	_pack_lamps()
	tick()


func _build_light() -> void:
	var bb := BackBufferCopy.new()
	bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	room.under.add_child(bb)
	_light = _mat(preload("res://shaders/room_atmos_light.gdshader"), true)
	_light.set_shader_parameter(&"haze", amount(&"haze"))
	_light.set_shader_parameter(&"pools", clampf(amount(&"haze") * 2.0, 0.0, 1.0))
	_light.set_shader_parameter(&"shade", amount(&"shade"))
	_light.set_shader_parameter(&"mist", amount(&"mist"))
	_light.set_shader_parameter(&"mist_col", _v3(scene.get("mist", Color.GRAY)))
	_light.set_shader_parameter(&"march", 3 if low else 8)
	_add(room.under, _rect(_light))


## The dust in the beams and the room's loose embers, behind the stands.
func _build_motes() -> void:
	var dust := amount(&"dust")
	if dust > 0.0:
		var m := _mat(preload("res://shaders/room_atmos_motes.gdshader"), true)
		var share := minf(dust, 1.0) * (0.5 if low else 1.0)
		m.set_shader_parameter(&"mode", 0)
		m.set_shader_parameter(&"shown", share)
		m.set_shader_parameter(&"flecks", clampf(dust - 1.0, 0.0, 1.0) * 0.4)
		m.set_shader_parameter(&"box", Vector4(0, 0, ShipRoom.W, foot + 260.0))
		m.set_shader_parameter(&"vel", Vector4(-1.2, 1.2, -0.9, 0.6))
		m.set_shader_parameter(&"life", 20.0)
		m.set_shader_parameter(&"gain", 0.6)
		m.set_shader_parameter(&"march", 3 if low else 6)
		_add(room.under, RoomAtmosFx.Swarm.new(DUST_N, m))
	var kind: StringName = scene.get("embers", &"")
	if amount(&"embers") <= 0.0 or kind == &"weld":
		return
	var e := _mat(preload("res://shaders/room_atmos_motes.gdshader"), true)
	e.set_shader_parameter(&"col", _v3(scene.get("ember", Color.WHITE)))
	e.set_shader_parameter(&"gain", 0.5 + amount(&"embers"))
	e.set_shader_parameter(&"shown", clampf(amount(&"embers") * 1.5, 0.0, 1.0))
	e.set_shader_parameter(&"march", 3 if low else 6)
	match kind:
		&"rise":
			var src := PackedVector4Array()
			for l in lamps:
				var p: Vector2 = l["p"]
				src.append(Vector4(p.x, p.y + 6.0, 14.0, 8.0))
			e.set_shader_parameter(&"mode", 1)
			e.set_shader_parameter(&"src", src)
			e.set_shader_parameter(&"n_src", src.size())
			e.set_shader_parameter(&"vel", Vector4(-2.0, 2.0, -9.0, -4.0))
			e.set_shader_parameter(&"life", 7.0)
			_add(room.under, RoomAtmosFx.Swarm.new(90, e))
		&"grit":
			e.set_shader_parameter(&"mode", 2)
			e.set_shader_parameter(&"box", Vector4(0, 20, ShipRoom.W, 300))
			e.set_shader_parameter(&"vel", Vector4(-0.8, 0.8, 6.0, 16.0))
			e.set_shader_parameter(&"life", 22.0)
			_add(room.under, RoomAtmosFx.Swarm.new(EMBER_N, e))
		&"flake":
			e.set_shader_parameter(&"mode", 2)
			e.set_shader_parameter(&"box", Vector4(200, 10, 760, 300))
			e.set_shader_parameter(&"vel", Vector4(-2.5, 2.5, 2.0, 6.0))
			e.set_shader_parameter(&"life", 26.0)
			e.set_shader_parameter(&"flecks", 0.5)
			_add(room.under, RoomAtmosFx.Swarm.new(EMBER_N / 2, e))


## What the work throws, and the stands' steam: in front of the hulls, under the banners.
func _build_front() -> void:
	if amount(&"sparks") > 0.0 or (amount(&"embers") > 0.0 and scene.get("embers", &"") == &"weld"):
		var m := _mat(preload("res://shaders/room_atmos_births.gdshader"), false)
		m.set_shader_parameter(&"spark", _v3(scene.get("spark", Color.WHITE)))
		m.set_shader_parameter(&"ember", _v3(scene.get("ember", Color.WHITE)))
		births = RoomAtmosFx.Births.new(BIRTH_N, m)
		_add(room.above, births)
	if amount(&"steam") > 0.0:
		var s := _mat(preload("res://shaders/room_atmos_steam.gdshader"), true)
		s.set_shader_parameter(&"gain", amount(&"steam"))
		s.set_shader_parameter(&"col", _v3(scene.get("steam", Color.GRAY)))
		steam = RoomAtmosFx.Births.new(STEAM_N, s)
		_add(room.above, steam)


static func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## Each lamp as the shaders read it: where it hangs, its height over the deck, where its beam lands, and the
## box on screen it can light at all.
## Why: docs/why/RoomAtmos.md#lamps
func _pack_lamps() -> void:
	var la := PackedVector4Array()
	var lb := PackedVector4Array()
	var ld := PackedVector4Array()
	var le := PackedVector4Array()
	var box := PackedVector4Array()
	_base_lc.clear()
	for l in lamps:
		var p: Vector2 = l["p"]
		var d := float(l.get("d", 0.0))
		var half := deg_to_rad(float(l.get("half", 30.0)))
		var soft := deg_to_rad(float(l.get("soft", 8.0)))
		var tilt := deg_to_rad(float(l.get("tilt", 0.0)))
		var h := foot + KD * d - p.y
		var d_land := d + h * tan(tilt)
		var slen := h / cos(tilt)
		var w0 := float(l.get("w0", 9.0))
		var reach := slen * tan(half + soft) * 1.7 + w0 + 8.0
		la.append(Vector4(p.x, p.y, d, half))
		lb.append(Vector4(w0, h, foot + KD * d_land, slen))
		ld.append(Vector4(tilt, soft, float(l.get("hot", 0.6)), float(l.get("fall", 2.0))))
		le.append(Vector4(float(l.get("air", 0.5)), float(l.get("pool", 0.3)), float(l.get("face", 6.0)), d_land))
		box.append(Vector4(p.x - reach, p.y - 2.0, p.x + reach, minf(ShipRoom.H, foot + KD * (d_land + reach) + 12.0)))
		var c: Color = l.get("col", Color.WHITE)
		var k := 0.0 if bool(l.get("dead", false)) else float(l.get("k", 1.0))
		_base_lc.append(Vector4(c.r * k, c.g * k, c.b * k, 1.0))
	for a: PackedVector4Array in [la, lb, ld, le, box, _base_lc]:
		while a.size() < MAX_LAMPS:
			a.append(Vector4.ZERO)
	for m in _lit:
		m.set_shader_parameter(&"n_lamps", mini(lamps.size(), MAX_LAMPS))
		for pair: Array in [[&"la", la], [&"lb", lb], [&"ld", ld], [&"le", le], [&"lbox", box]]:
			m.set_shader_parameter(pair[0], pair[1])
	_lc = PackedVector4Array()
	_set_casters([])


## The stands are placed: their silhouettes become the shadow casters, their posts get their mirrors on the
## deck and their bases' vents, and the shade's ellipse sits round them.
func placed(s: Array) -> void:
	_sets.clear()
	for st: Variant in s:
		if st is YardStandSet:
			_sets.append(st)
	_set_casters(_sets)
	_place_mirrors()
	_place_vents()
	_focus()


func _set_casters(ss: Array[YardStandSet]) -> void:
	_cr = PackedVector4Array()
	var cd := PackedVector4Array()
	_set_at.clear()
	var texs: Array[Texture2D] = []
	for i in 3:
		if i < ss.size():
			var st := ss[i]
			_cr.append(Vector4(st.position.x, st.position.y, st.size.x, st.size.y))
			var depth := (float(st.feet) - foot) / KD
			var half := clampf(float(st.thing.size.x) * 0.18, 20.0, 60.0)
			cd.append(Vector4(st.feet, depth, half, 0.0))
			texs.append(ImageTexture.create_from_image(st.caster_image()))
			_set_at.append(st.position)
		else:
			_cr.append(Vector4.ZERO)
			cd.append(Vector4.ZERO)
			texs.append(null)
	for m in _lit:
		m.set_shader_parameter(&"cr", _cr)
		m.set_shader_parameter(&"cd", cd)
		for i in 3:
			m.set_shader_parameter(StringName("cast%d" % i), texs[i])


func _place_mirrors() -> void:
	for mi in _mirrors:
		if is_instance_valid(mi):
			mi.queue_free()
		nodes.erase(mi)
	_mirrors.clear()
	if low or amount(&"metal") <= 0.0:
		return
	if _mirror_mat == null:
		_mirror_mat = ShaderMaterial.new()
		_mirror_mat.shader = preload("res://shaders/room_atmos_mirror.gdshader")
		_mirror_mat.set_shader_parameter(&"metal", amount(&"metal"))
		_mirror_mat.set_shader_parameter(&"tint", _v3(scene.get("tint", Color.GRAY)))
	for st in _sets:
		var m := _mirror_mat.duplicate() as ShaderMaterial
		var mi := RoomAtmosFx.Mirror.new(st, m)
		m.set_shader_parameter(&"feet", float(st.feet))
		_add(room.under, mi, _mirror_at)
		_mirrors.append(mi)


## Each post's base bleeds a little steam out of its outer side now and then (steam only).
func _place_vents() -> void:
	_vents.clear()
	for st in _sets:
		for i in st.post_x.size():
			var side := -1 if i == 0 else 1
			var x := float(st.post_x[i]) + float(st.post_w) * (0.18 if side < 0 else 0.82)
			_vents.append(Vector3(x, float(st.feet) - 9.0, side))


func _focus() -> void:
	if _sets.is_empty():
		return
	var r := Rect2(_sets[0].position, _sets[0].size)
	for st in _sets:
		r = r.merge(Rect2(st.position, st.size))
	_light.set_shader_parameter(&"focus", Vector4(r.get_center().x, r.get_center().y, r.size.x / 2.0 + 60.0,
		r.size.y / 2.0 + 70.0))


## This frame: the lamps' levels, the clock, a launched hull's caster, and what the work throws.
func tick() -> void:
	var us := Time.get_ticks_usec()
	var t := room.t
	var lv := room.atmos_levels()
	var lc := _base_lc.duplicate()
	for i in mini(lamps.size(), MAX_LAMPS):
		var q := lc[i]
		q.w = (lv[i] if i < lv.size() else 1.0) * room.lamp_k
		lc[i] = q
	if lc != _lc:
		_lc = lc
		for m in _lit:
			m.set_shader_parameter(&"lc", lc)
	for m in _clocked:
		m.set_shader_parameter(&"t", t)
	_follow_sets()
	for mi in _mirrors:
		mi.follow()
	_work(t)
	_steam(t)
	_last_t = t
	if births != null:
		births.flush()
	if steam != null:
		steam.flush()
	if _early != null:
		_send_heat(t)
	last_us = Time.get_ticks_usec() - us


func _follow_sets() -> void:
	var moved := false
	for i in mini(_sets.size(), _set_at.size()):
		var st := _sets[i]
		if is_instance_valid(st) and st.position != _set_at[i]:
			_set_at[i] = st.position
			_cr[i] = Vector4(st.position.x, st.position.y, _cr[i].z, _cr[i].w)
			moved = true
	if moved:
		for m in _lit:
			m.set_shader_parameter(&"cr", _cr)


## The heat this frame: the room's still heat (furnaces, the hot lamp) and each weld or grind burning.
func _send_heat(t: float) -> void:
	var hs := PackedVector4Array()
	for h in _heat_static:
		hs.append(Vector4(h.position.x, h.position.y, h.size.x, h.size.y))
	for w: Array in room.atmos_work(t):
		var tip: Vector2 = w[0]
		hs.append(Vector4(tip.x - 8.0, tip.y - 30.0, 16.0, 30.0))
	var n := mini(hs.size(), 12)
	while hs.size() < 12:
		hs.append(Vector4.ZERO)
	_early.set_shader_parameter(&"heat", hs)
	_early.set_shader_parameter(&"n_heat", n)


## Sparks (and Korvan's weld embers) born on each 30 fps frame the work burns, from the room's own work
## clock, each frame's throws from its own seed, so a film shows the same ones every time.
## Why: docs/why/RoomAtmos.md#work
func _work(t: float) -> void:
	if births == null:
		return
	var f := int(floorf(t * 30.0))
	var from := maxi(_last_f + 1, f - 3) if _last_f >= 0 else f
	_last_f = f
	var sparks := amount(&"sparks")
	var embers := amount(&"embers") if scene.get("embers", &"") == &"weld" else 0.0
	for ff in range(from, f + 1):
		var at := float(ff) / 30.0
		var work := room.atmos_work(at)
		for j in work.size():
			_throw(work[j] as Array, ff, j, at, sparks, embers)


func _throw(w: Array, ff: int, j: int, at: float, sparks: float, embers: float) -> void:
	var tip: Vector2 = w[0]
	var grind := int(w[1]) == 1
	var floor_y := float(w[2])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(ff, j, 17))
	# a burst every few frames while it burns, not a stream
	if sparks > 0.0 and rng.randf() < 0.4:
		var n := roundi(float(rng.randi_range(5, 10)) * sparks)
		for k in n:
			var ang := rng.randf_range(-PI * 0.95, -PI * 0.05)
			var sp := rng.randf_range(70.0, 140.0) if grind else rng.randf_range(50.0, 110.0)
			var v := Vector2(sp * cos(ang), sp * sin(ang) * 0.8)
			births.spawn(tip, v, at, rng.randf_range(0.3, 0.6), 0.0, floor_y)
	if embers > 0.0 and not grind and rng.randf() < 0.5 * embers:
		var v := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-6.0, -1.5))
		births.spawn(tip + Vector2(rng.randi_range(-2, 2), -1), v, at, rng.randf_range(1.0, 2.0), 1.0, floor_y)


## Each vent puffs on its own slow beat (8 to 13 s), at fixed moments of the room's clock.
## Why: docs/why/RoomAtmos.md#steam
func _steam(t: float) -> void:
	if steam == null or _last_t < 0.0 or t <= _last_t:
		return
	for i in _vents.size():
		var period := 8.0 + 5.0 * fposmod(sin(float(i) * 12.9898 + 4.1) * 43758.5453, 1.0)
		var phase := period * fposmod(sin(float(i) * 78.233 + 1.7) * 43758.5453, 1.0)
		var n := floorf((t - phase) / period)
		var puff := phase + n * period
		if puff > _last_t and puff <= t:
			var v: Vector3 = _vents[i]
			var drift := v.z * (1.0 + 1.5 * fposmod(n * 0.618, 1.0))
			steam.spawn(Vector2(v.x, v.y), Vector2(drift, 5.0 + 2.0 * fposmod(n * 0.37, 1.0)), puff, 4.0, 2.0, 0.0)
