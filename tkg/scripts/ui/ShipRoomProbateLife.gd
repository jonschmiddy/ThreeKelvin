class_name ShipRoomProbateLife
extends RefCounted

## What the Hook line's room draws each frame, in the mock's order (brief.js sceneP): the rail and the hung
## hulls, the drones, the cutters' lift, the belt and its parts behind the hulls; the floor
## crew in front of them; then, unlit, the cut edges' heat, the sparks, the scale puffs and the dust.
## Why: docs/why/ShipRoomProbate.md#the-line

const W := 960
const H := 540
const YARD := "res://art/sprites/station/yard/"
const DIR := ShipRoomProbateLine.DIR
const SLING := Color8(0x46, 0x52, 0x4c)
const LUG := Color8(0x3b, 0x3f, 0x3a)
const LANCE := Color8(0x2a, 0x26, 0x20)
const ARM := Color8(0x1c, 0x1c, 0x20)
const SHADOW := Color(0, 0, 0, 0.35)
const CRATE := [Color8(0x2a, 0x2e, 0x33), Color8(0x4a, 0x36, 0x22), Color8(0x8a, 0x6a, 0x44)]
const CABLE := Color8(0x16, 0x14, 0x12)
const CABLE_HI := Color8(0x2e, 0x2a, 0x24)
const TAPE := Color8(0x9a, 0x9a, 0x8a)
const SCREEN := [Color8(0x12, 0x13, 0x10), Color8(0x2a, 0x2c, 0x28)]
const CLIP := [Color8(0xc8, 0xbc, 0x98), Color8(0x8a, 0x80, 0x68), Color8(0x6a, 0x60, 0x50)]
const SPARK_HOT := Color8(0xff, 0xf2, 0xc0)
const SPARK := Color8(0xff, 0x9a, 0x40)
const PUFF := Color8(150, 140, 120)
const MOTE := Color8(255, 230, 180)
const LAMP_CORD := Color8(0x0b, 0x0d, 0x0d)
const LAMP_SHADE := Color8(0x1d, 0x24, 0x21)
const LAMP_GLOW := Color8(0xff, 0xf0, 0xc8)
const ROOF_GLOW := Color8(0xc8, 0x96, 0x50)
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## The work lamp over the cut spot, and the light the hot cut edges and the torch throw (the mock's numbers).
const WORK_X := 764
## The room's own lamps (Jon, Dec 3: "the lights currently come from nothing"), hung in the banners' gaps so none
## covers a banner, a hull or anything clickable: three caged industrial lamps on cords from the roof, the
## cones' sources with the work lamp; and a row of small floods under the rail, aimed down at the ships, the
## hulls' even key light. Why: docs/why/ShipRoomProbate.md#drama
const CAGED := [62, 318, 540]
const FLOODS := [206, 428, 652, 903]
const CAGE := Color8(0x3a, 0x38, 0x32)
const FLOOD_Y := 42
## The flood fixture's art hook (Jon, Dec 3: the floods to be made in PixelLab): a sprite at FLOOD_ART % x, or the
## shared FLOOD_ART_ALL, drawn with its bottom-centre pixel (floor(w / 2), h - 1) on the flood's lens centre
## (x, FLOOD_Y + 5), where its beam starts; with neither, the fixture is drawn in code.
const FLOOD_ART := "flood_%d.png"
const FLOOD_ART_ALL := "flood.png"
var flood_tex: Dictionary[int, Texture2D] = {}
const TORCH := Color(1.3, 0.75, 0.4)
const TORCH_HAZE := Vector3(255, 200, 120)
const GLOW := Color(1.3, 0.6, 0.28)
const ROOF_LAMP := Color(1.0, 0.9, 0.72)
const WORK_LAMP := Color(1.25, 1.0, 0.72)
## The floor carries nothing loose (Jon, Dec 2: pick A, as Korvan's and Solari's floors: clean plate, and only
## things in use on it). Why: docs/why/ShipRoomProbate.md#floor

var line: ShipRoomProbateLine
var tex: Dictionary[StringName, Texture2D] = {}
var crew: Dictionary = {}
var drones: Array = []
var roof: Array = []
var lift_meta: Dictionary = {}
## This frame (`at`).
var f := 0
var t := 0.0
var hooks: Array[ShipRoomProbateLine.HookAt] = []
var parts: Array[ShipRoomProbateLine.PartAt] = []
var lift := Vector2i.ZERO
var deck := 0
var cut_now := Vector2i(-1, -1)
## The moving lights this frame: each (x, y, radius, intensity) and its colour; pools ((x, y, rx, ry) and
## colour with intensity); front haze ((x, y, radius, intensity), colour 0-255); and the lights that throw a
## mask (`add_shade`).
var lights: Array[Vector4] = []
var light_cols: Array[Color] = []
var pools: Array[Vector4] = []
var pool_cols: Array[Color] = []
var fronts: Array[Vector4] = []
var front_cols: Array[Vector3] = []
var shades: Array[Vector4] = []
var shade_cols: Array[Color] = []
var shade_ps: Array[Vector4] = []
var shade_ms: PackedInt32Array = PackedInt32Array()
var puddles: Array = []
var crew_life: ShipRoomProbateCrew
## The post screen and the clipboard, on the game's own light and heavy posts (`placed`).
var screen_at := Vector2i(108, 318)
var clip_at := Vector2i(395, 300)


func _init(l: ShipRoomProbateLine) -> void:
	line = l
	for k: String in ["rail", "trolley", "hook", "lift", "belt", "belt_surface", "belt_grime"]:
		tex[StringName(k)] = load(DIR + k + ".png") as Texture2D if ResourceLoader.exists(DIR + k + ".png") else null
	var y: Variant = JSON.parse_string(FileAccess.get_file_as_string(YARD + "yard.json"))
	var art: Dictionary = (y as Dictionary).get("art", {}) if y is Dictionary else {}
	crew = art.get("crew", {})
	for look: String in ["t_loader", "t_rigger", "t_suit", "look_loader", "look_rigger"]:
		tex[StringName(look)] = load(YARD + str(crew[look].picture)) as Texture2D
	# the lamp tech with his hanging hand painted out, his arm drawn raised (Solari's tech_raised)
	tex[&"tech_raised"] = ShipRoomSolariCrew.cool_strip(tex[&"look_rigger"], false)
	tex[&"klift"] = ShipRoomProbateLift.picture()
	crew["tech_raised"] = crew["look_rigger"]
	tex[&"carrier_push"] = push_strip(tex[&"look_loader"], int(crew["look_loader"].frame_w))
	crew["carrier_push"] = crew["look_loader"]
	var life: Dictionary = art.get("life", {})
	for k in 3:
		var dm: Dictionary = life.get("drone_%d" % (k + 1), {})
		tex[StringName("drone_%d" % (k + 1))] = load(YARD + str(dm.get("picture", "life_drone_%d.png" % (k + 1)))) as Texture2D
	drones = line.meta.get("ydrones", [])
	roof = CAGED.duplicate()
	for x: int in FLOODS:
		for path: String in [DIR + FLOOD_ART % x, DIR + FLOOD_ART_ALL]:
			if ResourceLoader.exists(path):
				flood_tex[x] = load(path) as Texture2D
				break
	lift_meta = line.meta.get("lift", {})
	puddles = line.meta.get("puddles", [])
	crew_life = ShipRoomProbateCrew.new(self)
	for dm: Dictionary in drones:
		var m: Dictionary = life.get("drone_%d" % int(dm.k), {})
		dm["cx"] = float(m.get("cx", 9.5))
		dm["foot"] = float(m.get("foot", 14))


# ------------------------------------------------------------------ this frame
## Work out frame `fr`: where every hook, part, the lift and the crew are, and the moving lights.
func at(fr: int) -> void:
	f = fr
	t = float(fr) / ShipRoomProbateLine.FPS
	hooks = line.line_at(t)
	parts = line.parts_at(fr)
	lift = line.lift_at(t)
	deck = lift.y
	for arr: Array in [lights, light_cols, pools, pool_cols, fronts, front_cols, shades, shade_cols, shade_ps]:
		arr.clear()
	shade_ms = PackedInt32Array()
	cut_now = Vector2i(-1, -1)
	for i in hooks.size():
		var h := hooks[i]
		if h.cut >= 0:
			cut_now = line.cut_at(i, h.cut, h.x + h.sway)
	_steady_shades()
	if cut_now.x >= 0:
		var fl := 0.6 + 0.4 * sin(t * 37.0) * sin(t * 23.0)
		add_light(cut_now.x, cut_now.y, 210.0, 1.9 * fl, TORCH)
		add_shade(Vector4(cut_now.x, cut_now.y, 170.0, 1.6 * fl), Color(TORCH, 1.0), Vector4(0.7, 9.0, 0.0, 206.0), 0)
		add_front(Vector4(cut_now.x, cut_now.y, 14.0, 1.6 * fl), TORCH_HAZE)
	crew_life.at(fr, t)
	for i in hooks.size():
		var h := hooks[i]
		var k := line.heat_k(h.age)
		var s := line.hooks[i].stages[h.removed]
		if s.heat != null and k > 0.0:
			var o := line.origin(i, h.x + h.sway)
			add_light(o.x + s.x0 + s.w / 2.0, o.y + s.y0 + s.h / 2.0, 26.0, 0.7 * k, GLOW)
	for q in parts:
		var p := line.hooks[q.i].parts[q.j]
		var k := line.heat_k(float(q.d) / ShipRoomProbateLine.FPS)
		if p.heat != null and k > 0.0 and _shown(q):
			add_light(q.x, q.y, 26.0, 0.7 * k, GLOW)


## The roof lamps and the work lamp throw the hung line on the wall below them, every frame.
func _steady_shades() -> void:
	for x: Variant in roof:
		add_shade(Vector4(float(x), 52.0, 160.0, 0.65), Color(ROOF_LAMP, 1.0), Vector4(0.72, 8.0, 0.0, 206.0), 0)
	add_shade(Vector4(WORK_X, 96.0, 150.0, 1.5), Color(WORK_LAMP, 1.0), Vector4(0.6, 5.0, 0.0, 206.0), 0)


## Is a part drawn this frame: on the frame, and not taken into the carrier's tub at the belt's end?
func _shown(q: ShipRoomProbateLine.PartAt) -> bool:
	var p := line.hooks[q.i].parts[q.j]
	return q.x - p.d / 2 < W and not _taken(q)


## A riding part past TAKE_X that got there while the carrier was loading went into his tub; any other rides on
## off the frame (Jon, Dec 3, 6A: "the carrier loads straight off the end of the belt").
func _taken(q: ShipRoomProbateLine.PartAt) -> bool:
	if not q.locked or q.x <= ShipRoomProbateCrew.TAKE_X:
		return false
	var p := line.hooks[q.i].parts[q.j]
	var at := line.free_frame(q.k) + p.frames.size() - 1 + (ShipRoomProbateCrew.TAKE_X - p.lock.x)
	return ShipRoomProbateCrew.cart_at(float(at) / ShipRoomProbateLine.FPS).job == &"load"


func add_light(x: float, y: float, r: float, k: float, c: Color) -> void:
	if lights.size() < ShipRoomProbate.MAX_PTS:
		lights.append(Vector4(x, y, r, k))
		light_cols.append(c)


func add_pool(at_: Vector4, c: Color) -> void:
	if pools.size() < ShipRoomProbate.MAX_POOLS:
		pools.append(at_)
		pool_cols.append(c)


func add_front(at_: Vector4, c: Vector3) -> void:
	if fronts.size() < ShipRoomProbate.MAX_FRONTS:
		fronts.append(at_)
		front_cols.append(c)


## A light that throws mask `m` (0 the hook line, 1 the hulls and posts): (x, y, radius, intensity), its colour
## with its strength k in alpha, and (q, soft, first row, last row) (api.shade).
func add_shade(at_: Vector4, c: Color, qs: Vector4, m: int) -> void:
	if shades.size() < ShipRoomProbate.MAX_SHADES:
		shades.append(at_)
		shade_cols.append(c)
		shade_ps.append(qs)
		shade_ms.append(m)


## How often the tired lamp dips, in frames (Jon, Dec 3, 7B: about every 20 s; the mock's was 201, 6.7 s).
const TIRED_EVERY := 601


## The tired wall lamp's beat this frame: 0.45 for two frames, 0.8, then 0.6 on the sixth, every TIRED_EVERY.
static func tired_k(fr: int) -> float:
	var q := posmod(fr, TIRED_EVERY)
	if q < 2:
		return 0.45
	if q == 2:
		return 0.8
	if q == 5:
		return 0.6
	return 1.0


# ------------------------------------------------------------------ behind the hulls
func paint_back(ci: CanvasItem) -> void:
	paint_line(ci)
	_drones(ci)
	_cable(ci)
	_lift(ci)
	_belt(ci)
	for q in parts:
		_part(ci, q)
	if tex[&"belt_grime"] != null:
		ci.draw_texture(tex[&"belt_grime"], Vector2.ZERO)


## The hook line alone: the rail, each hook's trolley, block, slings, hull and lugs. Also drawn as the mask
## the lamps and the torch throw on the wall (ShipRoomProbate's line viewport).
func paint_line(ci: CanvasItem) -> void:
	_rail(ci)
	for i in hooks.size():
		_hook(ci, i, hooks[i])


func _rail(ci: CanvasItem) -> void:
	var rt: Texture2D = tex[&"rail"]
	var rw := int(line.meta.rail.w)
	var x := 0
	while x < W:
		ci.draw_texture(rt, Vector2(x, line.rail_top))
		x += rw


## A hook: its trolley and block, the two slings to lugs on what is left of the hull, the hull, the lugs.
func _hook(ci: CanvasItem, i: int, h: ShipRoomProbateLine.HookAt) -> void:
	var rb := line.rail_top + int(line.meta.rail.h)
	var tw := int(line.meta.trolley.w)
	var th := int(line.meta.trolley.h)
	var kw := int(line.meta.hook.w)
	var sly := rb + th + int(line.meta.hook.h)
	var wx := h.x + h.sway
	var o := line.origin(i, wx)
	var s := line.hooks[i].stages[h.removed]
	var cx := o.x + s.x0 + s.cx
	var l1 := cx - s.hw
	var l2 := cx + s.hw
	var t1 := o.y + s.y0 + s.lug_l
	var t2 := o.y + s.y0 + s.lug_r
	ci.draw_texture(tex[&"trolley"], Vector2(ShipRoomProbateLine.jsround(h.x - tw / 2.0), rb))
	ci.draw_texture(tex[&"hook"], Vector2(ShipRoomProbateLine.jsround(h.x - kw / 2.0), rb + th))
	pixel_line(ci, Vector2i(h.x, sly), Vector2i(l1, t1 - 3), SLING)
	pixel_line(ci, Vector2i(h.x, sly), Vector2i(l2, t2 - 3), SLING)
	ci.draw_texture(s.tex, Vector2(o.x + s.x0, o.y + s.y0))
	ci.draw_rect(Rect2(l1 - 2, t1 - 4, 5, 5), LUG)
	ci.draw_rect(Rect2(l2 - 2, t2 - 4, 5, 5), LUG)


## A 1 px line, Bresenham, ends included.
static func pixel_line(ci: CanvasItem, a: Vector2i, b: Vector2i, c: Color) -> void:
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	var p := a
	for _n in 4096:
		ci.draw_rect(Rect2(p.x, p.y, 1, 1), c)
		if p == b:
			return
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			p.x += sx
		if e2 <= dx:
			err += dx
			p.y += sy


## The shipyard's drones across the back wall on the mock's schedule (YDRONES).
func _drones(ci: CanvasItem) -> void:
	for dm: Dictionary in drones:
		var v := float(dm.v)
		var period := 1020.0 / v + float(dm.gap)
		var u := fposmod(t + float(dm.off), period)
		var x := -30.0 + v * u if int(dm.dir) > 0 else 990.0 - v * u
		if x < -30.0 or x > 990.0:
			continue
		var y := int(dm.y) + int(floorf(sin(t * 3.0 + float(dm.seed)) + 0.5))
		if dm.crate:
			var cx := int(floorf(x + 0.5))
			var cy := y + 3
			ci.draw_rect(Rect2(cx, cy - 2, 1, 2), CRATE[0])
			ci.draw_rect(Rect2(cx - 2, cy, 5, 4), CRATE[1])
			ci.draw_rect(Rect2(cx - 1, cy + 1, 3, 2), CRATE[2])
		ci.draw_texture(tex[StringName("drone_%d" % int(dm.k))],
			Vector2(floorf(x - float(dm.cx) + 0.5), floorf(y - float(dm.foot) + 0.5)))


## The cutters' lift at the cut (Korvan's, `ShipRoomProbateLift.korvan`), the two cutters on its deck, and the lance.
func _lift(ci: CanvasItem) -> void:
	ShipRoomProbateLift.korvan(ci, tex[&"klift"], lift.x, deck, 205)
	walker(ci, &"t_suit", lift.x - 8, deck, 0, false)
	walker(ci, &"t_rigger", lift.x + 7, deck, 0, false)
	if cut_now.x >= 0:
		pixel_line(ci, Vector2i(lift.x + 10, deck - 8), cut_now, LANCE)


## The carrier pushing his tub (Jon, Dec 3: "swings his arms while he pushes the cart with his body", then "he's
## floating along as the cart is pushed"): each walk frame's legs under a standing frame's upper body (PUSH_BASE),
## its hanging forearm painted out and drawn reaching forward to the handle, both hands on it; the body leaned a
## pixel into the push and riding the stride (PUSH_BOB), the elbow bending on the passing frames (PUSH_ELBOW).
## The hand ends 18-19 px right of the frame's left, 21 over his feet: the handle's top (`ShipRoomProbateCrew`).
const PUSH_BASE := 0
const PUSH_HIP := 28
## Per walk frame: the upper body's drop (down on the contact frames 2 and 6, up on the passing frames 0 and 4)
## and the forearm's reach (a pixel shorter as the elbow bends on the passing frames, out as he drives).
const PUSH_BOB := [-1, 0, 1, 0, -1, 0, 1, 0]
const PUSH_ELBOW := [-1, 0, 0, 0, -1, 0, 0, 0]
const PUSH_SKIN := Color8(225, 177, 155)
const PUSH_SKIN_LO := Color8(200, 145, 125)
const FAR_HAND := Color8(170, 120, 100)
static func push_strip(src: Texture2D, fw: int) -> Texture2D:
	if src == null:
		return null
	var img := src.get_image()
	img.convert(Image.FORMAT_RGBA8)
	var out := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	var fh := img.get_height()
	for fr in img.get_width() / fw:
		var ox := fr * fw
		var dy: int = PUSH_BOB[fr % 8]
		var ex: int = PUSH_ELBOW[fr % 8]
		# the legs, a row above the hip so a raised body leaves no gap, the walk's swinging hands painted out
		for y in range(PUSH_HIP - 1, fh):
			for x in fw:
				out.set_pixel(ox + x, y, _unhand(img, ox, x, y, y < 32))
		# the standing body over them, its hanging forearm painted out, leaned and bobbing
		for y in PUSH_HIP:
			for x in fw:
				var c := _unhand(img, PUSH_BASE * fw, x, y, y >= 22)
				if c.a <= 0.0 or x + 1 >= fw or y + dy < 0:
					continue
				out.set_pixel(ox + x + 1, y + dy, c)
		# the forearm from the elbow out to the handle, and both hands on it
		var r := 23 + dy
		for x in range(12, 18 + ex):
			out.set_pixel(ox + x, r, PUSH_SKIN)
			out.set_pixel(ox + x, r + 1, PUSH_SKIN_LO)
		for y in range(r - 1, r + 2):
			out.set_pixel(ox + 18 + ex, y, PUSH_SKIN)
		out.set_pixel(ox + 19 + ex, r - 1, FAR_HAND)
		out.set_pixel(ox + 19 + ex, r, FAR_HAND)
	return ImageTexture.create_from_image(out)


## A frame's pixel with a hand or forearm (skin, when `clear`) replaced by the nearest non-skin pixel left of it.
static func _unhand(img: Image, ox: int, x: int, y: int, clear: bool) -> Color:
	var c := img.get_pixel(ox + x, y)
	if not clear or not _skin(c):
		return c
	for k in range(x - 1, -1, -1):
		var l := img.get_pixel(ox + k, y)
		if l.a > 0.0 and not _skin(l):
			return l
	return Color(0, 0, 0, 0)


static func _skin(c: Color) -> bool:
	return c.a > 0.0 and c.r > 0.7 and c.g > 0.43 and c.g < 0.75 and c.b < 0.63


## A walker of the Korvan and Solari rooms (yard.json's crew), its frame `fr` of 8, mirrored about x when left.
func walker(ci: CanvasItem, look: StringName, x: float, feet: int, fr: int, left: bool) -> void:
	var m: Dictionary = crew[String(look)]
	var fw := int(m.frame_w)
	var fh := int(m.frame_h)
	var src := Rect2(posmod(fr, 8) * fw, 0, fw, fh)
	var dl := ShipRoomProbateLine.jsround(x - fw / 2.0)
	if left:
		ci.draw_set_transform(Vector2(ShipRoomProbateLine.jsround(x) * 2, 0), 0.0, Vector2(-1, 1))
		ci.draw_texture_rect_region(tex[look], Rect2(dl, feet - fh, fw, fh), src)
		ci.draw_set_transform(Vector2.ZERO)
	else:
		ci.draw_texture_rect_region(tex[look], Rect2(dl, feet - fh, fw, fh), src)


## Belt 532 and its two extra bays, its top one slat pitch scrolled 1 px a frame, its shadow on the floor.
func _belt(ci: CanvasItem) -> void:
	var b := line.belt
	var x0 := int(b.x0) - int(b.bext)
	var bt: Texture2D = tex[&"belt"]
	ci.draw_texture(bt, Vector2(704 - int(b.bext), int(b.y0)))
	ci.draw_texture_rect_region(bt, Rect2(866, int(b.y0), W - 866, bt.get_height()), Rect2(866 - 704, 0, W - 866, bt.get_height()))
	_surface(ci, x0, int(b.s0), int(b.s1) - int(b.s0), 0, W - x0)
	ci.draw_rect(Rect2(x0, int(b.foot) - 1, W - x0, 3), SHADOW)


## The belt's slatted top over columns [x0 + from, x0 + to), shifted down `dip` rows.
func _surface(ci: CanvasItem, x0: int, s0: int, h: int, dip: int, to: int, from: int = 0) -> void:
	var slat := int(line.belt.slat)
	var o := posmod(f, slat)
	var st: Texture2D = tex[&"belt_surface"]
	# the strip starts a slat early and moves right; only [from, to) of the belt is drawn
	var sx := from - (o - slat)
	ci.draw_texture_rect_region(st, Rect2(x0 + from, s0 + dip, to - from, h), Rect2(sx, 0, to - from, h))


## A part falling or riding: the belt gives under it as it lands, then the part at its angle.
func _part(ci: CanvasItem, q: ShipRoomProbateLine.PartAt) -> void:
	var p := line.hooks[q.i].parts[q.j]
	var by := int(line.belt.top)
	if not _shown(q):
		return
	if p.impact >= 0 and q.age >= 0 and q.age <= 1:
		var dip := 2 if p.heft == 2 and q.age == 0 else 1
		var xl := ShipRoomProbateLine.jsround(q.x - p.wid[q.ai] / 2.0) - 2
		var wd := p.wid[q.ai] + 4
		if q.age == 0 or p.heft > 0:
			_dip(ci, xl, wd, by, dip)
	ci.draw_texture_rect_region(p.atlas, Rect2(q.x - p.d / 2, q.y - p.d / 2, p.d, p.d), Rect2(q.ai * p.d, 0, p.d, p.d))


## The mock copies the belt's top 14 rows down 1-2 px under a landing part: the belt and its top, again, lower.
func _dip(ci: CanvasItem, xl: int, wd: int, by: int, dip: int) -> void:
	var b := line.belt
	var x0 := int(b.x0) - int(b.bext)
	var a := maxi(xl, x0)
	var e := mini(xl + wd, W)
	if e <= a:
		return
	var bt: Texture2D = tex[&"belt"]
	var bx := 704 - int(b.bext)
	var src_y := by - 1 - int(b.y0)
	# the left copy runs to 892; the right copy covers it from 866 on, as the mock clips it
	var l1 := mini(e, 866)
	if l1 > a:
		ci.draw_texture_rect_region(bt, Rect2(a, by - 1 + dip, l1 - a, 14), Rect2(a - bx, src_y, l1 - a, 14))
	var r0 := maxi(a, 866)
	if e > r0:
		ci.draw_texture_rect_region(bt, Rect2(r0, by - 1 + dip, e - r0, 14), Rect2(r0 - 704, src_y, e - r0, 14))
	_surface(ci, x0, int(b.s0), int(b.s1) - int(b.s0), dip, e - x0, a - x0)


# ------------------------------------------------------------------ in front of the hulls (lit)
## The post screen and the clipboard on their posts, then the floor crew (`ShipRoomProbateCrew`).
func paint_front(ci: CanvasItem) -> void:
	var sa := screen_at
	ci.draw_rect(Rect2(sa.x, sa.y, 16, 11), SCREEN[0])
	ci.draw_rect(Rect2(sa.x + 1, sa.y + 1, 14, 9), SCREEN[1])
	var c := clip_at
	ci.draw_rect(Rect2(c.x, c.y, 7, 9), CLIP[0])
	ci.draw_rect(Rect2(c.x, c.y, 7, 1), CLIP[1])
	for y in range(c.y + 2, c.y + 8, 2):
		ci.draw_rect(Rect2(c.x + 1, y, 5, 1), CLIP[2])
	crew_life.paint(ci)


## Where the walking crew stand this frame, for the test: each [name, box in frame pixels, feet row].
## The welders work the bellies from their ladders, so they are not walkers.
func crew_boxes() -> Array[Array]:
	var c := crew_life
	var out: Array[Array] = []
	out.append(["carrier", _box(&"look_loader", c.carrier.at.x, int(c.carrier.at.y)), int(c.carrier.at.y)])
	out.append(["lamp tech", _box(&"look_rigger", c.tech.x, 376), 376])
	return out


func _box(look: StringName, x: float, feet: int) -> Rect2i:
	var m: Dictionary = crew[String(look)]
	var fw := int(m.frame_w)
	var fh := int(m.frame_h)
	return Rect2i(ShipRoomProbateLine.jsround(x - fw / 2.0), feet - fh, fw, fh)


## The lift's power cable from its wall socket, slack along the walkway to the lift (liftCable).
func _cable(ci: CanvasItem) -> void:
	var ex := float(lift.x - 12)
	hose(ci, [Vector2(697, 188), Vector2(696, 200), Vector2(minf(697.0, ex) - 4.0, 207), Vector2((697.0 + ex) / 2.0, 209),
		Vector2(ex, 206)], CABLE, CABLE_HI)


## hosePath: a Catmull-Rom curve through `pts` in whole pixels, 2 px deep with a sheen row, taped every 58 px.
static func hose(ci: CanvasItem, pts: Array[Vector2], col: Color, hi: Color) -> void:
	var run := 0.0
	var last := Vector2.INF
	var seen: Dictionary[Vector2i, bool] = {}
	for pt in catmull(pts, 0.02):
		var q := Vector2i(ShipRoomProbateLine.jsround(pt.x), ShipRoomProbateLine.jsround(pt.y))
		if last != Vector2.INF:
			run += pt.distance_to(last)
		last = pt
		if seen.has(q):
			continue
		seen[q] = true
		var tape := fmod(run, 58.0) < 2.2
		ci.draw_rect(Rect2(q.x, q.y, 1, 2), TAPE if tape else col)
		if not tape:
			ci.draw_rect(Rect2(q.x, q.y, 1, 1), hi)


## The mock's Catmull-Rom through `pts`, `step` of each span at a time, ending on the last point.
static func catmull(pts: Array[Vector2], step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n - 1:
		var p0 := pts[maxi(0, i - 1)]
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p3 := pts[mini(n - 1, i + 2)]
		var u := 0.0
		while u < 1.0:
			var u2 := u * u
			var u3 := u2 * u
			out.append(0.5 * (2.0 * p1 + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3))
			u += step
	out.append(pts[n - 1])
	return out


## aoEllipse into a multiply image: solid in the middle, a Bayer rim (the hulls' shade on the floor under them).
static func ao_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, dark: float) -> void:
	for y in range(int(floorf(cy - ry)), int(cy + ry) + 1):
		for x in range(int(floorf(cx - rx)), int(cx + rx) + 1):
			if x < 0 or y < 0 or x >= W or y >= H:
				continue
			var k := 1.0 - Vector2((x - cx) / rx, (y - cy) / ry).length()
			if k <= 0.0:
				continue
			if k > 0.35 or (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16.0 < k / 0.35:
				var f := 1.0 - snappedf(dark * minf(1.0, 0.45 + k), 0.01)
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c.r * f, c.g * f, c.b * f, 1.0))


## contactShadow: an oval under the feet, darkest at the foot, its rim ordered-dithered.
static func contact_shadow(ci: CanvasItem, x0: int, x1: int, feet: int, length: int, dark: float) -> void:
	var cx := (x0 + x1) / 2.0
	var rx := (x1 - x0) / 2.0 + 2.0
	for dy in range(-1, length + 1):
		var y := feet + dy
		for x in range(int(floorf(cx - rx)), int(ceilf(cx + rx)) + 1):
			var k := 1.0 - Vector2((x - cx) / rx, (dy + 1.0) / (length + 1.0)).length()
			if k <= 0.0:
				continue
			if k > 0.35 or BAYER[(y & 3) * 4 + (x & 3)] / 16.0 < k / 0.35:
				ci.draw_rect(Rect2(x, y, 1, 1), Color(0, 0, 0, snappedf(dark * minf(1.0, 0.45 + k), 0.01)))


# ------------------------------------------------------------------ over the lit room (unlit)
## The cut edges' heat over what they are on, fading as they cool (9 s).
func paint_heat(ci: CanvasItem) -> void:
	for i in hooks.size():
		var h := hooks[i]
		var s := line.hooks[i].stages[h.removed]
		var k := line.heat_k(h.age)
		if s.heat != null and k > 0.0:
			var o := line.origin(i, h.x + h.sway)
			ci.draw_texture(s.heat, Vector2(o.x + s.x0, o.y + s.y0), Color(1, 1, 1, k))
	for q in parts:
		var p := line.hooks[q.i].parts[q.j]
		var k := line.heat_k(float(q.d) / ShipRoomProbateLine.FPS)
		if p.heat != null and k > 0.0 and _shown(q):
			ci.draw_texture_rect_region(p.heat, Rect2(q.x - p.d / 2, q.y - p.d / 2, p.d, p.d),
				Rect2(q.ai * p.d, 0, p.d, p.d), Color(1, 1, 1, k))


## Added light: the welders' sparks, the lamps in the puddles, the post screen, the torch's sparks, and sparks
## under a big part's landing.
func paint_sparks(ci: CanvasItem) -> void:
	crew_life.paint_add(ci, t)
	if cut_now.x >= 0:
		sparks(ci, cut_now.x, cut_now.y, t, 40)
	var by := int(line.belt.top)
	for q in parts:
		var p := line.hooks[q.i].parts[q.j]
		if p.heft == 2 and q.age >= 0 and q.age < 5 and not _taken(q):
			sparks(ci, q.x, by - 1, t * 1.3, 10)


## Added light over everything: the work lamp's face, the caged lamps' bulbs and the floods' lenses.
func paint_lamps(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(WORK_X - 6, 40, 12, 2), LAMP_GLOW)
	for x: int in CAGED:
		ci.draw_rect(Rect2(x - 2, 48, 5, 3), ROOF_GLOW)
		ci.draw_rect(Rect2(x - 1, 49, 3, 2), LAMP_GLOW)
	for x: int in FLOODS:
		if not flood_tex.has(x):
			ci.draw_rect(Rect2(x - 3, FLOOD_Y + 5, 7, 1), LAMP_GLOW)


## The lamps' bodies (lit by the room as everything else is): each caged lamp's cord from the roof, its shade
## and the wire cage round its bulb; each flood's bracket on the rail and its housing (or its sprite, FLOOD_ART).
func _lamp_bodies(ci: CanvasItem) -> void:
	for x: int in CAGED:
		ci.draw_rect(Rect2(x, 0, 1, 43), LAMP_CORD)
		ci.draw_rect(Rect2(x - 1, 43, 3, 1), LAMP_CORD)
		for r in 4:
			var hw := 3 + mini(r, 2)
			ci.draw_rect(Rect2(x - hw, 44 + r, hw * 2 + 1, 1), LAMP_SHADE.lightened(0.35) if r == 0 else LAMP_SHADE)
		for bx: int in [-4, 0, 4]:
			ci.draw_rect(Rect2(x + bx, 48, 1, 4), CAGE)
		ci.draw_rect(Rect2(x - 4, 51, 9, 1), CAGE)
	for x: int in FLOODS:
		var art: Texture2D = flood_tex.get(x)
		if art != null:
			ci.draw_texture(art, Vector2(x - art.get_width() / 2, FLOOD_Y + 5 - (art.get_height() - 1)))
			continue
		ci.draw_rect(Rect2(x, FLOOD_Y - 8, 1, 10), LAMP_CORD)
		ci.draw_rect(Rect2(x - 4, FLOOD_Y + 2, 9, 3), LAMP_SHADE.lightened(0.25))
		ci.draw_rect(Rect2(x - 4, FLOOD_Y + 2, 9, 1), LAMP_SHADE.lightened(0.6))
		ci.draw_rect(Rect2(x - 4, FLOOD_Y + 5, 1, 1), LAMP_SHADE)
		ci.draw_rect(Rect2(x + 4, FLOOD_Y + 5, 1, 1), LAMP_SHADE)


static func sparks(ci: CanvasItem, x: float, y: float, tt: float, n: int) -> void:
	for i in n:
		var s := fposmod(tt * 1.7 + ShipRoomProbateLine.hash1(i), 1.0)
		var vx := (ShipRoomProbateLine.hash1(i * 3) - 0.5) * 40.0
		var vy := -10.0 - ShipRoomProbateLine.hash1(i * 5) * 30.0
		var px := ShipRoomProbateLine.jsround(x + vx * s)
		var py := ShipRoomProbateLine.jsround(y + vy * s + 60.0 * s * s)
		ci.draw_rect(Rect2(px, py, 1, 1), SPARK_HOT if s < 0.3 else SPARK)


## Laid over: the scale puffs off a landing, the dust under the work lamp, the work lamp's cord and shade.
func paint_air(ci: CanvasItem) -> void:
	crew_life.paint_lamps(ci)
	var by := int(line.belt.top)
	for q in parts:
		var p := line.hooks[q.i].parts[q.j]
		if q.age < 0 or q.age >= 12 or _taken(q):
			continue
		var n := 4 + 4 * p.heft
		var k := 1.0 - q.age / 12.0
		var w := p.wid[q.ai]
		for i in n:
			var side := 1 if i % 2 else -1
			var dx := ShipRoomProbateLine.jsround(side * (w / 2.0 + 1.0 + q.age * (0.6 + ShipRoomProbateLine.hash1(i) * 0.8)))
			var dy := -ShipRoomProbateLine.jsround(q.age * (0.3 + ShipRoomProbateLine.hash1(i + 7) * 0.4)) - (i % 3)
			ci.draw_rect(Rect2(q.x + dx, by + dy - 1, 1, 1), Color(PUFF, snappedf(0.55 * k, 0.01)))
	_dust(ci, WORK_X, 1.0)
	ci.draw_rect(Rect2(WORK_X, 0, 1, 34), LAMP_CORD)
	ci.draw_rect(Rect2(WORK_X - 8, 34, 16, 6), LAMP_SHADE)
	_lamp_bodies(ci)


func _dust(ci: CanvasItem, lx: int, bright: float) -> void:
	for i in 46:
		var x := ShipRoomProbateLine.jsround(lx - 80 + fmod(ShipRoomProbateLine.hash1(i) * 160.0
			+ t * (2.0 + ShipRoomProbateLine.hash1(i * 2) * 3.0), 160.0))
		var y := ShipRoomProbateLine.jsround(50 + fmod(ShipRoomProbateLine.hash1(i * 7) * 150.0
			+ t * (1.0 + ShipRoomProbateLine.hash1(i * 3) * 2.0), 150.0))
		var near := 1.0 - minf(1.0, absf(x - lx) / (60.0 + (y - 40) * 0.5))
		if near <= 0.0:
			continue
		var a := near * bright * (0.35 + 0.35 * sin(t * 0.7 + i))
		ci.draw_rect(Rect2(x, y, 1, 1), Color(MOTE, a))
