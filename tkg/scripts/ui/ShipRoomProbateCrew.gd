class_name ShipRoomProbateCrew
extends RefCounted

## The Hook line's floor crew (brief.js floorCrew, mock v28): the Korvan and Solari rooms' own people on job
## loops: the carrier with his cart, the lamp tech, and three welders on the yard's scissor lifts under the
## bellies, in bursts (Jon, Dec 3, 6A: no signaller, no sorter). Drawn nearest-last by the feet.
## Why: docs/why/ShipRoomProbate.md#crew

const ARM := Color8(0x1c, 0x1c, 0x20)
const PART := Color8(0x7a, 0x6a, 0x58)
const TRUCK := Color8(0x46, 0x4e, 0x5a)
const WHEEL := Color8(0x1a, 0x18, 0x14)
const LUMPS := [Color8(0x5a, 0x50, 0x48), Color8(0x6a, 0x4a, 0x30), Color8(0x4a, 0x4e, 0x52), Color8(0x7a, 0x6a, 0x52)]
const LAMP_PX := Color8(0xe8, 0xf0, 0xff)
const HEAD_PX := Color8(0xff, 0xf4, 0xd8)
const SPARKS := [Color8(0xff, 0xf2, 0xc0), Color8(0xff, 0x9a, 0x40), Color8(0xa0, 0x3a, 0x14)]
const SCREEN_BG := Color(40 / 255.0, 110 / 255.0, 80 / 255.0)
const SCREEN_INK := Color(120 / 255.0, 220 / 255.0, 160 / 255.0)
const SHADOW_INK := Color(0, 0, 0, 0.32)
## The carrier's run (Jon, Dec 2: "Just give them real jobs instead of having them walk around"; Dec 3, 6A: "the
## carrier loads straight off the end of the belt"): he takes the part reaching the belt's end into his tub, pushes
## it down the right side, along the front and up to the junk heap by the left wall, tips it there and wheels it
## back empty. Its waypoints [x, feet]; its loop is seven 12 s line cycles, his loading over a part's arrival.
const CART_PATH: Array[Vector2] = [Vector2(944, 214), Vector2(944, 386), Vector2(42, 386), Vector2(42, 230)]
const CART_LOOP := 84.0
const CART_LOAD := 8.0
const CART_TIP := 4.0
const CART_PUSH := 30.0
const CART_T0 := 8.0
const CART_MAX := 5
## Where a riding part goes into his tub, when he is loading as it gets there; otherwise it rides on off the frame.
const TAKE_X := 930
## The offcuts' colours: white plate, rust, bare steel (the line's hulls).
const PLATES := [Color8(0xc8, 0xbe, 0xac), Color8(0x8a, 0x4a, 0x28), Color8(0x6e, 0x72, 0x76), Color8(0xa8, 0x5a, 0x30)]
const PLATE_INK := Color8(0x16, 0x12, 0x10)
const TUB := Color8(0x7a, 0x62, 0x4a)
const TUB_RIM := Color8(0xb4, 0xa0, 0x80)

var life: ShipRoomProbateLife
var welder: Texture2D
## The welder's strip with the torch's hot pixels cooled (Solari's), for his held pose with the arc off.
var welder_cold: Texture2D
var lift_tex: Texture2D
## Korvan's grinder tech (his atlas's "tech_tg"), the medium's worker.
var korvan_atlas: Texture2D
var tech_tg := Rect2(555, 0, 36, 44)
## The post screen's shift from where the mock's light post stood to where the game's stands (`placed`).
var screen_dx := 0
## This frame: the carrier's run, the lamp tech's route, the welders on (x, y, floor, j) and the lamps' spots.
var carrier := CartAt.new()
var tech := RouteAt.new()
var welds: Array[Vector4i] = []
var lifts: Array[ShipRoomProbateLift.WeldAt] = []
var inspect := Vector2i.ZERO
var head := Vector2i.ZERO
var tap := false
## The lamp tech's flashlight (Korvan's, as Solari's tech carries it).
var lamp := ShipRoomProbateLamp.new()
## The air's `screens` dial (0 to 1), read when the room is built.
var screens := float(RoomAtmosDials.dials(&"probate").get(&"screens", 0.0)) / 100.0 if RoomAtmosDials.on() else 0.0


func _init(l: ShipRoomProbateLife) -> void:
	life = l
	welder = load(ShipRoomProbateLife.YARD + "life_welder_strip.png") as Texture2D
	welder_cold = ShipRoomSolariCrew.cool_strip(welder, true)
	lift_tex = ShipRoomProbateLift.picture()
	korvan_atlas = ShipRoom.tex(&"korvan", "atlas.png")
	var a: Variant = JSON.parse_string(FileAccess.get_file_as_string(ShipRoom.DIR % "korvan" + "atlas.json"))
	if a is Dictionary and (a as Dictionary).has("tech_tg"):
		var r: Array = a["tech_tg"]
		tech_tg = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))


## Where a route has someone this frame: x, walking or at a job, the walk's direction, the job (or the one
## walked from), how far through the leg, and how far walked on it.
class RouteAt:
	var x := 0.0
	var walk := false
	var dir := 0.0
	var job: StringName = &""
	var from: StringName = &""
	var u := 0.0
	var dist := 0.0
	var left := false

	func _init(x_: float = 0.0, walk_: bool = false, dir_: float = 0.0, job_: StringName = &"", from_: StringName = &"",
			u_: float = 0.0, dist_: float = 0.0) -> void:
		x = x_
		walk = walk_
		dir = dir_
		job = job_
		from = from_
		u = u_
		dist = dist_


## The carrier this frame: where he stands (x, feet), his walking direction (zero at a job), the job (&"load",
## &"push", &"tip", &"back"), how far through it, how far walked, and the plates in the tub.
class CartAt:
	var at := Vector2.ZERO
	var dir := Vector2.ZERO
	var job: StringName = &"load"
	var u := 0.0
	var dist := 0.0
	var load := 0


## The carrier at t on the room clock.
static func cart_at(t: float) -> CartAt:
	var o := CartAt.new()
	var length := 0.0
	for i in CART_PATH.size() - 1:
		length += CART_PATH[i].distance_to(CART_PATH[i + 1])
	var push_s := length / CART_PUSH
	var back_s := CART_LOOP - CART_LOAD - push_s - CART_TIP
	var u := fposmod(t - CART_T0, CART_LOOP)
	if u < CART_LOAD:
		o.job = &"load"
		o.u = u / CART_LOAD
		o.at = CART_PATH[0]
		o.load = mini(CART_MAX, int(floorf(o.u * (CART_MAX + 1))))
		return o
	u -= CART_LOAD
	if u < push_s or u >= push_s + CART_TIP:
		var back := u >= push_s
		o.job = &"back" if back else &"push"
		o.u = (u - push_s - CART_TIP) / back_s if back else u / push_s
		o.dist = o.u * length
		o.load = 0 if back else CART_MAX
		var d := length - o.dist if back else o.dist
		for i in CART_PATH.size() - 1:
			var seg := CART_PATH[i].distance_to(CART_PATH[i + 1])
			if d <= seg or i == CART_PATH.size() - 2:
				var k := clampf(d / seg, 0.0, 1.0)
				o.at = CART_PATH[i].lerp(CART_PATH[i + 1], k)
				o.dir = (CART_PATH[i + 1] - CART_PATH[i]).normalized() * (-1.0 if back else 1.0)
				break
			d -= seg
		return o
	o.job = &"tip"
	o.u = (u - push_s) / CART_TIP
	o.at = CART_PATH[CART_PATH.size() - 1]
	o.load = maxi(0, CART_MAX - int(floorf(o.u * 1.6 * (CART_MAX + 1))))
	return o


## A route: walk between jobs at a steady pace, stop, do the job, walk on. legs: [x, seconds there, job].
static func route(legs: Array, v: float, t: float) -> RouteAt:
	var segs: Array[Array] = []
	var total := 0.0
	for i in legs.size():
		var x := float(legs[i][0])
		var d := float(legs[i][1])
		var nx := float(legs[(i + 1) % legs.size()][0])
		segs.append([total, total + d, x, x, false, legs[i][2], &""])
		total += d
		var w := absf(nx - x) / v
		segs.append([total, total + w, x, nx, true, &"", legs[i][2]])
		total += w
	var u := fposmod(t, total)
	for g: Array in segs:
		if u < float(g[1]):
			var span := float(g[1]) - float(g[0])
			var k := (u - float(g[0])) / span if g[4] else 0.0
			return RouteAt.new(float(g[2]) + (float(g[3]) - float(g[2])) * k, g[4], signf(float(g[3]) - float(g[2])),
				g[5], g[6], (u - float(g[0])) / span, absf((u - float(g[0])) * v))
	return RouteAt.new(float(legs[0][0]), false, 0.0, legs[0][2])


# ------------------------------------------------------------------ this frame
func at(f: int, t: float) -> void:
	carrier = cart_at(t)
	# his headlamp on the side he faces (`_draw_carrier`'s rule)
	var c_left := carrier.dir.x < 0.0 if absf(carrier.dir.x) > 0.5 else (carrier.job == &"push" or carrier.job == &"tip")
	head = Vector2i(ShipRoomProbateLine.jsround(carrier.at.x) + (-3 if c_left else 2), int(carrier.at.y) - 38)
	tech = route(lamp.legs(), 16.0, t)
	var tx := ShipRoomProbateLine.jsround(tech.x)
	tap = not tech.walk and tech.job == &"log"
	var look := not tech.walk and tech.job == &"look"
	var left: bool = tech.dir < 0.0 if tech.walk else (false if tap else lamp.spot < tx)
	tech.left = left
	inspect = Vector2i(tx + (-6 if left else 6), 376 - 26)
	lamp.at(tech.x, 376, left, look, int(life.crew["look_rigger"].frame_w))
	welds.clear()
	lifts.clear()
	for j in ShipRoomProbateLift.WSPOTS.size():
		var w := ShipRoomProbateLift.welder_at(j, t)
		lifts.append(w)
		if w.on:
			welds.append(Vector4i(w.tip.x, w.tip.y, w.floor_y, j))
	_lights(f)


## The lamps the crew carry and work by: the tech's hand lamp, the carrier's headlamp, the post screen while
## the tech logs at it, and each burning welder's torch (with its floor pool, front haze and floor shadows).
func _lights(f: int) -> void:
	if lamp.on:
		life.add_light(lamp.spot, int(lamp.plate.get(lamp.spot, 0)) + 1, 40.0, 1.0, Color(0.95, 1.0, 1.15))
		life.add_light(lamp.lens.x, lamp.lens.y, 26.0, 0.8, Color(0.95, 1.0, 1.1))
	elif not tap:
		life.add_light(inspect.x, inspect.y, 26.0, 0.8, Color(0.95, 1.0, 1.1))
	life.add_light(head.x, head.y, 28.0, 0.8, Color(1.0, 0.95, 0.85))
	if tap:
		life.add_light(116 + screen_dx, 323, 24.0, 1.0, Color(0.6, 1.15, 0.85))
	for w in welds:
		var k := 0.7 + 0.3 * (posmod(f * 7 + w.w * 5, 10) / 10.0)
		if ShipRoomProbateLift.kind(w.w) == &"grind":
			# a grinder throws no arc: a small warm spot where the wheel bites, and its sparks
			life.add_light(w.x, w.y, 20.0, 0.6 * k, Color(1.3, 0.8, 0.45))
			continue
		life.add_light(w.x, w.y, 44.0, 1.4 * k, Color(1.35, 0.95, 0.6))
		life.add_light(w.x, w.y, 96.0, 0.7 * k, Color(1.2, 0.85, 0.55))
		life.add_shade(Vector4(w.x, w.y, 96.0, 0.7 * k), Color(1.2, 0.85, 0.55, 0.6), Vector4(0.62, 2.0, 207.0, 539.0), 1)
		life.add_pool(Vector4(w.x, w.z, 26.0, 6.0), Color(1.3, 0.9, 0.6, 0.9 * k))
		life.add_front(Vector4(w.x, w.y, 6.0, 1.2 * k), Vector3(255, 220, 170))


# ------------------------------------------------------------------ in front of the hulls (lit)
## Everyone on the floor, nearest last by the feet (the mock sorts its queue by feet, ties in order).
func paint(ci: CanvasItem) -> void:
	var q: Array[Array] = []
	q.append([int(carrier.at.y) * 16 + 2, _draw_carrier])
	q.append([376 * 16 + 3, _draw_tech])
	for w in lifts:
		q.append([w.floor_y * 16 + 4 + w.j, _draw_welder.bind(w)])
	for w in lifts:
		ShipRoomProbateLift.hose_tail(ci, w.j, w.x, w.floor_y)
	q.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	for e in q:
		(e[1] as Callable).call(ci)


## The carrier and his cart: loading at the belt's end with the tub in front of him, pushing it loaded with his
## hands on its handle (Jon, Dec 3: "swings his arms while he pushes the cart with his body"; `carrier_push`, the
## walk's legs under a still, leaning upper body), tipping it into the junk heap, wheeling it back empty, arms
## swinging. The tub is drawn on the side nearer the eye than him when it is.
func _draw_carrier(ci: CanvasItem) -> void:
	var r := carrier
	var x := ShipRoomProbateLine.jsround(r.at.x)
	var fy := ShipRoomProbateLine.jsround(r.at.y)
	var walking := r.dir != Vector2.ZERO
	var left := r.dir.x < 0.0 if absf(r.dir.x) > 0.5 else (r.job == &"push" or r.job == &"tip")
	var fr := int(floorf(r.dist / 2.5)) % 8 if walking else (int(floorf(r.u * 12.0)) % 2 if r.job == &"load" else 0)
	# where the cart is: ahead of him along the way, or in front of him at the belt's end, or by him at the heap
	var cx := x
	var cy := fy
	var tilt := 0.0
	if walking and absf(r.dir.x) > 0.5:
		cx = x + int(signf(r.dir.x)) * 21
	elif walking:
		cy = fy + (7 if r.dir.y > 0.0 else -7)
	elif r.job == &"load":
		cy = fy + 7
	else:
		cx = x - 20
		tilt = clampf(sin(PI * r.u) * 1.4, 0.0, 1.0)
	var cart_behind := cy < fy
	var body := &"carrier_push" if walking and r.job == &"push" else &"look_loader"
	walker_shadow(ci, body, x, fy, fr, left, 0.35)
	var hs := signi(x - cx)
	if cart_behind:
		_cart(ci, cx, cy, r.load, tilt, hs, body == &"carrier_push")
	ShipRoomProbateLife.contact_shadow(ci, x - 7, x + 7, fy, 3, 0.5)
	life.walker(ci, body, x, fy, fr, left)
	if not cart_behind:
		_cart(ci, cx, cy, r.load, tilt, hs, body == &"carrier_push")
	if r.job == &"tip" and r.u > 0.15 and r.u < 0.8:
		# the offcuts sliding off the bed into the heap
		for k in 5:
			var q := fposmod(r.u * 2.4 + k * 0.2, 1.0)
			ci.draw_rect(Rect2(cx - 14 - ShipRoomProbateLine.jsround(q * 8.0), cy - 10 - ShipRoomProbateLine.jsround(q * 6.0 - q * q * 12.0),
				4, 2), PLATES[k % PLATES.size()])


## The cart: a scrap tub on two wheels (27 px, rusted steel with a lit rim), its handle toward him (`hs`: -1 he is
## left of it, 1 right, 0 straight behind it), the offcuts poking over the rim, tipped toward the heap by `tilt`
## (0 level, 1 its left end 8 rows down).
func _cart(ci: CanvasItem, cx: int, feet: int, load: int, tilt: float, hs: int, held: bool = false) -> void:
	ShipRoomProbateLife.contact_shadow(ci, cx - 14, cx + 14, feet, 3, 0.6)
	for wx: int in [-10, 6]:
		var wy := feet - 5 + mini(_drop(tilt, wx + 2), 3)
		ci.draw_rect(Rect2(cx + wx, wy, 5, 5), PLATE_INK)
		ci.draw_rect(Rect2(cx + wx + 1, wy + 1, 3, 3), TRUCK)
		ci.draw_rect(Rect2(cx + wx + 2, wy + 2, 1, 1), TUB_RIM)
	# the handle: two pixels thick, from the tub's near end up to his hands
	var hx := cx + hs * 14 if hs != 0 else cx
	var hy := feet - 10 + _drop(tilt, hx - cx)
	if held:
		# held: straight up from the tub's near end to his hands, 21 rows over his feet (`push_strip`)
		hx = cx + hs * 13
		for i in 12:
			ci.draw_rect(Rect2(hx - (1 if hs > 0 else 0), hy - i, 2, 1), PLATE_INK if i == 11 else TRUCK)
	else:
		for i in 10:
			var px := hx + hs * (i / 3)
			ci.draw_rect(Rect2(px, hy - i, 2, 1), PLATE_INK if i == 9 else TRUCK)
	for dx in range(-13, 14):
		var top: int = feet - 15 + _drop(tilt, dx)
		var bot: int = top + (7 if absi(dx) < 12 else 5)
		var edge := absi(dx) >= 12
		ci.draw_rect(Rect2(cx + dx, top, 1, bot - top + 1), PLATE_INK if edge else TUB)
		if not edge:
			ci.draw_rect(Rect2(cx + dx, top, 1, 1), TUB_RIM)
			ci.draw_rect(Rect2(cx + dx, bot, 1, 1), PLATE_INK)
			if posmod(dx, 6) == 0:
				ci.draw_rect(Rect2(cx + dx, top + 2, 1, 4), TUB.darkened(0.35))
	for i in load:
		var px := cx - 11 + (i * 9) % 21
		var w := 7 - i % 3
		var h := 3 + (i * 2) % 3
		var py: int = feet - 15 - h + 1 + _drop(tilt, px - cx + w / 2) - (i / 3)
		ci.draw_rect(Rect2(px, py, w, h), PLATE_INK)
		ci.draw_rect(Rect2(px + 1, py + 1, w - 1, h - 1), PLATES[i % PLATES.size()])
		ci.draw_rect(Rect2(px + 1, py + 1, w - 2, 1), PLATES[i % PLATES.size()].lightened(0.25))


## How far the cart's tub has dropped dx px from its middle when tipped by `tilt` (its left end 8 rows at 1).
static func _drop(tilt: float, dx: int) -> int:
	return ShipRoomProbateLine.jsround(tilt * 8.0 * (11 - dx) / 22.0)


func _draw_tech(ci: CanvasItem) -> void:
	var x := ShipRoomProbateLine.jsround(tech.x)
	var fy := 376
	var fr := int(floorf(tech.dist / 1.6)) if tech.walk else 0
	var body := &"tech_raised" if lamp.on else &"look_rigger"
	walker_shadow(ci, body, x, fy, fr, tech.left, -0.3)
	ShipRoomProbateLife.contact_shadow(ci, x - 7, x + 7, fy, 3, 0.5)
	life.walker(ci, body, x, fy, fr, tech.left)
	lamp.draw_arm(ci)


## A worker on Korvan's lift, parked raised under his belly (`ShipRoomProbateLift`), holding his pose between
## bursts: a welder (overhead or at his chest; the torch cooled while the arc is off), or the grinder tech.
func _draw_welder(ci: CanvasItem, w: ShipRoomProbateLift.WeldAt) -> void:
	ShipRoomProbateLift.korvan(ci, lift_tex, w.x, w.deck, w.floor_y)
	if w.kind == &"grind":
		_draw_grinder(ci, w)
		return
	ci.draw_texture_rect_region(welder if w.on else welder_cold, Rect2(w.x - 20, w.deck - 38, 32, 40),
		Rect2(w.frame * 32, 0, 32, 40))


## Korvan's grinder tech (ShipRoomKorvanFront._grinder): the tool in his hand, its disc on the seam, shaking a
## pixel while it runs, a hot spot where it bites; still and dark between runs.
func _draw_grinder(ci: CanvasItem, w: ShipRoomProbateLift.WeldAt) -> void:
	var x0 := w.x - 18
	var y0 := w.deck - 43
	ci.draw_texture_rect_region(korvan_atlas, Rect2(x0, y0, tech_tg.size.x, tech_tg.size.y), tech_tg)
	var j := (life.f >> 1) % 2 if w.on else 0
	var hx := x0 + 26
	var hy := y0 + 18
	var tx := w.tip.x
	var ty := w.tip.y
	ci.draw_rect(Rect2(hx + 1, hy - 1 + j, 4, 3), Color8(16, 18, 22))
	ci.draw_rect(Rect2(hx + 1, hy + j, 3, 1), Color8(70, 76, 86))
	ci.draw_rect(Rect2(hx + 2, hy - 1 + j, 2, 1), Color8(214, 160, 50))
	ci.draw_rect(Rect2(hx + 2, hy - 4 + j, 1, 3), Color8(24, 26, 30))
	for d in range(-3, 4):
		ci.draw_rect(Rect2(tx - 1, ty + d + j, 1, 1), Color8(150, 156, 166) if absi(d) < 3 else Color8(20, 22, 26))
	ci.draw_rect(Rect2(tx - 2, ty - 3 + j, 1, 4), Color8(30, 32, 38))


## Solari's walker shadow: the figure's own shape, flattened onto the floor behind it, leaning `lean` px a row.
func walker_shadow(ci: CanvasItem, look: StringName, x: float, feet: int, fr: int, left: bool, lean: float) -> void:
	var m: Dictionary = life.crew[String(look)]
	var fw := int(m.frame_w)
	var fh := int(m.frame_h)
	var tx: Texture2D = life.tex[look]
	var rows := maxi(3, ShipRoomProbateLine.jsround(fh * 0.25))
	var x0 := ShipRoomProbateLine.jsround(x - fw / 2.0)
	for r in rows:
		var sy := int(floorf(fh - 1 - r * float(fh) / rows))
		var dx := ShipRoomProbateLine.jsround(lean * r)
		var dy := feet - 1 - r / 2
		var src := Rect2(posmod(fr, 8) * fw, sy, fw, 1)
		if left:
			ci.draw_set_transform(Vector2(x0 + dx + fw, dy), 0.0, Vector2(-1, 1))
			ci.draw_texture_rect_region(tx, Rect2(0, 0, fw, 1), src, SHADOW_INK)
			ci.draw_set_transform(Vector2.ZERO)
		else:
			ci.draw_texture_rect_region(tx, Rect2(x0 + dx, dy, fw, 1), src, SHADOW_INK)


# ------------------------------------------------------------------ over the lit room (unlit)
## The lamps themselves: the tech's hand lamp and the carrier's headlamp, a pixel or two of white.
func paint_lamps(ci: CanvasItem) -> void:
	if tech.walk:
		ci.draw_rect(Rect2(inspect.x, inspect.y, 2, 2), LAMP_PX)
	ci.draw_rect(Rect2(head.x, head.y, 1, 1), HEAD_PX)


## Added light: the welders' sparks falling to the floor, the lamps in the puddles, the post screen.
func paint_add(ci: CanvasItem, t: float) -> void:
	lamp.paint_beam(ci)
	for w in welds:
		if ShipRoomProbateLift.kind(w.w) == &"grind":
			_grind_fan(ci, w, t)
			continue
		for q in 12:
			var s := fposmod(t * 1.4 + ShipRoomProbateLine.hash1(q + w.w * 13), 1.0)
			var sx := ShipRoomProbateLine.jsround(w.x + (ShipRoomProbateLine.hash1(q * 3 + w.w) - 0.5) * 16.0 * s)
			var sy := ShipRoomProbateLine.jsround(w.y + (w.z - w.y) * s * s)
			ci.draw_rect(Rect2(sx, sy, 1, 1), SPARKS[0] if s < 0.25 else (SPARKS[1] if s < 0.6 else SPARKS[2]))
	_glints(ci, t)
	var k := 1.0 if tap else 0.6
	var sx0 := 110 + screen_dx
	# screens are live (the air's `screens` dial): its lines scroll up a row twice a second, and every few seconds
	# it refreshes, a frame dark
	var live := screens > 0.0
	var scroll := floorf(t * 2.0) if live else 0.0
	var n := floorf(t / 4.0)
	if live and t >= n * 4.0 + 2.3 and t < n * 4.0 + 2.3 + 1.0 / 30.0:
		k *= 0.35
	ci.draw_rect(Rect2(sx0, 320, 12, 7), Color(SCREEN_BG, 0.8 * k))
	for r in 3:
		var w := 3 + int(floorf(ShipRoomProbateLine.hash1(r + scroll + floorf(t * (4.0 if tap else 0.5))) * 8.0))
		ci.draw_rect(Rect2(sx0 + 1, 321 + r * 2, w, 1), Color(SCREEN_INK, 0.7 * k))


## The grinder's fan of sparks: thrown off the disc where it bites the belly, back along the underside and
## falling, hot white to orange to dull red, short-lived; the hot spot on the plating (Korvan's grinder, drawn here
## in code).
func _grind_fan(ci: CanvasItem, w: Vector4i, t: float) -> void:
	var j := (life.f >> 1) % 2
	ci.draw_rect(Rect2(w.x, w.y + j, 1, 1), Color8(255, 236, 190))
	ci.draw_rect(Rect2(w.x - 1, w.y + j, 1, 1), Color8(255, 170, 70))
	for q in 18:
		var s := fposmod(t * 2.6 + ShipRoomProbateLine.hash1(q * 1.7 + w.w * 7), 1.0)
		var vx := -(30.0 + ShipRoomProbateLine.hash1(q * 3.1) * 44.0)
		var vy := -2.0 + ShipRoomProbateLine.hash1(q * 5.3) * 12.0
		var px := ShipRoomProbateLine.jsround(w.x - 1 + vx * s * 0.5)
		var py := ShipRoomProbateLine.jsround(w.y + 1 + vy * s * 0.5 + 30.0 * s * s)
		ci.draw_rect(Rect2(px, py, 1, 1), SPARKS[0] if s < 0.2 else (SPARKS[1] if s < 0.55 else SPARKS[2]))


## A wall lamp caught in a puddle under it: a 1-3 px streak at its x, rippling twice a second, dipping with
## the tired lamp.
func _glints(ci: CanvasItem, t: float) -> void:
	var st := floorf(t * 2.0)
	var lamps: Array = life.line.meta.get("wall_lamps", [])
	for pd: Array in life.puddles:
		var li := int(pd[4])
		if li < 0 or li >= lamps.size():
			continue
		var lx := int(lamps[li][0])
		var cx := int(pd[0])
		var cy := int(pd[1])
		var ry := int(pd[3])
		if absi(lx - cx) > int(pd[2]):
			continue
		var k := ShipRoomProbateLife.tired_k(life.f) if li == 0 else 1.0
		for y in range(cy - ry + 1, cy + ry + 1):
			var o := ShipRoomProbateLine.jsround(sin(y * 1.7 + st))
			var a := 0.55 * k * (1.0 - absf(y - cy) / (ry + 1.0))
			ci.draw_rect(Rect2(lx - 1 + o, y, 3 if y == cy else 1, 1), Color(1.0, 190 / 255.0, 110 / 255.0, a))
