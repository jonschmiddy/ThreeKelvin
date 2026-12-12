class_name ShipRoomThalpyr
extends ShipRoom

## Thalpyr's Casting bed (Jon, Nov 24: show18 approved): six furnaces and the bed they pour on, lit
## as the film lights it (ship_room_thalpyr.gdshader), its casting cycle, jibs, handlers and air.
## Why: docs/why/ShipRoomThalpyr.md#light

const C := preload("res://scripts/ui/ShipRoomThalpyrCycle.gd")
const FIRE := Color(1.0, 0.62, 0.30)
const WARM := Color(1.0, 0.55, 0.24)
const WHITE_HEAT := Color(1.0, 0.93, 0.78)
const ARC := Color(0.72, 0.85, 1.0)
const MAX_POOLS := 32
const MAX_HULL_LIGHTS := 20
const FOOT_ROW := 207
const BANDS := 15
enum Mode { ROOM, BACK, HULL, FRONT, POST, AIR, BLOOM }
const SHADERS := {Mode.AIR: preload("res://shaders/ship_room_thalpyr_air.gdshader"),
	Mode.BLOOM: preload("res://shaders/ship_room_thalpyr_bloom.gdshader")}

var mats: Dictionary[int, ShaderMaterial] = {}
var _fields: Image = null
var _fscale: PackedFloat32Array = PackedFloat32Array()
## the fields' bytes; per field k each byte's value as get_pixel read it, times fscale[k]; each field's byte offset
var _fbytes := PackedByteArray()
var _flut := PackedFloat64Array()
var _fko := PackedInt32Array()
var _fw := 0
## a byte's value as an RGBA8 image's get_pixel gives it, per channel (r, g, b, a: 256 each)
static var _byte_val := PackedFloat64Array()
## per field cell, its l3 through the furnaces' terms (which change only with `_pour_w`), good while its tag is `_pw_tag`
var _l3c := PackedVector3Array()
var _l3c_tag := PackedInt32Array()
var _pw_tag := 1
var _pw_last := PackedFloat32Array()
## this frame's door, arc, grinder and lamp tech weights out of `_lw`, as `l3_at` reads them
var _dk := 0
var _dw := 0.0
var _ai := -1
var _aw := 0.0
var _gw := 0.0
var _ti := -1
## this frame's pools by 32-cell column band, each band's in `_pools`' order: those that can reach a cell in it
var _bands: Array[PackedInt32Array] = []
var _banded := false
var _sol: Dictionary = {}
# this frame's light (set by `_light`, read by the hulls' bounce)
var _pools: Array[PackedFloat32Array] = []
var _hull_lights: Array[PackedFloat32Array] = []
## Each hull's box as placed (`_bounce`), and whose it is.
var _box_rest := PackedVector4Array()
var _box := PackedVector4Array()
var _boxed: Array[YardStandSet] = []
var _pour_w := PackedFloat32Array([0, 0, 0, 0, 0, 0])
## this frame's door, arc, grinder and lamp weights, for the CPU's light (`l3_at`)
var _lw: Dictionary[StringName, Variant] = {}
var bed: ShipRoomThalpyrBed
var crew: ShipRoomThalpyrCrew
var fx: ShipRoomThalpyrFx
var _layers: Array[Layer] = []


## A layer of the room's life: it paints itself with `paint` each frame.
class Layer extends Control:
	var paint: Callable

	func _init(p: Callable, mat: Material) -> void:
		paint = p
		material = mat
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(ShipRoom.W, ShipRoom.H)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		paint.call(self)


func hull_amb() -> float:
	return 0.5


func band_colour() -> Color:
	return Color8(12, 8, 6)


func hull_material() -> Material:
	return mats[Mode.HULL]


func thing_material() -> Material:
	return mats[Mode.POST]


func _build() -> void:
	_sol = layout.get("thalpyr", {})
	var sc: Dictionary = _sol.get("fields", {})
	_fscale.resize(32)
	_fscale.fill(1.0)
	for k: String in sc:
		_fscale[int(sc[k][0])] = float(sc[k][1])
	var asc := PackedFloat32Array()
	asc.resize(28)
	var ad: Dictionary = _sol.get("air", {})
	for k: String in ad:
		asc[int(ad[k][0])] = float(ad[k][1])
	var ft := tex(id, "fields.png")
	_fields = ft.get_image() if ft != null else null
	if _fields != null and _fields.is_compressed():
		_fields.decompress()
	_field_lut()
	for m: int in Mode.values():
		var mat := ShaderMaterial.new()
		mat.shader = SHADERS.get(m, preload("res://shaders/ship_room_thalpyr.gdshader"))
		mat.set_shader_parameter(&"mode", m)
		mat.set_shader_parameter(&"albedo", tex(id, "albedo.png"))
		mat.set_shader_parameter(&"emissive", tex(id, "emissive.png"))
		mat.set_shader_parameter(&"masks", tex(id, "masks.png"))
		mat.set_shader_parameter(&"fields", ft)
		mat.set_shader_parameter(&"air", tex(id, "air.png"))
		mat.set_shader_parameter(&"fscale", _fscale)
		mat.set_shader_parameter(&"ascale", asc)
		mats[m] = mat
	# the room's own picture replaces the package's
	(under.get_child(0) as ColorRect).material = mats[Mode.ROOM]
	bed = ShipRoomThalpyrBed.new(self)
	crew = ShipRoomThalpyrCrew.new(self)
	fx = ShipRoomThalpyrFx.new(self)
	_add_layer(under, func(ci: CanvasItem) -> void: bed.paint(ci, t, crew), mats[Mode.BACK])
	_add_layer(under, func(ci: CanvasItem) -> void: fx.paint(ci, t), null)
	_screen(under, Mode.AIR)
	_add_layer(under, func(ci: CanvasItem) -> void: fx.paint_dust(ci, t), null)
	_add_layer(above, func(ci: CanvasItem) -> void: crew.paint_front(ci, t, m_at), mats[Mode.FRONT])
	_add_layer(above, func(ci: CanvasItem) -> void: fx.paint_motes(ci, t, true), null)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add_layer(above, func(ci: CanvasItem) -> void: crew.paint_beam_light(ci, t), add)
	_screen(above, Mode.BLOOM)
	_light()


func _add_layer(parent: Control, p: Callable, mat: Material) -> void:
	var l := Layer.new(p, mat)
	parent.add_child(l)
	_layers.append(l)


## A full-frame pass reading what is drawn under it (a fresh copy of the screen first).
func _screen(parent: Control, m: Mode) -> void:
	var bb := BackBufferCopy.new()
	bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	parent.add_child(bb)
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Vector2(W, H)
	r.material = mats[m]
	parent.add_child(r)


## The material a thing drawn in the room uses: BACK into the albedo, FRONT over the hulls.
func material_for(m: Mode) -> ShaderMaterial:
	return mats[m]


func _tick(dt: float) -> void:
	_light()
	_bounce()
	fx.step(t, dt)
	crew.step(t, dt)
	for l in _layers:
		l.queue_redraw()


## The work burning at room time `at` (`RoomAtmos`): the welder's arc on his lift and the fettler's grinder,
## each on its own 10 s beat (`ShipRoomThalpyrCrew.weld_state`, `grind_on`).
func atmos_work(at: float) -> Array[Array]:
	var out: Array[Array] = []
	var tl := fposmod(at, C.LOOP)
	var ws := ShipRoomThalpyrCrew.weld_state(tl)
	if ws[1] == 1 and crew != null:
		out.append([Vector2(crew.weld_tip(ws[0])), 0, float(crew.weld_feet())])
	if ShipRoomThalpyrCrew.grind_on(tl) and crew != null:
		out.append([Vector2(crew.grind_tip(tl)), 1, float(ShipRoomThalpyrCrew.LANE)])
	return out


## Each bay's quench (`ShipRoomThalpyrCycle.QUENCH`): a burst of steam off the mould as the hot plate goes in.
## Why: docs/why/RoomAtmos.md#steam
func atmos_steam(at: float) -> Array[Array]:
	var out: Array[Array] = []
	var tl := fposmod(at, C.LOOP)
	for j in 6:
		var u := C.u_of(j, tl)
		if u >= C.QUENCH.x and u < C.QUENCH.x + 1.4:
			var k := 1.0 - (u - C.QUENCH.x) / 1.4
			out.append([Vector2(C.TAPS[j], C.MY0 - 1), 6.0 + 8.0 * k, 0.6 + 0.4 * k, 14.0, 1.5 * C.SIDE[j], 0.0, 3.0])
	return out


## The crew on their feet: the lamp tech, the two carriers on the deck, the handlers at the bed.
func atmos_walkers(at: float) -> Array[Vector4]:
	var out: Array[Vector4] = []
	if crew == null:
		return out
	var tl := fposmod(at, C.LOOP)
	var plans := [["look_rigger", ShipRoomThalpyrCrew.LAMP_TECH, 336.0], ["look_loader", ShipRoomThalpyrCrew.CARRY1, 392.0],
		["look_loader", ShipRoomThalpyrCrew.CARRY2, 392.0]]
	for p: Array in plans:
		var a := crew.walker_at(p[0], p[1], tl)
		var b := crew.walker_at(p[0], p[1], fposmod(tl - 0.2, C.LOOP))
		if a != null:
			out.append(Vector4(a.x, float(p[2]), (a.x - b.x) * 5.0 if b != null else 0.0, 1.0))
	for j in 6:
		var h := ShipRoomThalpyrCrew.handling(j, C.u_of(j, tl))
		var h0 := ShipRoomThalpyrCrew.handling(j, C.u_of(j, fposmod(tl - 0.2, C.LOOP)))
		for k in h.handlers.size():
			var x0 := h0.handlers[k].x if k < h0.handlers.size() else h.handlers[k].x
			out.append(Vector4(h.handlers[k].x, C.FLOOR, (h.handlers[k].x - x0) * 5.0, 0.0))
	return out


# ------------------------------------------------------------------ this frame's light (show18.frame)
func _pool(c: Vector4, b: Vector4, col: Color, steady: float, breath: float = 1.0, no_ring: bool = false) -> void:
	if steady <= 0.001 or _pools.size() >= MAX_POOLS:
		return
	_pools.append(PackedFloat32Array([c.x, c.y, c.z, c.w, b.x, b.y, b.z, b.w,
		col.r * steady, col.g * steady, col.b * steady, steady, breath, 1.0 if no_ring else 0.0]))


func hull_light(x: float, y: float, r: float, col: Color, s: float) -> void:
	if _hull_lights.size() < MAX_HULL_LIGHTS:
		_hull_lights.append(PackedFloat32Array([x, y, r, col.r * s, col.g * s, col.b * s]))


func _light() -> void:
	_pools.clear()
	_banded = false
	_hull_lights.clear()
	var fk := PackedFloat32Array()
	var lip := PackedFloat32Array()
	var efl := PackedFloat32Array()
	var pb := PackedFloat32Array()
	var roar := C.roar_k(t)
	var pk_max := 0.0
	for i in 6:
		var k := C.fire_k(i, t)
		var fl := C.pour_flare(i, t)
		fk.append(k)
		lip.append(maxf(fl, roar) if i == 1 else fl)
		efl.append(maxf(fl, 1.5 * roar) if i == 1 else fl)
		hull_light(C.TAPS[i], 120, 300, FIRE, 0.30 * 0.55 * k)
		var u := C.u_of(i, t)
		var pk := C.pour_k(u)
		pk_max = maxf(pk_max, pk)
		_pour_w[i] = 0.7 * pk
		pb.append(0.9 + 0.2 * C.hash1([i, int(t * 10.0)]))
		_bay_light(i, u, pk, pb[i])
	if _pour_w != _pw_last:
		_pw_tag += 1
		_pw_last = _pour_w.duplicate()
	var op := 0.85 * roar
	var tl := fposmod(t, C.LOOP)
	if tl >= 6.0 and tl < 13.6:
		var ph := fposmod(t * 1.2, 1.0)
		var lvl: float = [0.4, 0.65, 1.0][mini(2, int(maxf(0.0, cos(TAU * ph)) * 3.0))]
		var sx := C.TAPS[1] - 2 + 1 + int(roundf(40.0 * sin(TAU * ph)))
		_pool(Vector4(sx, 64, 18, 22), Vector4(0.35, 0, 0, 0), Color(1.0, 0.62, 0.15), 0.55 * lvl)
	var door_k := 0
	var door_b := 1.0
	if op > 0.0:
		door_b = [0.93, 0.97, 1.0][int(C.hash1([5, int(t * 8.0)]) * 3.0)]
		_pool(Vector4(C.TAPS[1], 100, 190, 130), Vector4(0.3, 0, 0, 0), WHITE_HEAT, 1.35 * op, door_b, true)
		door_k = clampi(int(roundf(op * 6.0)), 1, 5)
		hull_light(C.TAPS[1], 120, 560, WHITE_HEAT, op * door_b)
	var dxp := int(roundf(tl / C.LOOP * (W + 120) - 60))
	_pool(Vector4(dxp, 66, 12, 18), Vector4(0.4, 0, 0, 0), Color(0.8, 0.9, 1.0), 0.35)
	var tired := fposmod(t, 7.3)
	# show21's hot air: over a pouring bed, and over every furnace's top, in atmos.shimmer's order
	var shim := PackedVector4Array()
	for j in 6:
		var tx := C.TAPS[j]
		if C.pouring(C.u_of(j, tl)):
			shim.append(Vector4(tx - 10, tx + 11, 140, 158))
		shim.append(Vector4(tx - 18, tx + 19, 64, 74))
	var n_sh := shim.size()
	shim.resize(12)
	var cl := _crew_light()
	_lw = cl.duplicate()
	_lw[&"door_k"] = door_k
	_lw[&"door_w"] = op
	_dk = int(_lw.get(&"door_k", 0))
	_dw = float(_lw.get(&"door_w", 0.0))
	_ai = int(_lw.get(&"arc_i", -1))
	_aw = float(_lw.get(&"arc_w", 0.0))
	_gw = float(_lw.get(&"grind_w", 0.0))
	_ti = int(_lw.get(&"tech_i", -1))
	for m: ShaderMaterial in mats.values():
		m.set_shader_parameter(&"t_room", t)
		m.set_shader_parameter(&"lamp_k", lamp_k)
		m.set_shader_parameter(&"fk", fk)
		m.set_shader_parameter(&"flare", lip)
		m.set_shader_parameter(&"eflare", efl)
		m.set_shader_parameter(&"pour_w", _pour_w)
		m.set_shader_parameter(&"pour_b", pb)
		m.set_shader_parameter(&"door_k", door_k)
		m.set_shader_parameter(&"door_w", op)
		m.set_shader_parameter(&"door_b", door_b)
		m.set_shader_parameter(&"tired_b", 0.35 if tired < 0.12 or (tired > 3.1 and tired < 3.18) else 1.0)
		m.set_shader_parameter(&"brass", 0.45 + 0.5 * pk_max + 0.7 * op)
		m.set_shader_parameter(&"beam_op", op)
		m.set_shader_parameter(&"n_shim", n_sh)
		m.set_shader_parameter(&"shim", shim)
		m.set_shader_parameter(&"shim_tick", float(int(tl * 3.0)))
		for k: StringName in cl:
			m.set_shader_parameter(k, cl[k])
	_send_lists()


## A bay's moving light: its pour's wall glow and landing, its cooling mould, its jib, its stack.
func _bay_light(j: int, u: float, pk: float, gutter: float) -> void:
	var tx := float(C.TAPS[j])
	if pk > 0.0:
		_pool(Vector4(tx, 160, 46, 34), Vector4(0.3, 0, 0, 0), FIRE, 1.15 * pk, gutter, true)
		hull_light(tx, 172, 330, FIRE, 0.75 * pk * 1.15 * pk * gutter)
		var n := C.fill_of(u)
		var yl := C.IN1 - n + 1 if n > 0 else C.IN1
		_pool(Vector4(tx, yl, 16, 9), Vector4(0.4, 0, 0, 0), WHITE_HEAT, 0.6 * pk,
			0.75 + 0.5 * C.hash1([j, int(t * 12.0)]))
	if u < C.JIB.lift.x and u >= C.FALL:
		var hs := floorf(C.heat_of(u) * 6.0) / 6.0
		var col := WHITE_HEAT * hs + WARM * (1.0 - hs)
		_pool(Vector4(tx, 166, 30, 18), Vector4(0.35, 0, 0, 0), col, 0.5 * hs)
		_pool(Vector4(tx, FOOT_ROW + 4, 54, 12), Vector4(0.35, 0.6, FOOT_ROW, 400), WARM, 0.35 * hs)
		if hs > 0.5:
			hull_light(tx, 175, 220, WARM, 0.35 * hs * 0.35 * hs)
	if C.jib_moving(u):
		var js := C.jib_state(u)
		var jx := C.jib_tip_x(j, js.phi)
		var blink := 1.0 if fposmod(t * 2.0, 1.0) < 0.6 else 0.45
		_pool(Vector4(jx, C.ARM_Y + 6, 16, 14), Vector4(0.4, 0, 0, 0), Color(1.0, 0.7, 0.25), 0.4, blink)
		if js.carry:
			_pool(Vector4(jx, js.hy + 5, 18, 10), Vector4(0.4, 0, 0, 0), WARM, 0.9 * C.heat_of(u))
	if u >= C.JIB.lower.x and u < 29.0 and C.heat_of(u) > 0.08:
		_pool(Vector4(C.stack_x(j), 196, 20, 12), Vector4(0.4, 0, 0, 0), WARM, 0.4 * C.heat_of(u))


## The welder's arc, the fettler's grinder, the lamp tech's lamp and who walks through the light.
func _crew_light() -> Dictionary[StringName, Variant]:
	if crew == null:
		return {}
	return crew.light_state(t, self)


func _send_lists() -> void:
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var c := PackedVector4Array()
	var d := PackedVector4Array()
	for p in _pools:
		a.append(Vector4(p[0], p[1], p[2], p[3]))
		b.append(Vector4(p[4], p[5], p[6], p[7]))
		c.append(Vector4(p[8], p[9], p[10], p[11]))
		d.append(Vector4(p[12], p[13], 0, 0))
	var n := a.size()
	a.resize(MAX_POOLS)
	b.resize(MAX_POOLS)
	c.resize(MAX_POOLS)
	d.resize(MAX_POOLS)
	var hp := PackedVector4Array()
	var hc := PackedVector4Array()
	for h in _hull_lights:
		hp.append(Vector4(h[0], h[1], h[2], 0))
		hc.append(Vector4(h[3], h[4], h[5], 0))
	var nh := hp.size()
	hp.resize(MAX_HULL_LIGHTS)
	hc.resize(MAX_HULL_LIGHTS)
	for m: ShaderMaterial in mats.values():
		m.set_shader_parameter(&"n_pools", n)
		m.set_shader_parameter(&"pool_a", a)
		m.set_shader_parameter(&"pool_b", b)
		m.set_shader_parameter(&"pool_c", c)
		m.set_shader_parameter(&"pool_d", d)
		m.set_shader_parameter(&"n_hl", nh)
		m.set_shader_parameter(&"hl_pos", hp)
		m.set_shader_parameter(&"hl_col", hc)


# ------------------------------------------------------------------ the hulls' floor bounce
## Each hull's belly takes the floor's light under it (light_hulls: five cells under its canvas);
## each hull's box and bounce go to the shader by its columns, as a canvas item takes no instance uniforms.
func _bounce() -> void:
	var hulls: Dictionary = _sol.get("hulls", {})
	var box := PackedVector4Array([Vector4(-1, -1, 0, 1), Vector4(-1, -1, 0, 1), Vector4(-1, -1, 0, 1)])
	var bnc := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
	var i := 0
	_boxed.clear()
	for st: Variant in sets:
		var s := st as YardStandSet
		if s == null or s._view == null or i >= 3:
			continue
		var r := s.thing
		box[i] = Vector4(r.position.x - 12, r.end.x + 12, r.position.y, r.end.y - 1)
		_boxed.append(s)
		var hb: Array = hulls.get(HullData.weight_name(s.weight).to_lower(), [])
		if hb.size() >= 4:
			var ww := int(hb[2])
			var cx := int(hb[0]) + ww / 2
			var y := mini(H - 1, int(hb[1]) + int(hb[3]) + 18)
			var fl := Vector3.ZERO
			for dx: int in [-ww / 3, -ww / 6, 0, ww / 6, ww / 3]:
				fl += l3_at(cx + dx, y)
			fl /= 5.0
			bnc[i] = Vector4(fl.x, fl.y, fl.z, 0)
		i += 1
	var m := mats[Mode.HULL]
	m.set_shader_parameter(&"hull_box", box)
	m.set_shader_parameter(&"hull_bounce", bnc)
	_box_rest = box
	_box = box.duplicate()


func _placed() -> void:
	_bounce()


## A launched hull's rows rise with it (its columns stay its berth's). Why: docs/why/ShipRoom.md#the-grade-rises-with-the-hull
func _rows_moved(s: YardStandSet, off: Vector2) -> void:
	var i := _boxed.find(s)
	if i >= 0:
		_box = _box_rest.duplicate()
		_box[i] += Vector4(0.0, 0.0, off.y, off.y)
		mats[Mode.HULL].set_shader_parameter(&"hull_box", _box)


func hull_rows(s: YardStandSet) -> Vector2:
	var i := _boxed.find(s)
	return Vector2(_box[i].z, _box[i].w) if i >= 0 and i < _box.size() else Vector2(-1, -1)


## The fields read straight from their bytes: field k's value at a byte is the byte as get_pixel gives it (read off
## an RGBA8 image of every byte) times fscale[k], as get_pixel per channel read it. Why: docs/why/ShipRoomThalpyr.md#fx-cost
func _field_lut() -> void:
	if _fields == null:
		return
	# (fields.png imports as RGBA8; were it ever not, its bytes are read as RGBA8)
	if _fields.get_format() != Image.FORMAT_RGBA8:
		_fields.convert(Image.FORMAT_RGBA8)
	if _byte_val.is_empty():
		var b := PackedByteArray()
		for v in 256:
			b.append_array([v, v, v, v])
		var li := Image.create_from_data(256, 1, false, Image.FORMAT_RGBA8, b)
		_byte_val.resize(4 * 256)
		for v in 256:
			var px := li.get_pixel(v, 0)
			_byte_val[v] = px.r
			_byte_val[256 + v] = px.g
			_byte_val[512 + v] = px.b
			_byte_val[768 + v] = px.a
	_flut.resize(32 * 256)
	_fko.resize(32)
	_fw = _fields.get_width()
	for k in 32:
		_fko[k] = (k / 4) * 270 * _fw * 4 + k % 4
		var s := _fscale[k]
		var ch := (k % 4) * 256
		for v in 256:
			_flut[k * 256 + v] = _byte_val[ch + v] * s
	_fbytes = _fields.get_data()
	_l3c.resize(480 * 270)
	_l3c_tag.resize(480 * 270)
	_l3c_tag.fill(0)


## The light (l3, before stepping) at a frame pixel, as the shader sums it (no walkers' shadows).
## The fields read off their bytes (`_field_lut`), a cell's furnace terms kept while `_pour_w` holds, and the pools
## that cannot reach the cell skipped: the same sums in the same order.
func l3_at(x: int, y: int) -> Vector3:
	if _fields == null:
		return Vector3.ZERO
	var c := Vector2i(x / 2, y / 2)
	var cy := clampi(c.y, 0, 269)
	var cx := clampi(c.x, 0, 479)
	var o := (cy * _fw + cx) * 4
	var fb := _fbytes
	var lut := _flut
	var ko := _fko
	var cell := cy * 480 + cx
	var l3: Vector3
	if _l3c_tag[cell] == _pw_tag:
		l3 = _l3c[cell]
	else:
		l3 = Vector3(lut[fb[o]], lut[256 + fb[o + 1]], lut[512 + fb[o + 2]]) \
			+ lut[7424 + fb[o + ko[29]]] * Vector3(1.0, 0.78, 0.5)
		for i in 6:
			var v := lut[(4 + i) * 256 + fb[o + ko[4 + i]]] + (0.24 + _pour_w[i]) * lut[(10 + i) * 256 + fb[o + ko[10 + i]]]
			l3 += v * Vector3(FIRE.r, FIRE.g, FIRE.b)
		_l3c[cell] = l3
		_l3c_tag[cell] = _pw_tag
	if _dk > 0:
		l3 += lut[(16 + _dk) * 256 + fb[o + ko[16 + _dk]]] * _dw * Vector3(1.0, 0.93, 0.78)
	if _ai >= 0:
		l3 += lut[(22 + _ai) * 256 + fb[o + ko[22 + _ai]]] * _aw * Vector3(0.72, 0.85, 1.0)
	if _gw > 0.0:
		l3 += lut[25 * 256 + fb[o + ko[25]]] * 0.6 * Vector3(FIRE.r, FIRE.g, FIRE.b)
	if _ti >= 0:
		l3 += lut[(26 + _ti) * 256 + fb[o + ko[26 + _ti]]] * 0.5 * Vector3(1.0, 0.92, 0.75)
	var p := Vector2(c.x * 2.0 + 0.5, c.y * 2.0 + 0.5)
	if not _banded:
		_band_pools()
	for qi in _bands[clampi(c.x >> 5, 0, BANDS - 1)]:
		var q := _pools[qi]
		# a cell a radius or more off a pool's middle on either axis gets exactly 0 from it (`_sure`, written out)
		if (absf(p.x - q[0]) >= q[2] or absf(p.y - q[1]) >= q[3]) \
				and q[2] > 0.0 and q[3] > 0.0 and (q[1] < FOOT_ROW or q[4] > 0.0):
			continue
		l3 += _pool_at(p, q) * Vector3(q[8], q[9], q[10])
	return l3


## Which pools reach each band of 32 cells (64 columns; the end bands run on past the frame): left out only where
## every column in the band is a radius or more off the pool's middle, so `l3_at`'s own test would skip it there.
func _band_pools() -> void:
	_bands.resize(BANDS)
	for b in BANDS:
		var lo := -INF if b == 0 else 64.0 * b
		var hi := INF if b == BANDS - 1 else 64.0 * b + 64.0
		var ids := PackedInt32Array()
		for qi in _pools.size():
			var q := _pools[qi]
			if not _sure(q) or (q[0] - q[2] < hi and q[0] + q[2] > lo):
				ids.append(qi)
		_bands[b] = ids
	_banded = true


## Whether `_pool_at` gives exactly 0 a radius or more off the pool's middle on either axis: its radii (and a floor
## pool's falloff) above 0, so no division there makes an infinity or a NaN.
static func _sure(q: PackedFloat32Array) -> bool:
	return q[2] > 0.0 and q[3] > 0.0 and (q[1] < FOOT_ROW or q[4] > 0.0)


func _pool_at(p: Vector2, q: PackedFloat32Array) -> float:
	var f := 0.0
	if q[1] >= FOOT_ROW:
		var r := Vector2((p.x - q[0]) / q[2], (p.y - q[1]) / q[3]).length()
		f = clampf((1.0 - r) / q[4], 0.0, 1.0)
	else:
		var ux := clampf(absf(p.x - q[0]) / q[2], 0.0, 1.0)
		var uy := clampf(absf(p.y - q[1]) / q[3], 0.0, 1.0)
		f = pow(1.0 - ux * ux, 2.0) * pow(1.0 - uy * uy, 2.0)
	if q[5] > 0.0:
		f *= 1.0 - q[5] * clampf((p.y - (q[1] - q[3])) / (2.0 * q[3]), 0.0, 1.0)
	if q[7] > q[6] and (p.y < q[6] or p.y >= q[7]):
		f = 0.0
	return f


## The light multiplier m at a frame pixel on the CPU (no breath): the steam's and the spray's tint.
func m_at(x: int, y: int) -> Vector3:
	var l3 := l3_at(x, y)
	var l := maxf(l3.x, maxf(l3.y, l3.z))
	var q := floorf(l * 6.0 + 0.5) / 6.0
	var tq := minf(q, 1.0) if l >= 0.25 else l
	var ov := minf(q - 1.0, 0.35) if l >= 0.25 and q > 1.0 else 0.0
	var tr := l3 / maxf(l, 1e-6)
	var amb := Vector3(1.0, 0.84, 0.72) * 0.10
	var m := amb * (1.0 - tq) + (Vector3.ONE - 0.45 * (Vector3.ONE - tr)) * tq
	return m + ov * 0.3 * m
