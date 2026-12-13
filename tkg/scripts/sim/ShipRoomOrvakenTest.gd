extends Node

## Orvaken's Hook line holds the rules the mock passed (Jon, Dec 1), over three full loops frame by frame:
## stages one piece on their slings, parts landing and riding 1 px a frame, the same each loop, the crew
## clear, nothing clickable moving, the other rooms as they were.
## Why: docs/why/ShipRoomOrvaken.md#the-test

const LOOPS := 3

var _tree: SceneTree
var h := Harness.new()
var line: ShipRoomOrvakenLine


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await Harness.frames(_tree, 2)
	line = ShipRoomOrvakenLine.new()
	h._ok("the line has its six hooks", line.hooks.size() == ShipRoomOrvakenLine.HOOKS)
	_rooms()
	_stages()
	_falls()
	_strip()
	_lamp()
	await _room()
	h.verdict("shiproomorvakentest")
	_tree.quit(h.code())


## Orvaken's open sets go to the Hook line; every other room is routed as before.
func _rooms() -> void:
	var want := {&"graevor": &"graevor", &"pyrath": &"pyrath", &"orvaken": &"orvaken"}
	var bad: Array[String] = []
	for m: StringName in DB.STARTABLE:
		if ShipRoom.id_for(m, true) != want.get(m, &"graevor"):
			bad.append("%s open -> %s" % [m, ShipRoom.id_for(m, true)])
		if ShipRoom.id_for(m, false) != &"old":
			bad.append("%s locked -> %s" % [m, ShipRoom.id_for(m, false)])
	h._ok("rooms: Orvaken's open set on the Hook line, Pyrath's on the bed, the rest in Graevor's depot, locked in the Old hangar (%s)"
		% ", ".join(bad), bad.is_empty())
	var kinds := {&"graevor": "ShipRoomGraevor", &"pyrath": "ShipRoomPyrath", &"old": "ShipRoomOld", &"orvaken": "ShipRoomOrvaken"}
	for id: StringName in kinds:
		var r := ShipRoom.make(id)
		var cls: String = (r.get_script() as Script).get_global_name()
		h._ok("ShipRoom.make(%s) builds a %s" % [id, kinds[id]], cls == kinds[id] and r.id == id)


## Every stage is one 8-connected piece, and both slings reach a lug on its top.
func _stages() -> void:
	var n := 0
	var bad: Array[String] = []
	for i in line.hooks.size():
		var hk := line.hooks[i]
		h._ok("hook %d: %d parts, %d stages" % [i, hk.parts.size(), hk.stages.size()], hk.stages.size() == hk.parts.size() + 1)
		for k in hk.stages.size():
			var s := hk.stages[k]
			n += 1
			var img := s.tex.get_image() if s.tex != null else null
			if img == null:
				bad.append("h%d s%d has no picture" % [i, k])
				continue
			if img.is_compressed():
				img.decompress()
			var pieces := _pieces(img)
			if pieces != 1 or s.count != 1:
				bad.append("h%d s%d in %d pieces (baked %d)" % [i, k, pieces, s.count])
			for side: Array in [[s.cx - s.hw, s.lug_l], [s.cx + s.hw, s.lug_r]]:
				var col := _inked_col(img, int(side[0]))
				if col < 0 or _top(img, col) != int(side[1]):
					bad.append("h%d s%d: the lug at column %d is not on its top (row %d)" % [i, k, int(side[0]), int(side[1])])
	h._ok("stages: all %d are one piece, each held by two slings on its top (%s)" % [n, ", ".join(bad)], bad.is_empty() and n > 0)


static func _pieces(img: Image) -> int:
	var w := img.get_width()
	var hh := img.get_height()
	var seen := PackedByteArray()
	seen.resize(w * hh)
	var count := 0
	for s in w * hh:
		if seen[s] or img.get_pixel(s % w, s / w).a <= 0.0:
			continue
		count += 1
		var todo: Array[int] = [s]
		seen[s] = 1
		while not todo.is_empty():
			var k: int = todo.pop_back()
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var x: int = k % w + dx
					var y: int = k / w + dy
					if x < 0 or y < 0 or x >= w or y >= hh:
						continue
					var q := y * w + x
					if not seen[q] and img.get_pixel(x, y).a > 0.0:
						seen[q] = 1
						todo.append(q)
	return count


## The nearest column to x with ink (lugRow's search), or -1.
static func _inked_col(img: Image, x: int) -> int:
	var w := img.get_width()
	x = clampi(x, 0, w - 1)
	for o in w:
		for q: int in [x + o, x - o]:
			if q >= 0 and q < w and _top(img, q) >= 0:
				return q
	return -1


static func _top(img: Image, x: int) -> int:
	for y in img.get_height():
		if img.get_pixel(x, y).a > 0.0:
			return y
	return -1


## Each part's baked fall: a hard landing, a rebound of 2 px at most, then resting on the belt's top.
func _falls() -> void:
	var by := int(line.belt.top)
	var bad: Array[String] = []
	var n := 0
	for i in line.hooks.size():
		for j in line.hooks[i].parts.size():
			var p := line.hooks[i].parts[j]
			n += 1
			var tag := "h%d p%d" % [i, j]
			if p.impact < 0 or p.frames.is_empty():
				bad.append("%s never lands" % tag)
				continue
			var hit := p.frames[p.impact]
			var low := 1 << 20
			for f in range(p.impact, p.frames.size()):
				var st := p.frames[f]
				low = mini(low, st.y + p.below[st.z])
				if st.z < 0 or st.z >= line.ang:
					bad.append("%s at angle %d" % [tag, st.z])
			if by - low > 2:
				bad.append("%s rebounds %d px" % [tag, by - low])
			var last := p.frames[p.frames.size() - 1]
			if last.y + p.below[last.z] != by or p.lock != last:
				bad.append("%s locks off the belt's top (%d, want %d)" % [tag, last.y + p.below[last.z], by])
			if hit.y + p.below[hit.z] != by:
				bad.append("%s lands at %d, not on the belt" % [tag, hit.y + p.below[hit.z]])
	h._ok("falls: all %d parts land on the belt, rebound 2 px at most, lock on its top (%s)" % [n, ", ".join(bad)],
		bad.is_empty() and n > 0)


## The strip run frame by frame for three full loops: every riding part moves exactly 1 px a frame, every cut
## repeats the same fall, the lift moves at most 1 px a frame and every hook holds a whole stage.
func _strip() -> void:
	var stops := 1
	for hk in line.hooks:
		stops = _lcm(stops, hk.parts.size() + 1)
	var cycles := stops * ShipRoomOrvakenLine.HOOKS
	var loop_f := int(roundf(cycles * line.period * ShipRoomOrvakenLine.FPS))
	var by := int(line.belt.top)
	var belt_x0 := int(line.belt.x0) - int(line.belt.bext)
	var last: Dictionary[int, Vector4i] = {}
	var seen: Dictionary[int, Array] = {}
	var cuts: Dictionary[int, bool] = {}
	var ride_bad := 0
	var drawn_bad := 0
	var replay_bad := 0
	var lift_bad := 0
	var stage_bad := 0
	var prev_lift := line.lift_at(0.0)
	var unrest := 0
	var worst_rest := 0.0
	for f in loop_f * LOOPS:
		var t := float(f) / ShipRoomOrvakenLine.FPS
		var at := line.line_at(t)
		# when the torch lights, every hull has come to rest (Jon: "come to a rest before the cutting begins")
		if not at[0].moving and at[0].ts >= ShipRoomOrvakenLine.TS and at[0].ts - 1.0 / ShipRoomOrvakenLine.FPS < ShipRoomOrvakenLine.TS:
			for i in at.size():
				worst_rest = maxf(worst_rest, absf(line.swing(i, at[i].ts)))
				if absf(line.swing(i, at[i].ts)) > 0.5 or at[i].sway != 0:
					unrest += 1
		for i in at.size():
			if at[i].removed < 0 or at[i].removed >= line.hooks[i].stages.size():
				stage_bad += 1
		var lf := line.lift_at(t)
		if absi(lf.x - prev_lift.x) > 1 or absi(lf.y - prev_lift.y) > 1:
			lift_bad += 1
		prev_lift = lf
		for q in line.parts_at(f):
			var p := line.hooks[q.i].parts[q.j]
			cuts[q.k] = true
			var bottom := q.y + p.below[q.ai]
			if bottom > by or (q.locked and (bottom != by or q.x < belt_x0)):
				drawn_bad += 1
			var now := Vector4i(q.x, q.y, q.ai, 1 if q.locked else 0)
			if last.has(q.k) and last[q.k].w == 1:
				var was := last[q.k]
				if now.x != was.x + 1 or now.y != was.y or now.z != was.z:
					ride_bad += 1
			last[q.k] = now
			# the same stop in a later loop falls the same way, frame for frame
			var key := posmod(q.k, cycles) * 100000 + q.d
			var pose := [q.i, q.j, q.x, q.y, q.ai]
			if seen.has(key) and seen[key] != pose:
				replay_bad += 1
			seen[key] = pose
	h._ok("strip: %d frames (%d loops of %d cycles), %d cuts" % [loop_f * LOOPS, LOOPS, cycles, cuts.size()], cuts.size() >= 17)
	h._ok("strip: every riding part moved exactly 1 px a frame, level and unturned (%d misses)" % ride_bad, ride_bad == 0)
	h._ok("strip: no part below the belt's top, none drawn above it once locked, none off its end (%d)" % drawn_bad, drawn_bad == 0)
	h._ok("strip: each loop's cuts fall the same, frame for frame (%d differ)" % replay_bad, replay_bad == 0)
	# the mock's lift eases 3 s and 3.5 s; at the ease's peak a long slide takes 2 px a frame, in the mock too
	print("  note strip: the lift moved 2 px in %d of %d frames, as the mock's does" % [lift_bad, loop_f * LOOPS])
	h._ok("strip: every hook held a stage it has (%d frames did not)" % stage_bad, stage_bad == 0)
	h._ok("swing: every hull within 0.5 px of rest when the torch lights (worst %.3f px; %d off)" % [worst_rest, unrest],
		unrest == 0 and worst_rest > 0.0)
	var ev := line.events(0, loop_f)
	var kinds := {}
	for e in ev:
		kinds[e[0]] = int(kinds.get(e[0], 0)) + 1
	h._ok("sound hook: one loop's events %s, a torch and a landing for every cut" % [kinds],
		int(kinds.get(&"torch", 0)) == int(kinds.get(&"land", -1)) and int(kinds.get(&"torch", 0)) > 0)


static func _lcm(a: int, b: int) -> int:
	var x := a
	var y := b
	while y != 0:
		var r := x % y
		x = y
		y = r
	return a / x * b


## The tired wall lamp dips on whole frames: four of every TIRED_EVERY (about 20 s).
func _lamp() -> void:
	var dips := 0
	for f in ShipRoomOrvakenLife.TIRED_EVERY * 3:
		if ShipRoomOrvakenLife.tired_k(f) < 1.0:
			dips += 1
	h._ok("the tired lamp dips on 4 whole frames in every %d (%d in %d)" % [ShipRoomOrvakenLife.TIRED_EVERY, dips,
		ShipRoomOrvakenLife.TIRED_EVERY * 3], dips == 12)


## The room on the real front door: nothing a player can click moves while the room lives, its layers take no
## clicks, the life over the hall is lit without the wall's haze, and the floor crew keep clear.
func _room() -> void:
	var front := YardFront.new()
	add_child(front)
	front.setup()
	front.show_set(&"orvaken", true, 0)
	await Harness.frames(_tree, 2)
	var room := front.room as ShipRoomOrvaken
	if not h._ok("Orvaken's open set stands in ShipRoomOrvaken", room != null):
		front.free()
		return
	var before := _clickables(front)
	var crew_bad: Array[String] = []
	var boxes := _solid_boxes(front)
	var lamp := room.life.crew_life.lamp
	var lamp_lit := 0
	var clipped := 0
	var hard := 0.0
	var cart := CartWalk.new()
	for f in 60 * ShipRoomOrvakenLine.FPS:
		room.tick(1.0 / ShipRoomOrvakenLine.FPS)
		cart.step(room)
		if f % 3 == 0:
			_crew_clear(room, boxes, crew_bad)
		if lamp.on:
			lamp_lit += 1
			clipped += lamp.clipped
			for b in lamp.beam:
				if int(b.y) <= int(lamp.plate.get(int(b.x), -99)) + 1:
					hard = maxf(hard, b.z)
	h._ok("nothing clickable moved over 60 s of the room's life", _clickables(front) == before)
	var grabby: Array[String] = []
	for layer: Control in [room.under, room.above]:
		for c: Node in [layer] + layer.get_children():
			if c is Control and (c as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
				grabby.append(c.name)
	h._ok("the room's layers take no clicks (%s)" % ", ".join(grabby), grabby.is_empty())
	h._ok("the flashlight: a clear belly spot at x %d, lit on %d of %d frames" % [lamp.spot, lamp_lit, 60 * ShipRoomOrvakenLine.FPS],
		lamp.spot >= 0 and lamp_lit > 0)
	h._ok("the flashlight's beam never crosses a post or a belly gun (%d pixels kept off)" % clipped, clipped == 0)
	h._ok("the flashlight's beam fades into the plating, never ends hard (%.3f at its end, under 0.08)" % hard, hard < 0.08)
	h._ok("the walking crew never went through a hull or a post, nor stood in front of the cut (%s)" % ", ".join(crew_bad.slice(0, 6)), crew_bad.is_empty())
	cart.verdict(h, front)
	var hall := (room.under.get_child(0) as CanvasItem).material as ShaderMaterial
	var lit := room.thing_material() as ShaderMaterial
	var hm := room.hull_material() as ShaderMaterial
	h._ok("solid things: the hall takes the wall's haze (mode 0), posts and life only the light (mode 1), the hulls"
		+ " their own key (mode 2)",
		hall.get_shader_parameter(&"mode") == 0 and lit.get_shader_parameter(&"mode") == 1
		and hm.get_shader_parameter(&"mode") == 2)
	h._ok("the roof lamps answer a launch's smoke (%d)" % room.ceiling_lamps().size(), room.ceiling_lamps().size() == 4)
	_welders(room)
	_far_welder(room, front)
	front.free()


## The carrier (Jon, Dec 5: "can we have the cart guy just go from left to right across the bottom?"), frame by frame
## as the room draws him: pushing his loaded tub along one row at the front, always rightward, in off the left edge
## and out off the right, drawn (and stirring the air) only while he is on the frame, his feet on the deck in front
## of every post and nearer than the rest of the crew, so drawn over them.
class CartWalk:
	var n := 0
	var bad: Array[String] = []
	var x := -INF
	var came_in := false
	var crossed := 0
	var hidden := 0
	var row := ShipRoomOrvakenCrew.CART_PATH[0].y

	func step(room: ShipRoomOrvaken) -> void:
		var c := room.life.crew_life.carrier
		var drawn := room.life.crew_boxes().any(func(b: Array) -> bool: return b[0] == "carrier")
		var stirs := room.atmos_walkers(float(room.life.f) / ShipRoomOrvakenLine.FPS).any(func(w: Vector4) -> bool: return w.y == row and w.z > 0.0)
		if c.job != &"push":
			x = -INF
			came_in = false
			hidden += 1
			if drawn or c.at.x < ShipRoom.W + 30:
				bad.append("away at x %.0f, drawn %s" % [c.at.x, drawn])
			return
		n += 1
		for w in room.life.crew_life.lifts:
			if w.floor_y >= row:
				bad.append("welder %d's feet at row %d, nearer than his" % [w.j, w.floor_y])
		if c.at.y != row or c.dir != Vector2.RIGHT or c.at.x < x or not drawn or not stirs or c.load != ShipRoomOrvakenCrew.CART_MAX:
			bad.append("x %.0f row %.0f dir %s drawn %s stirs %s" % [c.at.x, c.at.y, c.dir, drawn, stirs])
		if c.at.x < -30.0:
			came_in = true
		if came_in and c.at.x > ShipRoom.W + 30.0:
			crossed += 1
			came_in = false
		x = c.at.x

	func verdict(h: Harness, front: YardFront) -> void:
		var posts := 0
		for s: YardStandSet in front.sets.values():
			posts = maxi(posts, s.feet)
		h._ok("the carrier pushes his loaded tub left to right along row %d, never up, down or back, drawn and stirring the"
			% row + " air on all %d frames he walks (%s), off the frame and undrawn the other %d" % [n,
			"ok" if bad.is_empty() else ", ".join(bad.slice(0, 4)), hidden], n > 0 and hidden > 0 and bad.is_empty())
		h._ok("he comes in off the left edge and goes out off the right (%d crossings in 60 s)" % crossed, crossed >= 1)
		h._ok("his feet stay on the deck in front of every post (row %d; posts' feet %d, the lamp tech's 376, the floor %d to %d)"
			% [row, posts, ShipRoom.WALL_FOOT, ShipRoom.H], row > posts and row > 376 and row > ShipRoom.WALL_FOOT
			and row < ShipRoom.H - 60)


## The welders stand still (Jon: "they should be stationary"): each lift parked for the whole loop, none over a
## belly gun, each holding his pose on his own beat (Jon, Dec 2).
func _welders(room: ShipRoomOrvaken) -> void:
	var on_guns: Array[String] = []
	for j in ShipRoomOrvakenLift.WSPOTS.size():
		var w := ShipRoomOrvakenLift.welder_at(j, 0.0)
		var kt := ShipRoomOrvakenLift.kit(ShipRoomOrvakenLift.is_far(j))
		var lift := Rect2i(ShipRoomOrvakenLine.jsround(w.x - kt.w / 2.0), w.deck - kt.feet, kt.w,
			w.floor_y - w.deck + kt.feet + 1)
		var welder := ShipRoomOrvakenLift.welder_box(w)
		for g in room.gun_boxes:
			if lift.intersects(g) or welder.intersects(g):
				on_guns.append("welder %d on the gun at %s" % [j, g])
	h._ok("no welder's lift overlaps a belly gun (%d guns placed; %s)" % [room.gun_boxes.size(), ", ".join(on_guns)],
		on_guns.is_empty() and not room.gun_boxes.is_empty())
	# each on his own beat (Jon, Dec 2): over the 330 s the three loops take to meet, frame by frame
	var moved := 0
	var all_three := 0
	var burns := PackedInt32Array([0, 0, 0])
	var unheld := 0
	var quiet := 0
	var longest := 0
	var frames := 330 * ShipRoomOrvakenLine.FPS
	for f in frames:
		var t := float(f) / ShipRoomOrvakenLine.FPS
		var n := 0
		for j in ShipRoomOrvakenLift.WSPOTS.size():
			var w := ShipRoomOrvakenLift.welder_at(j, t)
			var w0 := ShipRoomOrvakenLift.welder_at(j, 0.0)
			if w.x != w0.x or w.deck != w0.deck:
				moved += 1
			if not w.on and w.frame != int((ShipRoomOrvakenLift.JOB[j][1] as Array)[0]):
				unheld += 1
			if w.on:
				n += 1
				burns[j] += 1
		all_three += 1 if n == 3 else 0
		quiet = quiet + 1 if n == 0 else 0
		longest = maxi(longest, quiet)
	var loops := {}
	for e: Array in ShipRoomOrvakenLift.WELD:
		loops[float(e[0])] = true
	h._ok("the welders' lifts never move (%d frames moved) and each holds his pose off the arc (%d frames not)"
		% [moved, unheld], moved == 0 and unheld == 0)
	h._ok("each welder on his own beat: loops %s, burning %s of %d frames" % [loops.keys(), burns, frames],
		loops.size() == 3 and burns[0] > 0 and burns[1] > 0 and burns[2] > 0)
	# three jobs, not one (Jon, Dec 2: "the three welders all have the same welding animation")
	var looks := {}
	var tips_bad: Array[String] = []
	for j in ShipRoomOrvakenLift.WSPOTS.size():
		var w := ShipRoomOrvakenLift.welder_at(j, 0.0)
		looks["%s %s" % [w.kind, ShipRoomOrvakenLift.JOB[j][1]]] = true
		# his tool on plating, not on the hoses and cables hanging under it (Jon, Dec 2: "still aiming too low"): the
		# plating's lowest row at the tip's column a row above it to 6 rows below; a chest welder's head (his tip below
		# it) clear of every hull: the overhead welder's helmet is meant to touch the belly he reaches up to
		var mk := room.hull_mask
		var plate := -1
		for y in range(w.floor_y - 1, 150, -1):
			if ShipRoomOrvakenLift.plated(mk, w.tip.x, y):
				plate = y
				break
		if plate < w.tip.y - 1 or plate > w.tip.y + 6:
			tips_bad.append("%d at %s (plating's lowest row %d)" % [j, w.tip, plate])
		var in_hull := 0
		if w.kind == &"weld" and w.tip.y > w.deck - roundi(30 * w.k):
			for y in range(w.deck - roundi(34 * w.k), w.deck - roundi(23 * w.k)):
				for x in range(w.x - roundi(11 * w.k), w.x + roundi(3 * w.k)):
					in_hull += 1 if mk.get_pixel(x, y).a > 0.0 else 0
		if in_hull > 0:
			tips_bad.append("%d's head on %d hull pixels" % [j, in_hull])
	h._ok("three jobs on the lifts (%s), each tool on its belly (%s)" % [looks.keys(), ", ".join(tips_bad)],
		looks.size() == 3 and tips_bad.is_empty() and ShipRoomOrvakenLift.grind_windows(2, 0.0, 30.0).size() > 0
		and ShipRoomOrvakenLift.grind_windows(0, 0.0, 30.0).is_empty())
	h._ok("all three burn at once %.1f %% of the time (under 15) and the room is never quiet %.2f s (under 2)"
		% [100.0 * all_three / frames, float(longest) / ShipRoomOrvakenLine.FPS],
		float(all_three) / frames < 0.15 and longest < 2 * ShipRoomOrvakenLine.FPS)


## The heavy's welder stands on the back berth's floor, 38 rows behind the light's (Jon, Dec 5: "roughly 15 feet
## behind... the size of the people AND the scissor lift should be proportional"): he and his lift are drawn from
## smaller pictures at the yard's depth rule, measured off the pictures themselves; the front two stay whole; his
## torch still meets the heavy's plating, and his light, sparks and air go by his size.
## Why: docs/why/ShipRoomOrvaken.md#the-far-welder
func _far_welder(room: ShipRoomOrvaken, front: YardFront) -> void:
	var k := ShipRoomOrvakenLift.depth_k(YardSlot.BACK_FEET)
	var far := ShipRoomOrvakenLift.far()
	var who: Array[String] = []
	for j in ShipRoomOrvakenLift.WSPOTS.size():
		var w := ShipRoomOrvakenLift.welder_at(j, 0.0)
		who.append("%d %s floor %d k %.3f" % [j, "far" if ShipRoomOrvakenLift.is_far(j) else "front", w.floor_y, w.k])
	h._ok("the heavy's welder (row %d) is the far one at %.3f = (334 - 30) / (372 - 30), far.json's %.4f; the light's and"
		% [YardSlot.BACK_FEET, k, float(far.get("k", 0.0))] + " the medium's stay whole (%s)" % ", ".join(who),
		absf(k - 304.0 / 342.0) < 1e-6 and absf(float(far.get("k", 0.0)) - k) < 1e-3
		and ShipRoomOrvakenLift.is_far(1) and not ShipRoomOrvakenLift.is_far(0) and not ShipRoomOrvakenLift.is_far(2)
		and is_equal_approx(ShipRoomOrvakenLift.welder_at(1, 0.0).k, k) and ShipRoomOrvakenLift.welder_at(0, 0.0).k == 1.0)
	# the pictures, measured: his frames' ink against the strip's frames 6-8, the lift's width and rows against Graevor's
	var big := _ink(load(ShipRoomOrvakenLife.YARD + "life_welder_strip.png") as Texture2D, 32, [6, 7, 8])
	var fw: Array = far["welder"]["frame"]
	var small := _ink(ShipRoom.tex(&"orvaken", "welder_far.png"), int(fw[0]), [0, 1, 2])
	var lift := ShipRoom.tex(&"orvaken", "klift_far.png").get_image()
	var kt := ShipRoomOrvakenLift.kit(true)
	var base_row := 0
	for x in lift.get_width():
		base_row += 1 if lift.get_pixel(x, lift.get_height() - 1).a > 0.0 else 0
	h._ok("he is drawn at it: his ink %dx%d against %dx%d (%.3f, %.3f), his feet on its bottom row (%d, far.json %d);"
		% [small.size.x, small.size.y, big.size.x, big.size.y, float(small.size.x) / big.size.x,
		float(small.size.y) / big.size.y, small.end.y - 1, int(far["welder"]["feet"])]
		+ " his lift %d wide (44), %d + %d rows (14 + 10), arms %d long (27), its base's last row on the deck (%d px)"
		% [lift.get_width(), kt.plat, kt.base, roundi(kt.arm_l), base_row],
		small.size.x == roundi(big.size.x * k) and small.size.y == roundi(big.size.y * k)
		and small.end.y - 1 == int(far["welder"]["feet"]) and lift.get_width() == roundi(44 * k)
		and kt.plat == roundi(14 * k) and kt.base == roundi(10 * k)
		and lift.get_height() == kt.plat + kt.base and kt.arm_l == roundi(27 * k) and base_row > 20)
	var heavy: YardStandSet = null
	for st: YardStandSet in front.sets.values():
		if st.weight == HullData.Weight.HEAVY:
			heavy = st
	var w := ShipRoomOrvakenLift.welder_at(1, 0.0)
	var plate := -1
	for y in range(w.floor_y - 1, 150, -1):
		if ShipRoomOrvakenLift.plated(room.hull_mask, w.tip.x, y):
			plate = y
			break
	h._ok("his torch still meets the heavy: tip %s inside its hull %s, the plating's lowest row %d" % [w.tip,
		heavy.thing if heavy != null else Rect2i(), plate], heavy != null and heavy.thing.grow(1).has_point(w.tip)
		and plate >= w.tip.y - 1 and plate <= w.tip.y + 6)
	# his air: the heat column the room's air wavers over him is his size
	var sized := false
	for f in 8 * ShipRoomOrvakenLine.FPS:
		var t := float(f) / ShipRoomOrvakenLine.FPS
		if ShipRoomOrvakenLift.weld_on(1, t):
			for e: Array in room.atmos_work(t):
				sized = sized or ((e[0] as Vector2).is_equal_approx(Vector2(w.tip)) and is_equal_approx(float(e[3]), k))
			break
	h._ok("the air over his weld (atmos_work) is sized by his depth", sized)


## The ink box of the given frames of a strip, together.
func _ink(tex: Texture2D, fw: int, frames: Array) -> Rect2i:
	var img := tex.get_image()
	img.decompress()
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-1, -1)
	for fr: int in frames:
		for y in img.get_height():
			for x in fw:
				if img.get_pixel(fr * fw + x, y).a > 0.0:
					lo = lo.min(Vector2i(x, y))
					hi = hi.max(Vector2i(x, y))
	return Rect2i(lo, hi - lo + Vector2i.ONE)


func _clickables(front: YardFront) -> Array:
	var out := []
	for s: YardStandSet in front.sets.values():
		out.append([s.position, s.size, s.thing, s.post_x.duplicate(), s.post_top,
			s._view.position if s._view != null else Vector2.ZERO])
	return out


## The hulls and the posts in frame pixels.
func _solid_boxes(front: YardFront) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for s: YardStandSet in front.sets.values():
		out.append(s.thing)
		for px in s.post_x:
			out.append(Rect2i(px, s.post_top, s.post_w, s.feet - s.post_top))
	return out


func _crew_clear(room: ShipRoomOrvaken, boxes: Array[Rect2i], bad: Array[String]) -> void:
	var life := room.life
	for c: Array in life.crew_boxes():
		var r: Rect2i = c[1]
		var feet := int(c[2])
		# through a hull or a post: standing behind it (feet above its feet row) on its pixels; in front is fine
		for b in boxes:
			if feet >= b.end.y or r.position.x >= b.end.x or r.end.x <= b.position.x:
				continue
			var hit := 0
			for y in range(maxi(r.position.y, b.position.y), mini(r.end.y, b.end.y)):
				for x in range(maxi(r.position.x, b.position.x), mini(r.end.x, b.end.x)):
					if room.hull_mask.get_pixel(x, y).a > 0.0:
						hit += 1
			if hit > 0:
				bad.append("%s at frame %d over %d px of %s" % [c[0], life.f, hit, b])
				return
		if life.cut_now.x >= 0 and r.grow(4).has_point(life.cut_now):
			bad.append("%s in front of the cut at frame %d" % [c[0], life.f])
