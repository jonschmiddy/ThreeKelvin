class_name RoomAtmos
extends RefCounted

## THE ROOMS' AIR (Jon's dial page, Dec 4; his picks, Dec 5): the Cathedral look's lamps in haze, with his
## layers on top, as one kit every ship-select room draws with and each shipyard can later. Every layer is built
## from what the room knows of itself (its lamps, its stands, its floor line, its work's own clock, its crew)
## and from where it sits in the draw order, never from pixels.
## Why: docs/why/RoomAtmos.md#one-kit

const KD := RoomAtmosDials.KD
const MAX_LAMPS := 12
## How many of each the kit keeps: dust and loose embers on the GPU, births and puffs in a ring.
const DUST_N := 3000
const EMBER_N := 900
const BIRTH_N := 1024
const STEAM_N := 64
## A birth's kind (room_atmos_births.gdshader).
enum Kind { SPARK, EMBER, SEAM, DRIP, RING, BOUNCE, HOP, FLAKE, SLAG, KICK }
const G := 320.0

var room: ShipRoom
var dial: Dictionary[StringName, float] = {}
var scene: Dictionary[String, Variant] = {}
var lamps: Array[Dictionary] = []
var foot := 207.0
## GRAPHICS LOW: shorter shadow marches, no shimmer, brushed deck or plate, half the dust, puddles unmirrored.
var low := false
## Everything the kit added, for the tests (none of it is clickable).
var nodes: Array[CanvasItem] = []
var births: RoomAtmosFx.Births = null
var steam: RoomAtmosFx.Births = null
## The light on the ship pointed at, drawn again over the hover's sharp copy (`YardFront` holds it there).
var ghost_lit: RoomAtmosFx.PickLit = null
## What the last `tick` cost the CPU, in microseconds (`ShipRoomShot perf=1` prints it).
var last_us := 0
## Where each steam puff was born this run (for the tests): Vector2s.
var puffs_at: Array[Vector2] = []

var _lit: Array[ShaderMaterial] = []
var _clocked: Array[ShaderMaterial] = []
var _early: ShaderMaterial
var _light: ShaderMaterial
var _wet: ShaderMaterial
var _mirror_mat: ShaderMaterial
var _mirrors: Array[RoomAtmosFx.Mirror] = []
var _lc := PackedVector4Array()
var _base_lc := PackedVector4Array()
var _sets: Array[YardStandSet] = []
var _set_at: Array[Vector2] = []
var _cr := PackedVector4Array()
var _last_f := -1
var _heat_static: Array[Rect2i] = []
var _cols := PackedVector4Array()
var _fixtures: RoomAtmosFx.Fixtures = null
var _rings := PackedVector4Array()
var _ring_i := 0
var _pick_set: YardStandSet = null
var _pick_k := 0.0
var _pick_nodes: Array[RoomAtmosFx.PickLit] = []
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
	for c: Vector4 in scene.get("heat_cols", []):
		_cols.append(c)
	for i in 8:
		_rings.append(Vector4(-99, -99, -99, 0))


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
## picture (it reads the bare room), the wet deck and the light pass at the end of `under` (behind the stands),
## what the room throws at the end of `above` (in front of the hulls, under the banners).
## Why: docs/why/RoomAtmos.md#where-each-layer-sits
func build() -> void:
	var at := 1
	if not low and (amount(&"shimmer") > 0.0 or amount(&"metal") > 0.0 or amount(&"plate") > 0.0):
		var bb := BackBufferCopy.new()
		bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		room.under.add_child(bb)
		room.under.move_child(bb, at)
		at += 1
		_early = _mat(preload("res://shaders/room_atmos_early.gdshader"), true)
		_early.set_shader_parameter(&"metal", amount(&"metal"))
		_early.set_shader_parameter(&"plate", amount(&"plate"))
		_early.set_shader_parameter(&"tint", _v3(scene.get("tint", Color.GRAY)))
		_early.set_shader_parameter(&"shimmer", amount(&"shimmer"))
		_add(room.under, _rect(_early), at)
		at += 1
	if bool(scene.get("fixtures", false)):
		_fixtures = RoomAtmosFx.Fixtures.new(lamps)
		_add(room.under, _fixtures, at)
		at += 1
	if scene.has("pipe"):
		_add(room.under, RoomAtmosFx.Pipe.new(scene["pipe"] as Rect2i, room.thing_material()), at)
		at += 1
	_mirror_at = at
	_build_wet()
	_build_light()
	_build_motes()
	_build_front()
	_build_pick()
	_pack_lamps()
	tick()


## The puddles: one pass reading the screen, after the room's own life, before the light pass.
## Why: docs/why/RoomAtmos.md#wet-deck
func _build_wet() -> void:
	var ps: Array = scene.get("puddles", [])
	if amount(&"wet") <= 0.0 or ps.is_empty():
		return
	var bb := BackBufferCopy.new()
	bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	room.under.add_child(bb)
	_wet = _mat(preload("res://shaders/room_atmos_wet.gdshader"), true)
	_wet.set_shader_parameter(&"wet", amount(&"wet") * (0.5 if low else 1.0))
	_wet.set_shader_parameter(&"tint", _v3(scene.get("tint", Color.GRAY)))
	var pv := PackedVector4Array()
	for p: Vector4 in ps:
		pv.append(p)
	_wet.set_shader_parameter(&"n_puddles", mini(pv.size(), 8))
	while pv.size() < 8:
		pv.append(Vector4.ZERO)
	_wet.set_shader_parameter(&"puddles", pv)
	_add(room.under, _rect(_wet))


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
	_light.set_shader_parameter(&"mist_two", 1.0 if bool(scene.get("mist_two", false)) else 0.0)
	_light.set_shader_parameter(&"stir", amount(&"stir"))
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


## What the room throws (sparks, seams, drips, flakes, slag, dust kicked up) and its steam: in front of the hulls,
## under the banners.
func _build_front() -> void:
	var any := false
	for k: StringName in [&"sparks", &"bounce", &"cool", &"drips", &"rust", &"slag", &"stir"]:
		any = any or amount(k) > 0.0
	if any or (amount(&"embers") > 0.0 and scene.get("embers", &"") == &"weld"):
		var m := _mat(preload("res://shaders/room_atmos_births.gdshader"), true)
		m.set_shader_parameter(&"spark", _v3(scene.get("spark", Color.WHITE)))
		m.set_shader_parameter(&"ember", _v3(scene.get("ember", Color.WHITE)))
		m.set_shader_parameter(&"dust_col", _v3(scene.get("mist", Color.GRAY)) * 1.6)
		for k: StringName in [&"bounce", &"cool", &"drips", &"rust", &"slag", &"stir"]:
			m.set_shader_parameter(k, minf(1.0, amount(k) * 1.6))
		births = RoomAtmosFx.Births.new(BIRTH_N, m)
		_add(room.above, births)
	if amount(&"steam") > 0.0:
		var s := _mat(preload("res://shaders/room_atmos_steam.gdshader"), true)
		s.set_shader_parameter(&"gain", amount(&"steam"))
		s.set_shader_parameter(&"col", _v3(scene.get("steam", Color.GRAY)))
		s.set_shader_parameter(&"smoke", _v3(scene.get("smoke", Color(0.56, 0.53, 0.49))))
		steam = RoomAtmosFx.Births.new(STEAM_N, s)
		_add(room.above, steam)


## Light on your pick: a light from above on the ship pointed at, the others a step dimmer; first in `above`,
## so the front crew stand over it. Its twin over the hover's sharp copy is `ghost_lit`.
## Why: docs/why/RoomAtmos.md#light-on-your-pick
func _build_pick() -> void:
	if amount(&"pick") <= 0.0:
		return
	var tint := _v3(scene.get("pick", Color(1.0, 0.96, 0.88)))
	for i in 3:
		var add := ShaderMaterial.new()
		add.shader = preload("res://shaders/room_atmos_pick.gdshader")
		add.set_shader_parameter(&"tint", tint)
		var dim := ShaderMaterial.new()
		dim.shader = preload("res://shaders/room_atmos_dim.gdshader")
		for m: ShaderMaterial in [dim, add]:
			var n := RoomAtmosFx.PickLit.new(m)
			_add(room.above, n, 0)
			_pick_nodes.append(n)
	var g := ShaderMaterial.new()
	g.shader = preload("res://shaders/room_atmos_pick.gdshader")
	g.set_shader_parameter(&"tint", tint)
	ghost_lit = RoomAtmosFx.PickLit.new(g)
	nodes.append(ghost_lit)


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
		# a dead lamp that sputters has its light when it catches (`_sputter`)
		var k := float(l.get("k_on", 0.85)) if _sputters(l) else (0.0 if bool(l.get("dead", false)) else float(l.get("k", 1.0)))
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


func _sputters(l: Dictionary) -> bool:
	return bool(l.get("sputter", false)) and amount(&"tired") > 0.0


## The stands are placed: their silhouettes become the shadow casters (and what the puddles and the pick light
## draw from), their posts get their mirrors on the deck, and the shade's ellipse sits round them.
func placed(s: Array) -> void:
	_sets.clear()
	for st: Variant in s:
		if st is YardStandSet:
			_sets.append(st)
	_set_casters(_sets)
	_place_mirrors()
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
	for i in _pick_nodes.size():
		var j := i / 2
		_pick_nodes[i].show_set(ss[j] if j < ss.size() else null, texs[j] if j < texs.size() else null)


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


func _focus() -> void:
	if _sets.is_empty():
		return
	var r := Rect2(_sets[0].position, _sets[0].size)
	for st in _sets:
		r = r.merge(Rect2(st.position, st.size))
	_light.set_shader_parameter(&"focus", Vector4(r.get_center().x, r.get_center().y, r.size.x / 2.0 + 60.0,
		r.size.y / 2.0 + 70.0))


## The ship pointed at (or picked) and the hover's level (`YardFront`, its blur's own 0 to 1): the pick light
## follows it, never the stands themselves.
func pick(s: YardStandSet, k: float) -> void:
	_pick_set = s
	_pick_k = k


## This frame: the lamps' levels, the clock, a launched hull's caster, and what the room throws.
func tick() -> void:
	var us := Time.get_ticks_usec()
	var t := room.t
	var lv := room.atmos_levels()
	var lc := _base_lc.duplicate()
	for i in mini(lamps.size(), MAX_LAMPS):
		var q := lc[i]
		q.w = (lv[i] if i < lv.size() else 1.0) * room.lamp_k
		if _sputters(lamps[i]):
			q.w *= _sputter(t, i)
			if _fixtures != null:
				_fixtures.set_glass(i, q.w)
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
	_frames(t)
	_walkers(t)
	_tick_pick()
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


## A dead lamp that sputters (Korvan's last bar lamp, "tired lamps"): every 11 s it catches for about a second,
## a frame on, a frame off, a flash that holds, then dark again. Whole frames of the room's clock.
## Why: docs/why/RoomAtmos.md#tired-lamps
func _sputter(t: float, i: int) -> float:
	var tired := amount(&"tired")
	var period := 11.0
	var n := floorf((t + 2.3 * i) / period)
	var u := t + 2.3 * i - n * period - 6.0
	var span := 0.5 + 1.2 * minf(1.0, tired * 2.0)
	if u < 0.0 or u >= span:
		return 0.0
	var f := int(floorf(u * 30.0))
	var h := RoomAtmosFx.hash1(n * 31.0 + f)
	var lv := 0.0 if h < 0.45 else (0.35 if h < 0.7 else 1.0)
	# it catches for a held moment in the middle
	if u > span * 0.45 and u < span * 0.7:
		lv = 1.0
	return lv * minf(1.0, 0.4 + tired * 1.2)


## The heat this frame: the room's still heat (boxes and columns) and each weld or grind burning.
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
	var cs := _cols.duplicate()
	_early.set_shader_parameter(&"n_cols", mini(cs.size(), 8))
	while cs.size() < 8:
		cs.append(Vector4.ZERO)
	_early.set_shader_parameter(&"cols", cs)


## Every 30 fps frame of the room's clock since the last tick: what the room throws on it, each frame's throws
## from its own seed, so a film shows the same ones every time.
## Why: docs/why/RoomAtmos.md#work
func _frames(t: float) -> void:
	var f := int(floorf(t * 30.0))
	var from := maxi(_last_f + 1, f - 3) if _last_f >= 0 else f
	_last_f = f
	for ff in range(from, f + 1):
		var at := float(ff) / 30.0
		if births != null:
			var work := room.atmos_work(at)
			for j in work.size():
				_throw(work[j] as Array, ff, j, at)
			_cuts(ff, at)
			_drips(ff, at)
			_flakes(ff, at)
			_kicks(ff, at)
		if steam != null:
			_steam(ff, at)


func _throw(w: Array, ff: int, j: int, at: float) -> void:
	var tip: Vector2 = w[0]
	var grind := int(w[1]) == 1
	var floor_y := float(w[2])
	var sparks := amount(&"sparks")
	var bounce := amount(&"bounce")
	var embers := amount(&"embers") if scene.get("embers", &"") == &"weld" else 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(ff, j, 17))
	# a burst every few frames while it burns, not a stream; where the room draws its own sparks, only their
	# hops off the deck
	var own := bool(scene.get("own_sparks", false))
	var n_k := sparks if sparks > 0.0 else (0.5 if own and bounce > 0.0 else 0.0)
	if n_k > 0.0 and rng.randf() < 0.4:
		var kind := Kind.BOUNCE if bounce > 0.0 else Kind.SPARK
		if sparks <= 0.0:
			kind = Kind.HOP
		var n := roundi(float(rng.randi_range(5, 10)) * n_k)
		for k in n:
			var ang := rng.randf_range(-PI * 0.95, -PI * 0.05)
			var sp := rng.randf_range(70.0, 140.0) if grind else rng.randf_range(50.0, 110.0)
			var v := Vector2(sp * cos(ang), sp * sin(ang) * 0.8)
			var life := rng.randf_range(0.3, 0.6)
			# most of a bouncing spark's kind live to meet the deck (a weld up under a belly is a long fall)
			if kind != Kind.SPARK and rng.randf() < 0.6:
				life = maxf(life, (-v.y + sqrt(v.y * v.y + 2.0 * G * maxf(0.0, floor_y - tip.y))) / G + 0.03)
			births.spawn(tip, v, at, life, kind, floor_y)
	if embers > 0.0 and not grind and rng.randf() < 0.5 * embers:
		var v := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-6.0, -1.5))
		births.spawn(tip + Vector2(rng.randi_range(-2, 2), -1), v, at, rng.randf_range(1.0, 2.0), Kind.EMBER, floor_y)
	# the seam just laid: a pixel at the torch every other frame, along a short run either side
	if amount(&"cool") > 0.0 and not grind and ff % 2 == 0:
		var dx := float(rng.randi_range(-3, 3))
		births.spawn(tip + Vector2(dx, 1.0), Vector2.ZERO, at, rng.randf_range(2.6, 3.6), Kind.SEAM, floor_y)


## Probate's torch: glowing slag dripping off each cut, about seven a second.
func _cuts(ff: int, at: float) -> void:
	if amount(&"slag") <= 0.0:
		return
	var cuts := room.atmos_cuts(at)
	for j in cuts.size():
		var c: Array = cuts[j]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(ff, j, 53))
		if rng.randf() < 0.1 + 0.3 * amount(&"slag"):
			var v := Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-14.0, 4.0))
			births.spawn(c[0] as Vector2 + Vector2(rng.randi_range(-1, 1), 1), v, at, 4.0, Kind.SLAG, float(c[1]))


## Drips: each source drops on its own beat (1.6 to 3 s apart, every drop its own gap), the drop falls to its
## puddle, and a ring spreads where it lands.
## Why: docs/why/RoomAtmos.md#drips
func _drips(ff: int, at: float) -> void:
	if amount(&"drips") <= 0.0:
		return
	var srcs := room.atmos_drips()
	if srcs.is_empty():
		srcs.assign(scene.get("drips", []))
	var gap := 3.0 - 1.4 * clampf(amount(&"drips"), 0.0, 1.0)
	for i in srcs.size():
		var s: Vector3 = srcs[i]
		# a drop's moment: the source's beat with a hashed slip, so the drops never tick like a clock
		var n := floori(at / gap + RoomAtmosFx.hash1(i * 7.7))
		var drop := (float(n) - RoomAtmosFx.hash1(i * 7.7) + 0.6 * RoomAtmosFx.hash1(i * 3.1 + n)) * gap
		if int(floorf(drop * 30.0)) != ff:
			continue
		var fall := sqrt(2.0 * maxf(0.0, s.z - s.y) / G)
		births.spawn(Vector2(s.x, s.y), Vector2.ZERO, at, fall, Kind.DRIP, s.z)
		births.spawn(Vector2(s.x, s.z), Vector2.ZERO, at + fall, 0.9, Kind.RING, s.z)
		_rings[_ring_i] = Vector4(s.x, s.z, at + fall, 0)
		_ring_i = (_ring_i + 1) % 8
	if _wet != null:
		_wet.set_shader_parameter(&"rings", _rings)


## The Old hangar's roof sheds a rust flake now and then (one every 1 to 4 s, sometimes two), from its beams.
func _flakes(ff: int, at: float) -> void:
	var src: Array = scene.get("rust_from", [])
	if amount(&"rust") <= 0.0 or src.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(ff, 71))
	if rng.randf() >= (0.012 + 0.03 * amount(&"rust")):
		return
	for k in (2 if rng.randf() < 0.25 else 1):
		var r: Rect2 = src[rng.randi() % src.size()]
		var x := rng.randf_range(r.position.x, r.end.x)
		var floor_y := rng.randf_range(foot + 30.0, foot + 170.0)
		var v := Vector2(rng.randf_range(4.0, 9.0), rng.randf_range(16.0, 26.0))
		births.spawn(Vector2(x, r.position.y), v, at, (floor_y - r.position.y) / v.y + 1.2, Kind.FLAKE, floor_y)


## The crew kick a little dust as they walk: a puff of three or four motes off the deck at their feet, about
## two a second each, while they move.
func _kicks(ff: int, at: float) -> void:
	if amount(&"stir") <= 0.0:
		return
	var ws := room.atmos_walkers(at)
	for j in ws.size():
		var w: Vector4 = ws[j]
		if absf(w.z) < 2.0:
			continue
		if int(floorf(at * 2.2 + j * 0.37)) == int(floorf((at - 1.0 / 30.0) * 2.2 + j * 0.37)):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(ff, j, 91))
		for k in rng.randi_range(2, 4):
			var v := Vector2(-signf(w.z) * rng.randf_range(2.0, 10.0) + rng.randf_range(-4.0, 4.0), rng.randf_range(-14.0, -5.0))
			births.spawn(Vector2(w.x + rng.randi_range(-3, 3), w.y - 1.0), v, at, rng.randf_range(0.7, 1.2), Kind.KICK, w.y)


## The walkers this frame for the mist's wake and the puddles' legs.
func _walkers(t: float) -> void:
	if _wet == null and amount(&"stir") <= 0.0:
		return
	var ws := room.atmos_walkers(t)
	var pv := PackedVector4Array()
	for w in ws:
		if pv.size() < 8:
			pv.append(w)
	var n := pv.size()
	while pv.size() < 8:
		pv.append(Vector4(-99, -99, 0, 0))
	_light.set_shader_parameter(&"wakes", pv)
	_light.set_shader_parameter(&"n_wakes", n)
	if _wet != null:
		_wet.set_shader_parameter(&"walkers", pv)
		_wet.set_shader_parameter(&"n_walkers", n)


## Steam and smoke from the room's own sources (`atmos_steam`): each puffs at its rate while it runs, the
## moments fixed on the room's clock.
## Why: docs/why/RoomAtmos.md#steam
func _steam(ff: int, at: float) -> void:
	var src := room.atmos_steam(at)
	for i in src.size():
		var s: Array = src[i]
		var rate := float(s[1])
		var ph := RoomAtmosFx.hash1(i * 5.3)
		if int(floorf(at * rate + ph)) == int(floorf((at - 1.0 / 30.0) * rate + ph)):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(ff, i, 29))
		var p: Vector2 = s[0]
		var drift := float(s[4]) + rng.randf_range(-0.8, 0.8)
		var rise := float(s[3]) * rng.randf_range(0.8, 1.2)
		var life := float(s[6]) if s.size() > 6 else 4.0
		steam.spawn(p + Vector2(rng.randi_range(-1, 1), 0), Vector2(drift, rise), at, life, float(s[2]), float(s[5]))
		if puffs_at.size() < 256:
			puffs_at.append(p)


func _tick_pick() -> void:
	if _pick_nodes.is_empty():
		return
	var k := _pick_k * amount(&"pick")
	for i in _pick_nodes.size():
		var n := _pick_nodes[i]
		var mine := _pick_set != null and n.set_node == _pick_set
		# even nodes dim the others, odd ones light the pick
		if i % 2 == 0:
			n.set_k(0.0 if mine else k)
		else:
			n.set_k(k if mine else 0.0)
	if ghost_lit != null:
		var tex: Texture2D = null
		for n in _pick_nodes:
			if n.set_node == _pick_set:
				tex = n.tex
		ghost_lit.show_set(_pick_set, tex)
		ghost_lit.set_k(k)
