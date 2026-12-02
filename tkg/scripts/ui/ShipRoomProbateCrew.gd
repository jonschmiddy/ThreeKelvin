class_name ShipRoomProbateCrew
extends RefCounted

## The Hook line's floor crew (brief.js floorCrew, mock v28): the Korvan and Solari rooms' own people on job
## loops, about nine as those rooms run: the sorter, the signaller, the carrier with his hand truck, the lamp
## tech, and three welders on the yard's scissor lifts under the bellies, in bursts. Drawn nearest-last by the feet.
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
const CARRIER := [[812, 3.0, &"load"], [74, 2.5, &"dump"], [500, 3.0, &"load"], [74, 2.5, &"dump"]]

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
## This frame: the sorter (y, frame, carrying, left), the signaller (x, frame, flip), the carrier's route,
## the lamp tech's route, the welders on (x, y, floor, j) and the lamps' spots.
var sorter := [232, 0, false, true]
var signaller := [668, 0, false]
var carrier := RouteAt.new()
var tech := RouteAt.new()
var welds: Array[Vector4i] = []
var lifts: Array[ShipRoomProbateLift.WeldAt] = []
var inspect := Vector2i.ZERO
var head := Vector2i.ZERO
var tap := false
## The lamp tech's flashlight (Korvan's, as Solari's tech carries it).
var lamp := ShipRoomProbateLamp.new()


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
	var tt := fposmod(t, life.line.period)
	_sorter(f, tt)
	# the signaller waves the line on, holds a palm out, walks to the tool chest and back (5.4 to 10), holds again
	var out := tt < 5.4 or tt >= 10.0
	var dx := 0.0 if out else ((tt - 5.4) * 10.0 if tt < 6.4 else (10.0 if tt < 9.0 else 10.0 - (tt - 9.0) * 10.0))
	var wk := not out and (tt < 6.4 or tt >= 9.0)
	signaller = [ShipRoomProbateLine.jsround(668.0 + dx), (f >> 2) % 8 if wk else 0,
		false if (not out and tt < 6.4) else (tt >= 9.0 and tt < 10.0)]
	carrier = route(CARRIER, 26.0, t + 31.0)
	head = Vector2i(ShipRoomProbateLine.jsround(carrier.x), 384 - 38)
	tech = route(lamp.legs(), 12.0, t)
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


## Is the sorter carrying a part down to the rack, tt s into the line's cycle: from 5.4 s until he sets it down at
## 7.4. The sound's set-down (`HangarCues._probate_crew`) reads this edge.
static func sorter_carries(tt: float) -> bool:
	return tt >= 5.4 and tt < 7.4


func _sorter(f: int, tt: float) -> void:
	var near := false
	for x in life.riders:
		if x >= 906 and x <= 938:
			near = true
	var y := 232
	var fr := (f >> 2) % 8 if near else 0
	var carry := sorter_carries(tt)
	var left := true
	if tt >= 5.4 and tt < 9.6:
		var u := tt - 5.4
		if u < 1.4:
			y = 232 + ShipRoomProbateLine.jsround(26.0 * u / 1.4)
			fr = (f >> 2) % 8
			left = false
		elif u < 2.6:
			y = 258
			fr = 2 if u < 2.0 else 0
		elif u < 4.0:
			y = 258 - ShipRoomProbateLine.jsround(26.0 * (u - 2.6) / 1.4)
			fr = (f >> 2) % 8
	sorter = [y, fr, carry, left]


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
	q.append([int(sorter[0]) * 16 + 0, _draw_sorter])
	q.append([214 * 16 + 1, _draw_signaller])
	q.append([384 * 16 + 2, _draw_carrier])
	q.append([376 * 16 + 3, _draw_tech])
	for w in lifts:
		q.append([w.floor_y * 16 + 4 + w.j, _draw_welder.bind(w)])
	for w in lifts:
		ShipRoomProbateLift.hose_tail(ci, w.j, w.x, w.floor_y)
	q.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	for e in q:
		(e[1] as Callable).call(ci)


func _draw_sorter(ci: CanvasItem) -> void:
	var y := int(sorter[0])
	var left: bool = sorter[3]
	life.walker(ci, &"t_loader", 946, y, int(sorter[1]), left)
	if sorter[2]:
		ci.draw_rect(Rect2(939 if left else 947, y - 10, 4, 3), PART)


func _draw_signaller(ci: CanvasItem) -> void:
	var x := int(signaller[0])
	life.walker(ci, &"t_rigger", x, 214, int(signaller[1]), bool(signaller[2]))
	var tt := fposmod(life.t, life.line.period)
	if tt < 5.4 or tt >= 10.0:
		if tt < ShipRoomProbateLine.MOVE:
			var up := (life.f >> 3) % 2
			ci.draw_rect(Rect2(671, 214 - 15 - (3 if up else 1), 1, 4 if up else 3), ARM)
		else:
			ci.draw_rect(Rect2(671, 214 - 12, 4, 1), ARM)


## The carrier and his hand truck: the load grows as he shovels and goes as he tips it on the junk pile.
func _draw_carrier(ci: CanvasItem) -> void:
	var r := carrier
	var x := ShipRoomProbateLine.jsround(r.x)
	var fy := 384
	var dir := int(r.dir) if r.walk else (-1 if r.job == &"dump" else 1)
	var tx := x + dir * 12
	var load := 0
	if r.walk:
		load = 4 if r.from == &"load" else 0
	elif r.job == &"load":
		load = int(floorf(r.u * 5.0))
	else:
		load = maxi(0, 4 - int(floorf(r.u * 6.0)))
	var fr := int(floorf(r.dist / 2.5)) if r.walk else 0
	walker_shadow(ci, &"look_loader", x, fy, fr, dir < 0, 0.35)
	ShipRoomProbateLife.contact_shadow(ci, tx - 9, tx + 9, fy, 3, 0.5)
	for i in 24:
		ci.draw_rect(Rect2(tx + (i / 10) * -dir, fy - 1 - i, 1, 1), TRUCK)
	ci.draw_rect(Rect2(tx - 6, fy - 2, 14, 2), TRUCK)
	ci.draw_rect(Rect2(tx - 5, fy, 3, 1), WHEEL)
	ci.draw_rect(Rect2(tx + 5, fy, 3, 1), WHEEL)
	for i in load:
		var lx := tx - 5 + (i * 5) % 11
		var ly := fy - 4 - (i / 2) * 2
		ci.draw_rect(Rect2(lx, ly, 5, 2), LUMPS[i % 4])
		ci.draw_rect(Rect2(lx, ly - 1, 5, 1), WHEEL)
	if r.job == &"dump" and not r.walk and r.u < 0.6:
		for k in 4:
			var s := fposmod(r.u * 3.0 + k * 0.25, 1.0)
			ci.draw_rect(Rect2(tx - 8 - ShipRoomProbateLine.jsround(s * 6.0), fy - 5 + ShipRoomProbateLine.jsround(s * s * 6.0), 1, 1), LUMPS[0])
	ShipRoomProbateLife.contact_shadow(ci, x - 7, x + 7, fy, 3, 0.5)
	life.walker(ci, &"look_loader", x, fy, fr, dir < 0)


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
	ci.draw_rect(Rect2(head.x + 2, head.y, 1, 1), HEAD_PX)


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
	ci.draw_rect(Rect2(sx0, 320, 12, 7), Color(SCREEN_BG, 0.8 * k))
	for r in 3:
		var w := 3 + int(floorf(ShipRoomProbateLine.hash1(r + floorf(t * (4.0 if tap else 0.5))) * 8.0))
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
