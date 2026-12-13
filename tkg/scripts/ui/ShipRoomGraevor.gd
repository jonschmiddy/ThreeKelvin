class_name ShipRoomGraevor
extends ShipRoom

## Graevor's Parts depot (Jon, Nov 24: mix18 approved): the steel hall under its tubes, lit as
## its film was, with the film's life on the film's 30 s clock.
## Why: docs/why/ShipRoomGraevor.md#light

const SHADER := preload("res://shaders/ship_room_graevor.gdshader")
const LIGHT_TEX := 8
const DYN_TEX := 4
## The deck's row under the lift's welder, where his sparks die (the lift's feet).
const LIFT_FLOOR := 345.0
## The first row under the ceiling beam the depot's lamps and the banners hang from.
const BEAM_FOOT := 9

var _mats: Array[ShaderMaterial] = []
var _room_mat: ShaderMaterial
var _post_mat: ShaderMaterial
var _hull_mat: ShaderMaterial
var _life_mat: ShaderMaterial
var _light := ShipRoomGraevorLight.new()
var life: ShipRoomGraevorLife
var back: ShipRoomGraevorBack
var front: ShipRoomGraevorFront
var air: ShipRoomGraevorAir
var _shown := -1
var _sent: Dictionary[StringName, Variant] = {}


func hull_amb() -> float:
	return 0.6


func band_colour() -> Color:
	return Color8(14, 16, 22)


## The chains hang from the ceiling beam: its last row is 8. Why: docs/why/YardBanner.md#chains
func banner_top() -> int:
	return BEAM_FOOT


func _build() -> void:
	_room_mat = _graevor_mat(0)
	_post_mat = _graevor_mat(1)
	_hull_mat = _graevor_mat(2)
	_life_mat = _graevor_mat(3)
	(under.get_child(0) as CanvasItem).material = _room_mat
	life = ShipRoomGraevorLife.new(_life_mat)
	back = ShipRoomGraevorBack.new(life)
	back.screens = float(RoomAtmosDials.dials(id).get(&"screens", 0.0)) / 100.0 if RoomAtmosDials.on() else 0.0
	life.on(under)
	back.build_edits()
	air = ShipRoomGraevorAir.new(life)
	air.build_under(under)
	back.build()
	front = ShipRoomGraevorFront.new(life)
	life.on(above)
	front.build(air)
	air.build_post(above)
	_tick(0.0)


func _graevor_mat(m: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"mode", m)
	mat.set_shader_parameter(&"albedo", tex(id, "albedo.png"))
	mat.set_shader_parameter(&"emissive", tex(id, "emissive.png"))
	for i in LIGHT_TEX:
		mat.set_shader_parameter(StringName("lt%d" % i), tex(id, "light%d.png" % i))
	for i in DYN_TEX:
		mat.set_shader_parameter(StringName("dy%d" % i), tex(id, "dyn%d.png" % i))
	_mats.append(mat)
	return mat


func hull_material() -> Material:
	return _hull_mat


func thing_material() -> Material:
	return _post_mat


## The material a piece of the room's life is lit with (`ShipRoomGraevorLife`).
func life_material() -> Material:
	return _life_mat


func _placed() -> void:
	var posts: Array[Vector4] = []
	for st: Variant in sets:
		var s := st as YardStandSet
		if s == null:
			continue
		for x: int in s.post_x:
			posts.append(Vector4(x, s.post_top, s.post_w, s.feet - s.post_top))
	while posts.size() < 6:
		posts.append(Vector4(-9999, -9999, 0, 0))
	_uniform(&"posts", posts)
	for st: Variant in sets:
		_hull_rows(st as YardStandSet)
	if air != null:
		air.lifted(null, Vector2.ZERO, Vector2.ZERO)


## The film lit a hull's rows from its top to its foot with its guns on (hull_light's r0, r1), and its
## guns as part of it: the view and every gun drawn with its material get those rows.
func _hull_rows(s: YardStandSet) -> void:
	if s == null or s._view == null:
		return
	var at := Vector2i(s.position + s._view.position)
	var pics: Array = s.mounts.gun_pictures_canvas() if s.mounts != null else []
	var used := Rect2(s._view.canvas().get_used_rect())
	for p: Array in pics:
		var img: Image = p[1]
		if img != null:
			var r: Rect2 = p[0]
			var k := r.size / Vector2(img.get_size())
			var u := Rect2(img.get_used_rect())
			used = used.merge(Rect2(r.position + u.position * k, u.size * k))
	var rows := Vector2(at.y + floorf(used.position.y), at.y + ceilf(used.end.y) - 1)
	var band := berth_band(centre(s.weight))
	var li := Vector4(band.x, rows.x, rows.y, band.y)
	s._view.set_meta(&"rest_li", li)
	_set_li(s, li, false)


## The view and its guns get `li`; moving (`only_lit`), only those that had it, not a flame lit since.
func _set_li(s: YardStandSet, li: Vector4, only_lit: bool) -> void:
	var todo: Array[Node] = [s._view]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is CanvasItem and (not only_lit or (n as CanvasItem).get_instance_shader_parameter(&"li") != null):
			(n as CanvasItem).set_instance_shader_parameter(&"li", li)
		todo.append_array(n.get_children())


## Off its posts, the hull's row light (its top-lit rows, then the belly's shade) rises with it, and the finish's
## haze and sheen on its pixels are read where it stood: both stayed in the room and slid up the hull as lines
## (Jon, Dec 10). Why: docs/why/ShipRoom.md#the-grade-rises-with-the-hull
func _rows_moved(s: YardStandSet, off: Vector2) -> void:
	var v := s.view()
	var li: Variant = v.get_meta(&"rest_li", null)
	if li is Vector4:
		_set_li(s, (li as Vector4) + Vector4(0.0, off.y, off.y, 0.0), true)
	if not v.has_meta(&"lift_mask"):
		v.set_meta(&"lift_mask", ImageTexture.create_from_image(_lift_mask(s)))
	var m: ImageTexture = v.get_meta(&"lift_mask")
	air.lifted(m, (v.get_meta(&"lift_at") as Vector2) + off, off)


## The hull and its guns' pixels as one mask (alpha), its top left in the frame where it stands (meta `lift_at`).
func _lift_mask(s: YardStandSet) -> Image:
	var v := s.view()
	var body := v.canvas()
	# (where it stood: its ink's place, as `YardStandSet` placed it, whatever has moved since)
	var at := Vector2(s.thing.position - body.get_used_rect().position)
	var pics: Array = s.mounts.gun_pictures_canvas() if s.mounts != null else []
	var r := Rect2(Vector2.ZERO, Vector2(body.get_size()))
	for p: Array in pics:
		r = r.merge(p[0] as Rect2)
	var box := Rect2i(Vector2i(r.position.floor()), Vector2i(r.end.ceil()) - Vector2i(r.position.floor()))
	var m := Image.create(box.size.x, box.size.y, false, Image.FORMAT_RGBA8)
	var b := body.duplicate() as Image
	b.convert(Image.FORMAT_RGBA8)
	m.blend_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), -box.position)
	for p: Array in pics:
		var g := (p[1] as Image).duplicate() as Image if p[1] != null else null
		if g == null:
			continue
		g.convert(Image.FORMAT_RGBA8)
		var pr: Rect2 = p[0]
		if Vector2i(pr.size) != g.get_size() and pr.size.x >= 1.0 and pr.size.y >= 1.0:
			g.resize(int(pr.size.x), int(pr.size.y), Image.INTERPOLATE_NEAREST)
		m.blend_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), Vector2i(pr.position) - box.position)
	v.set_meta(&"lift_at", at + Vector2(box.position))
	return m


func hull_rows(s: YardStandSet) -> Vector2:
	var v := s.view()
	var li: Variant = v.get_instance_shader_parameter(&"li") if v != null else null
	return Vector2((li as Vector4).y, (li as Vector4).z) if li is Vector4 else Vector2(-1, -1)


## The band of columns the berth lamps' ship light (light7) covers round column `x`: the film baked one
## per berth, as wide as Graevor's hulls (`berth_bands`, read off light7 by art/tools/room_stands.py).
## Why: docs/why/ShipRoomGraevor.md#a-hull-takes-its-berths-light
func berth_band(x: int) -> Vector2i:
	var best := Vector2i(0, 0)
	var d := 1 << 20
	for v: Variant in stands().get("berth_bands", []):
		var b := Vector2i(int(v[0]), int(v[1]))
		var e := 0 if x >= b.x and x <= b.y else mini(absi(x - b.x), absi(x - b.y))
		if e < d:
			d = e
			best = b
	if d == 1 << 20:
		push_error("ship room graevor: no berth_bands in stands.json (run art/tools/room_stands.py)")
	return best


## A sheet's switch for the hull light (`ship_room_graevor.gdshader`'s `dbg`), 0 in play.
func hull_debug(k: int) -> void:
	_uniform(&"dbg", k)


func _uniform(n: StringName, v: Variant) -> void:
	# each set is a call into the renderer: only what changed since the last frame is sent
	if _sent.has(n) and _sent[n] == v:
		return
	_sent[n] = v
	for m in _mats:
		m.set_shader_parameter(n, v)


## The work burning at room time `at` (`RoomAtmos`): the lift's arc, the ladder welder at the light and the
## ladder grinder at the medium, each only while the film burns it (`weld_pose`, `weld_state`, `arc8`, `gfl`).
func atmos_work(at: float) -> Array[Array]:
	ShipRoomGraevorFilm.ensure()
	var out: Array[Array] = []
	var f := ShipRoomGraevorFilm.pyround(at * 30.0) % ShipRoomGraevorFilm.NF
	var t := float(f) / 30.0
	var fr: Dictionary = (ShipRoomGraevorFilm.D["frames"] as Array)[f]
	var wp := ShipRoomGraevorFilm.weld_pose(fposmod(t, 10.0))
	if wp.y == 1 and float(fr["arcA"]) > 0.0:
		out.append([Vector2(ShipRoomGraevorFilm.arc_tip(wp.x)), 0, LIFT_FLOOR])
	var w8: Array = ShipRoomGraevorFilm.K["weld8"]
	for i in w8.size():
		var sp: Dictionary = w8[i]
		if ShipRoomGraevorFilm.weld_state(sp, t).y < 0.5:
			continue
		var grind: bool = sp["kind"] == "grind"
		var on := float(fr["gfl"]) > 0.0 if grind else float((fr["arc8"] as Array)[i]) > 0.0
		if on:
			out.append([Vector2(float(sp["tip"][0]), float(sp["tip"][1])), 1 if grind else 0,
				float(ShipRoomGraevorFront.WFLOOR)])
	return out


## The crane's coolant line hisses when its hook checks (steam): a short burst off the bleed valve on the
## trolley's right side for 0.8 s. The film's crane only stops off the frame; on it, it brakes over the heavy.
## Why: docs/why/RoomAtmos.md#steam
func atmos_steam(at: float) -> Array[Array]:
	var f := ShipRoomGraevorFilm.pyround(at * 30.0) % ShipRoomGraevorFilm.NF
	for k in 24:
		var fs := posmod(f - k, ShipRoomGraevorFilm.NF)
		if fs in crane_stops():
			# the valve rides with the trolley
			var cr := ShipRoomGraevorFilm.crane(float(f) / 30.0)
			var K := ShipRoomGraevorFilm.K
			var valve := Vector2(cr.x + int(K["trolley_w"]) / 2 - 2, int(K["trolley_y"]) + int(K["trolley_h"]) - 6)
			return [[valve, 14.0, 0.7, 12.0, 3.0, 0.0, 2.0]]
	return []


static var _stops: Array[int] = []


## The film frames the crane's hook checks on: on the frame, its slowest moment (over 7 frames) within 20 frames
## either side, under 70 % of its run speed.
static func crane_stops() -> Array[int]:
	if _stops.is_empty():
		ShipRoomGraevorFilm.ensure()
		var xs: Array = ShipRoomGraevorFilm.D["crane"]["x"]
		var n := xs.size()
		var sp := PackedFloat32Array()
		for f in n:
			sp.append(absf(float(xs[posmod(f + 3, n)]) - float(xs[posmod(f - 3, n)])) / 6.0)
		for f in n:
			var x := float(xs[f])
			var low := sp[f] < 2.4
			for d in range(-20, 21):
				low = low and sp[f] <= sp[posmod(f + d, n)]
			if x > 20.0 and x < 940.0 and low:
				_stops.append(f)
		if _stops.is_empty():
			_stops.append(-1)
	return _stops


## The loading door the film opens (DOOR_AT), for the air's strobes and the light it spills (round 2).
func atmos_door(at: float) -> RoomAtmos.Door:
	var tC := ShipRoomGraevorFilm.win(fposmod(at, ShipRoomGraevorFilm.T), ShipRoomGraevorFilm.DOOR_AT)
	var r := Rect2i(ShipRoomGraevorBack.DX0, ShipRoomGraevorBack.DY0, ShipRoomGraevorBack.DX1 - ShipRoomGraevorBack.DX0 + 1,
		ShipRoomGraevorBack.DY1 - ShipRoomGraevorBack.DY0 + 1)
	return RoomAtmos.Door.new(r, ShipRoomGraevorFilm.opening(tC), tC > 0.6 and tC < 9.4)


## The crane's load (its shadow on the deck and the hulls' tops).
func atmos_crane(at: float) -> Rect2:
	var cr := ShipRoomGraevorFilm.crane(at)
	return Rect2(cr.lx, cr.ly, cr.lw, cr.lh)


## The crane checking hard over the heavy shakes the rafters above it.
func atmos_thumps(at: float) -> Array[Vector3]:
	var f := ShipRoomGraevorFilm.pyround(at * 30.0) % ShipRoomGraevorFilm.NF
	if f in crane_stops() and not (posmod(f - 1, ShipRoomGraevorFilm.NF) in crane_stops()):
		return [Vector3(ShipRoomGraevorFilm.crane(at).x, 4.0, 1.0)]
	return []


## The crew on the deck and the wall's walkway (`ShipRoomGraevorBack`'s walkers, the courier, the forklift).
func atmos_walkers(at: float) -> Array[Vector4]:
	var out: Array[Vector4] = []
	if back == null or front == null:
		return out
	var t := fposmod(at, 30.0)
	for wk: ShipRoomGraevorLife.Walker in back.walkers():
		_walker(out, wk, t, 0.0)
	_walker(out, front.courier(), t, 1.0)
	var fx := ShipRoomGraevorFilm.fork_x(t)
	if not is_nan(fx):
		# its rear wheels, where the dust comes off
		out.append(Vector4(fx + 14.0, ShipRoomGraevorFilm.FORK_LANE, 1120.0 / 26.0, 1.0))
	return out


static func _walker(out: Array[Vector4], wk: ShipRoomGraevorLife.Walker, t: float, front_k: float) -> void:
	var a := wk.at(t)
	var b := wk.at(t - 0.2)
	if a.is_empty() or a[4] <= 0.5:
		return
	out.append(Vector4(a[0], a[1], (a[0] - b[0]) * 5.0 if not b.is_empty() else 0.0, front_k))


## The film frame on show: the room's clock snapped to the film's 30 fps, wrapped at its 30 s.
func frame() -> int:
	return ShipRoomGraevorFilm.pyround(t * 30.0) % ShipRoomGraevorFilm.NF


func _tick(_dt: float) -> void:
	var f := frame()
	if f == _shown:
		return
	_shown = f
	_light.build(f)
	for n: StringName in _light.u:
		_uniform(n, _light.u[n])
	life.clear_all()
	back.draw(f, float(f) / 30.0, float(_light.u[&"lk"]))
	front.draw(f, float(f) / 30.0)
	air.draw(float(f) / 30.0, _light.u)
