class_name ShipRoomOrvaken
extends ShipRoom

## Orvaken's Hook line (Jon, Dec 1: the hangar mock): hall 403 lit by its wall lamps, roof lamps and a work
## lamp over the cut; six hung rejects stripped one part a stop onto belt 532; the cutters' lift, the
## shipyard's drones and the Graevor and Pyrath rooms' people. All on the mock's 30 fps frame clock.
## Why: docs/why/ShipRoomOrvaken.md#the-line

const SHADER := preload("res://shaders/ship_room_orvaken.gdshader")
const MAX_PTS := 24
const MAX_POOLS := 8
const MAX_FRONTS := 4
const MAX_SHADES := 10
const MASK_SHADER := preload("res://shaders/ship_room_orvaken_mask.gdshader")
## The rows the line's mask covers (the wall, with a row to spare).
const MASK_H := 208
## Where each cone starts: on a lamp you can see (Jon, Dec 3: "make sure that the lights... actually have a lamp or
## something physical"): the three caged lamps hung in the banners' gaps (`ShipRoomOrvakenLife.CAGED`, their
## bulbs) and the work lamp over the cut (its face).
const ROOF := [Vector2(62, 52), Vector2(318, 52), Vector2(540, 52), Vector2(764, 42)]
## Each cone's half-width where it leaves its lamp: the big pendant's glowing opening (orvaken/pendant_glow.png,
## rows 24-27: x -16 to +17 about its centre), the work lamp's face (12 px); the floods' beams start as wide as the
## small pendant's rim (flood_glow.png: -11 to +8).
const ROOF_RIM := [16.0, 16.0, 16.0, 6.0]
const BEAM_RIM := 9.0
## The roof lamps' cones (Jon, Dec 3: "the lighting isn't as good as the previous two rooms... what happened to the
## dramatic lighting and shadows?"): from each lamp (`ROOF`), CONE_W px wide per row down each side,
## CONE_K strong, fading out by CONE_REACH px; AMB_CUT off the baked ambient. Why: docs/why/ShipRoomOrvaken.md#drama
const CONE_W := 0.34
const CONE_K := 2.8
const CONE_REACH := 420.0
const AMB_CUT := 0.28
## Each cone's soft halo (its share of the cone's strength, out to this many cone widths): the light hull, between
## two lamps, still takes some.
const HALO := Vector2(0.28, 2.6)
const FALL_TOP := 0.2
## The hulls' own light (Jon, Dec 3: "the korvan/solari ships are evenly lit all over, but the probate's ships are
## unevenly lit and all three are white with light at some parts"): an even key (rgb, strength) graded HULL_GRADE
## darker by the belly, the cones only HULL_CONE on a hull and the moving lights HULL_MOVING, short of white.
const HULL_KEY := Vector4(1.0, 0.92, 0.78, 1.35)
const HULL_GRADE := 0.5
const HULL_CONE := 0.12
const HULL_MOVING := 0.5
const HULL_CAP := 1.3
## The floods' faint beams (Jon, Dec 3: "yes a beam is good"): from each flood's lens down toward the ship it
## lights, BEAM_W px wide per row each side, BEAM_K strong (the cones are CONE_K), fading out by each one's reach,
## which ends at its ship's top; the hall's and the crew's light only, never a hull's.
const BEAM_W := 0.22
const BEAM_K := 0.5
const BEAM_REACH := [175.0, 110.0, 115.0, 170.0]

var line: ShipRoomOrvakenLine
var life: ShipRoomOrvakenLife
var _room_mat: ShaderMaterial
var _lit_mat: ShaderMaterial
## The hulls' own material (mode 2): their even key light (`HULL_*`).
var _hull_mat: ShaderMaterial
var _mats: Array[ShaderMaterial] = []
var _layers: Array[Layer] = []
var _shown := -1
var _sent: Dictionary[StringName, Variant] = {}
var _mask_vp: SubViewport
## The hulls (with their guns) and posts as placed, alpha 1 where solid: the welders' floor-shadow mask.
var hull_mask: Image
## Every gun's box in frame pixels, as placed (the welders' lifts and the flashlight keep off them).
var gun_boxes: Array[Rect2i] = []


## A layer of the room's life: it paints itself with `paint` when the frame changes.
class Layer extends Control:
	var paint: Callable
	## What `paint` is a method of, held so a layer still in the tree never paints with a freed life.
	var _keep: Object

	func _init(p: Callable, mat: Material) -> void:
		paint = p
		_keep = p.get_object()
		material = mat
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(ShipRoom.W, ShipRoom.H)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		paint.call(self)


func hull_amb() -> float:
	return 0.55


## The floor runs on under the band (Jon, Dec 3: "the floors should continue all the way down"): it fades only
## part way, into a warm black, so its tiles and seams reach the frame's bottom.
func fall_top() -> float:
	return FALL_TOP


func band_colour() -> Color:
	return Color8(14, 11, 9)


func hull_material() -> Material:
	return _hull_mat


func thing_material() -> Material:
	return _lit_mat


## The four roof lamps over the line, as (x, reach), for a launch's smoke tops (`ShipLift.lamps`).
func ceiling_lamps() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for r: Vector2 in ROOF:
		out.append(Vector2(r.x, 40))
	return out


func _build() -> void:
	line = ShipRoomOrvakenLine.new()
	life = ShipRoomOrvakenLife.new(line)
	_room_mat = _orvaken_mat(0)
	_lit_mat = _orvaken_mat(1)
	_hull_mat = _orvaken_mat(2)
	(under.get_child(0) as CanvasItem).material = _room_mat
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_line_mask()
	_add_layer(under, life.paint_back, _lit_mat)
	_add_layer(under, life.paint_heat, null)
	_add_layer(above, life.paint_front, _lit_mat)
	_add_layer(above, life.paint_sparks, add)
	_add_layer(above, life.paint_air, null)
	_add_layer(above, life.paint_lamps, add)
	_tick(0.0)


func _orvaken_mat(m: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"mode", m)
	mat.set_shader_parameter(&"albedo", tex(id, "albedo.png"))
	for k: String in ["light_hi", "light_lo", "haze_hi", "haze_lo", "lamp0", "glass"]:
		mat.set_shader_parameter(StringName(k), tex(id, k + ".png"))
	# the light map's 16-bit scales, as bake.py wrote them
	var lt: Dictionary = line.meta.get("light", {})
	mat.set_shader_parameter(&"l_scale", float(lt.get("l_scale", 10000.0)))
	mat.set_shader_parameter(&"h_scale", float(lt.get("h_scale", 100.0)))
	var ca := PackedVector4Array()
	var cc := PackedVector4Array()
	for r: Vector2 in ROOF:
		ca.append(Vector4(r.x, r.y, CONE_W, CONE_K))
		cc.append(Vector4(ShipRoomOrvakenLife.ROOF_LAMP.r, ShipRoomOrvakenLife.ROOF_LAMP.g, ShipRoomOrvakenLife.ROOF_LAMP.b,
			CONE_REACH))
	var fl: Array = ShipRoomOrvakenLife.FLOODS
	for i in fl.size():
		ca.append(Vector4(float(fl[i]), ShipRoomOrvakenLife.FLOOD_Y + 5.5, BEAM_W, BEAM_K))
		cc.append(Vector4(ShipRoomOrvakenLife.ROOF_LAMP.r, ShipRoomOrvakenLife.ROOF_LAMP.g, ShipRoomOrvakenLife.ROOF_LAMP.b,
			float(BEAM_REACH[i])))
	ca.resize(8)
	cc.resize(8)
	var rims := PackedFloat32Array(ROOF_RIM)
	for i in fl.size():
		rims.append(BEAM_RIM)
	rims.resize(8)
	mat.set_shader_parameter(&"cone_r", rims)
	mat.set_shader_parameter(&"n_cone", ROOF.size())
	mat.set_shader_parameter(&"n_beam", fl.size())
	mat.set_shader_parameter(&"cone_a", ca)
	mat.set_shader_parameter(&"cone_c", cc)
	mat.set_shader_parameter(&"amb_cut", AMB_CUT)
	mat.set_shader_parameter(&"halo", HALO)
	mat.set_shader_parameter(&"hull_key", HULL_KEY)
	mat.set_shader_parameter(&"hull_grade", HULL_GRADE)
	mat.set_shader_parameter(&"hull_cone", HULL_CONE)
	mat.set_shader_parameter(&"hull_moving", HULL_MOVING)
	mat.set_shader_parameter(&"hull_cap", HULL_CAP)
	_mats.append(mat)
	return mat


## The hook line drawn again each frame, solid white, into a small viewport: the mask the roof lamps, the
## work lamp and the torch throw on the wall. Why: docs/why/ShipRoomOrvaken.md#cast-shadows
func _line_mask() -> void:
	_mask_vp = SubViewport.new()
	_mask_vp.size = Vector2i(W, MASK_H)
	_mask_vp.transparent_bg = true
	_mask_vp.disable_3d = true
	_mask_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var mm := ShaderMaterial.new()
	mm.shader = MASK_SHADER
	var l := Layer.new(life.paint_line, mm)
	_mask_vp.add_child(l)
	_layers.append(l)
	under.add_child(_mask_vp)
	for m in _mats:
		m.set_shader_parameter(&"line_mask", _mask_vp.get_texture())


func _add_layer(parent: Control, p: Callable, mat: Material) -> void:
	var l := Layer.new(p, mat)
	parent.add_child(l)
	_layers.append(l)


## The mock's frame on show: the room's clock on its 30 fps, never wrapped (the strip's loop is long).
func frame() -> int:
	return ShipRoomOrvakenLine.frame_of(t)


## The work burning at room time `at` (`RoomAtmos`): each lift's welder or grinder on its own beat
## (`ShipRoomOrvakenLift.welder_at`, the rule its picture, light, sparks and sound all read).
func atmos_work(at: float) -> Array[Array]:
	var out: Array[Array] = []
	for j in ShipRoomOrvakenLift.WSPOTS.size():
		var w := ShipRoomOrvakenLift.welder_at(j, at)
		if w.on:
			out.append([Vector2(w.tip), 1 if w.kind == &"grind" else 0, float(w.floor_y), w.k])
	return out


## The torch cuts burning at room time `at` (`RoomAtmos`: slag off each): the cut point of the part being torched
## and the row its slag lands on (the belt's top under the cut spot, else the deck at the wall's foot).
func atmos_cuts(at: float) -> Array[Array]:
	var out: Array[Array] = []
	if line == null:
		return out
	var t := float(ShipRoomOrvakenLine.frame_of(at)) / ShipRoomOrvakenLine.FPS
	var hooks := line.line_at(t)
	var belt: Dictionary = line.meta.get("belt", {})
	for i in hooks.size():
		var h := hooks[i]
		if h.cut >= 0:
			var c := line.cut_at(i, h.cut, h.x + h.sway)
			var on_belt := c.x >= int(belt.get("x0", 9999))
			out.append([Vector2(c), float(belt.get("top", 186)) if on_belt else float(WALL_FOOT + 1)])
	return out


## Smoke off each torch cut while it burns (Jon, Dec 5: "move it to the cutting").
## Why: docs/why/RoomAtmos.md#steam
func atmos_steam(at: float) -> Array[Array]:
	var out: Array[Array] = []
	for c: Array in atmos_cuts(at):
		out.append([c[0] as Vector2 + Vector2(0, -2), 6.0, 0.6, 11.0, 2.0, 1.0, 3.0])
	return out


## Drips from the roof into the room's own puddles on the open deck (`line.json`'s puddles, the far ones by the
## wall left dry).
func atmos_drips() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if life == null:
		return out
	for pd: Array in life.puddles:
		if float(pd[1]) > 300.0:
			out.append(Vector3(float(pd[0]) + 3.0, -8.0, float(pd[1])))
	return out


## The cutters' lift coming to rest on its next cut shakes the rafters over it (round 2: heavy things shake dust).
func atmos_thumps(at: float) -> Array[Vector3]:
	if line == null:
		return []
	var per := line.period
	var stop := ShipRoomOrvakenLine.GO + ShipRoomOrvakenLine.GLIDE
	var f := ShipRoomOrvakenLine.frame_of(at)
	if f != ShipRoomOrvakenLine.frame_of(floorf(at / per) * per + stop):
		return []
	var a := line.lift_at(at - ShipRoomOrvakenLine.GLIDE)
	var b := line.lift_at(at)
	if a == b:
		return []
	return [Vector3(b.x, 18.0, 1.0)]


## The carrier with his tub and the lamp tech, on the deck in front of the hulls.
func atmos_walkers(at: float) -> Array[Vector4]:
	var out: Array[Vector4] = []
	if life == null or life.crew_life == null:
		return out
	var c := ShipRoomOrvakenCrew.cart_at(at)
	if c.job != &"away":
		out.append(Vector4(c.at.x, c.at.y, c.dir.x * ShipRoomOrvakenCrew.CART_PUSH, 1.0))
	var legs := life.crew_life.lamp.legs()
	var r := ShipRoomOrvakenCrew.route(legs, 16.0, at)
	var r0 := ShipRoomOrvakenCrew.route(legs, 16.0, at - 0.2)
	out.append(Vector4(r.x, 376.0, (r.x - r0.x) * 5.0, 1.0))
	return out


func _tick(_dt: float) -> void:
	var f := frame()
	if f != _shown:
		_shown = f
		life.at(f)
		_uniform(&"tired", ShipRoomOrvakenLife.tired_k(f))
		_send_lights()
		for l in _layers:
			l.queue_redraw()
	_uniform(&"lamp_k", lamp_k)
	_send_pools()


func _send_lights() -> void:
	var c := PackedVector4Array()
	for col in life.light_cols:
		c.append(Vector4(col.r, col.g, col.b, 0.0))
	_list(&"n_pt", &"pt_a", &"pt_c", PackedVector4Array(life.lights), c, MAX_PTS)
	var fc := PackedVector4Array()
	for v in life.front_cols:
		fc.append(Vector4(v.x, v.y, v.z, 0.0))
	_list(&"n_front", &"front_a", &"front_c", PackedVector4Array(life.fronts), fc, MAX_FRONTS)
	var sc := PackedVector4Array()
	for col in life.shade_cols:
		sc.append(Vector4(col.r, col.g, col.b, col.a))
	_list(&"n_sh", &"sh_a", &"sh_c", PackedVector4Array(life.shades), sc, MAX_SHADES)
	var sp := PackedVector4Array(life.shade_ps)
	sp.resize(MAX_SHADES)
	_uniform(&"sh_p", sp)
	var sm := life.shade_ms.duplicate()
	sm.resize(MAX_SHADES)
	_uniform(&"sh_m", sm)


## A list of `n` (at, colour) pairs to the shader, padded to its array's size.
func _list(n_key: StringName, a_key: StringName, c_key: StringName, a: PackedVector4Array, c: PackedVector4Array,
		most: int) -> void:
	var n := mini(a.size(), most)
	a.resize(most)
	c.resize(most)
	_uniform(n_key, n)
	_uniform(a_key, a)
	_uniform(c_key, c)


## The welders' floor pools, and a launch's light (`extra`: [x, y, rx, ry, k, Color, ...] each) as pools.
func _send_pools() -> void:
	var a := PackedVector4Array(life.pools)
	var c := PackedVector4Array()
	for col in life.pool_cols:
		c.append(Vector4(col.r, col.g, col.b, col.a))
	for e: Variant in extra:
		var l := e as Array
		if l == null or l.size() < 6 or a.size() >= MAX_POOLS:
			continue
		var col := l[5] as Color
		a.append(Vector4(float(l[0]), float(l[1]), maxf(1.0, float(l[2])), maxf(1.0, float(l[3]))))
		c.append(Vector4(col.r, col.g, col.b, float(l[4])))
	_list(&"n_pool", &"pool_a", &"pool_c", a, c, MAX_POOLS)


## The hulls are placed: the shade under each ship, the welders' mask of hulls and posts, and the post screen
## and clipboard on the game's own posts.
func _placed() -> void:
	var key := sets_key(sets)
	var p: Placed = _kept_placed.get(key) if key != "" else null
	if p == null:
		p = _bake_placed(sets)
		if key != "":
			if _kept_placed.size() >= 24:
				_kept_placed.clear()
			_kept_placed[key] = p
	for st: Variant in sets:
		var s := st as YardStandSet
		if s == null or s.post_x.size() < 2:
			continue
		if s.weight == HullData.Weight.LIGHT:
			life.screen_at = Vector2i(s.post_x[0] + 5, 318)
			life.crew_life.screen_dx = life.screen_at.x - 108
		elif s.weight == HullData.Weight.HEAVY:
			life.clip_at = Vector2i(s.post_x[0] + 24, 300)
	gun_boxes = p.guns
	# each belly worker's lift raised so his tool meets the belly as the hulls stand
	ShipRoomOrvakenLift.place(p.mask)
	if p.light.y > p.light.x:
		life.crew_life.lamp.place(p.mask, p.light.x, p.light.y, p.posts, life.screen_at.x)
	_shadows.texture = p.shadows
	hull_mask = p.mask
	for m in _mats:
		m.set_shader_parameter(&"hull_mask", p.mask_tex)
	_shown = -1


## What the hulls standing make of the hall: the posts' and bellies' shadows, the hull mask with their guns, the
## guns' boxes, the posts, and the light hull's columns (`light`, empty when none). Kept by the stood sets, as a
## grade chip stood the same three again (Jon, Dec 10). Why: docs/why/ShipRoom.md#stood-once
class Placed:
	var shadows: Texture2D
	var mask: Image
	var mask_tex: Texture2D
	var guns: Array[Rect2i] = []
	var posts: Array[Rect2i] = []
	var light := Vector2i.ZERO


static var _kept_placed: Dictionary[String, Placed] = {}


func _warm(s: Array, key: String) -> void:
	if not _kept_placed.has(key):
		if _kept_placed.size() >= 24:
			_kept_placed.clear()
		_kept_placed[key] = _bake_placed(s)


func _bake_placed(stood: Array) -> Placed:
	var p := Placed.new()
	var img := contact_shadows(stood)
	var mask := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for st: Variant in stood:
		var s := st as YardStandSet
		if s == null or s.post_x.size() < 2:
			continue
		var half := s.post_w / 2.0
		var c0 := s.post_x[0] + half
		var c1 := s.post_x[1] + half
		ShipRoomOrvakenLife.ao_ellipse(img, (c0 + c1) / 2.0, s.feet - 8, (c1 - c0) / 2.0 + 34.0, 14.0, 0.42)
		for px in s.post_x:
			p.posts.append(Rect2i(px, s.post_top, s.post_w, s.feet - s.post_top))
			mask.fill_rect(p.posts[p.posts.size() - 1], Color.WHITE)
		if s._view != null:
			var at := Vector2i(s.position + s._view.position)
			var body := s._view.canvas()
			if body != null:
				var b := body.duplicate() as Image
				b.convert(Image.FORMAT_RGBA8)
				mask.blend_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), at)
				if s.weight == HullData.Weight.LIGHT:
					p.light = Vector2i(at.x, at.x + b.get_width())
			p.guns.append_array(_guns(s, at, mask))
	p.shadows = ImageTexture.create_from_image(img)
	p.mask = mask
	p.mask_tex = ImageTexture.create_from_image(mask)
	return p


## A set's guns into the hull mask, and their boxes in frame pixels (the flashlight's beam keeps off them).
func _guns(s: YardStandSet, at: Vector2i, mask: Image) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	if s.mounts == null:
		return out
	for p: Array in s.mounts.gun_pictures_canvas():
		var r: Rect2 = p[0]
		var g := p[1] as Image
		if g == null or r.size.x < 1.0 or r.size.y < 1.0:
			continue
		g = g.duplicate() as Image
		g.decompress()
		g.convert(Image.FORMAT_RGBA8)
		g.resize(int(r.size.x), int(r.size.y), Image.INTERPOLATE_NEAREST)
		var pos := at + Vector2i(r.position)
		mask.blend_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), pos)
		out.append(Rect2i(pos, g.get_size()))
	return out


func _uniform(n: StringName, v: Variant) -> void:
	# each set is a call into the renderer: only what changed since the last frame is sent
	if _sent.has(n) and _sent[n] == v:
		return
	_sent[n] = v
	for m in _mats:
		m.set_shader_parameter(n, v)
