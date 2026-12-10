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
enum Kind { SPARK, EMBER, SEAM, DRIP, RING, BOUNCE, HOP, FLAKE, SLAG, KICK, SIFT }
const G := 320.0

## The room, weakly: it owns this, and a strong ref back kept both alive past exit.
## Why: docs/why/RoomAtmos.md#weak-room
var room: AtmosHost:
	get:
		return _room.get_ref() as AtmosHost if _room != null else null
var dial: Dictionary[StringName, float] = {}
var scene: Dictionary[String, Variant] = {}
var lamps: Array[Dictionary] = []
var foot := 207.0
## The room's size in its pixels (a ship-select room's 960x540, a Shipyard hall's 766x482).
var size := Vector2(ShipRoom.W, ShipRoom.H)
## GRAPHICS LOW: shorter shadow marches, no shimmer, brushed deck or plate, half the dust, puddles unmirrored.
var low := false
## Everything the kit added, for the tests (none of it is clickable).
var nodes: Array[CanvasItem] = []
var births: RoomAtmosFx.Births = null
var steam: RoomAtmosFx.Births = null
## The light on the ship pointed at, drawn again over the hover's sharp copy (`YardFront` holds it there).
var ghost_lit: RoomAtmosFx.PickLit = null
## Your pick wakes up: its running lights and idle engines, and their twin over the hover's sharp copy.
var wake: RoomAtmosFx.WakeLit = null
var ghost_wake: RoomAtmosFx.WakeLit = null
## The back door's light: its lamp in `lamps` (-1 none), its opening and strobes.
var door_lamp := -1
var door_fx: RoomAtmosFx.DoorFx = null
## What the last `tick` cost the CPU, in microseconds (`ShipRoomShot perf=1` prints it).
var last_us := 0
## Where each steam puff was born this run (for the tests): Vector2s.
var puffs_at: Array[Vector2] = []
## The drops drawn lately, each (x, its puddle's row, the room time it lands, its key), and how many since built:
## what the drips' sound starts on (`HangarSound._drips`) and the tests read.
var landed: Array[Vector4] = []
var landed_n := 0

var _lit: Array[ShaderMaterial] = []
var _clocked: Array[ShaderMaterial] = []
var _early: ShaderMaterial
var _light: ShaderMaterial
var _wet: ShaderMaterial
var _mirror_mat: ShaderMaterial
var _mirrors: Array[RoomAtmosFx.Mirror] = []
var _lc := PackedVector4Array()
var _base_lc := PackedVector4Array()
## The ship-select stand sets (their posts' mirrors and the pick light), and everything standing as a caster.
var _sets: Array[YardStandSet] = []
var _casters: Array[Caster] = []
var _set_at: Array[Vector2] = []
## Where the room sat on the screen when last told: its corner, its scale (-1 before the first).
var _org := Vector2.ZERO
var _zm := -1.0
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
var _pick_t0 := -1.0
var _hull_add: Array[RoomAtmosFx.PickLit] = []
var _door_mat: ShaderMaterial
var _arcs := PackedVector4Array()
var _ws_at := -1.0
var _ws: Array[Vector4] = []
## Where the posts' mirrors go in `under`: after the early pass, before the contact shadows.
var _mirror_at := 1
var _room: WeakRef = null


## The kit for a room, or null when it has no air (an unknown room, or `atmos=off`).
static func make(r: AtmosHost) -> RoomAtmos:
	if not RoomAtmosDials.on() or RoomAtmosDials.scene(r.id).is_empty():
		return null
	return RoomAtmos.new(r)


func _init(r: AtmosHost) -> void:
	_room = weakref(r)
	size = r.atmos_size()
	dial = RoomAtmosDials.dials(r.id)
	scene = RoomAtmosDials.scene(r.id)
	foot = float(scene.get("foot", ShipRoom.WALL_FOOT))
	lamps.assign(scene.get("lamps", []))
	low = DisplaySettings.graphics_low
	for h: Rect2i in scene.get("heat", []):
		_heat_static.append(h)
	for c: Vector4 in scene.get("heat_cols", []):
		_cols.append(c)
	_add_door_lamp()
	for i in 8:
		_rings.append(Vector4(-99, -99, -99, 0))


## The back door's light on the deck: a lamp at the door's foot aimed out along the floor, warm, at the door's
## opening times its dial (`_tick_door`). Why: docs/why/RoomAtmos.md#round-2
func _add_door_lamp() -> void:
	var d: Dictionary = scene.get("door", {})
	if amount(&"door") <= 0.0 or d.is_empty() or lamps.size() >= MAX_LAMPS:
		return
	var r: Rect2i = d.get("rect", Rect2i())
	if bool(d.get("own", false)):
		var od := room.atmos_door(0.0)
		r = od.rect if od != null else Rect2i()
	if r.size.x <= 0:
		return
	door_lamp = lamps.size()
	lamps.append({"p": Vector2(r.get_center().x, r.end.y - 2), "d": 2.0, "half": 34.0, "soft": 10.0, "tilt": 78.0,
		"w0": r.size.x * 0.5, "col": Color(1.0, 0.76, 0.46), "k": 1.0, "air": 0.2, "pool": 0.45, "hot": 0.4,
		"fall": 1.3, "face": r.size.x * 0.4, "door": true})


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
	RoomAtmosFx.ignore(r, size)
	r.material = mat
	return r


## The kit's layers, each where the draw order makes it right: the early pass straight after the room's
## picture (it reads the bare room), the wet deck and the light pass at the end of `under` (behind the stands),
## what the room throws at the end of `above` (in front of the hulls, under the banners).
## Why: docs/why/RoomAtmos.md#where-each-layer-sits
func build() -> void:
	var early := room.atmos_early()
	var at := room.atmos_early_at()
	if not low and (amount(&"shimmer") > 0.0 or amount(&"metal") > 0.0 or amount(&"plate") > 0.0):
		var bb := BackBufferCopy.new()
		bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		early.add_child(bb)
		early.move_child(bb, at)
		at += 1
		_early = _mat(preload("res://shaders/room_atmos_early.gdshader"), true)
		_early.set_shader_parameter(&"metal", amount(&"metal"))
		_early.set_shader_parameter(&"plate", amount(&"plate"))
		_early.set_shader_parameter(&"tint", _v3(scene.get("tint", Color.GRAY)))
		_early.set_shader_parameter(&"shimmer", amount(&"shimmer"))
		_add(early, _rect(_early), at)
		at += 1
	if bool(scene.get("fixtures", false)):
		_fixtures = RoomAtmosFx.Fixtures.new(lamps)
		_add(early, _fixtures, at)
		at += 1
	# a pipe drawn only for its leak: none when the steam is off, so no bare pipe leaks nothing
	if scene.has("pipe") and amount(&"steam") > 0.0:
		_add(early, RoomAtmosFx.Pipe.new(scene["pipe"] as Rect2i, room.thing_material()), at)
		at += 1
	at = _build_door(at)
	_mirror_at = at
	_build_wet()
	_build_light()
	_build_motes()
	_build_front()
	_build_pick()
	_build_hulls()
	_pack_lamps()
	tick()


## The back door opening: one pass reading the bare wall (its leaf slides up or apart and the lit room behind
## shows), then its strobes; drawn before the room's own life so a walker passes in front of it.
func _build_door(at: int) -> int:
	var d: Dictionary = scene.get("door", {})
	if amount(&"door") <= 0.0 or d.is_empty():
		return at
	var early := room.atmos_early()
	if not bool(d.get("own", false)):
		var bb := BackBufferCopy.new()
		bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		early.add_child(bb)
		early.move_child(bb, at)
		at += 1
		_door_mat = _mat(preload("res://shaders/room_atmos_door.gdshader"), false)
		var r: Rect2i = d["rect"]
		_door_mat.set_shader_parameter(&"rect", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		_door_mat.set_shader_parameter(&"split", 1.0 if d.get("kind", &"roll") == &"split" else 0.0)
		_add(early, _rect(_door_mat), at)
		at += 1
	door_fx = RoomAtmosFx.DoorFx.new()
	_add(early, door_fx, at)
	return at + 1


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
	_light.set_shader_parameter(&"shadows", amount(&"shadows"))
	_light.set_shader_parameter(&"flash", amount(&"flash"))
	_light.set_shader_parameter(&"march", 3 if low else 8)
	var own := room.atmos_own()
	if own != null:
		_light.set_shader_parameter(&"own_map", own)
		_light.set_shader_parameter(&"has_own", true)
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
		m.set_shader_parameter(&"box", Vector4(0, 0, size.x, foot + 260.0))
		m.set_shader_parameter(&"vel", Vector4(-1.2, 1.2, -0.9, 0.6))
		m.set_shader_parameter(&"life", 20.0)
		m.set_shader_parameter(&"gain", 0.6)
		m.set_shader_parameter(&"march", 3 if low else 6)
		_add(room.under, RoomAtmosFx.Swarm.new(DUST_N, m, size))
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
			_add(room.under, RoomAtmosFx.Swarm.new(90, e, size))
		&"grit":
			e.set_shader_parameter(&"mode", 2)
			e.set_shader_parameter(&"box", Vector4(0, 20, size.x, 300))
			e.set_shader_parameter(&"vel", Vector4(-0.8, 0.8, 6.0, 16.0))
			e.set_shader_parameter(&"life", 22.0)
			_add(room.under, RoomAtmosFx.Swarm.new(EMBER_N, e, size))
		&"flake":
			e.set_shader_parameter(&"mode", 2)
			e.set_shader_parameter(&"box", Vector4(200, 10, 760, 300))
			e.set_shader_parameter(&"vel", Vector4(-2.5, 2.5, 2.0, 6.0))
			e.set_shader_parameter(&"life", 26.0)
			e.set_shader_parameter(&"flecks", 0.5)
			_add(room.under, RoomAtmosFx.Swarm.new(EMBER_N / 2, e, size))


## What the room throws (sparks, seams, drips, flakes, slag, dust kicked up) and its steam: in front of the hulls,
## under the banners.
func _build_front() -> void:
	var any := false
	for k: StringName in [&"sparks", &"bounce", &"cool", &"drips", &"rust", &"slag", &"stir", &"shake"]:
		any = any or amount(k) > 0.0
	if any or (amount(&"embers") > 0.0 and scene.get("embers", &"") == &"weld"):
		var m := _mat(preload("res://shaders/room_atmos_births.gdshader"), true)
		m.set_shader_parameter(&"spark", _v3(scene.get("spark", Color.WHITE)))
		m.set_shader_parameter(&"ember", _v3(scene.get("ember", Color.WHITE)))
		m.set_shader_parameter(&"dust_col", _v3(scene.get("mist", Color.GRAY)) * 1.6)
		for k: StringName in [&"bounce", &"cool", &"drips", &"rust", &"slag", &"stir", &"shake"]:
			m.set_shader_parameter(k, minf(1.0, amount(k) * 1.6))
		births = RoomAtmosFx.Births.new(BIRTH_N, m, size)
		_add(room.above, births)
	if amount(&"steam") > 0.0:
		var s := _mat(preload("res://shaders/room_atmos_steam.gdshader"), true)
		s.set_shader_parameter(&"gain", amount(&"steam"))
		s.set_shader_parameter(&"col", _v3(scene.get("steam", Color.GRAY)))
		s.set_shader_parameter(&"smoke", _v3(scene.get("smoke", Color(0.56, 0.53, 0.49))))
		steam = RoomAtmosFx.Births.new(STEAM_N, s, size)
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


## Round 2 on the hulls: an arc's flash (a caster each, lit), your pick waking. (The crane hangs behind the ships:
## its shadow is in the light pass, under every stand, so it never lands on one.)
func _build_hulls() -> void:
	if amount(&"flash") > 0.0:
		for i in 3:
			var a := ShaderMaterial.new()
			a.shader = preload("res://shaders/room_atmos_hullfx.gdshader")
			a.set_shader_parameter(&"mode", 0)
			var na := RoomAtmosFx.PickLit.new(a)
			_add(room.above, na, 0)
			_hull_add.append(na)
	if amount(&"wake") > 0.0:
		wake = RoomAtmosFx.WakeLit.new()
		_add(room.above, wake, 0)
		ghost_wake = RoomAtmosFx.WakeLit.new()
		nodes.append(ghost_wake)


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
		var end := foot + KD * d_land
		var pool := float(l.get("pool", 0.3))
		# an uplight (the capital's column lamps) throws its beam up to `top` and no pool on the deck
		if bool(l.get("up", false)):
			end = float(l.get("top", 0.0))
			slen = p.y - end
			d_land = d
			pool = 0.0
		var reach := slen * tan(half + soft) * 1.7 + w0 + 8.0
		la.append(Vector4(p.x, p.y, d, half))
		lb.append(Vector4(w0, h, end, slen))
		ld.append(Vector4(tilt, soft, float(l.get("hot", 0.6)), float(l.get("fall", 2.0))))
		le.append(Vector4(float(l.get("air", 0.5)), pool, float(l.get("face", 6.0)), d_land))
		box.append(Vector4(p.x - reach, minf(p.y, end) - 2.0, p.x + reach,
			minf(size.y, maxf(p.y + 4.0, foot + KD * (d_land + reach) + 12.0))))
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


## The stands are placed (ship-select stand sets, or a Shipyard's ships as `Caster`s): their silhouettes become
## the shadow casters (and what the puddles and the pick light draw from), a stand set's posts get their mirrors
## on the deck, and the shade's ellipse sits round them.
func placed(s: Array) -> void:
	_sets.clear()
	_casters.clear()
	for st: Variant in s:
		if st is YardStandSet:
			_sets.append(st)
			_casters.append(Caster.of_set(st))
		elif st is Caster:
			_casters.append(st)
	_set_casters(_casters)
	_place_mirrors()
	_focus()


func _set_casters(cs: Array[Caster]) -> void:
	_cr = PackedVector4Array()
	var cd := PackedVector4Array()
	_set_at.clear()
	var texs: Array[Texture2D] = []
	var ss := _sets
	for i in 3:
		if i < cs.size():
			var c := cs[i]
			var at := c.at()
			_cr.append(Vector4(at.x, at.y, c.size.x, c.size.y))
			var depth := (float(c.feet) - foot) / KD
			var half := clampf(c.width * 0.18, 20.0, 60.0)
			cd.append(Vector4(c.feet, depth, half, 0.0))
			texs.append(ImageTexture.create_from_image(c.image))
			_set_at.append(at)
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
	for j in _hull_add.size():
		_hull_add[j].show_set(ss[j] if j < ss.size() else null, texs[j] if j < texs.size() else null)
		_hull_add[j].set_k(1.0)


## A launch has lifted `st`'s hull clear of its posts (Jon, Dec 8: Korvan's launch shadows were "CRAZY"): from now
## its set casts its posts alone, where they stand (`rest`, the set's corner on its stands), and the hull nothing.
## Why: docs/why/RoomAtmos.md#launched-hulls
func launched(st: YardStandSet, rest: Vector2) -> void:
	var i := _sets.find(st)
	if i < 0 or i >= mini(_casters.size(), mini(_set_at.size(), 3)):
		return
	var c := Caster.new(rest, st.size, st.feet, float(st.thing.size.x), st.posts_caster_image(rest))
	_casters[i] = c
	_set_at[i] = rest
	_cr[i] = Vector4(rest.x, rest.y, c.size.x, c.size.y)
	var tex := ImageTexture.create_from_image(c.image)
	for m in _lit:
		m.set_shader_parameter(&"cr", _cr)
		m.set_shader_parameter(StringName("cast%d" % i), tex)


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
		_add(room.atmos_early(), mi, _mirror_at)
		_mirrors.append(mi)


func _focus() -> void:
	if _casters.is_empty():
		return
	var r := Rect2(_casters[0].at(), _casters[0].size)
	for c in _casters:
		r = r.merge(Rect2(c.at(), c.size))
	_light.set_shader_parameter(&"focus", Vector4(r.get_center().x, r.get_center().y, r.size.x / 2.0 + 60.0,
		r.size.y / 2.0 + 70.0))


## The ship pointed at (or picked) and the hover's level (`YardFront`, its blur's own 0 to 1): the pick light
## follows it, never the stands themselves.
func pick(s: YardStandSet, k: float) -> void:
	if k > 0.0 and (_pick_k <= 0.0 or s != _pick_set):
		_pick_t0 = room.t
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
		if i == door_lamp:
			q.w = _tick_door(t) * minf(1.0, amount(&"door") * 1.6) * room.lamp_k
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
	_tick_round2(t)
	if births != null:
		births.flush()
	if steam != null:
		steam.flush()
	if _early != null:
		_send_heat(t)
	last_us = Time.get_ticks_usec() - us


func _follow_sets() -> void:
	var moved := false
	for i in mini(_casters.size(), _set_at.size()):
		var at := _casters[i].at()
		if at != _set_at[i]:
			_set_at[i] = at
			_cr[i] = Vector4(at.x, at.y, _cr[i].z, _cr[i].w)
			moved = true
	if moved:
		for m in _lit:
			m.set_shader_parameter(&"cr", _cr)
	place_on_screen()


## Where the room sits in its viewport, for the passes that read the screen (a Shipyard inside the station
## screen, the cutaway zooming it); only when it moved.
func place_on_screen() -> void:
	var c := room.atmos_canvas()
	if c.origin == _org and c.get_scale().x == _zm:
		return
	_org = c.origin
	_zm = c.get_scale().x
	var vp := room.atmos_viewport()
	for m in _clocked:
		m.set_shader_parameter(&"org", c.origin)
		m.set_shader_parameter(&"zm", c.get_scale().x)
		m.set_shader_parameter(&"room_size", size)
		m.set_shader_parameter(&"view", vp)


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
		# a weld further back wavers a smaller column (`atmos_work`'s size)
		var s := float(w[3]) if w.size() > 3 else 1.0
		hs.append(Vector4(tip.x - 8.0 * s, tip.y - 30.0 * s, 16.0 * s, 30.0 * s))
	# a woken ship's idle engines: the air wavers just behind each nozzle
	if wake != null and wake.k > 0.5:
		for i in range(0, wake.nozzles.size(), 6):
			var n := wake.nozzles[i]
			hs.append(Vector4(n.x + n.z * 9.0 - 7.0, n.y - 12.0, 14.0, 14.0))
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
	var by_depth := float(w[3]) if w.size() > 3 else 1.0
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
			var v := Vector2(sp * cos(ang), sp * sin(ang) * 0.8) * by_depth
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
	var srcs := drip_sources()
	for d in drops_on(ff):
		var s: Vector3 = srcs[d.x]
		var fall := fall_of(s)
		births.spawn(Vector2(s.x, s.y), Vector2.ZERO, at, fall, Kind.DRIP, s.z)
		births.spawn(Vector2(s.x, s.z), Vector2.ZERO, at + fall, 0.9, Kind.RING, s.z)
		_rings[_ring_i] = Vector4(s.x, s.z, at + fall, 0)
		_ring_i = (_ring_i + 1) % 8
		landed.append(Vector4(s.x, s.z, at + fall, d.y * srcs.size() + d.x))
		landed_n += 1
		if landed.size() > 256:
			landed = landed.slice(128)
	if _wet != null:
		_wet.set_shader_parameter(&"rings", _rings)


## The drips' sources: each (x, the row it drops from, its puddle's row).
func drip_sources() -> Array[Vector3]:
	var srcs := room.atmos_drips()
	if srcs.is_empty():
		srcs.assign(scene.get("drips", []))
	return srcs


## How far apart a source's drops are, s: Jon's dial, times the room's `drip_spread` (the Old hangar's x3, Jon,
## Dec 5: "1/3 as much").
func drip_gap() -> float:
	return (3.0 - 1.4 * clampf(amount(&"drips"), 0.0, 1.0)) * float(scene.get("drip_spread", 1.0))


## The drops that leave their sources on 30 fps frame `ff`, each (source, its drop number).
func drops_on(ff: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if amount(&"drips") <= 0.0:
		return out
	var gap := drip_gap()
	var at := float(ff) / 30.0
	for i in drip_sources().size():
		# a drop's moment: the source's beat with a hashed slip, so the drops never tick like a clock
		var n := floori(at / gap + RoomAtmosFx.hash1(i * 7.7))
		var drop := (float(n) - RoomAtmosFx.hash1(i * 7.7) + 0.6 * RoomAtmosFx.hash1(i * 3.1 + n)) * gap
		if int(floorf(drop * 30.0)) == ff:
			out.append(Vector2i(i, n))
	return out


## A drop's fall from its source to its puddle, s.
static func fall_of(s: Vector3) -> float:
	return sqrt(2.0 * maxf(0.0, s.z - s.y) / G)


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
	var ws := _walkers_at(at)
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


## The room's walkers at `at`, asked once a frame (Thalpyr's are worked out from its whole casting cycle).
func _walkers_at(at: float) -> Array[Vector4]:
	if at != _ws_at:
		_ws_at = at
		_ws = room.atmos_walkers(at)
	return _ws


## The walkers this frame for the mist's wake and the puddles' legs.
func _walkers(t: float) -> void:
	if _wet == null and amount(&"stir") <= 0.0 and amount(&"shadows") <= 0.0:
		return
	var ws := _walkers_at(float(int(floorf(t * 30.0))) / 30.0)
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



## Round 2: the back door's opening this frame (0 shut, 1 open), its strobes; fed to its pass and its lamp.
## Why: docs/why/RoomAtmos.md#round-2
func _tick_door(t: float) -> float:
	var d: Dictionary = scene.get("door", {})
	var st: Door = room.atmos_door(t) if bool(d.get("own", false)) else RoomAtmos.door_cycle(d, t)
	if st == null:
		return 0.0
	if _door_mat != null:
		_door_mat.set_shader_parameter(&"open", st.open)
	if door_fx != null:
		door_fx.show_door(st.rect, st.strobe, t, minf(1.0, amount(&"door") * 1.6))
	return st.open


## A back door this frame: where it is, how open (0 shut, 1 open), and whether its strobes turn.
class Door:
	var rect := Rect2i()
	var open := 0.0
	var strobe := false

	func _init(r: Rect2i, o: float, s: bool) -> void:
		rect = r
		open = o
		strobe = s


## A door's beat (`every` s, from `at`): strobes 0.6 s before it moves, opens over 1.5 s, stands open 4 s, shuts
## over 1.5 s, strobes until shut.
static func door_cycle(d: Dictionary, t: float) -> Door:
	var u := fposmod(t - float(d.get("at", 0.0)), float(d.get("every", 24.0)))
	var open := 0.0
	if u >= 0.6 and u < 2.1:
		open = smoothstep(0.0, 1.0, (u - 0.6) / 1.5)
	elif u >= 2.1 and u < 6.1:
		open = 1.0
	elif u >= 6.1 and u < 7.6:
		open = 1.0 - smoothstep(0.0, 1.0, (u - 6.1) / 1.5)
	return Door.new(d.get("rect", Rect2i()), floorf(open * 24.0) / 24.0, u < 7.6)


## Round 2 each frame: the arcs' flash (a flicker on the deck and the hulls round each burning weld), the crane's
## shadow, your pick's waking.
func _tick_round2(t: float) -> void:
	_arcs = PackedVector4Array()
	if amount(&"flash") > 0.0:
		var f := int(floorf(t * 30.0))
		var work := room.atmos_work(t)
		for j in work.size():
			var w: Array = work[j]
			if int(w[1]) != 0 or _arcs.size() >= 4:
				continue
			# a flicker on each frame: off, low, full, bright
			var h := RoomAtmosFx.hash1(f * 7.0 + j * 3.1)
			var lv := 0.0 if h < 0.2 else (0.5 if h < 0.55 else (0.8 if h < 0.85 else 1.0))
			var tip: Vector2 = w[0]
			_arcs.append(Vector4(tip.x, tip.y, float(w[2]), lv * minf(1.0, amount(&"flash") * 1.6)))
	var n := _arcs.size()
	var arcs := _arcs.duplicate()
	while arcs.size() < 4:
		arcs.append(Vector4(-99, -99, 0, 0))
	_light.set_shader_parameter(&"arcs", arcs)
	_light.set_shader_parameter(&"n_arcs", n)
	var crane := Vector4(-99, -99, 0, 0)
	if amount(&"crane") > 0.0:
		var c: Rect2 = room.atmos_crane(t)
		if c.size.x > 0.0:
			crane = Vector4(c.position.x, c.end.x, minf(1.0, amount(&"crane") * 1.6), c.end.y)
			_light.set_shader_parameter(&"crane_top", c.position.y)
	_light.set_shader_parameter(&"crane", crane)
	for na in _hull_add:
		(na.material as ShaderMaterial).set_shader_parameter(&"arcs", arcs)
		(na.material as ShaderMaterial).set_shader_parameter(&"n_arcs", n)
		na.queue_redraw()
	if wake != null:
		var k := _pick_k * minf(1.0, amount(&"wake") * 1.6)
		var since := t - _pick_t0 if _pick_t0 >= 0.0 else 0.0
		wake.show_wake(_pick_set, k, t, since)
		ghost_wake.show_wake(_pick_set, k, t, since)
	_shake(t)


## Heavy things shake dust down: when the room says something heavy has landed (`atmos_thumps`), dust sifts from
## the rafters over it for about a second, each frame's motes from its own seed.
func _shake(t: float) -> void:
	if births == null or amount(&"shake") <= 0.0:
		return
	var f := int(floorf(t * 30.0))
	for k in range(0, 30):
		var at := float(f - k) / 30.0
		var ths := room.atmos_thumps(at)
		for j in ths.size():
			var th := ths[j]
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(Vector3i(f, j, 113))
			if rng.randf() > 0.35 + 0.6 * minf(1.0, amount(&"shake")):
				continue
			for q in rng.randi_range(2, 2 + roundi(4.0 * minf(1.0, amount(&"shake")))):
				var x := th.x + rng.randf_range(-60.0, 60.0)
				var floor_y := rng.randf_range(foot + 10.0, foot + 150.0)
				var v := Vector2(rng.randf_range(4.0, 8.0), rng.randf_range(14.0, 24.0))
				births.spawn(Vector2(x, th.y + rng.randf_range(0.0, 12.0)), v, t, (floor_y - th.y) / v.y + 0.8,
					Kind.SIFT, floor_y)


## A thing standing on the deck as the air sees it: a ship-select stand set, or a Shipyard ship on its stands.
## Its picture's corner and size, its feet's row, its hull's width, its picture (colours and alpha), and what it
## moves with (a stand set itself, or the ship's view as it lifts off).
class Caster:
	var size := Vector2.ZERO
	var feet := 0
	var width := 0.0
	var image: Image
	var follow: Control = null
	var _base := Vector2.ZERO
	var _at0 := Vector2.ZERO

	func _init(corner: Vector2, sz: Vector2, feet_row: int, w: float, img: Image, with: Control = null) -> void:
		_base = corner
		size = sz
		feet = feet_row
		width = w
		image = img
		follow = with
		_at0 = with.position if with != null else Vector2.ZERO

	static func of_set(st: YardStandSet) -> Caster:
		return Caster.new(st.position, st.size, st.feet, float(st.thing.size.x), st.caster_image(), st)

	## Where its picture's corner is now.
	func at() -> Vector2:
		if follow != null and is_instance_valid(follow):
			return _base + (follow.position - _at0)
		return _base
